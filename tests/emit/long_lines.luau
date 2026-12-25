--!strict
-- Gerado pelo Cluaupp a partir de long_lines.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Types -----
type Order = {
	Buyer: string,
	Item: string,
	Amount: number,
	Discount: number,
	TotalWithDiscount: (
		self: any,
		pricePerUnit: number,
		discountOfTheDay: number,
		isPremiumMember: boolean,
		couponCode: string
	) -> number,
}

----- Definitions -----
const Order = {}
Order.__index = Order
Order.__name = "Order"

function Order.TotalWithDiscount(
	self: Order,
	pricePerUnit: number,
	discountOfTheDay: number,
	isPremiumMember: boolean,
	couponCode: string
): number
	return pricePerUnit * self.Amount - discountOfTheDay - self.Discount
end

const function RegisterPurchase(
	buyerName: string,
	itemName: string,
	amountRequested: number,
	isPremiumMember: boolean
): number
	return Clpp.len(buyerName) + Clpp.len(itemName) + amountRequested
end

const function CanBuyEverything(
	coinsAvailable: number,
	priceOfTheItem: number,
	isInventoryFull: boolean,
	isShopOpen: boolean
): boolean
	if
		coinsAvailable >= priceOfTheItem
		and not isInventoryFull
		and isShopOpen
		and priceOfTheItem > 0
		and coinsAvailable < 100000
	then
		return true
	elseif coinsAvailable == priceOfTheItem * 1000 or isInventoryFull and isShopOpen and priceOfTheItem > 200000 then
		return false
	end
	local remainingAttemptsForThisBuyer: number = 3
	while
		remainingAttemptsForThisBuyer > 0 and coinsAvailable < priceOfTheItem and not isInventoryFull and isShopOpen
	do
		remainingAttemptsForThisBuyer -= 1
	end
	return coinsAvailable >= priceOfTheItem and not isInventoryFull and isShopOpen and remainingAttemptsForThisBuyer > 0
end

const function Describe(order: Order, shopName: string, sellerName: string): string
	local separatorBetweenParts: string = " / "
	local everything: string = order.Buyer
		.. separatorBetweenParts
		.. order.Item
		.. separatorBetweenParts
		.. shopName
		.. separatorBetweenParts
		.. sellerName
	local registered: number = RegisterPurchase(
		"a buyer with a long name",
		"an item with a long name",
		order.Amount,
		true
	)
	local label: string = if registered > 1000
		then "this order is much bigger than usual"
		else "this order has a perfectly ordinary size"
	print(`order from {order.Buyer} for {order.Amount} of {order.Item} at {shopName} sold by {sellerName}`)
	print(
		`thank you {order.Buyer}, your {order.Amount} units of {order.Item}`
			.. ` were packed at {shopName} and will be sent by {sellerName}`
			.. " tomorrow, unless it rains or the road is closed by the snow again: ask "
			.. `{sellerName}`
	)
	print("um texto fixo que sozinho já não cabe em cento e vinte colunas fica inteiro, porque o StyLua também não corta textos no meio")
	return everything .. label
end

const function MakeOrder(buyerName: string): Order
	return setmetatable({
		Buyer = `the buyer {buyerName}`,
		Item = "a sword made of something quite rare",
		Amount = 1 + Clpp.len(buyerName),
		Discount = 0.0,
	}, Order) :: any
end

const function Retry(order: Order)
	do
		const _ok, _result = pcall(function(): ...any
			if
				not CanBuyEverything(
					order.Amount * 100,
					RegisterPurchase("a buyer", "an item", order.Amount, false),
					false,
					true
				)
			then
				return "return"
			end
			print(
				Describe(order, "the shop at the end of the street", "the seller who never sleeps")
					.. Describe(order, "", "")
			)
			return nil
		end)
		if not _ok then
			local e = Clpp.message(_result)
			print(e)
		elseif _result == "return" then
			return
		end
	end
end

----- Main -----
local onPurchaseConfirmedByTheServer: (string) -> () = function(buyerName: string)
	print(Clpp.pad(buyerName, 20, ".", true))
end
local handlers = {}
table.insert(
	handlers,
	function(nameOfTheBuyerWhoPaid: string, amountOfItemsPurchased: number, wasThePurchaseGifted: boolean)
		print(
			RegisterPurchase(
				nameOfTheBuyerWhoPaid,
				"an item with a long name",
				amountOfItemsPurchased,
				wasThePurchaseGifted
			)
		)
	end
)
onPurchaseConfirmedByTheServer("Ana")
Retry(MakeOrder("Ana"))

return {
	CanBuyEverything = CanBuyEverything,
	Describe = Describe,
	RegisterPurchase = RegisterPurchase,
}
