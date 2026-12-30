--!strict
-- O que a CL++ faz diferente do Luau. O gerador só usa este módulo onde a
-- diferença aparece; ver docs/saida-luau.md, seção 5.
--
-- @native: contas e buffers, que o servidor compila para código de máquina.

const Clpp = {}

-- Descreve como escrever um valor: "float", a tabela de um enum, ou
-- { of = Shape } para o que está dentro de uma coleção. `map = true`: um
-- dicionário com chave numérica, que o Luau não separa de uma lista.
export type Shape = any

----- Numbers -----

-- Sem expoente: 1e-07 vira 0.0000001.
const function plain(value: number): string
	if value ~= value then
		return "NaN"
	end
	const text = tostring(value)
	const sign, digits, exponent = string.match(text, "^(-?)([%d%.]+)e([%+%-]%d+)$")
	if not sign or not digits or not exponent then
		return text
	end
	const whole, fraction = string.match(digits, "^(%d+)%.?(%d*)$")
	const all = (whole or "") .. (fraction or "")
	const point = #(whole or "") + (tonumber(exponent) :: number)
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
	const quotient = a / b
	-- "+ 0" tira o sinal do zero (-2 / 3 e 0 / -3 são 0, não -0).
	return (if quotient < 0 then math.ceil(quotient) else math.floor(quotient)) + 0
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
	return if value < 0 then math.ceil(value) + 0 else math.floor(value)
end

-- Um número guardado num tipo menor dá a volta, como na CL++.
@native
function Clpp.i8(value: number): number
	return (value + 0x80) % 0x100 - 0x80
end

@native
function Clpp.i16(value: number): number
	return (value + 0x8000) % 0x10000 - 0x8000
end

@native
function Clpp.i32(value: number): number
	return (value + 0x80000000) % 0x100000000 - 0x80000000
end

@native
function Clpp.u8(value: number): number
	return value % 0x100
end

@native
function Clpp.u16(value: number): number
	return value % 0x10000
end

@native
function Clpp.u32(value: number): number
	return value % 0x100000000
end

const scratch = buffer.create(4)

-- O f32 mais perto: quem arredonda é o próprio buffer.
@native
function Clpp.f32(value: number): number
	buffer.writef32(scratch, 0, value)
	return buffer.readf32(scratch, 0)
end

-- O f16 mais perto; no empate, o par (IEEE 754).
@native
function Clpp.f16(value: number): number
	if value == 0 or value ~= value or math.abs(value) == math.huge then
		return value
	end
	const _, exponent = math.frexp(value)
	const step = 2 ^ math.max(exponent - 11, -24)
	const scaled = value / step
	local whole = math.floor(scaled)
	const rest = scaled - whole
	if rest > 0.5 or (rest == 0.5 and whole % 2 == 1) then
		whole += 1
	end
	const rounded = whole * step
	return if math.abs(rounded) > 65504 then math.sign(rounded) * math.huge else rounded
end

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
	const text = plain(value)
	if (size == "f32" or size == "f16") and value % 1 ~= 0 then
		const round: (number) -> number = if size == "f32" then Clpp.f32 else Clpp.f16
		for digits = 1, 9 do
			const short = tonumber(string.format(`%.{digits}g`, value)) :: number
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

-- O texto de um Math.min, max ou clamp com number e float misturados: a resposta
-- é do tipo de quem ganhou (`kinds`: "nf" quando `a` é number e `b` é float).
function Clpp.chosen(name: string, kinds: string, a: number, b: number, c: number?): string
	local value, place = a, 1
	if c then
		value = math.clamp(a, b, c)
		place = if a < b then 2 elseif a > c then 3 else 1
	elseif (a <= b) ~= (name == "min") then
		value, place = b, 2
	end
	return if string.sub(kinds, place, place) == "f" then Clpp.float(value) else plain(value + 0)
end

-- Os arrays compactos; os campos deles estão na seção Packed.
const Packed: any = {}

@native
const function isPacked(value: any): boolean
	return type(value) == "table" and getmetatable(value) == Packed
end

-- Só números seguidos a partir de 1? Um dicionário { [0] = a, [1] = b } também
-- tem um `#`, mas com chaves a mais.
const function isList(value: any): boolean
	const length = #value
	if length == 0 then
		return next(value) == nil
	elseif next(value, length) == nil and value[1] ~= nil then
		return true
	end
	local count = 0
	for _ in value do
		count += 1
	end
	return count == length
end

const ESCAPES = table.freeze({ ["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" })

-- `above`: as tabelas que estão sendo escritas agora. Uma classe do Luau tem a si
-- mesma em `__index`, e escrevê-la de novo não teria fim.
const function write(value: any, shape: Shape, nested: boolean, above: { [any]: boolean }): string
	const kind = type(value)
	if value == nil then
		return "null"
	elseif kind == "string" then
		return if nested then `"{string.gsub(value, '[\\"\n\r\t]', ESCAPES)}"` else value
	elseif kind == "number" then
		-- "+ 0": sem o sinal do zero, que um inteiro da CL++ não tem.
		return if type(shape) == "string" then Clpp.float(value, shape) else plain(value + 0)
	elseif kind == "function" then
		return "function"
	elseif kind ~= "table" then
		return tostring(value)
	end
	const meta: any = getmetatable(value)
	if meta == Packed and value.layout.kind ~= "optional" then
		shape = { of = if string.sub(value.layout.kind, 1, 1) == "f" then value.layout.kind else nil }
	elseif meta ~= Packed and type(meta) == "table" and meta.__name then
		return `{meta.__name} \{...}`
	end
	if above[value] then
		return "{...}"
	end
	above[value] = true
	if type(shape) == "table" and shape.__enum and value.kind then
		const fields = shape.__enum[value.kind]
		const text = `{shape.__enum.name}::{value.kind}`
		if #fields == 0 then
			above[value] = nil
			return text
		end
		const parts = table.create(#fields)
		for _, field in fields do
			table.insert(parts, write(value[field.name], field.shape, true, above))
		end
		above[value] = nil
		return `{text}({table.concat(parts, ", ")})`
	end
	const inner = if type(shape) == "table" then shape.of else nil
	const isMap = type(shape) == "table" and shape.map
	if meta == Packed or next(value) == nil or (not isMap and isList(value)) then
		const parts = table.create(#value)
		for _, item in value do
			table.insert(parts, write(item, inner, true, above))
		end
		above[value] = nil
		return `\{{table.concat(parts, ", ")}}`
	end
	const parts = {}
	for _, key in Clpp.keys(value) do
		table.insert(parts, `[{write(key, nil, true, above)}] = {write(value[key], inner, true, above)}`)
	end
	above[value] = nil
	return `\{{table.concat(parts, ", ")}}`
end

-- Qualquer valor em texto, como a CL++ escreve.
function Clpp.text(value: any, shape: Shape?): string
	return write(value, shape, false, {})
end

-- A mensagem de um erro capturado sem tipo.
function Clpp.message(err: any): string
	if type(err) ~= "table" then
		const text = tostring(err)
		if string.find(text, "attempt to modify a readonly table", 1, true) then
			return "cannot change a frozen value (it was frozen with freeze(); call unfreeze() first)"
		end
		-- O Luau põe "arquivo:linha:" nos erros dele.
		return string.match(text, "^[^\n]-:%d+: (attempt to .*)$") or text
	end
	const meta: any = getmetatable(err)
	const name = if type(meta) == "table" and meta.__name then meta.__name else "error"
	return if err.Message ~= nil then `{name}: {err.Message}` else name
end

function Clpp.len(value: any): number
	if type(value) == "string" then
		return utf8.len(value) or #value
	elseif isPacked(value) or isList(value) then
		return #value
	end
	return Clpp.size(value)
end

-- Quantas chaves um dicionário tem. O `#` não serve: ele conta só 1, 2, 3...
function Clpp.size(map: { [any]: any }): number
	local count = 0
	for _ in map do
		count += 1
	end
	return count
end

-- Também com acento: À <-> à (o string.lower só conhece A-Z).
function Clpp.lower(text: string): string
	return (string.gsub(string.lower(text), "\195([\128-\158])", function(letter: string): string
		const code = string.byte(letter)
		return "\195" .. string.char(if code == 151 then code else code + 32)
	end))
end

function Clpp.upper(text: string): string
	return (string.gsub(string.upper(text), "\195([\160-\190])", function(letter: string): string
		const code = string.byte(letter)
		return "\195" .. string.char(if code == 183 then code else code - 32)
	end))
end

function Clpp.chars(text: string): { string }
	const letters = table.create(#text)
	for _, code in utf8.codes(text) do
		table.insert(letters, utf8.char(code))
	end
	return letters
end

const function outOfRange(index: number, length: number): never
	error(`index {index} is out of range (length {length})`, 0)
end

-- A letra `index`, contando letras (e não bytes) a partir de 0.
function Clpp.char(text: string, index: number): string
	const from = if index >= 0 then utf8.offset(text, index + 1) else nil
	if not from or from > #text then
		outOfRange(index, utf8.len(text) or #text)
	end
	const after = utf8.offset(text, 2, from :: number) or #text + 1
	return string.sub(text, from :: number, after - 1)
end

function Clpp.sub(text: string, from: number, to: number): string
	const length = utf8.len(text) or #text
	from = math.clamp(from, 0, length)
	to = math.clamp(to, from, length)
	const first = utf8.offset(text, from + 1) or #text + 1
	const last = utf8.offset(text, to + 1) or #text + 1
	return string.sub(text, first, last - 1)
end

-- Posição em bytes -> posição em letras (a partir de 0).
const function letterAt(text: string, byte: number?): number
	if not byte then
		return -1
	end
	return utf8.len(string.sub(text, 1, byte - 1)) or byte - 1
end

function Clpp.indexOf(text: string, part: string): number
	return letterAt(text, (string.find(text, part, 1, true)))
end

function Clpp.lastIndexOf(text: string, part: string): number
	if part == "" then
		return Clpp.len(text)
	end
	local last: number? = nil
	local at = string.find(text, part, 1, true)
	while at do
		last = at
		at = string.find(text, part, at + 1, true)
	end
	return letterAt(text, last)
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
	const missing = width - Clpp.len(text)
	if missing <= 0 or fill == "" then
		return text
	end
	const padding = Clpp.sub(string.rep(fill, missing), 0, missing)
	return if left then padding .. text else text .. padding
end

function Clpp.toNumber(text: string): number
	const value = tonumber(text)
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
	const values = { ... }
	const given = select("#", ...)
	local at = 0
	return (string.gsub(template, "{}", function()
		at += 1
		if at > given then
			error(`Text.format: the template has more \{} than values ({given})`, 0)
		end
		return Clpp.text(values[at])
	end))
end

-- Um JSON numa linha só vira um com uma linha por item e dois espaços.
function Clpp.prettyJson(json: string): string
	const out: { string } = {}
	local depth = 0
	local at = 1
	while at <= #json do
		const char = string.sub(json, at, at)
		local last = at
		if char == '"' then
			last += 1
			while string.sub(json, last, last) ~= '"' do
				last += if string.sub(json, last, last) == "\\" then 2 else 1
			end
			table.insert(out, string.sub(json, at, last))
		elseif char == "[" or char == "{" then
			const close = string.sub(json, at + 1, at + 1)
			if close == "]" or close == "}" then
				last += 1
				table.insert(out, char .. close)
			else
				depth += 1
				table.insert(out, char .. "\n" .. string.rep("  ", depth))
			end
		elseif char == "]" or char == "}" then
			depth -= 1
			table.insert(out, "\n" .. string.rep("  ", depth) .. char)
		elseif char == "," then
			table.insert(out, ",\n" .. string.rep("  ", depth))
		elseif char == ":" then
			table.insert(out, ": ")
		else
			table.insert(out, char)
		end
		at = last + 1
	end
	return table.concat(out)
end

----- Packed -----

-- Um array de números com tamanho (i8, u16, f32...) ou de value defs só com
-- eles. Os itens moram lado a lado num buffer: um i16 gasta 2 bytes, não 16.
export type Packed<T> = {
	data: buffer,
	count: number,
	iter: (self: Packed<T>) -> () -> (number?, T),
	toTable: (self: Packed<T>) -> { T },
}

-- Um `array<optional<T>>`: um nil no meio some de uma tabela comum (o `#` e o
-- table.insert não o contam), então a quantidade fica guardada ao lado.
export type Sparse<T> = {
	data: { [number]: T },
	count: number,
	iter: (self: Sparse<T>) -> () -> (number?, T),
	toTable: (self: Sparse<T>) -> { T },
}

-- Como ler e guardar um item: vem de um nome ("i16") ou de Clpp.layout.
export type Layout = {
	kind: string,
	size: number,
	read: (data: buffer, offset: number) -> any,
	write: (data: buffer, offset: number, value: any) -> (),
}

const LAYOUTS: { [string]: Layout } = table.freeze({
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
})

-- Aqui o `data` é uma tabela, e não um buffer.
const SPARSE: any = table.freeze({
	kind = "optional",
	size = 1,
	read = function(data: any, offset: number): any
		return data[offset + 1]
	end,
	write = function(data: any, offset: number, value: any)
		data[offset + 1] = value
	end,
})

-- Copia `length` bytes (ou itens de um Sparse) de um lugar para outro.
@native
const function copyItems(layout: Layout, to: any, at: number, from: any, first: number, length: number)
	if layout == SPARSE then
		table.move(from, first + 1, first + length, at + 1, to)
	else
		buffer.copy(to, at, from, first, length)
	end
end

-- Os campos de um value def, um depois do outro.
function Clpp.layout(def: any, fields: { { string } }): Layout
	local size = 0
	const parts = table.create(#fields)
	-- Clonar um modelo já com os campos e o def é bem mais rápido que montar a
	-- tabela campo por campo.
	const model: any = setmetatable({}, def)
	for _, field in fields do
		const layout = LAYOUTS[field[2]]
		table.insert(parts, { name = field[1], offset = size, read = layout.read, write = layout.write })
		model[field[1]] = if layout.kind == "bool" then false else 0
		size += layout.size
	end
	return table.freeze({
		kind = "record",
		size = size,
		read = function(data: buffer, offset: number): any
			const value = table.clone(model)
			for _, part in parts do
				value[part.name] = part.read(data, offset + part.offset)
			end
			return table.freeze(value)
		end,
		write = function(data: buffer, offset: number, value: any)
			for _, part in parts do
				part.write(data, offset + part.offset, value[part.name])
			end
		end,
	})
end

const function create(layout: Layout, count: number): any
	return setmetatable({
		data = if layout == SPARSE then {} else buffer.create(math.max(count, 4) * layout.size),
		count = count,
		layout = layout,
	}, Packed)
end

-- Um array novo no buffer; `items` pode ser uma tabela ou outro Packed.
function Clpp.packed(shape: string | Layout, items: any?): any
	const layout: Layout = if type(shape) == "string" then LAYOUTS[shape] else shape
	if items == nil then
		return create(layout, 0)
	elseif isPacked(items) and items.layout == layout then
		return items
	end
	const list = create(layout, #items)
	const data, size, writeItem = list.data, layout.size, layout.write
	for at, item in items do
		writeItem(data, (at - 1) * size, item)
	end
	return list
end

-- Um array que pode ter nil: `Clpp.sparse("a", nil, "c")` tem 3 itens.
function Clpp.sparse(...: any): any
	const list = create(SPARSE, select("#", ...))
	list.data = { ... }
	return list
end

-- O mesmo, de uma tabela com `count` itens.
function Clpp.toSparse(items: any, count: number?): any
	if isPacked(items) and (items :: any).layout == SPARSE then
		return items
	end
	const list = create(SPARSE, count or #items)
	table.move(items, 1, list.count, 1, list.data)
	return list
end

-- Quantos bytes cada item ocupa ("u16" -> 2).
function Clpp.sizeOf(shape: string): number
	return LAYOUTS[shape].size
end

-- Um array com `count` itens copiados de um buffer que chegou pela rede.
function Clpp.received(shape: string, data: buffer, offset: number, count: number): any
	const list = create(LAYOUTS[shape], count)
	buffer.copy(list.data, 0, data, offset, count * list.layout.size)
	return list
end

@native
const function toTable(list: any): { any }
	const count, data = list.count, list.data
	const size, read = list.layout.size, list.layout.read
	const items = table.create(count)
	for at = 1, count do
		items[at] = read(data, (at - 1) * size)
	end
	return items
end

-- As funções prontas (Table.sum, Text.join...) só entendem tabelas.
Packed.toTable = toTable

-- Dobra o buffer quando enche, para o push não copiar tudo toda vez.
@native
const function reserve(list: any, used: number, size: number)
	if list.layout ~= SPARSE and used + size > buffer.len(list.data) then
		const larger = buffer.create(used * 2)
		buffer.copy(larger, 0, list.data, 0, used)
		list.data = larger
	end
end

-- `for _, item in list:iter() do`
@native
function Packed.iter(list: any): () -> (number?, any)
	local at = 0
	const count = list.count
	const size, read = list.layout.size, list.layout.read
	return function(): (number?, any)
		if at >= count then
			return nil, nil
		end
		at += 1
		return at, read(list.data, (at - 1) * size)
	end
end

-- Uma tabela comum com os mesmos itens, para as funções do Luau e o JSON.
Packed.toTable = toTable

-- Num código genérico (array<T>) ele se comporta como uma tabela.
function Packed.__index(list: any, key: any): any
	if type(key) ~= "number" then
		return Packed[key]
	elseif key < 1 or key > list.count then
		return nil
	end
	return list.layout.read(list.data, (key - 1) * list.layout.size)
end

function Packed.__newindex(list: any, key: any, value: any)
	Clpp.set(list, key - 1, value)
end

function Packed.__len(list: any): number
	return list.count
end

function Packed.__iter(list: any): () -> (number?, any)
	return Packed.iter(list)
end

table.freeze(Packed)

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
	elseif isPacked(a) and isPacked(b) then
		return a.count == b.count and Clpp.same(toTable(a), toTable(b))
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

-- Um enum com dados: os outros valores são procurados com `==`.
const function isVariant(value: any): boolean
	return type(value) == "table" and getmetatable(value) == nil and type(value.kind) == "string"
end

-- O `==` de um enum: a mesma variante com os mesmos valores. Uma lista ou um
-- dicionário lá dentro só é igual a si mesmo, como no `==` de fora.
function Clpp.equal(a: any, b: any): boolean
	if a == b then
		return true
	elseif not isVariant(a) or not isVariant(b) then
		return false
	end
	for key, value in a do
		if not Clpp.equal(value, b[key]) then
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
			const got, wanted = string.split(actual, "\n"), string.split(expected, "\n")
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
			`assertEqual failed\n  expected: {write(expected, nil, true, {})}\n  got:      {write(actual, nil, true, {})}`,
			0
		)
	end
end

----- Collections -----

-- As funções daqui aceitam os tipos de array: tabela, Packed ou Sparse.
export type List<T> = Packed<T> | Sparse<T> | { T }

@native
const function checkIndex(index: number, length: number)
	if index < 0 or index >= length then
		outOfRange(index, length)
	end
end

const function checkWritable(list: any)
	if table.isfrozen(list) then
		error("attempt to modify a readonly table", 0)
	end
end

-- Leitura conferida, com os erros da CL++.
@native
function Clpp.at<T>(list: List<T>, index: number): T
	const source: any = list
	if isPacked(source) then
		checkIndex(index, source.count)
		return source.layout.read(source.data, index * source.layout.size)
	end
	checkIndex(index, #source)
	return source[index + 1]
end

@native
function Clpp.set<T>(list: List<T>, index: number, value: T)
	const target: any = list
	if isPacked(target) then
		checkWritable(target)
		checkIndex(index, target.count)
		target.layout.write(target.data, index * target.layout.size, value)
		return
	end
	checkIndex(index, #target)
	target[index + 1] = value
end

-- Um código genérico só descobre que a lista tem nil quando ele chega: a
-- tabela vira um Sparse ali mesmo.
const function widen(list: any)
	const items = table.clone(list)
	table.clear(list)
	list.data, list.count, list.layout = items, #items, SPARSE
	setmetatable(list, Packed)
end

@native
function Clpp.push<T>(list: List<T>, value: T)
	const target: any = list
	if value == nil and not isPacked(target) then
		widen(target)
	end
	if getmetatable(target) ~= Packed then
		table.insert(target, value)
		return
	end
	const count, layout = target.count, target.layout
	const size = layout.size
	const offset = count * size
	if layout == SPARSE or offset + size > buffer.len(target.data) then
		reserve(target, offset, size)
	end
	layout.write(target.data, offset, value)
	target.count = count + 1
end

@native
function Clpp.pop<T>(list: List<T>): T
	const target: any = list
	if #target == 0 then
		error("pop() on an empty array", 0)
	elseif not isPacked(target) then
		return table.remove(target) :: T
	end
	const count = target.count - 1
	target.count = count
	const value = target.layout.read(target.data, count * target.layout.size)
	if target.layout == SPARSE then
		target.data[count + 1] = nil
	end
	return value
end

-- No Packed o `count` muda antes do buffer: num array congelado o erro sai
-- sem estragar nada.
@native
function Clpp.insert<T>(list: List<T>, index: number, value: T)
	const target: any = list
	if value == nil and not isPacked(target) then
		widen(target)
	end
	if not isPacked(target) then
		table.insert(target, index + 1, value)
		return
	end
	const count, layout = target.count, target.layout
	if index < 0 or index > count then
		error(`insert index {index} is out of range (length {count})`, 0)
	end
	const size = layout.size
	reserve(target, count * size, size)
	target.count = count + 1
	copyItems(layout, target.data, (index + 1) * size, target.data, index * size, (count - index) * size)
	layout.write(target.data, index * size, value)
end

@native
function Clpp.remove<T>(list: List<T>, index: number): T
	const target: any = list
	const count = #target
	if index < 0 or index >= count then
		error(`remove index {index} is out of range (length {count})`, 0)
	elseif not isPacked(target) then
		return table.remove(target, index + 1) :: T
	end
	const data, size = target.data, target.layout.size
	const value = target.layout.read(data, index * size)
	target.count = count - 1
	copyItems(target.layout, data, index * size, data, (index + 1) * size, (count - index - 1) * size)
	if target.layout == SPARSE then
		data[count] = nil
	end
	return value
end

@native
function Clpp.find<T>(list: List<T>, value: T): number
	const source: any = list
	if not isPacked(source) then
		const at = table.find(source, value)
		if at or not isVariant(value) then
			return (at or 0) - 1
		end
		for i, item in source do
			if Clpp.equal(item, value) then
				return i - 1
			end
		end
		return -1
	end
	const data, size, read = source.data, source.layout.size, source.layout.read
	for at = 0, source.count - 1 do
		if Clpp.equal(read(data, at * size), value) then
			return at
		end
	end
	return -1
end

function Clpp.slice(list: any, from: number, to: number): any
	const count = #list
	const first = math.clamp(from, 0, count)
	const last = math.clamp(to, first, count)
	if not isPacked(list) then
		return table.move(list, first + 1, last, 1, table.create(last - first))
	end
	const size = list.layout.size
	const part = create(list.layout, last - first)
	copyItems(list.layout, part.data, 0, list.data, first * size, part.count * size)
	return part
end

function Clpp.clone(value: any): any
	return if isPacked(value) then Clpp.slice(value, 0, value.count) else table.clone(value)
end

-- Em ordem, com NaN no fim. Sem NaN, o table.sort sozinho é bem mais rápido.
const function sortTable(items: { any })
	for _, item in items do
		if item ~= item then
			table.sort(items, function(a: any, b: any): boolean
				if a ~= a or b ~= b then
					return a == a and b ~= b
				end
				return a < b
			end)
			return
		end
	end
	table.sort(items)
end

function Clpp.sort<T>(list: List<T>)
	const target: any = list
	if not isPacked(target) then
		sortTable(target)
		return
	end
	checkWritable(target)
	const items = toTable(target)
	sortTable(items)
	const data, size, writeItem = target.data, target.layout.size, target.layout.write
	for at, item in items do
		writeItem(data, (at - 1) * size, item)
	end
end

-- Em ordem por uma função que diz se `a` vem antes de `b`. Quem empata continua
-- na ordem em que estava, e uma função que se contradiz não dá erro.
@native
function Clpp.sortBy<T>(list: List<T>, before: (a: T, b: T) -> boolean)
	const target: any = list
	const packed = isPacked(target)
	if packed then
		checkWritable(target)
	end
	const total = if packed then target.count else #target
	local from: { T } = if packed then toTable(target) else table.clone(target)
	local to: { T } = table.create(total)
	local width = 1
	while width < total do
		for first = 1, total, width * 2 do
			const middle = math.min(first + width, total + 1)
			const last = math.min(first + width * 2, total + 1)
			local left, right = first, middle
			for at = first, last - 1 do
				if left < middle and (right >= last or not before(from[right], from[left])) then
					to[at] = from[left]
					left += 1
				else
					to[at] = from[right]
					right += 1
				end
			end
		end
		from, to = to, from
		width *= 2
	end
	if not packed then
		table.move(from, 1, total, 1, target)
		return
	end
	const data, size, writeItem = target.data, target.layout.size, target.layout.write
	for at, item in from do
		writeItem(data, (at - 1) * size, item)
	end
end

function Clpp.get<K, V>(map: { [K]: V }, key: K): V
	const value = map[key]
	if value == nil then
		error(`key {Clpp.text(key)} not found in dictionary`, 0)
	end
	return value
end

function Clpp.getOr<K, V>(map: { [K]: V }, key: K, fallback: V): V
	const value = map[key]
	return if value == nil then fallback else value
end

function Clpp.removeKey<K, V>(map: { [K]: V }, key: K): V?
	const value = map[key]
	map[key] = nil
	return value
end

-- a .. b fora de um `for`, com o fim de fora.
function Clpp.range(from: number, to: number): { number }
	const list = table.create(math.max(to - from, 0))
	for value = from, to - 1 do
		table.insert(list, value)
	end
	return list
end

-- As chaves em ordem estável: o Luau não guarda a ordem de inserção.
function Clpp.keys<K>(map: { [K]: any }): { K }
	const keys: { any } = {}
	local kind: string? = nil
	local mixed = false
	for key in map do
		table.insert(keys, key)
		kind = kind or type(key)
		mixed = mixed or type(key) ~= kind
	end
	if not mixed and (kind == "number" or kind == "string") then
		table.sort(keys)
		return keys
	end
	table.sort(keys, function(a: any, b: any): boolean
		if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then
			return a < b
		end
		return tostring(a) < tostring(b)
	end)
	return keys
end

function Clpp.values<V>(map: { [any]: V }): { V }
	const keys = Clpp.keys(map)
	const values = table.create(#keys)
	for at, key in keys do
		values[at] = map[key]
	end
	return values
end

function Clpp.merge<K, V>(a: { [K]: V }, b: { [K]: V }): { [K]: V }
	const merged = table.clone(a)
	for key, value in b do
		merged[key] = value
	end
	return merged
end

function Clpp.reverse<T>(list: { T }): { T }
	const reversed = table.create(#list)
	for at = #list, 1, -1 do
		table.insert(reversed, list[at])
	end
	return reversed
end

function Clpp.sorted<T>(list: { T }): { T }
	const copy = table.clone(list)
	Clpp.sort(copy)
	return copy
end

function Clpp.count<T>(list: { T }, wanted: T): number
	local count = 0
	for _, item in list do
		if item == wanted or (isVariant(wanted) and Clpp.equal(item, wanted)) then
			count += 1
		end
	end
	return count
end

function Clpp.concat<T>(a: { T }, b: { T }): { T }
	return table.move(b, 1, #b, #a + 1, table.clone(a))
end

function Clpp.unique<T>(list: { T }): { T }
	const result = {}
	const seen: { [any]: boolean } = {}
	for _, item in list do
		-- Números e textos têm uma busca direta; o resto compara com __eq.
		if type(item) ~= "number" and type(item) ~= "string" then
			if Clpp.find(result, item) < 0 then
				table.insert(result, item)
			end
		elseif item ~= item or not seen[item] then
			if item == item then
				seen[item] = true
			end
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
	const shuffled = table.clone(list)
	for at = #shuffled, 2, -1 do
		const other = math.random(1, at)
		shuffled[at], shuffled[other] = shuffled[other], shuffled[at]
	end
	return shuffled
end

-- Congela um valor e tudo dentro dele (o resultado de um comptime).
function Clpp.deepFreeze<T>(value: T): T
	if type(value) == "table" and not table.isfrozen(value :: any) then
		table.freeze(value :: any)
		if not isPacked(value) then
			for _, item in value :: any do
				Clpp.deepFreeze(item)
			end
		end
	end
	return value
end

----- Time -----

function Clpp.date(seconds: number): { [string]: number }
	const date: any = os.date("!*t", seconds)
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
		const above: any = getmetatable(meta)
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

-- O valor de um atributo, se ele for desse tipo; senão nil. "number" é um
-- inteiro, entre `low` e `high`; um enum vem como ele é: Enum.Material.
function Clpp.attribute(value: any, kind: any, low: number?, high: number?): any
	const found = typeof(value)
	local matches = found == kind
	if kind == "number" then
		matches = found == "number" and value % 1 == 0 and value >= (low or value) and value <= (high or value)
	elseif kind == "float" then
		matches = found == "number"
	elseif kind == "bool" then
		matches = found == "boolean"
	elseif type(kind) ~= "string" then
		matches = found == "EnumItem" and value.EnumType == kind
	end
	return if matches then value else nil
end

-- Cria uma instância no meio de uma expressão, com o Parent por último.
function Clpp.create(class: string, properties: { [string]: any }, parent: any?): any
	const instance = (Instance :: any).new(class)
	for name, value in properties do
		instance[name] = value
	end
	instance.Parent = parent
	return instance
end

-- `check` confere cada item: `:is<array<number>>`.
function Clpp.isArray(value: any, check: ((any) -> boolean)?): boolean
	if type(value) ~= "table" or (getmetatable(value) ~= nil and not isPacked(value)) or (#value == 0 and next(value) ~= nil) then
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

----- Schemas -----

-- Como salvar um tipo e ler de volta. Um texto ("i32", "string", "Vector3")
-- ou uma tabela com `kind`. O que é salvo só tem tabelas, textos, números e
-- booleanos: é o que um DataStore guarda.
export type Schema = {
	New: () -> any,
	Save: (value: any) -> any,
	Load: (saved: any) -> any,
}

const RANGES: { [string]: { number } } = table.freeze({
	i8 = { -0x80, 0x7F },
	i16 = { -0x8000, 0x7FFF },
	i32 = { -0x80000000, 0x7FFFFFFF },
	u8 = { 0, 0xFF },
	u16 = { 0, 0xFFFF },
	u32 = { 0, 0xFFFFFFFF },
	u64 = { 0, 2 ^ 53 },
	number = { -2 ^ 53, 2 ^ 53 },
	i64 = { -2 ^ 53, 2 ^ 53 },
	float = { -math.huge, math.huge },
	f64 = { -math.huge, math.huge },
	f32 = { -math.huge, math.huge },
	f16 = { -math.huge, math.huge },
})

-- Os tipos da Roblox viram uma lista de números.
const PARTS: { [string]: { count: number, split: (any) -> { number }, make: (...number) -> any } } = table.freeze({
	Vector3 = {
		count = 3,
		split = function(value: any): { number }
			return { value.X, value.Y, value.Z }
		end,
		make = function(...: number): any
			return Vector3.new(...)
		end,
	},
	Vector2 = {
		count = 2,
		split = function(value: any): { number }
			return { value.X, value.Y }
		end,
		make = function(...: number): any
			return (Vector2 :: any).new(...)
		end,
	},
	CFrame = {
		count = 12,
		split = function(value: any): { number }
			return { value:GetComponents() }
		end,
		make = function(...: number): any
			return (CFrame :: any).new(...)
		end,
	},
	Color3 = {
		count = 3,
		split = function(value: any): { number }
			return { value.R, value.G, value.B }
		end,
		make = function(...: number): any
			return (Color3 :: any).new(...)
		end,
	},
	UDim2 = {
		count = 4,
		split = function(value: any): { number }
			return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
		end,
		make = function(...: number): any
			return (UDim2 :: any).new(...)
		end,
	},
})

const function finite(value: any, place: string): number
	if type(value) ~= "number" then
		error(`{place}: esperava um número, veio {typeof(value)}`, 0)
	elseif value ~= value or math.abs(value) == math.huge then
		error(`{place}: NaN e infinito não podem ser salvos`, 0)
	end
	return value
end

const function expectTable(value: any, place: string): { [any]: any }
	if type(value) ~= "table" then
		error(`{place}: esperava uma tabela, veio {typeof(value)}`, 0)
	end
	return value
end

const function save(value: any, shape: any, place: string): any
	if type(shape) == "string" then
		if RANGES[shape] then
			return finite(value, place)
		elseif PARTS[shape] then
			const numbers = PARTS[shape].split(value)
			for _, number in numbers do
				finite(number, place)
			end
			return numbers
		end
		return value
	end
	const kind = shape.kind
	if kind == "optional" then
		return if value == nil then nil else save(value, shape.of, place)
	elseif kind == "array" then
		const items = table.create(#value)
		for at, item in value do
			items[at] = save(item, shape.of, `{place}[{at - 1}]`)
		end
		return items
	elseif kind == "dictionary" then
		-- Só texto como chave: com números o DataStore perderia os buracos.
		const items = {}
		for key, item in value do
			const text = tostring(if type(shape.key) == "table" then key.kind else key)
			items[text] = save(item, shape.of, `{place}[{text}]`)
		end
		return items
	elseif kind == "enum" then
		const saved: any = { kind = value.kind }
		for _, field in (shape.fields and shape.fields[value.kind]) or {} do
			saved[field[1]] = save(value[field[1]], field[2], `{place}.{field[1]}`)
		end
		return if next(saved, "kind") == nil and next(saved) == "kind" then value.kind else saved
	end
	const saved = {}
	for _, field in shape.fields do
		saved[field[1]] = save(value[field[1]], field[2], `{place}.{field[1]}`)
	end
	return saved
end

-- Um tipo trocado é erro, e não o valor padrão: quem lê decide antes de
-- escrever por cima do que estava salvo.
const function load(saved: any, shape: any, place: string): any
	if type(shape) == "string" then
		const range, parts = RANGES[shape], PARTS[shape]
		if range then
			const value = finite(saved, place)
			const whole = if range[2] == math.huge then value else Clpp.trunc(value)
			return math.clamp(whole, range[1], range[2])
		elseif parts then
			const numbers = expectTable(saved, place)
			if #numbers ~= parts.count then
				error(`{place}: esperava {parts.count} números, vieram {#numbers}`, 0)
			end
			for _, number in numbers do
				finite(number, place)
			end
			return parts.make(table.unpack(numbers))
		elseif shape == "string" or shape == "bool" then
			const wanted = if shape == "bool" then "boolean" else shape
			if type(saved) ~= wanted then
				error(`{place}: esperava {shape}, veio {typeof(saved)}`, 0)
			end
		end
		return saved
	end
	const kind = shape.kind
	if kind == "optional" then
		return if saved == nil then nil else load(saved, shape.of, place)
	elseif kind == "array" then
		const items = table.create(#expectTable(saved, place))
		for at, item in saved do
			items[at] = load(item, shape.of, `{place}[{at - 1}]`)
		end
		return if shape.layout then Clpp.packed(shape.layout, items) else items
	elseif kind == "dictionary" then
		const items = {}
		for text, item in expectTable(saved, place) do
			local key: any = text
			if type(shape.key) == "table" then
				key = load(text, shape.key, place)
			elseif shape.key ~= "string" then
				key = tonumber(text)
			end
			if key == nil then
				error(`{place}: a chave {text} não é um número`, 0)
			end
			items[key] = load(item, shape.of, `{place}[{text}]`)
		end
		return items
	elseif kind == "enum" then
		const name = if type(saved) == "table" then saved.kind else saved
		const fields = shape.fields and shape.fields[name]
		if type(name) ~= "string" or not shape.enum.__enum[name] then
			error(`{place}: {shape.enum.__enum.name} não tem {tostring(name)}`, 0)
		elseif not fields then
			return shape.enum[name]
		end
		const value: any = { kind = name }
		for _, field in fields do
			value[field[1]] = load(expectTable(saved, place)[field[1]], field[2], `{place}.{field[1]}`)
		end
		return value
	end
	-- Um campo que não existia quando foi salvo fica com o valor padrão.
	const fresh = shape.new()
	const value: any = if table.isfrozen(fresh) then table.clone(fresh) else fresh
	for _, field in shape.fields do
		const part = expectTable(saved, place)[field[1]]
		if part ~= nil then
			value[field[1]] = load(part, field[2], `{place}.{field[1]}`)
		elseif type(field[2]) == "table" and field[2].kind == "optional" then
			value[field[1]] = nil
		end
	end
	return if table.isfrozen(fresh) then table.freeze(value) else value
end

-- O Schema<T> das libs, a partir dos campos do def.
function Clpp.schema(shape: { def: any, new: () -> any, fields: { { any } } }): Schema
	const schema: any = shape
	const name: string = shape.def.__name
	schema.kind = "def"
	schema.New = shape.new
	schema.Save = function(value: any): any
		return save(value, schema, name)
	end
	schema.Load = function(saved: any): any
		return load(saved, schema, name)
	end
	return table.freeze(schema) :: any
end

return table.freeze(Clpp)
