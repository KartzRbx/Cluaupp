----- Mais Roblox -----
-- Continua o mundo de tests/flare/mundo.luau: aqui há personagens, partes e
-- um Humanoid que anda. O jogo é o de examples/arena.
math.randomseed(7)
function task.wait(seconds)
	later(math.max(seconds or 0, 0.01), coroutine.running())
	return coroutine.yield()
end
function task.delay(seconds, fn, ...)
	later(seconds, coroutine.create(fn), ...)
end

local vector = {}
vector.__index = function(self, key)
	if key == "Magnitude" then
		return math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2)
	elseif key == "Unit" then
		return self * (1 / self.Magnitude)
	end
	return vector[key]
end
function vector.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, vector)
end
function vector.__add(a, b)
	return vector.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
function vector.__sub(a, b)
	return vector.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
function vector.__mul(a, k)
	return vector.new(a.X * k, a.Y * k, a.Z * k)
end
function vector:Dot(b)
	return self.X * b.X + self.Y * b.Y + self.Z * b.Z
end
Vector3 = vector

local BASES = { Part = "BasePart", IntValue = "ValueBase" }
function METHODS:IsA(class)
	return self.class == class or BASES[self.class] == class or class == "Instance"
end
function METHODS:FindFirstChildOfClass(class)
	for _, child in self.children do
		if child.class == class then
			return child
		end
	end
	return nil
end
function METHODS:IsDescendantOf(other)
	local parent = rawget(self, "Parent")
	return parent == other or (parent ~= nil and parent:IsDescendantOf(other))
end
function METHODS:Destroy()
	local parent = rawget(self, "Parent")
	if parent and parent.children[self.Name] == self then
		parent.children[self.Name] = nil
	end
	rawset(self, "Parent", nil)
end
function METHODS:GetPivot()
	return { LookVector = self.look }
end
function METHODS:MoveTo(place)
	rawset(self, "goal", place)
end

local function newInstance(class)
	if class == "RemoteEvent" or class == "UnreliableRemoteEvent" or class == "RemoteFunction" then
		return newRemote(class)
	end
	local node = newNode(class, class)
	if class == "IntValue" then
		rawset(node, "Value", 0)
	end
	return node
end

-- Enum.X.Y é sempre o mesmo valor.
Enum = setmetatable({}, {
	__index = function(enums, name)
		local items = setmetatable({}, {
			__index = function(self, item)
				self[item] = `{name}.{item}`
				return rawget(self, item)
			end,
			__newindex = rawset,
		})
		rawset(enums, name, items)
		return items
	end,
})
Color3 = {
	fromRGB = function(r, g, b)
		return { R = r, G = g, B = b }
	end,
}
RaycastParams = {
	new = function()
		return {}
	end,
}
workspace = newNode("Workspace", "Workspace", game)
local wall = newNode("Part", "Parede", workspace)
local isHidden = false
function METHODS:Raycast(_origin, _direction, params)
	assert(params.FilterType == Enum.RaycastFilterType.Exclude and #params.FilterDescendantsInstances == 1)
	return if isHidden then { Instance = wall } else nil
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
local input = newNode("UserInputService", "UserInputService", game)
rawset(players, "PlayerAdded", newSignal())

local server = newSide("servidor", nil)
server.Instance = { new = newInstance }
current = server
server.require(scripts["ReplicatedStorage/Shared/Remotes"])
task.spawn(server.require, scripts["Server/Main"])

local hurt = 0
local function spawnCharacter(player, at)
	local character = newNode("Model", player.Name, workspace)
	rawset(character, "look", vector.new(0, 0, 1))
	local root = newNode("Part", "HumanoidRootPart", character)
	rawset(root, "Position", at)
	rawset(newNode("Humanoid", "Humanoid", character), "Health", 100)
	rawset(player, "Character", character)
	player.CharacterAdded:Fire(character)
end
local function join(name, at)
	local player = newNode("Player", name, players)
	rawset(player, "CharacterAdded", newSignal())
	table.insert(list, player)
	local side = newSide(name, player)
	rawset(player, "InputBegan", newSignal())
	local plainService = side.game.GetService
	side.game.GetService = function(self, service)
		return if service == "UserInputService" then { InputBegan = player.InputBegan } else plainService(self, service)
	end
	side.print = function(text)
		-- Os golpes são muitos: só a conta deles.
		if string.find(text, " levou ") then
			hurt += 1
		else
			print(`[{name}] {text}`)
		end
	end
	current = server
	players.PlayerAdded:Fire(player)
	spawnCharacter(player, at)
	current = side
	task.spawn(side.require, scripts["Client/Main"])
	return player, side.require(scripts["ReplicatedStorage/Shared/Remotes"]), side
end
local function leave(player)
	table.remove(list, table.find(list, player))
	current = server
	players.PlayerRemoving:Fire(player)
	player.Character:Destroy()
	player:Destroy()
end

local function enemies()
	local found = {}
	for _, child in workspace.children do
		local mover = child.children.Humanoid
		if mover and not players.children[child.Name] then
			table.insert(found, child)
		end
	end
	table.sort(found, function(a, b)
		return a.Name < b.Name
	end)
	return found
end
-- O Humanoid anda até o lugar do MoveTo.
local function walk(seconds)
	for _ = 1, seconds / 0.05 do
		advance(0.05)
		for _, enemy in enemies() do
			local mover, root = enemy.children.Humanoid, enemy.children.HumanoidRootPart
			local goal = rawget(mover, "goal")
			if goal and (goal - root.Position).Magnitude > 0.1 then
				local way = goal - root.Position
				root.Position += way.Unit * math.min(way.Magnitude, mover.WalkSpeed * 0.05)
			end
		end
	end
end
local function status(title)
	print(`-- {title}`)
	for _, player in list do
		local stats, body = player.children.leaderstats, player.Character.children.Humanoid
		print(`   {player.Name}: vida {body.Health}, {stats.children.Moedas.Value} moedas, {stats.children.Derrotas.Value} derrotas, velocidade {body.WalkSpeed}`)
	end
	local names = {}
	for _, enemy in enemies() do
		table.insert(names, `{enemy.Name} ({enemy.children.Humanoid.Health})`)
	end
	print(`   inimigos: {table.concat(names, ", ")}`)
end

----- A partida -----
local ana, remotes, anaSide = join("Ana", vector.new(0, 4, 0))
walk(0.5)
status("Ana sozinha espera")
local bia, biaRemotes, biaSide = join("Bia", vector.new(200, 4, 0))
walk(0.5)

local function ask(side, contract, item, amount)
	current = side
	task.spawn(function()
		print(`   {side.name} pede {amount}x {item}: ` .. contract.Buy.Invoke(setmetatable({ item = item, amount = amount }, contract.Buy)))
	end)
	advance(0.05)
end
print("-- loja")
ask(anaSide, remotes, "bomb", 1)
ask(anaSide, remotes, "fire_sword", 1)
ask(anaSide, remotes, "potion", 2)
ask(anaSide, remotes, "bone", 1)
ask(anaSide, remotes, "nada", 1)
ask(biaSide, biaRemotes, "bomb", 2)

walk(5)
status("a onda 1 chegou")

-- Chega perto e golpeia.
local function attack(side, contract, target)
	current = side
	local root, goal = side.player.Character.children.HumanoidRootPart, target.children.HumanoidRootPart.Position
	root.Position = goal - (goal - root.Position).Unit * 4
	local way = goal - root.Position
	contract.Attack.Fire(setmetatable({ direction = way }, contract.Attack))
end
isHidden = true
walk(6)
status("atrás da parede ninguém é atingido")
print(`   golpes: {hurt}`)
isHidden = false
walk(3)
status("sem a parede, a Ana apanha")
print(`   golpes: {if hurt > 0 then "sim" else "não"}`)

print("-- a poção tem recarga, e a bomba cai onde a Ana mandou")
local function use(side, contract, item, at)
	current = side
	contract.UseItem.Fire(setmetatable({ item = item, at = at }, contract.UseItem))
	advance(0.3)
end
use(anaSide, remotes, "potion")
use(anaSide, remotes, "potion")
use(anaSide, remotes, "bomb", vector.new(500, 0, 0))
use(anaSide, remotes, "bomb", vector.new(1, 4, 0))
use(anaSide, remotes, "bomb", vector.new(1, 4, 0))
use(anaSide, remotes, "fire_sword")
status("depois da bomba")

for _ = 1, 40 do
	local near = enemies()[1]
	if near then
		attack(anaSide, remotes, near)
	end
	walk(0.25)
	if ana.children.leaderstats.children.Derrotas.Value >= 3 then
		break
	end
end
status("a Ana luta: a Bia não ajudou, então não ganha nada")
walk(3)
status("a onda 2 chegou, com mais inimigos e mais vida")

print("-- pedidos estranhos não derrubam nada")
current = anaSide
remotes.Attack.Fire(setmetatable({ direction = vector.new(0, 0, 0) }, remotes.Attack))
remotes.MoveSlot.Fire(setmetatable({ from = 0, to = 200 }, remotes.MoveSlot))
remotes.MoveSlot.Fire(setmetatable({ from = 0, to = 1 }, remotes.MoveSlot))
advance(0.05)

print("-- o tempo acaba, e a Bia sai")
walk(90)
status("fim")
leave(bia)
walk(8)
status("só a Ana")
