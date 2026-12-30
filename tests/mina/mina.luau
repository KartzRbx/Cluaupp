-- Um Roblox de mentira para jogar examples/mina: um servidor, os clientes com as
-- telas deles, um DataStore e um MarketplaceService que podem falhar.
-- tests/run/equivalence.py põe os módulos gerados em MODULES e roda no `luau`.
local MODULES = {}
--MODULES--

----- Agendador -----
local queue, clock, count = {}, 100, 0
local dead: { [thread]: boolean } = {}
-- De que lado (servidor ou cliente) é cada tarefa.
local sideOf: { [thread]: any } = {}
local function me()
	return sideOf[coroutine.running()]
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
local function later(delay, thread, ...)
	count += 1
	table.insert(queue, { at = clock + delay, order = count, thread = thread, args = table.pack(...) })
	return thread
end
local function newThread(fn, side)
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	sideOf[thread] = sideOf[thread] or side or me()
	return thread
end
local task = {
	spawn = function(fn, ...)
		local thread = newThread(fn)
		resume(thread, ...)
		return thread
	end,
	defer = function(fn, ...)
		return later(0, newThread(fn), ...)
	end,
	delay = function(seconds, fn, ...)
		return later(seconds, newThread(fn), ...)
	end,
	wait = function(seconds)
		later(math.max(seconds or 0, 1 / 60), coroutine.running())
		return coroutine.yield()
	end,
	cancel = function(thread)
		dead[thread] = true
	end,
}
local os = {
	time = function()
		return 1_000_000 + math.floor(clock)
	end,
	clock = function()
		return clock
	end,
}
local frame
local function advance(seconds)
	local limit = clock + seconds
	while clock < limit - 1e-6 do
		clock += 1 / 60
		frame()
		while true do
			local best
			for at, item in queue do
				if item.at <= clock and (not best or item.at < queue[best].at or (item.at == queue[best].at and item.order < queue[best].order)) then
					best = at
				end
			end
			if not best then
				break
			end
			local item = table.remove(queue, best)
			resume(item.thread, table.unpack(item.args, 1, item.args.n))
		end
	end
end

----- Tipos de dados -----
local kinds = setmetatable({}, { __mode = "k" })
local function typeofMock(value)
	return kinds[value] or typeof(value)
end
local vector = {}
function vector.__index(self, key)
	return if key == "Magnitude" then math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2) else vector[key]
end
function vector.new(x, y, z)
	local made = setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, vector)
	kinds[made] = "Vector3"
	return made
end
function vector.__sub(a, b)
	return vector.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
function vector.__mul(a, k)
	return vector.new(a.X * k, a.Y * k, a.Z * k)
end
Vector3 = vector
local function values(kind, ...)
	local names = { ... }
	return function(...)
		local made = {}
		for at, name in names do
			made[name] = (select(at, ...)) or 0
		end
		kinds[made] = kind
		return made
	end
end
Vector2 = { new = values("Vector2", "X", "Y") }
UDim = { new = values("UDim", "Scale", "Offset") }
UDim2 = { new = values("UDim2", "XS", "XO", "YS", "YO") }
UDim2.fromScale = function(x, y)
	return UDim2.new(x, 0, y, 0)
end
UDim2.fromOffset = function(x, y)
	return UDim2.new(0, x, 0, y)
end
Color3 = { new = values("Color3", "R", "G", "B") }
Color3.fromRGB = Color3.new
Font = { fromEnum = values("Font", "Name") }
TweenInfo = { new = values("TweenInfo", "Time") }
-- Enum.X.Y é sempre o mesmo valor.
Enum = setmetatable({}, {
	__index = function(enums, name)
		local items = setmetatable({}, {
			__index = function(self, item)
				rawset(self, item, `{name}.{item}`)
				return rawget(self, item)
			end,
		})
		rawset(enums, name, items)
		return items
	end,
})

----- Instâncias -----
local Signal = {}
Signal.__index = Signal
local function newSignal()
	return setmetatable({ handlers = {} }, Signal)
end
function Signal:Connect(fn)
	local connection = { Connected = true }
	kinds[connection] = "RBXScriptConnection"
	function connection:Disconnect()
		connection.Connected = false
	end
	table.insert(self.handlers, { fn = fn, connection = connection, side = me() })
	return connection
end
function Signal:Once(fn)
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end
function Signal:Fire(...)
	for _, handler in table.clone(self.handlers) do
		if handler.connection.Connected then
			resume(newThread(function(...)
				handler.fn(...)
			end, handler.side), ...)
		end
	end
end

local BASES = { Part = { "BasePart" }, Frame = { "GuiObject" }, TextLabel = { "GuiObject" }, TextButton = { "GuiButton", "GuiObject" } }
local EVENTS = { "Destroying", "Changed", "Activated", "OnServerEvent" }
local ZEROS = { NumberValue = { Value = 0 } }
local METHODS = {}
local Node = {}
function Node.__index(self, key)
	local data = rawget(self, "data")
	if METHODS[key] then
		return METHODS[key]
	elseif data[key] ~= nil then
		return data[key]
	elseif table.find(EVENTS, key) then
		data[key] = newSignal()
		return data[key]
	elseif key == "OnClientEvent" then
		local side = me()
		side.events[self] = side.events[self] or newSignal()
		return side.events[self]
	end
	return self:FindFirstChild(key)
end
local function newNode(class, name, parent)
	local node = setmetatable({ class = class, data = { Name = name or class }, children = {}, attributes = {} }, Node)
	kinds[node] = "Instance"
	for key, value in ZEROS[class] or {} do
		node.data[key] = value
	end
	if parent then
		node.Parent = parent
	end
	return node
end
function Node.__newindex(self, key, value)
	local data = rawget(self, "data")
	if key == "Parent" then
		assert(not rawget(self, "destroyed") or value == nil, `{data.Name} já foi destruído`)
		local old = data.Parent
		if old then
			table.remove(old.children, table.find(old.children, self))
		end
		data.Parent = value
		if value then
			table.insert(value.children, self)
		end
		return
	end
	data[key] = value
	if self.class == "NumberValue" and key == "Value" then
		self.Changed:Fire(value)
	end
end
function METHODS:FindFirstChild(name)
	for _, child in rawget(self, "children") do
		if child.data.Name == name then
			return child
		end
	end
	return nil
end
METHODS.WaitForChild = METHODS.FindFirstChild
function METHODS:GetChildren()
	return table.clone(self.children)
end
function METHODS:IsA(class)
	return self.class == class or class == "Instance" or table.find(BASES[self.class] or {}, class) ~= nil
end
function METHODS:SetAttribute(name, value)
	self.attributes[name] = value
end
function METHODS:GetAttribute(name)
	return self.attributes[name]
end
function METHODS:AddTag() end
function METHODS:Destroy()
	self.Destroying:Fire()
	self.Parent = nil
	rawset(self, "destroyed", true)
	for _, child in self:GetChildren() do
		child:Destroy()
	end
end
function METHODS:GetPivot()
	return { Position = self.at }
end
function METHODS:ViewportPointToRay()
	return { Origin = Vector3.new(), Direction = Vector3.new(0, 0, 1) }
end
-- O raio acerta a pedra que o jogador mira.
function METHODS:Raycast()
	local aim = me().aim
	return if aim then { Instance = aim } else nil
end

----- Rede -----
-- O que passa por um remote é copiado, demora e guarda a ordem.
local LATENCY = 0.03
local function sent(data, refs)
	if typeof(data) == "buffer" then
		local copy = buffer.create(buffer.len(data))
		buffer.copy(copy, 0, data)
		data = copy
	end
	return data, if type(refs) == "table" then table.clone(refs) else refs
end
local server
local sides = {}
function METHODS:FireServer(data, refs)
	local player = me().player
	data, refs = sent(data, refs)
	later(LATENCY, newThread(function()
		if player.Parent then
			self.OnServerEvent:Fire(player, data, refs)
		end
	end, server))
end
function METHODS:FireClient(player, data, refs)
	data, refs = sent(data, refs)
	local side = sides[player]
	later(LATENCY, newThread(function()
		if player.Parent then
			self.OnClientEvent:Fire(data, refs)
		end
	end, side))
end
function METHODS:InvokeServer(data, refs)
	local side, thread = me(), coroutine.running()
	data, refs = sent(data, refs)
	later(LATENCY, newThread(function()
		local answer, more = sent(self.OnServerInvoke(side.player, data, refs))
		later(LATENCY, thread, answer, more)
	end, server))
	return coroutine.yield()
end

----- Serviços -----
local root = newNode("DataModel", "game")
workspace = newNode("Workspace", "Workspace", root)
workspace.CurrentCamera = newNode("Camera", "Camera")
local players = newNode("Players", "Players", root)
local list = {}
players.PlayerAdded = newSignal()
players.PlayerRemoving = newSignal()
players.GetPlayers = function()
	return table.clone(list)
end

local saved: { [string]: any } = {}
local store = { isDown = false }
local function copy(value)
	if type(value) == "table" then
		assert(getmetatable(value) == nil and not kinds[value], "só tabelas simples vão para o DataStore")
		local made, isList, isMap = {}, false, false
		for key, item in value do
			isList = isList or type(key) == "number"
			isMap = isMap or type(key) == "string"
			made[key] = copy(item)
		end
		assert(not (isList and isMap), "lista misturada com dicionário")
		return made
	end
	assert(type(value) ~= "function" and value == value, "valor que não vira JSON")
	return value
end
function store:UpdateAsync(key, change)
	task.wait(0.2)
	if store.isDown then
		error("502: API Services rejected request", 0)
	end
	local made = change(copy(saved[key]))
	if made ~= nil then
		saved[key] = copy(made)
	end
	return made
end
function store:GetAsync(key)
	task.wait(0.2)
	return copy(saved[key])
end

-- Quantas vezes a pergunta do VIP ainda falha, e de quem é o passe.
local market = { failures = 0, asked = 0, owners = {} }
local closing = {}
local guids = 0
local SERVICES = {
	DataStoreService = {
		GetDataStore = function()
			return store
		end,
	},
	HttpService = {
		GenerateGUID = function()
			guids += 1
			return "guid" .. guids
		end,
	},
	MessagingService = {
		SubscribeAsync = function() end,
		PublishAsync = function() end,
	},
	MarketplaceService = {
		UserOwnsGamePassAsync = function(_, userId)
			market.asked += 1
			task.wait(0.1)
			if market.failures > 0 then
				market.failures -= 1
				error("HTTP 429", 0)
			end
			return market.owners[userId] == true
		end,
	},
	TweenService = {
		Create = function(_, object, info, goal)
			local tween = { Completed = newSignal() }
			function tween:Play()
				task.delay(info.Time, function()
					for key, value in goal do
						object[key] = value
					end
					tween.Completed:Fire()
				end)
			end
			return tween
		end,
	},
}
local function newSide(name, player)
	local side = { name = name, player = player, loaded = {}, events = {}, step = newSignal() }
	local mine = if player then setmetatable({ LocalPlayer = player }, { __index = players }) else players
	local input = { InputBegan = newSignal(), InputEnded = newSignal() }
	function input:GetMouseLocation()
		return Vector2.new(1, 1)
	end
	side.input = input
	local run = {
		IsServer = function()
			return player == nil
		end,
		IsStudio = function()
			return false
		end,
		PostSimulation = side.step,
		Heartbeat = side.step,
	}
	local game = setmetatable({
		PlaceId = 1,
		JobId = "servidor-1",
		BindToClose = function(_, fn)
			table.insert(closing, fn)
		end,
		GetService = function(_, service)
			if service == "Players" then
				return mine
			elseif service == "RunService" then
				return run
			elseif service == "UserInputService" then
				return input
			end
			return SERVICES[service] or assert(root:FindFirstChild(service), service)
		end,
	}, { __index = root })
	local function say(...)
		print(`   [{name}]`, ...)
	end
	local Instance = {
		new = function(class)
			return newNode(class)
		end,
	}
	function side.require(node)
		if side.loaded[node] == nil then
			side.loaded[node] = node.source(game, node, side.require, Instance, typeofMock, task, os, say, say) or true
		end
		return side.loaded[node]
	end
	return side
end
-- Roda algo como se fosse código deste lado.
local function as(side, fn)
	resume(newThread(fn, side))
end
frame = function()
	server.step:Fire(1 / 60)
	for _, player in list do
		sides[player].step:Fire(1 / 60)
	end
end

----- O jogo -----
local scripts = {}
for path, source in MODULES do
	local parts = string.split(path, "/")
	local parent = root
	for i = 1, #parts - 1 do
		parent = parent:FindFirstChild(parts[i]) or newNode("Folder", parts[i], parent)
	end
	local node = newNode("ModuleScript", parts[#parts], parent)
	rawset(node, "source", source)
	scripts[path] = node
end
server = newSide("servidor", nil)
as(server, function()
	server.require(scripts["ServerScriptService/Server/Main"])
end)
local Sessions, Ranking, Upgrade
as(server, function()
	Sessions = server.require(scripts["ServerScriptService/Server/Sessions"])
	Ranking = server.require(scripts["ReplicatedStorage/Shared/Ranking"])
	Upgrade = server.require(scripts["ReplicatedStorage/Shared/Remotes"]).Upgrade
end)

local function title(text)
	print("\n== " .. text)
end
local rocks = workspace.Mina:GetChildren()

local function leave(player)
	local at = table.find(list, player)
	if at then
		table.remove(list, at)
		players.PlayerRemoving:Fire(player)
		player:Destroy()
	end
end
local function join(name, id, display)
	local player = newNode("Player", name, players)
	player.UserId = id
	player.DisplayName = display or name
	newNode("PlayerGui", "PlayerGui", player)
	local character = newNode("Model", name, workspace)
	character.at = rocks[1].Position
	player.Character = character
	player.Kick = function(_, text)
		-- Quem já está saindo não vê a mensagem.
		if table.find(list, player) then
			print(`   {name} expulso: {text}`)
			leave(player)
		end
	end
	table.insert(list, player)
	sides[player] = newSide(name, player)
	players.PlayerAdded:Fire(player)
	as(sides[player], function()
		sides[player].require(scripts["StarterPlayer/Client/Main"])
	end)
	return player
end

----- O que o teste olha e faz -----
local function find(parent, ...)
	for _, name in { ... } do
		parent = assert(parent:FindFirstChild(name), `não achou {name} em {parent.Name}`)
	end
	return parent
end
local function text(player)
	local gui = player.PlayerGui.Hud
	return `{gui.Moedas.Text} | {gui.Corrida.Text} | {string.gsub(gui.Placar.Text, "\n", " / ")}`
end
-- Os avisos na tela agora.
local function notices(player)
	local said = {}
	for _, child in player.PlayerGui.Hud.Avisos:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(said, child.Text)
		end
	end
	return table.concat(said, "; ")
end
local function press(player, key, isUp)
	local side = sides[player]
	local input = { KeyCode = Enum.KeyCode[key], UserInputType = if key == "Mouse" then Enum.UserInputType.MouseButton1 else Enum.UserInputType.Keyboard }
	side.input[if isUp then "InputEnded" else "InputBegan"]:Fire(input, false)
end
-- Clica no botão de uma linha da loja ou da mochila, como o jogador faria.
local function click(player, window, row, button)
	local root = player.PlayerGui.Janelas[window]
	if not root.Visible then
		press(player, if window == "Loja" then "B" else "M")
	end
	find(root, "Lista", row, button).Activated:Fire()
	advance(0.2)
end
local function rowsOf(player, window)
	local root, shown = player.PlayerGui.Janelas[window], {}
	if not root.Visible then
		press(player, if window == "Loja" then "B" else "M")
	end
	for _, row in root.Lista:GetChildren() do
		if row:IsA("Frame") then
			local button = row:FindFirstChild("Usar") or row.Comprar
			table.insert(shown, `{(string.gsub(row.Texto.Text, "\n.*", ""))} <{button.Text}>`)
		end
	end
	return table.concat(shown, ", ")
end
local function dataOf(player)
	return Sessions.Get(player).Profile.Data
end
local function show(value)
	if type(value) ~= "table" then
		return tostring(value)
	end
	local keys, parts = {}, {}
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
local function mine(player, rock, seconds)
	sides[player].aim = rock
	player.Character.at = rock.Position
	press(player, "Mouse")
	advance(seconds)
	press(player, "Mouse", true)
	advance(0.1)
end

math.randomseed(5)
print(`{#rocks} pedras na mina`)

title("Ana entra: os dados novos chegam à tela")
local ana = join("Ana", 1)
advance(1)
print("  ", text(ana))
print("   mochila:", rowsOf(ana, "Mochila"))
print("   loja:", rowsOf(ana, "Loja"))
print("   uma janela por vez:", ana.PlayerGui.Janelas.Loja.Visible, ana.PlayerGui.Janelas.Mochila.Visible)

title("comprar sem moedas não muda nada")
click(ana, "Loja", "iron", "Comprar")
print("  ", notices(ana), "|", dataOf(ana).Coins, dataOf(ana).Pickaxe)
click(ana, "Loja", "Canil", "Comprar")
print("  ", notices(ana))

title("com moedas: a melhoria, e o preço seguinte")
click(ana, "Loja", "Força", "Comprar")
print("  ", dataOf(ana).Coins, find(ana.PlayerGui.Janelas.Loja, "Lista", "Força", "Texto").Text)
click(ana, "Loja", "wood", "Comprar")
print("  ", notices(ana))

title("minerar segurando o botão")
mine(ana, rocks[1], 1)
print("   ganhou:", dataOf(ana).Earned, "| pedra caída:", rocks[1].Transparency == 0.8)
advance(0.5)
print("  ", text(ana))
advance(5)
print("   a pedra volta:", rocks[1].Transparency == 0, rocks[1].CanCollide)

----- Um cliente que mente -----
local function remotesOf(player)
	local got
	as(sides[player], function()
		got = sides[player].require(scripts["ReplicatedStorage/Shared/Remotes"])
	end)
	return got
end
local function send(player, event, message)
	as(sides[player], function()
		remotesOf(player)[event].Fire(setmetatable(message, remotesOf(player)[event]))
	end)
end
local function ask(player, query, message)
	as(sides[player], function()
		local ok, answer = pcall(function()
			return remotesOf(player)[query].Invoke(setmetatable(message, remotesOf(player)[query]))
		end)
		print(`   {query}:`, if ok then `{answer.done} {answer.text}` else answer)
	end)
	advance(0.3)
end

title("a recarga é do servidor: 60 golpes de uma vez valem 1")
local before = dataOf(ana).Earned
sides[ana].aim = nil
ana.Character.at = rocks[13].Position
for _ = 1, 60 do
	send(ana, "Mine", { rock = 12 })
end
advance(0.2)
print("   ganhou:", dataOf(ana).Earned - before)
advance(2)

title("pedra longe, que não existe ou já caída")
before = dataOf(ana).Earned
send(ana, "Mine", { rock = 29 })
send(ana, "Mine", { rock = 30 })
send(ana, "Mine", { rock = 255 })
advance(1)
ana.Character = nil
send(ana, "Mine", { rock = 12 })
advance(1)
print("   ganhou:", dataOf(ana).Earned - before)
ana.Character = workspace.Ana

title("pedidos que a tela nunca faria")
ask(ana, "BuyItem", { item = "admin" })
ask(ana, "BuyItem", { item = "" })
ask(ana, "BuyItem", { item = string.rep("x", 500) })
before = show(dataOf(ana))
send(ana, "Equip", { item = "ruby" })
send(ana, "Equip", { item = "tea" })
send(ana, "TogglePet", { index = 200 })
send(ana, "DrinkPotion", { item = "tea" })
send(ana, "DrinkPotion", { item = "wood" })
advance(0.3)
print("   nada mudou:", show(dataOf(ana)) == before)

title("bytes escritos à mão")
local host = scripts["ReplicatedStorage/Shared/Remotes"]
for _, bad in { "", "\200", "\1", "\2\5ab", "\2\0" } do
	as(sides[ana], function()
		host.Reliable:FireServer(buffer.fromstring(bad), nil)
		host.Reliable:FireServer(bad, { "x" })
		print("   pergunta:", host.Query:InvokeServer(buffer.fromstring(bad), nil))
	end)
end
advance(0.3)
print("   nada mudou:", show(dataOf(ana)) == before)

title("mascotes: o canil limita quantos ajudam")
dataOf(ana).Coins = 5000
click(ana, "Loja", "mole", "Comprar")
click(ana, "Loja", "mole", "Comprar")
print("   mochila:", rowsOf(ana, "Mochila"), "| bônus", dataOf(ana):PetBonus())
click(ana, "Mochila", "Mascote1", "Usar")
print("  ", notices(ana))
click(ana, "Loja", "Canil", "Comprar")
click(ana, "Mochila", "Mascote1", "Usar")
print("   mochila:", rowsOf(ana, "Mochila"), "| bônus", dataOf(ana):PetBonus())
click(ana, "Mochila", "Mascote0", "Usar")
print("   bônus sem o primeiro:", dataOf(ana):PetBonus())

title("poção: dobra por 30 s, e outra recomeça a conta")
click(ana, "Loja", "tea", "Comprar")
click(ana, "Loja", "tea", "Comprar")
click(ana, "Mochila", "tea", "Usar")
local session = Sessions.Get(ana)
print("   multiplicador:", session:Multiplier(clock), rowsOf(ana, "Mochila"))
advance(20)
click(ana, "Mochila", "tea", "Usar")
advance(20)
print("   40 s depois:", session:Multiplier(clock))
advance(11)
print("   acabou:", session:Multiplier(clock), "|", notices(ana))

title("sair e voltar: tudo salvo")
click(ana, "Loja", "iron", "Comprar")
local had = show(dataOf(ana))
leave(ana)
advance(1)
record(1)
print("   sessões abertas:", #Sessions.All())
ana = join("Ana", 1)
advance(1)
print("   igual:", show(dataOf(ana)) == had, "| nível da Força:", dataOf(ana):Level(Upgrade.Power))
print("  ", text(ana))

title("VIP: a internet falha duas vezes, e a terceira vale")
market.failures = 2
market.owners[2] = true
local bia = join("Bia", 2)
advance(3)
print("   ainda não:", Sessions.Get(bia).IsVip)
advance(3)
print("   agora:", Sessions.Get(bia).IsVip, notices(bia))

title("VIP: falha sempre, ou o jogador sai no meio")
market.failures = 100
local caio = join("Caio", 3)
advance(10)
print("   Caio joga sem o bônus:", Sessions.Get(caio).IsVip, "tentativas:", 100 - market.failures)
local duda = join("Duda", 4)
advance(1)
leave(duda)
local asked = market.asked
advance(10)
print("   depois de sair ninguém pergunta mais:", market.asked == asked)
market.failures = 0

title("placar: empate divide o lugar")
dataOf(ana).Earned = 500
dataOf(bia).Earned = 900
dataOf(caio).Earned = 500
Sessions.Changed:Fire()
advance(0.5)
print("  ", (string.gsub(bia.PlayerGui.Hud.Placar.Text, "\n", " / ")))
local function order(...)
	local scores = {}
	for at, coins in { ... } do
		table.insert(scores, setmetatable({ UserId = at, Name = "J" .. at, Coins = coins, Place = 0 }, Ranking.Score))
	end
	Ranking.Order(scores)
	local places = {}
	for _, score in scores do
		table.insert(places, `{score.Place}:{score.Name}`)
	end
	return table.concat(places, " ")
end
print("  ", order(5, 5, 9, 1, 5, 9), "| vazio:", order())

----- A corrida do ouro -----
local function untilText(pattern)
	for _ = 1, 100 do
		if string.find(ana.PlayerGui.Hud.Corrida.Text, pattern) then
			return
		end
		advance(1)
	end
	error("nunca apareceu: " .. pattern)
end
local function glowing()
	local lit = 0
	for _, rock in rocks do
		lit += if rock:FindFirstChild("Highlight") then 1 else 0
	end
	return lit
end
title("corrida: tudo em dobro, e quem sai no meio não conta")
untilText("Acabou")
untilText("Corrida do ouro em")
untilText("CORRIDA")
print("  ", ana.PlayerGui.Hud.Corrida.Text ~= "", "pedras acesas:", glowing())
for _, player in { ana, bia, caio } do
	dataOf(player).Levels = {}
	dataOf(player).Pets = {}
	dataOf(player).Pickaxe = "wood"
	Sessions.Get(player):Refresh()
end
advance(0.1)
local earned = dataOf(ana).Earned
mine(ana, rocks[2], 1)
print("   Ana:", Sessions.Get(ana).RushCoins, dataOf(ana).Earned - earned)
mine(bia, rocks[3], 3)
print("   Bia na frente:", Sessions.RushWinners()[1].Name, Sessions.Get(bia).RushCoins)
leave(bia)
advance(1)
mine(caio, rocks[4], 1)
print("   sem a Bia, empatados:", #Sessions.RushWinners(), Sessions.Get(caio).RushCoins)
local coins = dataOf(ana).Coins
untilText("Acabou")
advance(0.2)
print("   prêmio:", dataOf(ana).Coins - coins, "| Ana:", notices(ana))
print("   pedras acesas:", glowing())

title("corrida em que ninguém minera, e em que todos saem")
untilText("CORRIDA")
untilText("Acabou")
advance(0.2)
print("  ", notices(ana))
untilText("CORRIDA")
print("   pedras acesas:", glowing())
leave(ana)
leave(caio)
advance(1)
print("   vazio:", #Sessions.All(), "pedras acesas:", glowing())

title("a volta depois de sair no meio: o que ganhou ficou")
bia = join("Bia", 2)
advance(1)
print("   Bia:", dataOf(bia).Earned > 900, Sessions.Get(bia).RushCoins, bia.PlayerGui.Hud.Corrida.Text)

title("o DataStore fora do ar: a loja espera, e nada é apagado")
before = show(saved.Player_1.Data)
store.isDown = true
ana = join("Ana", 1)
advance(3)
ask(ana, "BuyItem", { item = "iron" })
send(ana, "Mine", { rock = 0 })
advance(1)
leave(ana)
advance(20)
store.isDown = false
print("   intacto:", show(saved.Player_1.Data) == before, Sessions.Get(ana) == nil)

title("o servidor fecha: todos salvos")
for _, fn in closing do
	as(server, fn)
end
advance(5)
record(2)
