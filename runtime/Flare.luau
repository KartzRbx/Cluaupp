--!strict
-- Os remotes dos contratos .flare (docs/flare.md). O módulo gerado de cada
-- contrato descreve as mensagens com os codecs daqui e abre um Contract.
--
-- Tudo que é enviado num quadro vai junto, num buffer só. O servidor não confia
-- em nada que chega: tamanho, tipo, limite e classe são conferidos aqui, antes
-- de o jogo ver a mensagem.

----- Services -----
const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

----- Dependencies -----
const Clpp = require(script.Parent.Clpp)

----- Constants -----
const IS_SERVER = RunService:IsServer()
const DEFAULT_LIMIT = 1000
const MAX_LENGTH = 65535
-- O Roblox descarta um UnreliableRemoteEvent com mais de 1000 bytes.
const MAX_UNRELIABLE = 900
-- Quanto cada jogador pode enviar, somando todas as mensagens.
const BYTES_PER_SECOND = 256 * 1024
const BYTES_BURST = 512 * 1024
-- Mensagens guardadas até o primeiro Connect.
const MAX_PENDING = 256
const REMOTE_TIMEOUT = 30
const NOT_FINITE = "NaN ou infinito"

----- Types -----
export type Codec = {
	write: (value: any) -> (),
	read: () -> any,
	optional: boolean?,
}

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Options = {
	from: "client" | "server",
	reliable: boolean?,
	rate: number?,
}

type Handler = (...any) -> ...any

type Bucket = { tokens: number, at: number }

type Queue = { data: buffer, used: number, refs: { any } }

type Sender = {
	queue: Queue,
	bytes: Bucket,
	buckets: { [string]: Bucket },
	warned: { [string]: boolean },
}

type Message = {
	name: string,
	id: number,
	from: "client" | "server",
	reliable: boolean,
	rate: number,
	codec: Codec?,
	returns: Codec?,
	handlers: { Handler },
	pending: { { any } },
	-- Perguntas que chegaram antes do On.
	waiting: { thread },
}

type Remotes = {
	reliable: RemoteEvent,
	unreliable: UnreliableRemoteEvent,
	query: RemoteFunction,
}

const Flare = {}

----- Writing -----

-- A mensagem sendo escrita. Os codecs nunca esperam (yield), então uma basta.
local out = buffer.create(1024)
local outAt = 0
local outRefs: { any } = {}
-- O campo atual, para o erro dizer onde foi.
local place = ""

const function fail(reason: string): never
	error(`{place}: {reason}`, 0)
end

-- Garante espaço para mais `size` bytes e devolve onde eles começam.
@native
const function reserve(size: number): number
	const at = outAt
	outAt = at + size
	if outAt > buffer.len(out) then
		const larger = buffer.create(math.max(buffer.len(out) * 2, outAt))
		buffer.copy(larger, 0, out, 0, at)
		out = larger
	end
	return at
end

const function begin(name: string)
	outAt = 0
	outRefs = {}
	place = name
end

const function slice(data: buffer, used: number): buffer
	const copy = buffer.create(used)
	buffer.copy(copy, 0, data, 0, used)
	return copy
end

----- Reading -----

local input = buffer.create(0)
local inAt = 0
local inRefs: { any } = {}
local inRef = 0
-- Por que a mensagem atual não vale. A leitura continua até o fim dela, para a
-- próxima do mesmo buffer começar no lugar certo.
local problem: string? = nil

const function reject(reason: string)
	if problem == nil then
		problem = `{place}: {reason}`
	end
end

@native
const function take(size: number): number
	const at = inAt
	inAt = at + size
	if inAt > buffer.len(input) then
		error("a mensagem acabou no meio", 0)
	end
	return at
end

const function open(data: buffer, refs: any)
	input = data
	inAt = 0
	inRefs = if type(refs) == "table" then refs else {}
	inRef = 0
	problem = nil
end

----- Numbers -----

const function integer(
	size: number,
	lowest: number,
	highest: number,
	write: (data: buffer, offset: number, value: number) -> (),
	read: (data: buffer, offset: number) -> number
): (low: number?, high: number?) -> Codec
	return function(low: number?, high: number?): Codec
		const least, most = low or lowest, high or highest
		return table.freeze({
			write = @native function(value: number)
				if not (value >= least and value <= most) or value % 1 ~= 0 then
					fail(`{value} fora de {least}..{most}`)
				end
				write(out, reserve(size), value)
			end,
			read = @native function(): number
				const value = read(input, take(size))
				if not (value >= least and value <= most) or value % 1 ~= 0 then
					reject(`{value} fora de {least}..{most}`)
				end
				return value
			end,
		})
	end
end

const function real(
	size: number,
	write: (data: buffer, offset: number, value: number) -> (),
	read: (data: buffer, offset: number) -> number
): (low: number?, high: number?) -> Codec
	return function(low: number?, high: number?): Codec
		const least, most = low or -math.huge, high or math.huge
		return table.freeze({
			-- `value - value` só é zero para um número de verdade: NaN e infinito não.
			write = @native function(value: number)
				if value - value ~= 0 then
					fail(NOT_FINITE)
				elseif value < least or value > most then
					fail(`{value} fora de {least}..{most}`)
				end
				write(out, reserve(size), value)
			end,
			read = @native function(): number
				const value = read(input, take(size))
				if value - value ~= 0 then
					reject(NOT_FINITE)
				elseif value < least or value > most then
					reject(`{value} fora de {least}..{most}`)
				end
				return value
			end,
		})
	end
end

Flare.u8 = integer(1, 0, 255, buffer.writeu8, buffer.readu8)
Flare.u16 = integer(2, 0, 65535, buffer.writeu16, buffer.readu16)
Flare.u32 = integer(4, 0, 4294967295, buffer.writeu32, buffer.readu32)
Flare.i8 = integer(1, -128, 127, buffer.writei8, buffer.readi8)
Flare.i16 = integer(2, -32768, 32767, buffer.writei16, buffer.readi16)
Flare.i32 = integer(4, -2147483648, 2147483647, buffer.writei32, buffer.readi32)
Flare.number = integer(8, -9007199254740991, 9007199254740991, buffer.writef64, buffer.readf64)
Flare.f32 = real(4, buffer.writef32, buffer.readf32)
Flare.f64 = real(8, buffer.writef64, buffer.readf64)

----- Values -----

function Flare.bool(): Codec
	return table.freeze({
		write = function(value: boolean)
			buffer.writeu8(out, reserve(1), if value then 1 else 0)
		end,
		read = function(): boolean
			return buffer.readu8(input, take(1)) ~= 0
		end,
	})
end

-- Um tamanho ocupa um byte quando o limite cabe nele.
const function writeLength(most: number, count: number)
	if most <= 255 then
		buffer.writeu8(out, reserve(1), count)
	else
		buffer.writeu16(out, reserve(2), count)
	end
end

const function readLength(most: number): number
	return if most <= 255 then buffer.readu8(input, take(1)) else buffer.readu16(input, take(2))
end

-- O limite conta letras, como o `len` da CL++; no buffer vão os bytes.
function Flare.string(low: number?, high: number?): Codec
	const least, most = low or 0, high or DEFAULT_LIMIT
	const bytes = most * 4
	return table.freeze({
		write = function(value: string)
			const letters = utf8.len(value)
			if not letters then
				fail("o texto não é UTF-8")
			elseif letters < least or letters > most then
				fail(`{letters} letras, fora de {least}..{most}`)
			elseif #value > MAX_LENGTH then
				fail(`o texto passa de {MAX_LENGTH} bytes`)
			end
			writeLength(bytes, #value)
			buffer.writestring(out, reserve(#value), value)
		end,
		read = function(): string
			const size = readLength(bytes)
			const value = buffer.readstring(input, take(size), size)
			const letters = utf8.len(value)
			if not letters then
				reject("o texto não é UTF-8")
			elseif letters < least or letters > most then
				reject(`{letters} letras, fora de {least}..{most}`)
			end
			return value
		end,
	})
end

-- Uma opção de um enum do contrato: um byte.
function Flare.choice(values: { any }): Codec
	const positions: { [string]: number } = {}
	for at, value in values do
		positions[value.kind] = at
	end
	return table.freeze({
		write = function(value: any)
			buffer.writeu8(out, reserve(1), positions[value.kind])
		end,
		read = function(): any
			const value = values[buffer.readu8(input, take(1))]
			if value == nil then
				reject("não é uma opção do enum")
			end
			return value
		end,
	})
end

-- Um enum da Roblox (Enum.Material).
function Flare.enum(kind: any): Codec
	const id = Flare.u16()
	return table.freeze({
		write = function(value: any)
			id.write(value.Value)
		end,
		read = function(): any
			const value = kind:FromValue(id.read())
			if value == nil then
				reject(`não é um {kind}`)
			end
			return value
		end,
	})
end

----- Roblox -----

-- Vários números seguidos, todos f32 e finitos.
@native
const function writeFloats(...: number)
	const count = select("#", ...)
	const at = reserve(count * 4)
	for i = 1, count do
		const value = select(i, ...)
		if value - value ~= 0 then
			fail(NOT_FINITE)
		end
		buffer.writef32(out, at + (i - 1) * 4, value)
	end
end

@native
const function readFloat(): number
	const value = buffer.readf32(input, take(4))
	if value - value ~= 0 then
		reject(NOT_FINITE)
		return 0
	end
	return value
end

function Flare.Vector3(): Codec
	return table.freeze({
		write = function(value: Vector3)
			writeFloats(value.X, value.Y, value.Z)
		end,
		read = function(): Vector3
			const x, y, z = readFloat(), readFloat(), readFloat()
			return Vector3.new(x, y, z)
		end,
	})
end

function Flare.Vector2(): Codec
	return table.freeze({
		write = function(value: Vector2)
			writeFloats(value.X, value.Y)
		end,
		read = function(): Vector2
			const x, y = readFloat(), readFloat()
			return Vector2.new(x, y)
		end,
	})
end

-- Posição e rotação em 24 bytes: o eixo já multiplicado pelo ângulo.
function Flare.CFrame(): Codec
	return table.freeze({
		write = function(value: CFrame)
			const axis, angle = value:ToAxisAngle()
			writeFloats(value.X, value.Y, value.Z, axis.X * angle, axis.Y * angle, axis.Z * angle)
		end,
		read = function(): CFrame
			const x, y, z = readFloat(), readFloat(), readFloat()
			const turnX, turnY, turnZ = readFloat(), readFloat(), readFloat()
			const position = CFrame.new(x, y, z)
			const turn = Vector3.new(turnX, turnY, turnZ)
			const angle = turn.Magnitude
			return if angle > 0 then position * CFrame.fromAxisAngle(turn / angle, angle) else position
		end,
	})
end

function Flare.Color3(): Codec
	const function byte(channel: number): number
		return math.round(math.clamp(channel, 0, 1) * 255)
	end
	return table.freeze({
		write = function(value: Color3)
			const at = reserve(3)
			buffer.writeu8(out, at, byte(value.R))
			buffer.writeu8(out, at + 1, byte(value.G))
			buffer.writeu8(out, at + 2, byte(value.B))
		end,
		read = function(): Color3
			const at = take(3)
			return Color3.fromRGB(
				buffer.readu8(input, at),
				buffer.readu8(input, at + 1),
				buffer.readu8(input, at + 2)
			)
		end,
	})
end

-- Instâncias vão numa lista ao lado do buffer, na ordem em que aparecem.
function Flare.instance(class: string): Codec
	return table.freeze({
		write = function(value: Instance)
			table.insert(outRefs, value)
		end,
		read = function(): any
			inRef += 1
			const value = inRefs[inRef]
			if typeof(value) ~= "Instance" or not value:IsA(class) then
				reject(if value == nil then `o {class} não existe deste lado` else `não é um {class}`)
				return nil
			end
			return value
		end,
	})
end

----- Collections -----

function Flare.optional(item: Codec): Codec
	return table.freeze({
		optional = true,
		write = function(value: any)
			buffer.writeu8(out, reserve(1), if value == nil then 0 else 1)
			if value ~= nil then
				item.write(value)
			end
		end,
		read = function(): any
			return if buffer.readu8(input, take(1)) ~= 0 then item.read() else nil
		end,
	})
end

-- Uma struct que ainda não foi escrita: a que aparece dentro dela mesma.
function Flare.lazy(get: () -> Codec): Codec
	return table.freeze({
		write = function(value: any)
			get().write(value)
		end,
		read = function(): any
			return get().read()
		end,
	})
end

const function checkCount(count: number, least: number, most: number, stop: (reason: string) -> ())
	if count < least or count > most then
		stop(`{count} itens, fora de {least}..{most}`)
	end
end

-- Parar de vez: uma contagem falsa faria o servidor ler itens que não existem.
const function halt(reason: string)
	error(`{place}: {reason}`, 0)
end

function Flare.array(item: Codec, low: number?, high: number?): Codec
	const least, most = low or 0, high or DEFAULT_LIMIT
	return table.freeze({
		write = function(values: { any })
			checkCount(#values, least, most, halt)
			writeLength(most, #values)
			for _, value in values do
				item.write(value)
			end
		end,
		read = function(): { any }
			const count = readLength(most)
			checkCount(count, least, most, halt)
			const values = table.create(count)
			for at = 1, count do
				values[at] = item.read()
			end
			return values
		end,
	})
end

-- array<u16> e afins já são um buffer: os bytes vão direto.
function Flare.packed(shape: string, low: number?, high: number?, smallest: number?, largest: number?): Codec
	const least, most = low or 0, high or DEFAULT_LIMIT
	const size = Clpp.sizeOf(shape)
	const checked = smallest ~= nil or shape == "f32" or shape == "f64"
	const lowest, highest = smallest or -math.huge, largest or math.huge

	@native
	const function check(list: any, stop: (reason: string) -> ())
		if checked then
			for _, value in list do
				if value - value ~= 0 then
					stop(NOT_FINITE)
					return
				elseif value < lowest or value > highest then
					stop(`{value} fora de {lowest}..{highest}`)
					return
				end
			end
		end
	end

	return table.freeze({
		write = function(values: any)
			const list = Clpp.packed(shape, values)
			checkCount(list.count, least, most, halt)
			check(list, fail)
			writeLength(most, list.count)
			const bytes = list.count * size
			buffer.copy(out, reserve(bytes), list.data, 0, bytes)
		end,
		read = function(): any
			const count = readLength(most)
			checkCount(count, least, most, halt)
			const list = Clpp.received(shape, input, take(count * size), count)
			check(list, reject)
			return list
		end,
	})
end

function Flare.dictionary(key: Codec, item: Codec, low: number?, high: number?): Codec
	const least, most = low or 0, high or DEFAULT_LIMIT
	return table.freeze({
		write = function(values: { [any]: any })
			local count = 0
			for _ in values do
				count += 1
			end
			checkCount(count, least, most, halt)
			writeLength(most, count)
			for name, value in values do
				key.write(name)
				item.write(value)
			end
		end,
		read = function(): { [any]: any }
			const count = readLength(most)
			checkCount(count, least, most, halt)
			const values = {}
			for _ = 1, count do
				const name, value = key.read(), item.read()
				-- Uma chave recusada pode ser nil ou NaN, que o Luau não aceita.
				if problem == nil then
					values[name] = value
				end
			end
			return values
		end,
	})
end

-- Um def do contrato: os campos na ordem do .flare.
function Flare.struct(name: string, def: any, fields: { { any } }): Codec
	const parts = table.create(#fields)
	for _, field in fields do
		table.insert(parts, { name = field[1], codec = field[2] :: Codec, place = `{name}.{field[1]}` })
	end
	return table.freeze({
		write = function(value: any)
			for _, part in parts do
				const item = value[part.name]
				place = part.place
				if item == nil and not part.codec.optional then
					fail("faltou")
				end
				part.codec.write(item)
			end
		end,
		read = function(): any
			const value: any = {}
			for _, part in parts do
				place = part.place
				value[part.name] = part.codec.read()
			end
			return setmetatable(value, def)
		end,
	})
end

----- Limits -----

-- Um balde que enche `rate` por segundo. Devolve se ainda havia `cost` nele.
const function spend(bucket: Bucket, cost: number, rate: number, burst: number): boolean
	const now = os.clock()
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.at) * rate)
	bucket.at = now
	if bucket.tokens < cost then
		return false
	end
	bucket.tokens -= cost
	return true
end

const function newQueue(): Queue
	return { data = buffer.create(256), used = 0, refs = {} }
end

----- Contract -----

const Contract = {}
Contract.__index = Contract

const Event = {}
Event.__index = Event

export type Contract = typeof(setmetatable(
	{} :: {
		name: string,
		remotes: Remotes,
		messages: { Message },
		queue: Queue,
		senders: { [Player]: Sender },
	},
	Contract
))

export type Event = typeof(setmetatable({} :: { contract: Contract, message: Message }, Event))

const function remote(host: Instance, class: string, name: string): any
	const found = host:FindFirstChild(name)
	if found then
		return found
	elseif IS_SERVER then
		const made = (Instance :: any).new(class)
		made.Name = name
		made.Parent = host
		return made
	end
	const arrived = host:WaitForChild(name, REMOTE_TIMEOUT)
	if not arrived then
		error(`{host.Name}: o servidor não abriu este contrato: ligue o .flare num arquivo !server`, 0)
	end
	return arrived
end

-- Cada contrato tem os próprios remotes, dentro do módulo gerado.
function Flare.open(host: Instance): Contract
	return setmetatable({
		name = host.Name,
		remotes = {
			reliable = remote(host, "RemoteEvent", "Reliable"),
			unreliable = remote(host, "UnreliableRemoteEvent", "Unreliable"),
			query = remote(host, "RemoteFunction", "Query"),
		},
		messages = {},
		queue = newQueue(),
		senders = {},
	}, Contract)
end

-- A ordem dá o número de cada mensagem: os dois lados leem o mesmo módulo.
function Contract.event(self: Contract, name: string, options: Options, codec: Codec?, returns: Codec?): Event
	const message: Message = {
		name = name,
		id = #self.messages + 1,
		from = options.from,
		reliable = options.reliable ~= false,
		rate = options.rate or 60,
		codec = codec,
		returns = returns,
		handlers = {},
		pending = {},
		waiting = {},
	}
	table.insert(self.messages, message)
	return setmetatable({ contract = self, message = message }, Event)
end

const function senderOf(self: Contract, player: Player): Sender
	const known = self.senders[player]
	if known then
		return known
	end
	const now = os.clock()
	const sender: Sender = {
		queue = newQueue(),
		bytes = { tokens = BYTES_BURST, at = now },
		buckets = {},
		warned = {},
	}
	-- Quem já saiu não entra na lista: ninguém o tiraria dela.
	if player.Parent ~= nil then
		self.senders[player] = sender
	end
	return sender
end

-- Um aviso por jogador e motivo: quem ataca não enche o log.
const function complain(sender: Sender?, who: string, name: string, reason: string)
	if sender then
		if sender.warned[name] then
			return
		end
		sender.warned[name] = true
	end
	warn(`[Flare] {name} de {who} recusado: {reason}`)
end

const function allowed(sender: Sender, message: Message): boolean
	const burst = math.max(message.rate, 1)
	local bucket = sender.buckets[message.name]
	if not bucket then
		bucket = { tokens = burst, at = os.clock() }
		sender.buckets[message.name] = bucket
	end
	return spend(bucket, 1, message.rate, burst)
end

----- Sending -----

const function encode(message: Message, value: any)
	begin(message.name)
	buffer.writeu8(out, reserve(1), message.id)
	if message.codec then
		if value == nil then
			fail("faltou a mensagem")
		end
		message.codec.write(value)
	end
end

const function append(queue: Queue)
	const used = queue.used + outAt
	if used > buffer.len(queue.data) then
		const larger = buffer.create(math.max(buffer.len(queue.data) * 2, used))
		buffer.copy(larger, 0, queue.data, 0, queue.used)
		queue.data = larger
	end
	buffer.copy(queue.data, queue.used, out, 0, outAt)
	queue.used = used
	table.move(outRefs, 1, #outRefs, #queue.refs + 1, queue.refs)
end

-- nil quando não há instâncias: a lista vazia também ocuparia espaço.
const function refsOf(refs: { any }): { any }?
	return if #refs > 0 then refs else nil
end

const function flush(queue: Queue, send: (data: buffer, refs: { any }?) -> ())
	if queue.used == 0 then
		return
	end
	const data, refs = slice(queue.data, queue.used), refsOf(queue.refs)
	queue.used = 0
	queue.refs = {}
	send(data, refs)
end

const function flushAll(self: Contract)
	const reliable = self.remotes.reliable
	if IS_SERVER then
		for player, sender in self.senders do
			flush(sender.queue, function(data: buffer, refs: { any }?)
				reliable:FireClient(player, data, refs)
			end)
		end
	else
		flush(self.queue, function(data: buffer, refs: { any }?)
			reliable:FireServer(data, refs)
		end)
	end
end

const function checkSide(message: Message, sends: boolean, method: string)
	if ((message.from == "server") == IS_SERVER) ~= sends then
		const side = if IS_SERVER then "servidor" else "cliente"
		error(`{message.name}.{method} não vale no {side}: a mensagem sai do {if message.from == "server" then "servidor" else "cliente"}`, 0)
	end
end

const function checkUnreliable(message: Message)
	if outAt > MAX_UNRELIABLE then
		error(`{message.name}: {outAt} bytes, e uma mensagem sem reliable vai até {MAX_UNRELIABLE}`, 0)
	end
end

-- Do cliente para o servidor.
function Event.fire(self: Event, value: any?)
	const message, contract = self.message, self.contract
	checkSide(message, true, "Fire")
	encode(message, value)
	if message.reliable then
		append(contract.queue)
	else
		checkUnreliable(message)
		contract.remotes.unreliable:FireServer(slice(out, outAt), refsOf(outRefs))
	end
end

-- Do servidor para cada um da lista. A mensagem é escrita uma vez só.
function Event.fireTo(self: Event, players: { Player }, value: any?)
	const message, contract = self.message, self.contract
	checkSide(message, true, "Fire")
	encode(message, value)
	if message.reliable then
		for _, player in players do
			append(senderOf(contract, player).queue)
		end
		return
	end
	checkUnreliable(message)
	const data, refs = slice(out, outAt), refsOf(outRefs)
	for _, player in players do
		contract.remotes.unreliable:FireClient(player, data, refs)
	end
end

function Event.fireAll(self: Event, value: any?)
	self:fireTo(Players:GetPlayers(), value)
end

function Event.fireExcept(self: Event, except: Player, value: any?)
	const players = Players:GetPlayers()
	const at = table.find(players, except)
	if at then
		table.remove(players, at)
	end
	self:fireTo(players, value)
end

----- Receiving -----

const function deliver(message: Message, values: { any })
	if #message.handlers == 0 then
		if #message.pending < MAX_PENDING then
			table.insert(message.pending, values)
		end
		return
	end
	for _, handler in table.clone(message.handlers) do
		task.spawn(handler, table.unpack(values, 1, 2))
	end
end

-- Lê o buffer inteiro antes de chamar o jogo: um handler pode enviar e
-- perguntar à vontade.
const function readBatch(self: Contract, player: Player?, sender: Sender?, calls: { any }): string?
	const who = if player then player.Name else "servidor"
	const from = if player then "client" else "server"
	while inAt < buffer.len(input) do
		const message = self.messages[buffer.readu8(input, take(1))]
		if message == nil or message.from ~= from or message.returns then
			error("mensagem desconhecida", 0)
		end
		problem = nil
		place = message.name
		const value = if message.codec then message.codec.read() else nil
		if sender and not allowed(sender, message) then
			complain(sender, who, message.name, `mais de {message.rate} por segundo`)
		elseif problem then
			complain(sender, who, message.name, problem)
		else
			table.insert(calls, { message = message, values = if player then { player, value } else { value } })
		end
	end
	return nil
end

const function receive(self: Contract, player: Player?, data: any, refs: any)
	const sender = if player then senderOf(self, player) else nil
	const who = if player then player.Name else "servidor"
	if typeof(data) ~= "buffer" then
		complain(sender, who, self.name, "não veio um buffer")
		return
	end
	-- O +64 cobra também quem envia muitos buffers vazios.
	if sender and not spend(sender.bytes, buffer.len(data) + 64, BYTES_PER_SECOND, BYTES_BURST) then
		complain(sender, who, self.name, "bytes demais")
		return
	end
	open(data, refs)
	const calls: { any } = {}
	const ok, reason = pcall(readBatch, self, player, sender, calls)
	if not ok then
		complain(sender, who, self.name, tostring(reason))
	end
	for _, call in calls do
		deliver(call.message, call.values)
	end
end

function Event.connect(self: Event, handler: Handler): any
	const message = self.message
	checkSide(message, false, "Connect")
	table.insert(message.handlers, handler)
	for _, values in message.pending do
		task.defer(handler, table.unpack(values, 1, 2))
	end
	table.clear(message.pending)
	return {
		Connected = true,
		Disconnect = function(connection: Connection)
			if connection.Connected then
				connection.Connected = false
				table.remove(message.handlers, table.find(message.handlers, handler) :: number)
			end
		end,
	}
end

function Event.once(self: Event, handler: Handler): any
	local connection: any
	connection = self:connect(function(...)
		if connection.Connected then
			connection:Disconnect()
			handler(...)
		end
	end)
	return connection
end

----- Queries -----

function Event.on(self: Event, handler: Handler)
	const message = self.message
	checkSide(message, false, "On")
	if #message.handlers > 0 then
		error(`{message.name}.On já tem quem responda`, 0)
	end
	table.insert(message.handlers, handler)
	-- Depois dos eventos que também esperavam, na ordem em que chegaram.
	for _, thread in message.waiting do
		task.defer(thread)
	end
	table.clear(message.waiting)
end

-- Espera a resposta do servidor. Uma pergunta recusada é um erro aqui.
function Event.invoke(self: Event, value: any?): any
	const message, contract = self.message, self.contract
	checkSide(message, true, "Invoke")
	-- O que já foi enviado chega antes da pergunta.
	flushAll(contract)
	encode(message, value)
	const data, refs = contract.remotes.query:InvokeServer(slice(out, outAt), refsOf(outRefs))
	if typeof(data) ~= "buffer" then
		error(`{message.name}: o servidor recusou a pergunta`, 0)
	end
	open(data, refs)
	place = `{message.name}.returns`
	const result = (message.returns :: Codec).read()
	if problem then
		error(problem, 0)
	end
	return result
end

const function answer(self: Contract, player: Player, data: any, refs: any): (buffer?, { any }?)
	const sender = senderOf(self, player)
	if typeof(data) ~= "buffer" or not spend(sender.bytes, buffer.len(data) + 64, BYTES_PER_SECOND, BYTES_BURST) then
		complain(sender, player.Name, self.name, "não veio um buffer, ou bytes demais")
		return nil, nil
	end
	open(data, refs)
	local value: any = nil
	local message: Message? = nil
	const ok, reason = pcall(function()
		const found = self.messages[buffer.readu8(input, take(1))]
		if found == nil or not found.returns then
			error("pergunta desconhecida", 0)
		end
		message = found
		place = found.name
		if found.codec then
			value = found.codec.read()
		end
	end)
	if not ok or not message or problem then
		complain(sender, player.Name, if message then message.name else self.name, problem or tostring(reason))
		return nil, nil
	elseif not allowed(sender, message) then
		complain(sender, player.Name, message.name, `mais de {message.rate} por segundo`)
		return nil, nil
	end
	if #message.handlers == 0 then
		table.insert(message.waiting, coroutine.running())
		coroutine.yield()
	end
	const answered, result = pcall(message.handlers[1], player, value)
	if not answered then
		warn(`[Flare] {message.name}.On falhou: {result}`)
		return nil, nil
	end
	const written, mistake = pcall(function()
		begin(`{message.name}.returns`)
		const returns = message.returns :: Codec
		if result == nil and not returns.optional then
			fail("faltou a resposta")
		end
		returns.write(result)
	end)
	if not written then
		warn(`[Flare] {mistake}`)
		return nil, nil
	end
	return slice(out, outAt), refsOf(outRefs)
end

-- Chamado no fim do módulo gerado, com todas as mensagens já declaradas.
function Contract.listen(self: Contract)
	const remotes = self.remotes
	if IS_SERVER then
		const function onEvent(player: Player, data: any, refs: any)
			receive(self, player, data, refs)
		end
		remotes.reliable.OnServerEvent:Connect(onEvent)
		remotes.unreliable.OnServerEvent:Connect(onEvent)
		remotes.query.OnServerInvoke = function(player: Player, data: any, refs: any)
			return answer(self, player, data, refs)
		end
		Players.PlayerRemoving:Connect(function(player: Player)
			self.senders[player] = nil
		end)
	else
		const function onEvent(data: any, refs: any)
			receive(self, nil, data, refs)
		end
		remotes.reliable.OnClientEvent:Connect(onEvent)
		remotes.unreliable.OnClientEvent:Connect(onEvent)
	end
	RunService.PostSimulation:Connect(function()
		flushAll(self)
	end)
end

return table.freeze(Flare)
