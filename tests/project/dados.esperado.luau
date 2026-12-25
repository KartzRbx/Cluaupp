-- out/server/Dados.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Dados.clp. Não edite: edite o .clp.

----- Dependencies -----
const Keep = require(game:GetService("ReplicatedStorage").Cluaupp.Keep)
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
		{ "Guild", { kind = "optional", of = "string" } },
		{ "Rank", { kind = "enum", enum = Itens.Rank, fields = { Hero = { { "title", "string" }, { "stars", "u8" } } } } },
		{ "Home", "Vector3" },
	},
})

function PlayerData.default_Rank(): any
	return Itens.Rank.Novice
end

function PlayerData.default_Home(): any
	return Vector3.new(0, 5, 0)
end

----- Main -----
const PLAYERS: Keep.Store<PlayerData> = setmetatable({
	Name = "Players",
	Prefix = "Player_",
	SaveEvery = 300,
	IsMock = false,
	KickText = "Não deu para carregar seus dados. Entre de novo em um minuto.",
	Steps = {},
	Loaded = Keep.Store.default_Loaded(),
	Leaving = Keep.Store.default_Leaving(),
	Schema = PlayerDataSchema :: any,
	Profiles = {},
	Writing = 0,
	Memory = {},
	IsStarted = false,
}, Keep.Store) :: any

return {
	PLAYERS = PLAYERS,
	PlayerData = PlayerData,
}

-- out/server/Main.server.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Keep = require(game:GetService("ReplicatedStorage").Cluaupp.Keep)
const Itens = require(game:GetService("ReplicatedStorage").Shared.Itens)
const Dados = require(script.Parent.Dados)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Definitions -----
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
	return `{out}, casa {Clpp.float(data.Home.Y)}`
end

----- Main -----
Dados.PLAYERS.Loaded:Connect(function(profile: Keep.Profile<Dados.PlayerData>)
	print(`{profile.Owner.Name} abriu: {Describe(profile.Data)}`)
	local data: Dados.PlayerData = profile.Data
	data.Coins = Clpp.i32(data.Coins + 50)
	table.insert(data.Items, setmetatable({ Name = "espada", Power = 300 }, Itens.Item) :: any)
	Clpp.push(data.Scores, -7)
	Clpp.push(data.Path, table.freeze(setmetatable({ X = 3, Y = -4 }, Itens.Spot)) :: any)
	data.Levels[7] = true
	data.Speeds["run"] = 1.5
	data.Guild = "Lobos"
	data.Rank = Itens.Rank.Hero("Rei", 5)
	data.Home = Vector3.new(1, 9, 2)
end)
Dados.PLAYERS.Leaving:Connect(function(profile: Keep.Profile<Dados.PlayerData>)
	print(`{profile.Owner.Name} saindo com {profile.Data.Coins}`)
	profile.Data.Title = "visto"
end)
Dados.PLAYERS:Start()

-- out/server/Sinais.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Sinais.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Spark = require(game:GetService("ReplicatedStorage").Cluaupp.Spark)
const Sweep = require(game:GetService("ReplicatedStorage").Cluaupp.Sweep)

----- Definitions -----
const function TestSpark()
	local coins: Spark.Signal<number> = setmetatable({
		Count = 0,
		IsDestroyed = false,
		Made = 0,
		Waiting = {},
	}, Spark.Signal) :: any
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
	print(`conectados {coins.Count}`)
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
	print(`depois do Destroy: {coins.Count} {tostring(dead.Connected)}`)
	local opened: Spark.Event = setmetatable({ Inner = Spark.Event.default_Inner() }, Spark.Event) :: any
	opened:Once(function()
		print("evento")
	end)
	opened:Fire()
	opened:Fire()
end

const function TestSweep()
	local sweep: Sweep.Sweep = setmetatable({ Items = {}, Named = {}, IsDestroyed = false }, Sweep.Sweep) :: any
	local chat: Spark.Signal<string> = setmetatable({
		Count = 0,
		IsDestroyed = false,
		Made = 0,
		Waiting = {},
	}, Spark.Signal) :: any
	sweep:Add(function()
		print("limpou 1")
	end)
	sweep:Add(function()
		error("defeito na limpeza", 0)
	end)
	sweep:Add(chat:Connect(function(text: string)
		print(`chat {text}`)
	end))
	sweep:Add(Players.PlayerAdded:Connect(function(p: Player)
		print("nunca")
	end))
	sweep:Add(task.delay(5.0, function()
		print("nunca")
	end))
	sweep:Set("alvo", function()
		print("alvo antigo")
	end)
	sweep:Set("alvo", function()
		print("alvo novo")
	end)
	chat:Fire("oi")
	sweep:Clean()
	chat:Fire("ninguém")
	print(`sobrou {#sweep.Items} {chat.Count}`)
	local inner: Sweep.Sweep = setmetatable({ Items = {}, Named = {}, IsDestroyed = false }, Sweep.Sweep) :: any
	inner:Add(function()
		print("o de dentro")
	end)
	sweep:Add(inner)
	sweep:Destroy()
	sweep:Add(function()
		print("atrasado, limpo na hora")
	end)
end

return {
	TestSpark = TestSpark,
	TestSweep = TestSweep,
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
	Item = Item,
	Rank = Rank,
	Spot = Spot,
}

