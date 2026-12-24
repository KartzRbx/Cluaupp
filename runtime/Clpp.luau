--!strict
-- O que a CL++ faz diferente do Luau. O gerador só usa este módulo onde a
-- diferença aparece; ver docs/saida-luau.md, seção 5.

local Clpp = {}

-- Descreve como escrever um valor: "float", a tabela de um enum, ou
-- { of = Shape } para o que está dentro de uma coleção.
export type Shape = any

----- Numbers -----

-- Sem expoente: 1e-07 vira 0.0000001.
local function plain(value: number): string
	if value ~= value then
		return "NaN"
	end
	local text = tostring(value)
	local sign, digits, exponent = string.match(text, "^(-?)([%d%.]+)e([%+%-]%d+)$")
	if not sign or not digits or not exponent then
		return text
	end
	local whole, fraction = string.match(digits, "^(%d+)%.?(%d*)$")
	local all = (whole or "") .. (fraction or "")
	local point = #(whole or "") + (tonumber(exponent) :: number)
	if point <= 0 then
		return sign .. "0." .. string.rep("0", -point) .. all
	elseif point >= #all then
		return sign .. all .. string.rep("0", point - #all)
	end
	return sign .. string.sub(all, 1, point) .. "." .. string.sub(all, point + 1)
end

function Clpp.idiv(a: number, b: number): number
	if b == 0 then
		error("division by zero", 0)
	end
	local quotient = a / b
	return if quotient < 0 then math.ceil(quotient) else math.floor(quotient)
end

function Clpp.imod(a: number, b: number): number
	if b == 0 then
		error("division by zero", 0)
	end
	-- "+ 0" tira o sinal do zero (-4 % 2 é 0, não -0).
	return math.fmod(a, b) + 0
end

function Clpp.whole(value: number): number
	if value % 1 ~= 0 then
		error(
			`number needs a whole number, got {Clpp.float(value)} (convert with Math.floor, Math.round or Math.trunc)`,
			0
		)
	end
	return value
end

function Clpp.trunc(value: number): number
	return if value < 0 then math.ceil(value) else math.floor(value)
end

-- Um número guardado num tipo menor dá a volta, como na CL++.
local function wrapper(bits: number, signed: boolean): (number) -> number
	local size = 2 ^ bits
	local half = size / 2
	return if signed
		then function(value: number): number
			return (value + half) % size - half
		end
		else function(value: number): number
			return value % size
		end
end

Clpp.i8 = wrapper(8, true)
Clpp.i16 = wrapper(16, true)
Clpp.i32 = wrapper(32, true)
Clpp.u8 = wrapper(8, false)
Clpp.u16 = wrapper(16, false)
Clpp.u32 = wrapper(32, false)

-- O float mais perto com essa quantidade de bits de precisão.
local function rounder(bits: number): (number) -> number
	return function(value: number): number
		if value == 0 or value ~= value or math.abs(value) == math.huge then
			return value
		end
		local mantissa, exponent = math.frexp(value)
		return math.ldexp(math.round(mantissa * 2 ^ bits) / 2 ^ bits, exponent)
	end
end

Clpp.f32 = rounder(24)
Clpp.f16 = rounder(11)

function Clpp.fail(message: string): any
	error(message, 0)
end

-- Só com --checked: no jogo sai math.sqrt, que devolve NaN.
function Clpp.sqrt(value: number): number
	if value < 0 then
		error(`Math.sqrt of a negative number ({plain(value)})`, 0)
	end
	return math.sqrt(value)
end

function Clpp.cbrt(value: number): number
	return math.sign(value) * math.abs(value) ^ (1 / 3)
end

function Clpp.isInt(value: any, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

function Clpp.isWhole(value: any): boolean
	return type(value) == "number" and value % 1 == 0
end

----- Text -----

-- Um float como a CL++ escreve: 2.0, não 2. Um f32 ou f16 sai com os dígitos
-- que bastam para ele: 0.1, não 0.10000000149011612.
function Clpp.float(value: number?, size: string?): string
	if value == nil then
		return "null"
	end
	local text = plain(value)
	if (size == "f32" or size == "f16") and value % 1 ~= 0 then
		local round = if size == "f32" then Clpp.f32 else Clpp.f16
		for digits = 1, 9 do
			local short = tonumber(string.format(`%.{digits}g`, value)) :: number
			if round(short) == value then
				return plain(short)
			end
		end
	end
	if value % 1 == 0 and math.abs(value) < 1e16 then
		return text .. ".0"
	end
	return text
end

local Packed: any = {}

local function write(value: any, shape: Shape, nested: boolean): string
	local kind = type(value)
	if value == nil then
		return "null"
	elseif kind == "string" then
		return if nested then `"{value}"` else value
	elseif kind == "number" then
		return if type(shape) == "string" then Clpp.float(value, shape) else plain(value)
	elseif kind == "function" then
		return "function"
	elseif kind ~= "table" then
		return tostring(value)
	end
	local meta: any = getmetatable(value)
	if meta == Packed then
		shape = { of = if string.sub(value.kind, 1, 1) == "f" then value.kind else nil }
	elseif type(meta) == "table" and meta.__name then
		return `{meta.__name} \{...}`
	end
	if type(shape) == "table" and shape.__enum and value.kind then
		local fields = shape.__enum[value.kind]
		local text = `{shape.__enum.name}::{value.kind}`
		if #fields == 0 then
			return text
		end
		local parts = {}
		for _, field in fields do
			table.insert(parts, write(value[field.name], field.shape, true))
		end
		return `{text}({table.concat(parts, ", ")})`
	end
	local inner = if type(shape) == "table" then shape.of else nil
	local parts = {}
	if #value > 0 or next(value) == nil then
		for _, item in value do
			table.insert(parts, write(item, inner, true))
		end
		return `\{{table.concat(parts, ", ")}}`
	end
	for _, key in Clpp.keys(value) do
		table.insert(parts, `[{write(key, nil, true)}] = {write(value[key], inner, true)}`)
	end
	return `\{{table.concat(parts, ", ")}}`
end

-- Qualquer valor em texto, como a CL++ escreve.
function Clpp.text(value: any, shape: Shape?): string
	return write(value, shape, false)
end

-- A mensagem de um erro capturado sem tipo.
function Clpp.message(err: any): string
	if type(err) ~= "table" then
		local text = tostring(err)
		if string.find(text, "attempt to modify a readonly table", 1, true) then
			return "cannot change a frozen value (it was frozen with freeze(); call unfreeze() first)"
		end
		-- O Luau põe "arquivo:linha:" nos erros dele.
		return string.match(text, "^[^\n]-:%d+: (attempt to .*)$") or text
	end
	local meta: any = getmetatable(err)
	local name = if type(meta) == "table" and meta.__name then meta.__name else "error"
	return if err.Message ~= nil then `{name}: {err.Message}` else name
end

function Clpp.len(value: any): number
	if type(value) == "string" then
		return utf8.len(value) or #value
	elseif #value > 0 then
		return #value
	end
	local count = 0
	for _ in value do
		count += 1
	end
	return count
end

-- Também com acento: À <-> à (o string.lower só conhece A-Z).
function Clpp.lower(text: string): string
	return (string.gsub(string.lower(text), "\195([\128-\158])", function(letter: string): string
		local code = string.byte(letter)
		return "\195" .. string.char(if code == 151 then code else code + 32)
	end))
end

function Clpp.upper(text: string): string
	return (string.gsub(string.upper(text), "\195([\160-\190])", function(letter: string): string
		local code = string.byte(letter)
		return "\195" .. string.char(if code == 183 then code else code - 32)
	end))
end

function Clpp.chars(text: string): { string }
	local letters = {}
	for _, code in utf8.codes(text) do
		table.insert(letters, utf8.char(code))
	end
	return letters
end

local function outOfRange(index: number, length: number): never
	error(`index {index} is out of range (length {length})`, 0)
end

-- A letra `index`, contando letras (e não bytes) a partir de 0.
function Clpp.char(text: string, index: number): string
	local from = if index >= 0 then utf8.offset(text, index + 1) else nil
	if not from or from > #text then
		outOfRange(index, utf8.len(text) or #text)
	end
	local after = utf8.offset(text, 2, from :: number) or #text + 1
	return string.sub(text, from :: number, after - 1)
end

function Clpp.sub(text: string, from: number, to: number): string
	local length = utf8.len(text) or #text
	from = math.clamp(from, 0, length)
	to = math.clamp(to, from, length)
	local first = utf8.offset(text, from + 1) or #text + 1
	local last = utf8.offset(text, to + 1) or #text + 1
	return string.sub(text, first, last - 1)
end

-- Posição em bytes -> posição em letras (a partir de 0).
local function letterAt(text: string, byte: number?): number
	if not byte then
		return -1
	end
	return utf8.len(string.sub(text, 1, byte - 1)) or byte - 1
end

function Clpp.indexOf(text: string, part: string): number
	return letterAt(text, (string.find(text, part, 1, true)))
end

function Clpp.lastIndexOf(text: string, part: string): number
	for at = #text - #part + 1, 1, -1 do
		if string.sub(text, at, at + #part - 1) == part then
			return letterAt(text, at)
		end
	end
	return -1
end

function Clpp.countText(text: string, part: string): number
	return if part == "" then Clpp.len(text) + 1 else #string.split(text, part) - 1
end

function Clpp.replace(text: string, from: string, to: string): string
	if from == "" then
		return text
	end
	return table.concat(string.split(text, from), to)
end

function Clpp.reverseText(text: string): string
	return table.concat(Clpp.reverse(Clpp.chars(text)))
end

function Clpp.pad(text: string, width: number, fill: string, left: boolean): string
	local missing = width - Clpp.len(text)
	if missing <= 0 or fill == "" then
		return text
	end
	local padding = Clpp.sub(string.rep(fill, missing), 0, missing)
	return if left then padding .. text else text .. padding
end

function Clpp.toNumber(text: string): number
	local value = tonumber(text)
	if not value then
		error(`cannot convert "{text}" to a number`, 0)
	end
	return value :: number
end

function Clpp.trim(text: string): string
	return (string.match(text, "^%s*(.-)%s*$")) :: string
end

function Clpp.trimStart(text: string): string
	return (string.match(text, "^%s*(.*)$")) :: string
end

function Clpp.trimEnd(text: string): string
	return (string.match(text, "^(.-)%s*$")) :: string
end

function Clpp.startsWith(text: string, prefix: string): boolean
	return string.sub(text, 1, #prefix) == prefix
end

function Clpp.endsWith(text: string, suffix: string): boolean
	return suffix == "" or string.sub(text, -#suffix) == suffix
end

-- Text.format: cada {} recebe o próximo valor.
function Clpp.format(template: string, ...: any): string
	local values = { ... }
	local given = select("#", ...)
	local at = 0
	return (string.gsub(template, "{}", function()
		at += 1
		if at > given then
			error(`Text.format: the template has more \{} than values ({given})`, 0)
		end
		return Clpp.text(values[at])
	end))
end

----- Checks -----

function Clpp.assert(condition: any, message: string)
	if not condition then
		error(if message == "" then "assertion failed" else `assertion failed: {message}`, 0)
	end
end

-- Mesmo conteúdo: enums, arrays e dicionários por dentro; defs por identidade
-- (ou pelo __eq de um value def).
function Clpp.same(a: any, b: any): boolean
	if a == b then
		return true
	elseif Clpp.isPacked(a) and Clpp.isPacked(b) then
		return Clpp.same(a:toTable(), b:toTable())
	elseif type(a) ~= "table" or type(b) ~= "table" or getmetatable(a) or getmetatable(b) then
		return false
	end
	for key, value in a do
		if not Clpp.same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function Clpp.assertEqual(actual: any, expected: any, _message: string?)
	if not Clpp.same(actual, expected) then
		if type(actual) == "string" and type(expected) == "string" and string.find(expected, "\n") then
			local got, wanted = string.split(actual, "\n"), string.split(expected, "\n")
			for at, line in wanted do
				if got[at] ~= line then
					error(
						`assertEqual failed at line {at} of {#wanted}\n  expected: {line}\n  got:      {got[at] or ""}`,
						0
					)
				end
			end
		end
		error(
			`assertEqual failed\n  expected: {write(expected, nil, true)}\n  got:      {write(actual, nil, true)}`,
			0
		)
	end
end

----- Collections -----

-- Leitura conferida (cluaupp --checked), com os erros da CL++.
function Clpp.at<T>(list: { T }, index: number): T
	if index < 0 or index >= #list then
		outOfRange(index, #list)
	end
	return list[index + 1]
end

function Clpp.get<K, V>(map: { [K]: V }, key: K): V
	local value = map[key]
	if value == nil then
		error(`key {Clpp.text(key)} not found in dictionary`, 0)
	end
	return value
end

function Clpp.getOr<K, V>(map: { [K]: V }, key: K, fallback: V): V
	local value = map[key]
	return if value == nil then fallback else value
end

function Clpp.set<T>(list: { T }, index: number, value: T)
	if index < 0 or index >= #list then
		outOfRange(index, #list)
	end
	list[index + 1] = value
end

function Clpp.pop<T>(list: { T }): T
	if Clpp.isPacked(list) then
		return (list :: any):pop()
	elseif #list == 0 then
		error("pop() on an empty array", 0)
	end
	return table.remove(list) :: T
end

function Clpp.remove<T>(list: { T }, index: number): T
	if Clpp.isPacked(list) then
		return (list :: any):remove(index)
	elseif index < 0 or index >= #list then
		error(`remove index {index} is out of range (length {#list})`, 0)
	end
	return table.remove(list, index + 1) :: T
end

function Clpp.removeKey<K, V>(map: { [K]: V }, key: K): V?
	local value = map[key]
	map[key] = nil
	return value
end

-- a .. b fora de um `for`, com o fim de fora.
function Clpp.range(from: number, to: number): { number }
	local list = {}
	for value = from, to - 1 do
		table.insert(list, value)
	end
	return list
end

function Clpp.slice<T>(list: { T }, from: number, to: number): { T }
	if Clpp.isPacked(list) then
		return (list :: any):slice(from, to)
	end
	from = math.clamp(from, 0, #list)
	to = math.clamp(to, from, #list)
	return table.move(list, from + 1, to, 1, {})
end

-- As chaves em ordem estável: o Luau não guarda a ordem de inserção.
function Clpp.keys<K>(map: { [K]: any }): { K }
	local keys = {}
	for key in map do
		table.insert(keys, key)
	end
	table.sort(keys, function(a: any, b: any)
		if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then
			return a < b
		end
		return tostring(a) < tostring(b)
	end)
	return keys
end

function Clpp.values<V>(map: { [any]: V }): { V }
	local values = {}
	for _, key in Clpp.keys(map) do
		table.insert(values, map[key])
	end
	return values
end

function Clpp.merge<K, V>(a: { [K]: V }, b: { [K]: V }): { [K]: V }
	local merged = table.clone(a)
	for key, value in b do
		merged[key] = value
	end
	return merged
end

function Clpp.reverse<T>(list: { T }): { T }
	local reversed = {}
	for at = #list, 1, -1 do
		table.insert(reversed, list[at])
	end
	return reversed
end

function Clpp.sorted<T>(list: { T }): { T }
	local copy = table.clone(list)
	Clpp.sort(copy)
	return copy
end

-- Em ordem, com NaN no fim.
function Clpp.sort<T>(list: { T })
	if Clpp.isPacked(list) then
		(list :: any):sort()
		return
	end
	table.sort(list, function(a: any, b: any): boolean
		if a ~= a or b ~= b then
			return a == a
		end
		return a < b
	end)
end

function Clpp.count<T>(list: { T }, wanted: T): number
	local count = 0
	for _, item in list do
		if item == wanted then
			count += 1
		end
	end
	return count
end

function Clpp.concat<T>(a: { T }, b: { T }): { T }
	return table.move(b, 1, #b, #a + 1, table.clone(a))
end

function Clpp.unique<T>(list: { T }): { T }
	local result = {}
	for _, item in list do
		if not table.find(result, item) then
			table.insert(result, item)
		end
	end
	return result
end

function Clpp.sum(list: { number }): number
	local total = 0
	for _, item in list do
		total += item
	end
	return total
end

function Clpp.choice<T>(list: { T }): T
	return Clpp.at(list, math.random(0, #list - 1))
end

function Clpp.shuffle<T>(list: { T }): { T }
	local shuffled = table.clone(list)
	for at = #shuffled, 2, -1 do
		local other = math.random(1, at)
		shuffled[at], shuffled[other] = shuffled[other], shuffled[at]
	end
	return shuffled
end

function Clpp.date(seconds: number): { [string]: number }
	local date: any = os.date("!*t", seconds)
	return {
		year = date.year,
		month = date.month,
		day = date.day,
		hour = date.hour,
		minute = date.min,
		second = date.sec,
		weekday = date.wday - 1,
	}
end

----- Packed -----

-- Um array de números com tamanho (i8, u16, f32...) ou de value defs só com
-- eles. Os itens moram lado a lado num buffer: um i16 gasta 2 bytes, não 16.
export type Packed<T> = {
	data: buffer,
	count: number,
	kind: string,
	get: (self: Packed<T>, index: number) -> T,
	set: (self: Packed<T>, index: number, value: T) -> (),
	push: (self: Packed<T>, value: T) -> (),
	pop: (self: Packed<T>) -> T,
	insert: (self: Packed<T>, index: number, value: T) -> (),
	remove: (self: Packed<T>, index: number) -> T,
	find: (self: Packed<T>, value: T) -> number,
	slice: (self: Packed<T>, from: number, to: number) -> Packed<T>,
	sort: (self: Packed<T>) -> (),
	clone: (self: Packed<T>) -> Packed<T>,
	toTable: (self: Packed<T>) -> { T },
	iter: (self: Packed<T>) -> () -> (number?, T),
}

-- Como ler e guardar um item: vem de um nome ("i16") ou de Clpp.layout.
export type Layout = {
	kind: string,
	size: number,
	read: (data: buffer, offset: number) -> any,
	write: (data: buffer, offset: number, value: any) -> (),
}

local LAYOUTS: { [string]: Layout } = {
	i8 = { kind = "i8", size = 1, read = buffer.readi8, write = buffer.writei8 },
	u8 = { kind = "u8", size = 1, read = buffer.readu8, write = buffer.writeu8 },
	i16 = { kind = "i16", size = 2, read = buffer.readi16, write = buffer.writei16 },
	u16 = { kind = "u16", size = 2, read = buffer.readu16, write = buffer.writeu16 },
	i32 = { kind = "i32", size = 4, read = buffer.readi32, write = buffer.writei32 },
	u32 = { kind = "u32", size = 4, read = buffer.readu32, write = buffer.writeu32 },
	i64 = { kind = "i64", size = 8, read = buffer.readf64, write = buffer.writef64 },
	u64 = { kind = "u64", size = 8, read = buffer.readf64, write = buffer.writef64 },
	f32 = { kind = "f32", size = 4, read = buffer.readf32, write = buffer.writef32 },
	f64 = { kind = "f64", size = 8, read = buffer.readf64, write = buffer.writef64 },
	f16 = {
		kind = "f16",
		size = 4,
		read = buffer.readf32,
		write = function(data: buffer, offset: number, value: number)
			buffer.writef32(data, offset, Clpp.f16(value))
		end,
	},
	bool = {
		kind = "bool",
		size = 1,
		read = function(data: buffer, offset: number): boolean
			return buffer.readu8(data, offset) ~= 0
		end,
		write = function(data: buffer, offset: number, value: boolean)
			buffer.writeu8(data, offset, if value then 1 else 0)
		end,
	},
}

-- Os campos de um value def, um depois do outro.
function Clpp.layout(def: any, fields: { { string } }): Layout
	local size = 0
	local parts: { { name: string, offset: number, layout: Layout } } = {}
	for _, field in fields do
		local layout = LAYOUTS[field[2]]
		table.insert(parts, { name = field[1], offset = size, layout = layout })
		size += layout.size
	end
	return {
		kind = "record",
		size = size,
		read = function(data: buffer, offset: number): any
			local value: any = {}
			for _, part in parts do
				value[part.name] = part.layout.read(data, offset + part.offset)
			end
			return table.freeze(setmetatable(value, def))
		end,
		write = function(data: buffer, offset: number, value: any)
			for _, part in parts do
				part.layout.write(data, offset + part.offset, value[part.name])
			end
		end,
	}
end

function Clpp.isPacked(value: any): boolean
	return type(value) == "table" and getmetatable(value) == Packed
end

-- Um array novo no buffer; `items` pode ser uma tabela ou outro Packed.
function Clpp.packed(shape: string | Layout, items: any?): any
	local layout: Layout = if type(shape) == "string" then LAYOUTS[shape] else shape
	if items and Clpp.isPacked(items) and items.layout == layout then
		return items
	end
	local count = if items then #items else 0
	local self = setmetatable({
		data = buffer.create(math.max(count, 4) * layout.size),
		count = count,
		kind = layout.kind,
		layout = layout,
	}, Packed)
	if items then
		for at = 1, count do
			layout.write(self.data, (at - 1) * layout.size, items[at])
		end
	end
	return self
end

-- Num código genérico (array<T>) ele se comporta como uma tabela.
function Packed.__index(self: any, key: any): any
	if type(key) ~= "number" then
		return Packed[key]
	elseif key < 1 or key > self.count then
		return nil
	end
	return self.layout.read(self.data, (key - 1) * self.layout.size)
end

function Packed.__newindex(self: any, key: any, value: any)
	self:set(key - 1, value)
end

function Packed.__len(self: any): number
	return self.count
end

function Packed.__iter(self: any): (any, any, number)
	return function(_: any, at: number): (number?, any)
		if at >= self.count then
			return nil, nil
		end
		return at + 1, self.layout.read(self.data, at * self.layout.size)
	end,
		self,
		0
end

-- `for _, item in list:iter() do`: igual ao __iter, com o tipo do item.
function Packed.iter(self: any): any
	local at = 0
	local count = self.count
	return function(): (number?, any)
		if at >= count then
			return nil, nil
		end
		at += 1
		return at, self.layout.read(self.data, (at - 1) * self.layout.size)
	end
end

function Packed.get(self: any, index: number): any
	if index < 0 or index >= self.count then
		outOfRange(index, self.count)
	end
	return self.layout.read(self.data, index * self.layout.size)
end

local function checkWritable(self: any)
	if table.isfrozen(self) then
		error("attempt to modify a readonly table", 0)
	end
end

function Packed.set(self: any, index: number, value: any)
	checkWritable(self)
	if index < 0 or index >= self.count then
		outOfRange(index, self.count)
	end
	self.layout.write(self.data, index * self.layout.size, value)
end

-- Dobra o buffer quando enche, para o push não copiar tudo toda vez.
local function reserve(self: any)
	local used = self.count * self.layout.size
	if used + self.layout.size > buffer.len(self.data) then
		local larger = buffer.create(math.max(used * 2, 4 * self.layout.size))
		buffer.copy(larger, 0, self.data, 0, used)
		self.data = larger
	end
end

function Packed.push(self: any, value: any)
	checkWritable(self)
	reserve(self)
	self.layout.write(self.data, self.count * self.layout.size, value)
	self.count += 1
end

function Packed.pop(self: any): any
	if self.count == 0 then
		error("pop() on an empty array", 0)
	end
	self.count -= 1
	return self.layout.read(self.data, self.count * self.layout.size)
end

function Packed.insert(self: any, index: number, value: any)
	checkWritable(self)
	if index < 0 or index > self.count then
		error(`insert index {index} is out of range (length {self.count})`, 0)
	end
	reserve(self)
	local size = self.layout.size
	buffer.copy(self.data, (index + 1) * size, self.data, index * size, (self.count - index) * size)
	self.layout.write(self.data, index * size, value)
	self.count += 1
end

function Packed.remove(self: any, index: number): any
	checkWritable(self)
	if index < 0 or index >= self.count then
		error(`remove index {index} is out of range (length {self.count})`, 0)
	end
	local size = self.layout.size
	local value = self.layout.read(self.data, index * size)
	buffer.copy(self.data, index * size, self.data, (index + 1) * size, (self.count - index - 1) * size)
	self.count -= 1
	return value
end

function Packed.find(self: any, value: any): number
	for at = 0, self.count - 1 do
		if self.layout.read(self.data, at * self.layout.size) == value then
			return at
		end
	end
	return -1
end

function Packed.slice(self: any, from: number, to: number): any
	from = math.clamp(from, 0, self.count)
	to = math.clamp(to, from, self.count)
	local part = Clpp.packed(self.layout)
	local size = self.layout.size
	part.count = to - from
	part.data = buffer.create(math.max(part.count, 4) * size)
	buffer.copy(part.data, 0, self.data, from * size, part.count * size)
	return part
end

function Packed.clone(self: any): any
	return self:slice(0, self.count)
end

function Packed.toTable(self: any): { any }
	local items = table.create(self.count)
	for at = 0, self.count - 1 do
		items[at + 1] = self.layout.read(self.data, at * self.layout.size)
	end
	return items
end

function Packed.sort(self: any)
	checkWritable(self)
	local items = self:toTable()
	Clpp.sort(items)
	for at, item in items do
		self.layout.write(self.data, (at - 1) * self.layout.size, item)
	end
end

-- Os quatro abaixo servem para os dois tipos de array: o gerador só os usa
-- quando não sabe qual é (dentro de um array<T>).
function Clpp.push(list: any, value: any)
	if Clpp.isPacked(list) then
		list:push(value)
	else
		table.insert(list, value)
	end
end

function Clpp.insert(list: any, index: number, value: any)
	if Clpp.isPacked(list) then
		list:insert(index, value)
	else
		table.insert(list, index + 1, value)
	end
end

function Clpp.find(list: any, value: any): number
	return if Clpp.isPacked(list) then list:find(value) else (table.find(list, value) or 0) - 1
end

function Clpp.clone(value: any): any
	return if Clpp.isPacked(value) then value:clone() else table.clone(value)
end

-- Congela um valor e tudo dentro dele (o resultado de um comptime).
function Clpp.deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value :: any) then
		table.freeze(value :: any)
		if not Clpp.isPacked(value) then
			for _, item in value :: any do
				Clpp.deepFreeze(item)
			end
		end
	end
	return value
end

----- Types -----

-- `value:is<Def>`, subindo a herança.
function Clpp.isDef(value: any, def: any): boolean
	if type(value) ~= "table" then
		return false
	end
	local meta: any = getmetatable(value)
	while type(meta) == "table" do
		if meta == def then
			return true
		end
		local above: any = getmetatable(meta)
		meta = if type(above) == "table" then above.__index else nil
	end
	return false
end

function Clpp.isEnum(value: any, enum: any): boolean
	return type(value) == "table" and value.kind ~= nil and enum.__enum[value.kind] ~= nil
end

-- A instância, se ela for dessa classe; senão nil.
function Clpp.cast(value: any, class: string): any
	return if typeof(value) == "Instance" and value:IsA(class) then value else nil
end

-- Cria uma instância no meio de uma expressão, com o Parent por último.
function Clpp.create(class: string, properties: { [string]: any }, parent: any?): any
	local instance = (Instance :: any).new(class)
	for name, value in properties do
		instance[name] = value
	end
	instance.Parent = parent
	return instance
end

-- `check` confere cada item: `:is<array<number>>`.
function Clpp.isArray(value: any, check: ((any) -> boolean)?): boolean
	if type(value) ~= "table" or (getmetatable(value) ~= nil and not Clpp.isPacked(value)) or (#value == 0 and next(value) ~= nil) then
		return false
	end
	if check then
		for _, item in value do
			if not check(item) then
				return false
			end
		end
	end
	return true
end

function Clpp.isDictionary(value: any): boolean
	return type(value) == "table" and getmetatable(value) == nil and #value == 0 and value.kind == nil
end

return table.freeze(Clpp)
