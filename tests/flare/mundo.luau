-- Um Roblox de mentira para rodar os dois lados de um jogo com contrato: um
-- servidor e dois clientes no mesmo processo. tests/run/equivalence.py põe os
-- módulos gerados em MODULES e roda este arquivo no `luau`.
local MODULES = {}
--MODULES--

----- Agendador -----
local queue, clock, count = {}, 0, 0
local function later(delay, thread, ...)
	count += 1
	table.insert(queue, { at = clock + delay, order = count, thread = thread, args = table.pack(...) })
end
local os = {
	clock = function()
		return clock
	end,
}
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		print("ERRO: " .. tostring(err))
	end
end
local task = {
	spawn = function(fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		resume(thread, ...)
		return thread
	end,
	defer = function(fn, ...)
		later(0, if type(fn) == "thread" then fn else coroutine.create(fn), ...)
	end,
}

----- Instâncias -----
local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(fn)
	table.insert(self.handlers, fn)
end
function Signal:Fire(...)
	for _, fn in self.handlers do
		task.spawn(fn, ...)
	end
end

local Node = {}
local METHODS = {}
function Node.__index(self, key)
	return METHODS[key] or rawget(self, "children")[key]
end
local function newNode(class, name, parent)
	local node = setmetatable({ class = class, Name = name, children = {}, isInstance = true }, Node)
	if parent then
		parent.children[name] = node
		rawset(node, "Parent", parent)
	end
	return node
end
function Node.__newindex(self, key, value)
	rawset(self, key, value)
	if key == "Parent" and value then
		value.children[self.Name] = self
	end
end
function METHODS:FindFirstChild(name)
	return self.children[name]
end
METHODS.WaitForChild = METHODS.FindFirstChild
function METHODS:IsA(class)
	return self.class == class or class == "Instance"
end

local function typeofMock(value)
	return if type(value) == "table" and rawget(value, "isInstance") then "Instance" else typeof(value)
end

local Vector3 = {}
Vector3.__index = Vector3
function Vector3.new(x, y, z)
	return setmetatable({ X = x, Y = y, Z = z }, Vector3)
end

----- Rede -----
local game = newNode("DataModel", "game")
local players = newNode("Players", "Players", game)
rawset(players, "PlayerRemoving", newSignal())
local list = {}
rawset(players, "GetPlayers", function()
	return table.clone(list)
end)
local sides = {}

-- O que passa por um remote é copiado, como na rede.
local function sent(data, refs)
	if typeof(data) == "buffer" then
		local copy = buffer.create(buffer.len(data))
		buffer.copy(copy, 0, data)
		data = copy
	end
	return data, if type(refs) == "table" then table.clone(refs) else refs
end

local function newRemote(class)
	local node = newNode(class, class)
	rawset(node, "OnServerEvent", newSignal())
	rawset(node, "clients", {})
	return node
end

-- Cada lado vê o mesmo remote com os métodos dele.
local function newSide(name, player)
	local side = { name = name, loaded = {}, step = newSignal() }
	local run = {
		IsServer = function()
			return player == nil
		end,
		PostSimulation = side.step,
	}
	local mine = setmetatable({ LocalPlayer = player }, { __index = players })
	side.game = {
		GetService = function(_, service)
			if service == "RunService" then
				return run
			end
			return if service == "Players" then mine else game.children[service]
		end,
	}
	side.Instance = { new = newRemote }
	side.print = function(...)
		print(`[{name}]`, ...)
	end
	function side.require(node)
		if side.loaded[node] == nil then
			side.loaded[node] = node.source(side.game, node, side.require, side.Instance, typeofMock, task, Vector3, os, side.print, side.print)
		end
		return side.loaded[node]
	end
	side.player = player
	table.insert(sides, side)
	return side
end

-- O lado que está rodando decide quem é o `player` de um FireServer.
local current
function METHODS:FireServer(data, refs)
	local player = current.player
	data, refs = sent(data, refs)
	later(0.01, coroutine.create(function()
		current = sides[1]
		self.OnServerEvent:Fire(player, data, refs)
	end))
end
function METHODS:FireClient(player, data, refs)
	data, refs = sent(data, refs)
	later(0.01, coroutine.create(function()
		for _, side in sides do
			if side.player == player then
				current = side
				self.clients[player]:Fire(data, refs)
			end
		end
	end))
	-- O servidor percorre os jogadores em qualquer ordem: aqui ela é fixa.
	queue[#queue].order += (table.find(list, player) or 0) * 1000
end
function METHODS:InvokeServer(data, refs)
	local side, thread = current, coroutine.running()
	data, refs = sent(data, refs)
	later(0.01, coroutine.create(function()
		current = sides[1]
		local answer, more = sent(self.OnServerInvoke(side.player, data, refs))
		later(0.01, coroutine.create(function()
			current = side
			resume(thread, answer, more)
		end))
	end))
	return coroutine.yield()
end

-- OnClientEvent é um sinal por cliente.
local plain = Node.__index
function Node.__index(self, key)
	if key == "OnClientEvent" then
		local player = current.player
		self.clients[player] = self.clients[player] or newSignal()
		return self.clients[player]
	end
	return plain(self, key)
end

local function advance(seconds)
	local limit = clock + seconds
	while clock < limit do
		clock += 0.01
		for _, side in sides do
			current = side
			side.step:Fire()
		end
		table.sort(queue, function(a, b)
			return if a.at == b.at then a.order < b.order else a.at < b.at
		end)
		while queue[1] and queue[1].at <= clock do
			local item = table.remove(queue, 1)
			resume(item.thread, table.unpack(item.args, 1, item.args.n))
		end
	end
end

----- O jogo -----
local scripts = {}
for path, source in MODULES do
	local parts = string.split(path, "/")
	local parent = game
	for i = 1, #parts - 1 do
		parent = parent.children[parts[i]] or newNode("Folder", parts[i], parent)
	end
	local node = newNode("ModuleScript", parts[#parts], parent)
	rawset(node, "source", source)
	scripts[path] = node
end

local function newPlayer(name)
	local player = newNode("Player", name, players)
	table.insert(list, player)
	return player
end
local server = newSide("servidor", nil)
local ana, bia = newPlayer("Ana"), newPlayer("Bia")

-- Os clientes entram antes de o servidor ligar os handlers dele: nada se perde.
current = server
server.require(scripts["ReplicatedStorage/Shared/Remotes"])
for _, player in { ana, bia } do
	local side = newSide(player.Name, player)
	current = side
	task.spawn(side.require, scripts["Client/Main"])
end
advance(0.05)
current = server
task.spawn(server.require, scripts["Server/Main"])
advance(0.5)

----- Ataques -----
local host = scripts["ReplicatedStorage/Shared/Remotes"]
local reliable, query = host.children.Reliable, host.children.Query
local attacks = 0

local function pack(...)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, (select(i, ...)))
	end
	return buffer.fromstring(table.concat(parts))
end
local function f32(value)
	return string.pack("<f", value)
end
local function text(value, size)
	return string.pack("<I1", size or #value) .. value
end
-- Cada ataque vem de um jogador novo, para o aviso dele aparecer.
local function attack(title, data, refs, remote)
	attacks += 1
	local player = newPlayer("Hacker" .. attacks)
	print(`-- {title}`)
	current = { player = player }
	if remote == query then
		task.spawn(function()
			print("resposta:", typeof((query:InvokeServer(data, refs))))
		end)
	else
		(remote or reliable):FireServer(data, refs)
	end
	advance(0.05)
	return player
end

-- BuyItem = 1, Give = 2, Ready = 3, Effect = 4, Notice = 5, Price = 6, Total = 7
local function buy(item, amount, slot, codes, price)
	return "\1" .. item .. string.char(amount) .. slot .. codes .. price
end
local good = buy(text("faca"), 1, "\0", "\0", f32(2))
attack("compra certa, feita à mão", pack(good))
attack("texto no lugar do buffer", "oi")
attack("nada", nil)
attack("mensagem que não existe", pack("\200"))
attack("mensagem que só o servidor envia", pack("\5", string.pack("<I2", 2), "oi"))
attack("query enviada como event", pack("\7"))
attack("quantidade fora do limite", pack(buy(text("faca"), 200, "\0", "\0", f32(2))))
attack("quantidade zero, e a próxima vale", pack(buy(text("faca"), 0, "\0", "\0", f32(2)), good))
attack("preço NaN", pack(buy(text("faca"), 1, "\0", "\0", f32(0 / 0))))
attack("preço infinito", pack(buy(text("faca"), 1, "\0", "\0", f32(math.huge))))
attack("enum que não existe", pack(buy(text("faca"), 1, "\1\9", "\0", f32(2))))
attack("texto inválido", pack(buy(text("\255\254"), 1, "\0", "\0", f32(2))))
attack("texto maior que a mensagem", pack(buy(text("faca", 70), 1, "\0", "\0", f32(2))))
attack("lista grande demais", pack(buy(text("faca"), 1, "\0", "\250", f32(2))))
attack("mensagem cortada", pack(string.sub(good, 1, 5)))
-- O tamanho de uma chave sem limite ocupa dois bytes.
local give = "\2" .. f32(0) .. f32(0) .. f32(0) .. string.pack("<I2 I2", 1, 4) .. "ouro" .. string.pack("<I4", 1) .. "\1"
attack("instância certa", pack(give), { bia })
attack("instância de outra classe", pack(give), { host })
attack("tabela no lugar da instância", pack(give), { { Name = "falso" } })
attack("sem a instância", pack(give))
attack("lista de instâncias que não é lista", pack(give), 5)
attack("pergunta que não existe", pack("\99"), nil, query)
attack("event como pergunta", pack(good), nil, query)
attack("pergunta certa", pack("\7"), nil, query)

-- 5 por segundo: das 20 passam 5, e um segundo depois mais 5.
local spammer = attack("20 compras de uma vez", pack(string.rep(good, 20)))
print("-- um segundo depois")
advance(1)
current = { player = spammer }
reliable:FireServer(pack(string.rep(good, 20)))
advance(0.05)
attack("600 KB de uma vez", buffer.create(600 * 1024))

----- Saída -----
print("-- jogador que saiu")
table.remove(list, table.find(list, bia))
rawset(bia, "Parent", nil)
players.PlayerRemoving:Fire(bia)
current = server
server.require(host).Notice.Fire(bia, setmetatable({ text = "tarde demais" }, server.require(host).Notice))
server.require(host).Notice.FireAll(setmetatable({ text = "fim" }, server.require(host).Notice))
advance(0.05)
