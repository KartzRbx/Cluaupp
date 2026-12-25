-- Servidores de mentira que dividem o mesmo DataStore, para testar as libs.
-- tests/run/equivalence.py põe os módulos gerados em MODULES e roda no `luau`.
local MODULES = {}
--MODULES--

----- Agendador -----
local queue, clock, count = {}, 0, 0
local dead: { [thread]: boolean } = {}
local function later(delay, thread, ...)
	count += 1
	table.insert(queue, { at = clock + delay, order = count, thread = thread, args = table.pack(...) })
	return thread
end
local function resume(thread, ...)
	if dead[thread] then
		return
	end
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		print("ERRO: " .. string.gsub(tostring(err), "^.-:%d+: ", ""))
	end
end
local function threadOf(fn)
	return if type(fn) == "thread" then fn else coroutine.create(fn)
end
local task = {
	spawn = function(fn, ...)
		local thread = threadOf(fn)
		resume(thread, ...)
		return thread
	end,
	defer = function(fn, ...)
		return later(0, threadOf(fn), ...)
	end,
	delay = function(seconds, fn, ...)
		return later(seconds, threadOf(fn), ...)
	end,
	wait = function(seconds)
		later(math.max(seconds or 0, 0.05), coroutine.running())
		return coroutine.yield()
	end,
	cancel = function(thread)
		dead[thread] = true
	end,
}
local function advance(seconds)
	local limit = clock + seconds
	while true do
		local best
		for at, item in queue do
			if item.at <= limit and (not best or item.at < queue[best].at or (item.at == queue[best].at and item.order < queue[best].order)) then
				best = at
			end
		end
		if not best then
			break
		end
		local item = table.remove(queue, best)
		clock = math.max(clock, item.at)
		resume(item.thread, table.unpack(item.args, 1, item.args.n))
	end
	clock = limit
end
local os = {
	time = function()
		return 1_000_000 + math.floor(clock)
	end,
	clock = function()
		return clock
	end,
}

----- Instâncias -----
local kinds = {}
local function typeofMock(value)
	return kinds[value] or typeof(value)
end
local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(fn)
		local connection = { Connected = true }
		kinds[connection] = "RBXScriptConnection"
		function connection:Disconnect()
			connection.Connected = false
		end
		table.insert(self.handlers, { fn = fn, connection = connection })
		return connection
	end
	function signal:Fire(...)
		for _, handler in table.clone(self.handlers) do
			if handler.connection.Connected then
				task.spawn(handler.fn, ...)
			end
		end
	end
	return signal
end
local Vector3 = {
	new = function(x, y, z)
		local value = table.freeze({ X = x, Y = y, Z = z })
		kinds[value] = "Vector3"
		return value
	end,
}

----- DataStore -----
local saved: { [string]: any } = {}
local store = { failures = 0, calls = 0, latency = 0.2 }

-- O que não vira JSON é recusado, como no DataStore.
local function copy(value, path)
	if type(value) == "table" then
		assert(getmetatable(value) == nil and not kinds[value], path .. " tem metatable")
		local made, list, map = {}, false, false
		for key, item in value do
			list = list or type(key) == "number"
			map = map or type(key) == "string"
			made[key] = copy(item, `{path}.{key}`)
		end
		assert(not (list and map), path .. " mistura lista e dicionário")
		return made
	end
	assert(value == nil or type(value) == "string" or type(value) == "number" or type(value) == "boolean", path .. " é " .. type(value))
	assert(value == value, path .. " é NaN")
	return value
end
function store:UpdateAsync(key, change)
	store.calls += 1
	task.wait(store.latency)
	if store.failures > 0 then
		store.failures -= 1
		error("502: API Services rejected request", 0)
	end
	-- Duas vezes, como quando outro servidor escreve no meio.
	change(copy(saved[key], key))
	local made = change(copy(saved[key], key))
	if made ~= nil then
		saved[key] = copy(made, key)
	end
	return made
end

local function show(value)
	if type(value) ~= "table" then
		return tostring(value)
	end
	local parts, keys = {}, {}
	for key in value do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	for _, key in keys do
		table.insert(parts, if type(key) == "number" then show(value[key]) else `{key}={show(value[key])}`)
	end
	return "{" .. table.concat(parts, " ") .. "}"
end
local function record(id)
	local found = saved["Player_" .. id]
	print("   salvo:", if found then show(found.Data) else "nada", if found and found.Lock then "(com trava)" else "(sem trava)")
end

----- Servidores -----
local guids = 0
local function newServer(name, setup)
	local list = {}
	local players = { PlayerAdded = newSignal(), PlayerRemoving = newSignal() }
	function players:GetPlayers()
		return table.clone(list)
	end
	local server = { name = name, closing = {}, isDown = false }
	local services = {
		Players = players,
		HttpService = {
			GenerateGUID = function()
				guids += 1
				return "guid" .. guids
			end,
		},
		DataStoreService = {
			GetDataStore = function()
				-- Um servidor que caiu não chama mais nada.
				return {
					UpdateAsync = function(_, key, change)
						if server.isDown then
							coroutine.yield()
						end
						return store:UpdateAsync(key, change)
					end,
				}
			end,
		},
	}
	local game = {
		GetService = function(_, service)
			return services[service]
		end,
		BindToClose = function(_, fn)
			table.insert(server.closing, fn)
		end,
	}
	local function say(...)
		print(`[{name} {math.floor(clock)}s]`, ...)
	end
	local loaded = {}
	local function node(path)
		return setmetatable({}, {
			__index = function(_, key)
				if key == "Parent" then
					return node(string.match(path, "^(.*)/[^/]*$") or "")
				end
				local place = if path == "" then key else `{path}/{key}`
				return node(if place == "Shared" then "shared" elseif place == "Cluaupp" then "include" else place)
			end,
			__call = function()
				return path
			end,
		})
	end
	services.ReplicatedStorage = node("")
	local function require(target)
		local path = target()
		if loaded[path] == nil then
			loaded[path] = assert(MODULES[path], path)(game, node(path), require, typeofMock, task, Vector3, os, say, say) or true
		end
		return loaded[path]
	end
	function server.module(path)
		return require(node(path))
	end
	function server.join(player, id)
		local joined = { Name = player, UserId = id, Parent = players }
		kinds[joined] = "Instance"
		function joined:Kick(text)
			say(player, "expulso:", text)
			server.leave(joined)
		end
		table.insert(list, joined)
		players.PlayerAdded:Fire(joined)
		return joined
	end
	function server.leave(joined)
		local at = table.find(list, joined)
		if at then
			table.remove(list, at)
			players.PlayerRemoving:Fire(joined)
			joined.Parent = nil
		end
	end
	function server.shutdown()
		local left = #server.closing
		local start = clock
		for _, fn in server.closing do
			task.spawn(function()
				fn()
				left -= 1
			end)
		end
		while left > 0 and clock - start < 30 do
			advance(0.1)
		end
		print(`   {name} fechou em {string.format("%.1f", clock - start)}s, faltando {left}`)
	end
	server.store = server.module("server/Dados").PLAYERS
	if setup then
		setup(server.store)
	end
	server.module("server/Main")
	return server
end

local function title(text)
	print("\n== " .. text)
end

----- As situações -----
local one = newServer("um")

title("Spark")
one.module("server/Sinais").TestSpark()
title("Sweep")
one.module("server/Sinais").TestSweep()
advance(10)

title("jogador novo: padrões, e salva ao sair")
local ana = one.join("Ana", 1)
advance(1)
record(1)
one.leave(ana)
advance(1)
record(1)

title("volta em outro servidor com tudo no lugar")
local two = newServer("dois")
ana = two.join("Ana", 1)
advance(1)

title("troca rápida: espera o outro servidor salvar")
store.latency = 1.5
two.leave(ana)
ana = one.join("Ana", 1)
advance(10)
store.latency = 0.2

title("sai e volta para o mesmo servidor antes de salvar")
one.leave(ana)
ana = one.join("Ana", 1)
advance(10)

title("salva sozinho a cada 300 segundos")
one.store:Get(ana).Data.Coins = 12345
advance(305)
record(1)

title("o servidor some com a trava; o novo assume depois de insistir")
local stuck = one.store:Get(ana)
ana = two.join("Ana", 1)
advance(30)
print("   ainda esperando:", two.store:Get(ana) == nil)
advance(30)
stuck.Data.Coins = 1
print("   o antigo tenta salvar por cima:", (function()
	local result
	task.spawn(function()
		result = stuck:Save()
	end)
	advance(1)
	return result
end)(), stuck.IsActive)
two.leave(ana)
advance(2)
record(1)

title("trava velha: quem parou de renovar perde na hora")
saved.Player_2 = { Data = { Coins = 5 }, Version = 0, Lock = { Id = "morto", At = os.time() - 1000 } }
local bia = one.join("Bia", 2)
advance(1)
one.leave(bia)
advance(1)

title("DataStore instável: tenta de novo")
store.failures = 2
local caio = one.join("Caio", 3)
advance(10)
store.failures = 2
one.leave(caio)
advance(10)
record(3)

title("DataStore fora do ar: expulsa e não escreve nada")
local before = show(saved.Player_3)
store.failures = 1000
caio = one.join("Caio", 3)
advance(60)
store.failures = 0
print("   intacto:", show(saved.Player_3) == before)

title("dado de outro tipo: não abre, e fica como estava")
saved.Player_4 = { Data = { Coins = "muitas", Title = "x" }, Version = 0 }
one.join("Duda", 4)
advance(5)
record(4)

title("dado que não é do Keep")
saved.Player_5 = { coins = 3 }
one.join("Edu", 5)
advance(5)
print("   intacto:", show(saved.Player_5))

title("fora da faixa, campo que falta e enum que não existe")
saved.Player_6 = { Data = { Coins = 9e15, Items = { { Name = "a", Power = -5 }, { Name = "b" } }, Scores = { 99999, 1.9 } }, Version = 0 }
local fabi = one.join("Fabi", 6)
advance(1)
one.leave(fabi)
saved.Player_7 = { Data = { Rank = "Deus" }, Version = 0 }
one.join("Gui", 7)
advance(1)

title("NaN não é salvo: fica o último que deu certo")
local hugo = one.join("Hugo", 8)
advance(1)
one.leave(hugo)
advance(1)
hugo = one.join("Hugo", 8)
advance(1)
one.store:Get(hugo).Data.Speeds.run = 0 / 0
one.leave(hugo)
advance(1)
record(8)

title("formato novo: os passos rodam uma vez, e a versão velha não abre")
saved.Player_9 = { Data = { Money = 70 }, Version = 0 }
local three = newServer("três", function(new)
	new.Steps = {
		function(old)
			old.Coins = old.Money
			old.Money = nil
			return old
		end,
		function(old)
			old.Title = "passo 2"
			return old
		end,
	}
end)
local iris = three.join("Íris", 9)
advance(1)
three.leave(iris)
advance(1)
iris = three.join("Íris", 9)
advance(1)
three.leave(iris)
advance(1)
print("   versão", saved.Player_9.Version)
one.join("Íris", 9)
advance(5)

title("sai antes de os dados chegarem: não deixa trava")
store.latency = 2
local joca = one.join("Joca", 10)
advance(1)
one.leave(joca)
advance(10)
record(10)
store.latency = 0.2

title("o servidor fecha: todos salvos antes de terminar")
for id = 20, 24 do
	three.join("P" .. id, id)
end
advance(1)
store.failures = 3
three.shutdown()
for id = 20, 24 do
	assert(saved["Player_" .. id].Lock == nil and saved["Player_" .. id].Data.Coins == 150)
end
print("   os 5 estão salvos e sem trava")
