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
local function newInstance(name)
	local instance = { Name = name, Destroying = newSignal() }
	kinds[instance] = "Instance"
	function instance:Destroy()
		self.Destroying:Fire()
	end
	return instance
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
local store = { failures = 0, calls = 0, latency = 0.2, versions = {} }
-- O MessagingService: por JobId, e pode estar fora do ar.
local topics: { [string]: { any } } = {}
local messaging = { isDown = false }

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
		store.versions[key] = store.versions[key] or {}
		table.insert(store.versions[key], copy(made, key))
	end
	return made
end
local function reach()
	store.calls += 1
	task.wait(store.latency)
	if store.failures > 0 then
		store.failures -= 1
		error("502: API Services rejected request", 0)
	end
end
function store:GetAsync(key)
	reach()
	return copy(saved[key], key)
end
function store:RemoveAsync(key)
	reach()
	local old = saved[key]
	saved[key] = nil
	return old
end
function store:GetVersionAsync(key, version)
	reach()
	return copy(store.versions[key][tonumber(version)], key)
end
-- Duas versões por página, da mais nova para a mais velha com "Descending".
function store:ListVersionsAsync(key, direction, _min, _max)
	reach()
	local list = {}
	for at in store.versions[key] or {} do
		table.insert(list, if direction == "Descending" then 1 else #list + 1, { Version = tostring(at), IsDeleted = at == 2 })
	end
	local pages = { IsFinished = #list <= 2 }
	local from = 1
	function pages:GetCurrentPage()
		return table.move(list, from, math.min(from + 1, #list), 1, {})
	end
	function pages:AdvanceToNextPageAsync()
		reach()
		from += 2
		pages.IsFinished = from + 2 > #list
	end
	return pages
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
	print("   salvo:", if found then show(found.Data) else "nada", if found and found.Session then "(com sessão)" else "(sem sessão)")
end

----- Servidores -----
local guids = 0
local function newServer(name, setup, studio)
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
				return setmetatable({}, {
					__index = function(_, method)
						return function(_, ...)
							if server.isDown then
								coroutine.yield()
							end
							if studio then
								error(studio, 0)
							end
							return store[method](store, ...)
						end
					end,
				})
			end,
		},
		RunService = {
			IsStudio = function()
				return studio ~= nil
			end,
		},
		MessagingService = {
			SubscribeAsync = function(_, topic, fn)
				task.wait(0.1)
				topics[topic] = topics[topic] or {}
				table.insert(topics[topic], fn)
			end,
			PublishAsync = function(_, topic, message)
				task.wait(0.1)
				if messaging.isDown then
					error("MessagingService fora do ar", 0)
				end
				for _, fn in topics[topic] or {} do
					task.delay(0.5, function()
						if not server.isDown then
							fn({ Data = message, Sent = clock })
						end
					end)
				end
			end,
		},
	}
	local game = {
		JobId = "job-" .. name,
		PlaceId = 7,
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
-- O profile de um jogador num servidor.
local function open(server, id)
	return server.module("server/Entrada").Profiles[id]
end
-- Chama algo que espera, e devolve o resultado depois de `seconds`.
local function call(seconds, fn)
	local result
	task.spawn(function()
		result = table.pack(fn())
	end)
	advance(seconds)
	if not result then
		return "ainda esperando"
	end
	return table.unpack(result, 1, result.n)
end

local one = newServer("um")
local states = one.module("include/DataServiceV2")
states.OnCriticalToggle:Connect(function(isCritical)
	print("   estado crítico:", isCritical, states.IsCriticalState)
end)

title("Signal")
one.module("server/Sinais").TestSignal()
advance(1)
one.module("server/Sinais").TestWrap()
title("Janitor")
one.module("server/Sinais").TestJanitor(newInstance("a"), newInstance("b"))
advance(10)

title("jogador novo: padrões, e salva ao sair")
local ana = one.join("Ana", 1)
advance(1)
record(1)
one.leave(ana)
advance(1)
record(1)
print("   usuários:", show(saved.Player_1.UserIds))

title("volta em outro servidor com tudo no lugar")
local two = newServer("dois")
ana = two.join("Ana", 1)
advance(1)
print("   sessões:", open(two, 1).SessionLoadCount, "servidor:", open(two, 1).Session.JobId)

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
local profile = open(one, 1)
profile.Data.Coins = 12345
profile.OnSave:Connect(function()
	print("   vai salvar")
end)
local data = profile.Data
profile.OnAfterSave:Connect(function(last)
	print("   salvou", last.Coins, "é uma cópia:", last ~= data)
end)
advance(305)
record(1)

title("Save e LastSavedData; um salvamento atrasado não passa por cima do novo")
profile.Data.Coins = 500
store.failures = 1
profile:Save()
profile.Data.Coins = 600
profile:Save()
print("   ainda não:", profile.LastSavedData.Coins)
advance(5)
print("   depois:", profile.LastSavedData.Coins, saved.Player_1.Data.Coins)

title("outro servidor pede a sessão: este salva o que tem e solta")
profile.Data.Coins = 777
ana = two.join("Ana", 1)
advance(10)
print("   o antigo está ativo:", profile:IsActive())

title("o servidor some com a sessão; o novo assume depois de insistir")
messaging.isDown = true
profile = open(two, 1)
local three = newServer("três")
ana = three.join("Ana", 1)
advance(30)
print("   ainda esperando:", open(three, 1) == nil)
advance(30)
print("   o novo tem:", open(three, 1) ~= nil)
profile.Data.Coins = 1
print("   o antigo tenta salvar por cima:")
profile:Save()
advance(1)
print("   o antigo está ativo:", profile:IsActive())
three.leave(ana)
advance(2)
record(1)
messaging.isDown = false

title("dois servidores pedem a mesma sessão: o último pedido vale")
ana = one.join("Ana", 1)
advance(1)
ana = two.join("Ana", 1)
advance(1)
ana = three.join("Ana", 1)
advance(20)
print("   dois:", open(two, 1) ~= nil, "três:", open(three, 1) ~= nil)
three.leave(ana)
advance(2)

title("sessão velha: quem parou de renovar perde na hora")
local function old(data, version, session)
	return { Data = data, Version = version, Created = 5, Loads = 1, UserIds = {}, Messages = {}, Session = session }
end
saved.Player_2 = old({ Coins = 5 }, 0, { Id = "morto", At = os.time() - 1000, Turn = 0, PlaceId = 7, JobId = "outro" })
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

title("DataStore fora do ar: não escreve nada, e desiste quando o jogador sai")
local before = show(saved.Player_3)
states.OnError:Connect(function(problem)
	if problem.ProfileKey == "sem Cancel" then
		print("   OnError:", problem.StoreName, problem.Message)
	end
end)
store.failures = 1000
caio = one.join("Caio", 3)
advance(60)
print("   esperando:", open(one, 3) == nil)
one.leave(caio)
advance(15)
local calls = store.calls
advance(60)
print("   parou de tentar:", store.calls == calls)
print("   sem Cancel desiste:", call(140, function()
	return one.store:StartSessionAsync("sem Cancel", nil)
end))
store.failures = 0
print("   intacto:", show(saved.Player_3) == before)
advance(150)

title("dado de outro tipo: não abre, e fica como estava")
saved.Player_4 = old({ Coins = "muitas", Title = "x" }, 0)
one.join("Duda", 4)
advance(5)
record(4)

title("dado que não é do DataServiceV2")
saved.Player_5 = { coins = 3 }
one.join("Edu", 5)
advance(5)
print("   MessageAsync e GetAsync também não:", call(2, function()
	return one.store:MessageAsync("Player_5", { a = 1 }), one.store:GetAsync("Player_5", nil)
end))
print("   intacto:", show(saved.Player_5))

title("fora da faixa, campo que falta e enum que não existe")
saved.Player_6 = old({ Coins = 9e15, Items = { { Name = "a", Power = -5 }, { Name = "b" } }, Scores = { 99999, 1.9 } }, 0)
local fabi = one.join("Fabi", 6)
advance(1)
one.leave(fabi)
saved.Player_7 = old({ Rank = "Deus" }, 0)
one.join("Gui", 7)
advance(1)
saved.Player_7 = old({ Runes = { Fire = 3, Lava = 1 } }, 0)
one.join("Gui", 7)
advance(1)

title("NaN não é salvo: fica o último que deu certo")
local hugo = one.join("Hugo", 8)
advance(1)
one.leave(hugo)
advance(1)
hugo = one.join("Hugo", 8)
advance(1)
open(one, 8).Data.Speeds.run = 0 / 0
one.leave(hugo)
advance(1)
record(8)

title("formato novo: os passos rodam uma vez, e a versão velha não abre")
saved.Player_9 = old({ Money = 70 }, 0)
local four = newServer("quatro", function(new)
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
local iris = four.join("Íris", 9)
advance(1)
four.leave(iris)
advance(1)
iris = four.join("Íris", 9)
advance(1)
four.leave(iris)
advance(1)
print("   versão", saved.Player_9.Version)
one.join("Íris", 9)
advance(5)

title("sai antes de os dados chegarem: não deixa sessão")
store.latency = 2
local joca = one.join("Joca", 10)
advance(1)
one.leave(joca)
advance(10)
record(10)
store.latency = 0.2

title("mensagens: chegam com o profile aberto ou fechado, até alguém cuidar")
print("   fechado:", call(1, function()
	return two.store:MessageAsync("Player_11", { gift = 10 })
end))
local lia = one.join("Lia", 11)
advance(1)
profile = open(one, 11)
profile:MessageHandler(function(message)
	print("   viu e não cuidou:", message.gift)
end)
profile:MessageHandler(function(message, processed)
	profile.Data.Coins += message.gift
	processed()
	print("   recebeu:", message.gift, profile.Data.Coins)
end)
print("   aberto em outro servidor:", call(3, function()
	return two.store:MessageAsync("Player_11", { gift = 20 })
end))
one.leave(lia)
advance(1)
print("   sobrou:", #saved.Player_11.Messages, saved.Player_11.Data.Coins)

title("ler sem abrir, SetAsync e versões antigas")
lia = one.join("Lia", 11)
advance(1)
print("   nada salvo:", call(1, function()
	return two.store:GetAsync("ninguém", nil)
end))
local view = call(1, function()
	return two.store:GetAsync("Player_11", nil)
end)
print("   leu:", view.Data.Coins, view:IsActive(), view.Session.JobId)
view.Data.Coins = 5000
call(3, function()
	view:SetAsync()
end)
record(11)
print("   sessão do outro:", open(one, 11) == nil)
call(5, function()
	local query = two.store:VersionQuery("Player_11", "Descending", nil, nil)
	while true do
		local found = query:NextAsync()
		if not found then
			break
		end
		print("   versão com", found.Data.Coins)
	end
end)
print("   SetAsync numa sessão:", pcall(function()
	local noa = one.join("Noa", 12)
	advance(1)
	profile = open(one, 12)
	profile:SetAsync()
end))
print("   RemoveAsync:", call(1, function()
	return two.store:RemoveAsync("Player_11")
end), saved.Player_11)

title("Steal toma a sessão sem esperar")
profile = call(1, function()
	return two.store:StartSessionAsync("Player_12", { Steal = true })
end)
print("   no dois:", profile:IsActive(), "no um:", open(one, 12):IsActive())
advance(2)
print("   no um, avisado:", open(one, 12) == nil)
profile:EndSession()
profile:EndSession()
advance(1)
print("   depois do EndSession:", profile:IsActive(), saved.Player_12.Session)

title("Mock: outra memória, nada no DataStore")
calls = store.calls
local mock = one.store:Mock()
profile = call(1, function()
	return mock:StartSessionAsync("Player_1", nil)
end)
profile.Data.Coins = 42
profile:EndSession()
advance(1)
print("   salvo no Mock:", mock:GetAsync("Player_1", nil).Data.Coins, "chamadas:", store.calls - calls, mock == one.store:Mock())

title("Studio sem acesso ao DataStore: funciona, só na memória")
for _, problem in { "403: Studio access to APIs is not allowed", "ConnectFail" } do
	calls = store.calls
	local studio = newServer("studio", nil, problem)
	local rui = studio.join("Rui", 1)
	advance(1)
	studio.leave(rui)
	advance(1)
	studio.join("Rui", 1)
	advance(1)
	print("  ", studio.module("include/DataServiceV2").DataStoreState, "chamadas:", store.calls - calls)
end

title("SetConstant")
states.SetConstant("AUTO_SAVE_PERIOD", 20)
print("   nome errado:", pcall(states.SetConstant, "AUTO", 1))

title("o servidor fecha: todos salvos antes de terminar")
for id = 20, 24 do
	four.join("P" .. id, id)
end
advance(1)
store.failures = 3
four.shutdown()
for id = 20, 24 do
	assert(saved["Player_" .. id].Session == nil and saved["Player_" .. id].Data.Coins == 150)
end
print("   os 5 estão salvos e sem sessão")
print("   depois de fechar não abre:", four.module("include/DataServiceV2").IsClosing, call(1, function()
	return four.store:StartSessionAsync("Player_20", nil)
end))
