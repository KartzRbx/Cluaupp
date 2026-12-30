-- out/server/Dados.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Dados.clp. Não edite: edite o .clp.

----- Dependencies -----
const DataServiceV2 = require(game:GetService("ReplicatedStorage").Cluaupp.DataServiceV2)
const Itens = require(game:GetService("ReplicatedStorage").Shared.Itens)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Types -----
export type PlayerData = {
	Coins: number,
	Title: string,
	Items: { Itens.Item },
	Scores: Clpp.Packed<number>,
	Path: Clpp.Packed<Itens.Spot>,
	Levels: { [number]: boolean },
	Speeds: { [string]: number },
	Runes: { [Itens.Element]: number },
	Guild: string?,
	Rank: Itens.Rank,
	Home: Vector3,
}

----- Definitions -----
const PlayerData = {}
PlayerData.__index = PlayerData
PlayerData.__name = "PlayerData"

const ItemSchema = Clpp.schema({
	def = Itens.Item,
	new = function(): Itens.Item
		return setmetatable({ Name = "", Power = 1 }, Itens.Item) :: any
	end,
	fields = {
		{ "Name", "string" },
		{ "Power", "u16" },
	},
})

const SpotSchema = Clpp.schema({
	def = Itens.Spot,
	new = function(): Itens.Spot
		return table.freeze(setmetatable({ X = 0, Y = 0 }, Itens.Spot)) :: any
	end,
	fields = {
		{ "X", "i16" },
		{ "Y", "i16" },
	},
})

const PlayerDataSchema = Clpp.schema({
	def = PlayerData,
	new = function(): PlayerData
		return setmetatable({
			Coins = 100,
			Title = "novo",
			Items = {},
			Scores = Clpp.packed("i16"),
			Path = Clpp.packed(Itens.Spot.__layout),
			Levels = {},
			Speeds = {},
			Runes = {},
			Rank = Itens.Rank.Novice,
			Home = Vector3.new(0, 5, 0),
		}, PlayerData) :: any
	end,
	fields = {
		{ "Coins", "i32" },
		{ "Title", "string" },
		{ "Items", { kind = "array", of = ItemSchema } },
		{ "Scores", { kind = "array", of = "i16", layout = "i16" } },
		{ "Path", { kind = "array", of = SpotSchema, layout = Itens.Spot.__layout } },
		{ "Levels", { kind = "dictionary", key = "number", of = "bool" } },
		{ "Speeds", { kind = "dictionary", key = "string", of = "float" } },
		{ "Runes", { kind = "dictionary", key = { kind = "enum", enum = Itens.Element }, of = "u8" } },
		{ "Guild", { kind = "optional", of = "string" } },
		{ "Rank", { kind = "enum", enum = Itens.Rank, fields = { Hero = { { "title", "string" }, { "stars", "u8" } } } } },
		{ "Home", "Vector3" },
	},
})

function PlayerData.default_Rank(): any
	return Itens.Rank.Novice
end

----- Main -----
const PLAYERS: DataServiceV2.ProfileStore<PlayerData> = setmetatable({
	Name = "Players",
	Steps = {},
	Schema = PlayerDataSchema :: any,
	IsMock = false,
}, DataServiceV2.ProfileStore) :: any

return {
	PLAYERS = PLAYERS,
	PlayerData = PlayerData,
}

-- out/server/Entrada.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Entrada.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const DataServiceV2 = require(game:GetService("ReplicatedStorage").Cluaupp.DataServiceV2)
const Itens = require(game:GetService("ReplicatedStorage").Shared.Itens)
const Dados = require(script.Parent.Dados)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Definitions -----
const Module = {}

const function Describe(data: Dados.PlayerData): string
	local out: string = `{data.Coins} moedas, {data.Title}, {#data.Items} itens`
	for _, item in data.Items do
		out = `{out} {item.Name}:{item.Power}`
	end
	out = `{out}, pontos {Clpp.text(data.Scores)}, caminho {data.Path.count}`
	for _, spot in data.Path:iter() do
		out = `{out} {spot.X}/{spot.Y}`
	end
	do
		const _subject = data.Rank
		if _subject.kind == "Novice" then
			out = `{out}, novato`
		else
			local title = _subject.title
			local stars = _subject.stars
			out = `{out}, {title} {stars}`
		end
	end
	local guild: string? = data.Guild
	if guild ~= nil then
		out = `{out}, guilda {guild}`
	end
	if data.Levels[7] ~= nil then
		out = `{out}, fase 7`
	end
	if data.Runes[Itens.Element.Fire] ~= nil then
		out = `{out}, runas de fogo {data.Runes[Itens.Element.Fire]}`
	end
	return `{out}, casa {Clpp.float(data.Home.Y)}`
end

const function OnPlayerAdded(player: Player)
	local profile = Dados.PLAYERS:StartSessionAsync(
		`Player_{player.UserId}`,
		setmetatable({ Cancel = function(): boolean
			return player.Parent ~= Players
		end, Steal = false }, DataServiceV2.SessionParams) :: any
	)
	if profile == nil then
		player:Kick("Não deu para carregar seus dados. Entre de novo em um minuto.")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnLastSave:Connect(function(reason: string)
		print(`{player.Name} saindo com {profile.Data.Coins} ({reason})`)
		profile.Data.Title = "visto"
	end)
	profile.OnSessionEnd:Connect(function()
		Module.Profiles[player.UserId] = nil
		player:Kick("Seus dados foram abertos em outro servidor.")
	end)
	Module.Profiles[player.UserId] = profile
	print(`{player.Name} abriu: {Describe(profile.Data)}`)
	local data: Dados.PlayerData = profile.Data
	data.Coins = Clpp.i32(data.Coins + 50)
	table.insert(data.Items, setmetatable({ Name = "espada", Power = 300 }, Itens.Item) :: any)
	Clpp.push(data.Scores, -7)
	Clpp.push(data.Path, table.freeze(setmetatable({ X = 3, Y = -4 }, Itens.Spot)) :: any)
	data.Levels[7] = true
	data.Speeds["run"] = 1.5
	data.Runes[Itens.Element.Fire] = 2
	data.Guild = "Lobos"
	data.Rank = Itens.Rank.Hero("Rei", 5)
	data.Home = Vector3.new(1, 9, 2)
end

const function Start()
	Players.PlayerAdded:Connect(OnPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		if Module.Profiles[player.UserId] ~= nil then
			Module.Profiles[player.UserId]:EndSession()
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(OnPlayerAdded, player)
	end
end

----- Main -----
Module.Profiles = ({}) :: { [number]: DataServiceV2.Profile<Dados.PlayerData> }

Module.Start = Start
return Module

-- out/server/Main.server.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Entrada = require(script.Parent.Entrada)

----- Main -----
Entrada.Start()

-- out/server/Sinais.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Sinais.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Signal = require(game:GetService("ReplicatedStorage").Cluaupp.Signal)
const Janitor = require(game:GetService("ReplicatedStorage").Cluaupp.Janitor)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Types -----
type Lamp = {
	Name: string,
	TurnOff: (self: any) -> (),
}

----- Definitions -----
const Lamp = {}
Lamp.__index = Lamp
Lamp.__name = "Lamp"

const function TestSignal()
	local coins: Signal.Signal<number> = setmetatable({
		IsDestroyed = false,
		Made = 0,
		Waiting = {},
	}, Signal.Signal) :: any
	local first = coins:Connect(function(n: number)
		print(`primeiro {n}`)
	end)
	coins:Once(function(n: number)
		print(`uma vez {n}`)
	end)
	coins:Connect(function(n: number)
		if n == 1 then
			first:Disconnect()
			coins:Connect(function(late: number)
				print(`chegou no meio {late}`)
			end)
		end
		print(`terceiro {n}`)
	end)
	task.spawn(function()
		print(`esperou {coins:Wait()}`)
	end)
	coins:Fire(1)
	coins:Fire(2)
	coins:Connect(function(n: number)
		error("um defeito", 0)
	end)
	coins:Connect(function(n: number)
		print(`depois do defeito {n}`)
	end)
	coins:Fire(3)
	coins:Destroy()
	coins:Fire(4)
	local dead = coins:Connect(function(n: number)
		print("nunca")
	end)
	print(`depois do Destroy: {tostring(dead.Connected)}`)
	local opened: Signal.Event = setmetatable({ Inner = Signal.Event.default_Inner() }, Signal.Event) :: any
	opened:Once(function()
		print("evento")
	end)
	opened:Fire()
	opened:Fire()
	print(`é sinal: {tostring(Signal.Is(coins))} {tostring(Signal.Is(opened))} {tostring(Signal.Is(3))}`)
	local late: Signal.Signal<number> = setmetatable({
		IsDestroyed = false,
		Made = 0,
		Waiting = {},
	}, Signal.Signal) :: any
	late:Connect(function(n: number)
		print(`adiado {n}`)
	end)
	late:Once(function(n: number)
		print(`adiado uma vez {n}`)
	end)
	late:FireDeferred(1)
	late:FireDeferred(2)
	print("antes do adiado")
	local alone: Signal.Signal<number> = setmetatable({
		IsDestroyed = false,
		Made = 0,
		Waiting = {},
	}, Signal.Signal) :: any
	task.spawn(function()
		alone:Wait()
		print("nunca")
	end)
	alone:DisconnectAll()
	alone:Fire(1)
end

const function TestWrap()
	local joined: Signal.Signal<Player> = Signal.Wrap(Players.PlayerAdded)
	joined:Connect(function(player: Player)
		print(`sinal: entrou {player.Name}`)
		joined:Destroy()
	end)
end

function Lamp.TurnOff(self: Lamp)
	print(`apagou {self.Name}`)
end

const function TestJanitor(part: Instance, other: Instance)
	local janitor: Janitor.Janitor = setmetatable({
		CurrentlyCleaning = false,
		Items = {},
		Named = {},
		IsDestroyed = false,
	}, Janitor.Janitor) :: any
	local chat: Signal.Signal<string> = setmetatable({
		IsDestroyed = false,
		Made = 0,
		Waiting = {},
	}, Signal.Signal) :: any
	janitor:Add(function()
		print("limpou 1")
	end, true, nil)
	janitor:Add(function()
		error("defeito na limpeza", 0)
	end, nil, nil)
	janitor:Add(chat:Connect(function(text: string)
		print(`chat {text}`)
	end), "Disconnect", nil)
	janitor:Add(Players.PlayerAdded:Connect(function(p: Player)
		print("nunca")
	end), nil, nil)
	janitor:Add(task.delay(5.0, function()
		print("nunca")
	end), true, nil)
	local lamp: Lamp = janitor:Add(setmetatable({ Name = "sala" }, Lamp) :: any, "TurnOff", nil)
	print(`devolveu {lamp.Name}`)
	janitor:Add(function()
		print("alvo antigo")
	end, true, "alvo")
	janitor:Add(function()
		print("alvo novo")
	end, true, "alvo")
	janitor:Add(setmetatable({ Name = "rua" }, Lamp) :: any, "TurnOff", 1)
	local street: Lamp = janitor:Get(1)
	print(`no índice 1: {street.Name}, no 2: {tostring(janitor:Get(2) == nil)}, todos: {Clpp.size(janitor:GetAll())}`)
	janitor:RemoveNoClean(1):Remove("não existe")
	janitor:Add(setmetatable({ Name = "a" }, Lamp) :: any, "TurnOff", "a")
	janitor:Add(setmetatable({ Name = "b" }, Lamp) :: any, "TurnOff", "b")
	janitor:Add(setmetatable({ Name = "c" }, Lamp) :: any, "TurnOff", "c")
	janitor:RemoveList({ "a", "b" }):RemoveListNoClean({ "c" })
	chat:Fire("oi")
	janitor:Cleanup()
	chat:Fire("ninguém")
	print(
		`limpando: {tostring(janitor.CurrentlyCleaning)}, é janitor: `
			.. `{tostring(Janitor.Is(janitor))} {tostring(Janitor.Is(chat))}`
	)
	janitor:LinkToInstance(other, false)
	janitor:LinkToInstance(part, false)
	janitor:Add(function()
		print("a instância foi destruída")
	end, true, nil)
	other:Destroy()
	print("a ligação trocada não limpa")
	part:Destroy()
	local links: Janitor.Janitor = janitor:LinkToInstances({ part, other })
	links:Cleanup()
	part:Destroy()
	local inner: Janitor.Janitor = setmetatable({
		CurrentlyCleaning = false,
		Items = {},
		Named = {},
		IsDestroyed = false,
	}, Janitor.Janitor) :: any
	inner:Add(function()
		print("o de dentro")
	end, true, nil)
	janitor:Add(inner, "Destroy", nil)
	janitor:Destroy()
	janitor:Add(function()
		print("atrasado, limpo na hora")
	end, true, nil)
end

return {
	TestJanitor = TestJanitor,
	TestSignal = TestSignal,
	TestWrap = TestWrap,
}

-- out/shared/Itens.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/shared/Itens.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Types -----
export type Rank =
	{ kind: "Novice" }
	| { kind: "Hero", title: string, stars: number }

export type Element =
	{ kind: "Fire" }
	| { kind: "Ice" }

export type Item = {
	Name: string,
	Power: number,
}

export type Spot = {
	X: number,
	Y: number,
}

----- Definitions -----
const Rank = {}
Rank.__enum = {
	name = "Rank",
	Novice = {} :: { any },
	Hero = { { name = "title" }, { name = "stars" } } :: { any },
}
Rank.Novice = table.freeze({ kind = "Novice" } :: any) :: Rank

function Rank.Hero(title: string, stars: number): Rank
	return { kind = "Hero", title = title, stars = stars }
end

const Element = {}
Element.__enum = {
	name = "Element",
	Fire = {} :: { any },
	Ice = {} :: { any },
}
Element.Fire = table.freeze({ kind = "Fire" } :: any) :: Element
Element.Ice = table.freeze({ kind = "Ice" } :: any) :: Element

const Item = {}
Item.__index = Item
Item.__name = "Item"

const Spot = {}
Spot.__index = Spot
Spot.__name = "Spot"
Spot.__layout = Clpp.layout(Spot, { { "X", "i16" }, { "Y", "i16" } })

function Spot.__eq(a: any, b: any): boolean
	return a.X == b.X and a.Y == b.Y
end

return {
	Element = Element,
	Item = Item,
	Rank = Rank,
	Spot = Spot,
}

