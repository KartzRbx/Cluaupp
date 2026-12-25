-- out/client/Main.client.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/client/Main.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Main -----
Remotes.Notice.Connect(function(notice: Remotes.Notice)
	print(`aviso: {notice.text}`)
end)
Remotes.Effect.Once(function(effect: Remotes.Effect)
	print(`efeito em {Clpp.float(effect.at.X)} com {Clpp.float(effect.power, "f32")}`)
end)
Remotes.Ready.Fire()
if Players.LocalPlayer.Name == "Ana" then
	local buy: Remotes.BuyItem = setmetatable({
		item = "poção",
		amount = 3,
		slot = Remotes.Slot.Body,
		codes = Clpp.packed("i16", { -5, 300 }),
		price = Clpp.f32(1.5),
	}, Remotes.BuyItem) :: any
	Remotes.BuyItem.Fire(buy)
	print(`total: {Remotes.Total.Invoke()}`)
	local sword: Remotes.Item? = Remotes.Price.Invoke(setmetatable({ item = "espada" }, Remotes.Price) :: any)
	if sword ~= nil then
		print(
			`espada {sword.id} {Clpp.text(sword.tags)} com peça {sword.parts[1].id} `
				.. `{Clpp.text(sword.parts[1].tags)}`
		)
	end
	print(Remotes.Price.Invoke(setmetatable({ item = "nada" }, Remotes.Price) :: any) == nil)
	Remotes.Give.Fire(setmetatable({
		target = Players.LocalPlayer,
		where = Vector3.new(0, 9, 0),
		stock = { ouro = 40 },
		fast = true,
	}, Remotes.Give) :: any)
	buy.amount = 100
	do
		const _ok, _result = pcall(function()
			Remotes.BuyItem.Fire(buy)
		end)
		if not _ok then
			local problem = Clpp.message(_result)
			print(problem)
		end
	end
end

-- out/server/Main.server.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Main -----
local sold: number = 0
Remotes.BuyItem.Connect(function(player: Player, order: Remotes.BuyItem)
	local slot: string = "sem lugar"
	local chosen: Remotes.Slot? = order.slot
	if chosen ~= nil then
		if chosen.kind == "Head" then
			slot = "cabeça"
		else
			slot = "corpo"
		end
	end
	sold += order.amount
	print(
		`{player.Name} comprou {order.amount} {order.item}, {slot}, `
			.. `{Clpp.text(order.codes)}, {Clpp.float(order.price, "f32")}`
	)
	Remotes.Effect.Fire(
		player,
		setmetatable({ at = Vector3.new(1, 2, 3), power = Clpp.f32(0.5) }, Remotes.Effect) :: any
	)
	Remotes.Notice.FireExcept(player, setmetatable({ text = `{player.Name} foi às compras` }, Remotes.Notice) :: any)
end)
Remotes.Give.Connect(function(player: Player, gift: Remotes.Give)
	print(
		`{player.Name} deu {gift.stock["ouro"]} a {gift.target.Name} em `
			.. `{Clpp.float(gift.where.Y)}, {tostring(gift.fast)}`
	)
end)
Remotes.Ready.Connect(function(player: Player)
	print(`{player.Name} chegou`)
	Remotes.Notice.FireAll(setmetatable({ text = `olá, {player.Name}` }, Remotes.Notice) :: any)
end)
Remotes.Price.On(function(player: Player, ask: Remotes.Price): Remotes.Item?
	if ask.item ~= "espada" then
		return nil
	end
	local handle: Remotes.Item = setmetatable({ id = 8, tags = { "cabo" }, parts = {} }, Remotes.Item) :: any
	return setmetatable({ id = 7, tags = { "aço", "raro" }, parts = { handle } }, Remotes.Item) :: any
end)
Remotes.Total.On(function(player: Player): number
	return sold
end)

-- out/shared/Remotes.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/shared/Remotes.flare. Não edite: edite o .flare.

----- Dependencies -----
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)
const Flare = require(game:GetService("ReplicatedStorage").Cluaupp.Flare)

----- Types -----
export type Slot =
	{ kind: "Head" }
	| { kind: "Body" }

export type Item = {
	id: number,
	tags: { string },
	parts: { Item },
}

export type BuyItem = {
	item: string,
	amount: number,
	slot: Slot?,
	codes: Clpp.Packed<number>,
	price: number,
}

export type Give = {
	target: Player,
	where: Vector3,
	stock: { [string]: number },
	fast: boolean,
}

export type Ready = {
}

export type Effect = {
	at: Vector3,
	power: number,
}

export type Notice = {
	text: string,
}

export type Price = {
	item: string,
}

export type Total = {
}

----- Definitions -----
const Slot = {}
Slot.__enum = {
	name = "Slot",
	Head = {} :: { any },
	Body = {} :: { any },
}
Slot.Head = table.freeze({ kind = "Head" } :: any) :: Slot
Slot.Body = table.freeze({ kind = "Body" } :: any) :: Slot

const Item = {}
Item.__index = Item
Item.__name = "Item"

const BuyItem = {}
BuyItem.__index = BuyItem
BuyItem.__name = "BuyItem"

const Give = {}
Give.__index = Give
Give.__name = "Give"

const Ready = {}
Ready.__index = Ready
Ready.__name = "Ready"

const Effect = {}
Effect.__index = Effect
Effect.__name = "Effect"

const Notice = {}
Notice.__index = Notice
Notice.__name = "Notice"

const Price = {}
Price.__index = Price
Price.__name = "Price"

const Total = {}
Total.__index = Total
Total.__name = "Total"

----- Contract -----
const contract = Flare.open(script)

local itemCodec: Flare.Codec
itemCodec = Flare.struct("Item", Item, {
	{ "id", Flare.u16() },
	{ "tags", Flare.array(Flare.string(1, 10), 0, 4) },
	{ "parts", Flare.array(Flare.lazy(function() return itemCodec end)) },
})

const buyItemEvent = contract:event("BuyItem", { from = "client", rate = 5 }, Flare.struct("BuyItem", BuyItem, {
	{ "item", Flare.string(1, 20) },
	{ "amount", Flare.u8(1, 99) },
	{ "slot", Flare.optional(Flare.choice({ Slot.Head, Slot.Body })) },
	{ "codes", Flare.packed("i16", 0, 8) },
	{ "price", Flare.f32() },
}))

function BuyItem.Fire(message: BuyItem)
	buyItemEvent:fire(message)
end

function BuyItem.Connect(handler: (player: Player, message: BuyItem) -> ()): RBXScriptConnection
	return buyItemEvent:connect(handler)
end

function BuyItem.Once(handler: (player: Player, message: BuyItem) -> ()): RBXScriptConnection
	return buyItemEvent:once(handler)
end

const giveEvent = contract:event("Give", { from = "client", rate = 60 }, Flare.struct("Give", Give, {
	{ "target", Flare.instance("Player") },
	{ "where", Flare.Vector3() },
	{ "stock", Flare.dictionary(Flare.string(), Flare.u32()) },
	{ "fast", Flare.bool() },
}))

function Give.Fire(message: Give)
	giveEvent:fire(message)
end

function Give.Connect(handler: (player: Player, message: Give) -> ()): RBXScriptConnection
	return giveEvent:connect(handler)
end

function Give.Once(handler: (player: Player, message: Give) -> ()): RBXScriptConnection
	return giveEvent:once(handler)
end

const readyEvent = contract:event("Ready", { from = "client", rate = 60 })

function Ready.Fire()
	readyEvent:fire()
end

function Ready.Connect(handler: (player: Player) -> ()): RBXScriptConnection
	return readyEvent:connect(handler)
end

function Ready.Once(handler: (player: Player) -> ()): RBXScriptConnection
	return readyEvent:once(handler)
end

const effectEvent = contract:event("Effect", { from = "server", reliable = false }, Flare.struct("Effect", Effect, {
	{ "at", Flare.Vector3() },
	{ "power", Flare.f32(0, 1.5) },
}))

function Effect.Fire(player: Player, message: Effect)
	effectEvent:fireTo({ player }, message)
end

function Effect.FireAll(message: Effect)
	effectEvent:fireAll(message)
end

function Effect.FireList(players: { Player }, message: Effect)
	effectEvent:fireTo(players, message)
end

function Effect.FireExcept(except: Player, message: Effect)
	effectEvent:fireExcept(except, message)
end

function Effect.Connect(handler: (message: Effect) -> ()): RBXScriptConnection
	return effectEvent:connect(handler)
end

function Effect.Once(handler: (message: Effect) -> ()): RBXScriptConnection
	return effectEvent:once(handler)
end

const noticeEvent = contract:event("Notice", { from = "server" }, Flare.struct("Notice", Notice, {
	{ "text", Flare.string(0, 300) },
}))

function Notice.Fire(player: Player, message: Notice)
	noticeEvent:fireTo({ player }, message)
end

function Notice.FireAll(message: Notice)
	noticeEvent:fireAll(message)
end

function Notice.FireList(players: { Player }, message: Notice)
	noticeEvent:fireTo(players, message)
end

function Notice.FireExcept(except: Player, message: Notice)
	noticeEvent:fireExcept(except, message)
end

function Notice.Connect(handler: (message: Notice) -> ()): RBXScriptConnection
	return noticeEvent:connect(handler)
end

function Notice.Once(handler: (message: Notice) -> ()): RBXScriptConnection
	return noticeEvent:once(handler)
end

const priceEvent = contract:event("Price", { from = "client", rate = 60 }, Flare.struct("Price", Price, {
	{ "item", Flare.string() },
}), Flare.optional(itemCodec))

function Price.Invoke(message: Price): Item?
	return priceEvent:invoke(message)
end

function Price.On(handler: (player: Player, message: Price) -> Item?)
	priceEvent:on(handler)
end

const totalEvent = contract:event("Total", { from = "client", rate = 60 }, nil, Flare.number())

function Total.Invoke(): number
	return totalEvent:invoke()
end

function Total.On(handler: (player: Player) -> number)
	totalEvent:on(handler)
end

contract:listen()

return {
	BuyItem = BuyItem,
	Effect = Effect,
	Give = Give,
	Item = Item,
	Notice = Notice,
	Price = Price,
	Ready = Ready,
	Slot = Slot,
	Total = Total,
}

