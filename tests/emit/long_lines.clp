<< Tudo o que passa de 120 colunas quebra como o StyLua quebraria.
link @clpp.text as Text

def Order {
    string Buyer = ""
    string Item = ""
    number Amount = 1
    float Discount = 0.0

    float TotalWithDiscount(float pricePerUnit, float discountOfTheDay, bool isPremiumMember, string couponCode) {
        return pricePerUnit * @Amount - discountOfTheDay - @Discount
    }
}

<< Uma assinatura comprida.
export number RegisterPurchase(string buyerName, string itemName, number amountRequested, bool isPremiumMember) {
    return len(buyerName) + len(itemName) + amountRequested
}

export bool CanBuyEverything(number coinsAvailable, number priceOfTheItem, bool isInventoryFull, bool isShopOpen) {
    if (coinsAvailable >= priceOfTheItem and not isInventoryFull and isShopOpen and priceOfTheItem > 0 and coinsAvailable < 100000) {
        return true
    } else if (coinsAvailable == priceOfTheItem * 1000 or (isInventoryFull and isShopOpen and priceOfTheItem > 200000)) {
        return false
    }
    number remainingAttemptsForThisBuyer = 3
    while (remainingAttemptsForThisBuyer > 0 and coinsAvailable < priceOfTheItem and not isInventoryFull and isShopOpen) {
        remainingAttemptsForThisBuyer -= 1
    }
    return coinsAvailable >= priceOfTheItem and not isInventoryFull and isShopOpen and remainingAttemptsForThisBuyer > 0
}

export string Describe(Order order, string shopName, string sellerName) {
    string separatorBetweenParts = " / "
    string everything = order.Buyer .: separatorBetweenParts .: order.Item .: separatorBetweenParts .: shopName .: separatorBetweenParts .: sellerName
    number registered = RegisterPurchase("a buyer with a long name", "an item with a long name", order.Amount, true)
    string label = registered > 1000 ? "this order is much bigger than usual" : "this order has a perfectly ordinary size"
    post("order from " .: order.Buyer .: " for " .: order.Amount .: " of " .: order.Item .: " at " .: shopName .: " sold by " .: sellerName)
    post("thank you " .: order.Buyer .: ", your " .: order.Amount .: " units of " .: order.Item .: " were packed at " .: shopName .: " and will be sent by " .: sellerName .: " tomorrow, unless it rains or the road is closed by the snow again: ask " .: sellerName)
    post("um texto fixo que sozinho já não cabe em cento e vinte colunas fica inteiro, porque o StyLua também não corta textos no meio")
    return everything .: label
}

Order MakeOrder(string buyerName) {
    return Order { Buyer = "the buyer " .: buyerName, Item = "a sword made of something quite rare", Amount = 1 + len(buyerName) }
}

void Retry(Order order) {
    try {
        guard (CanBuyEverything(order.Amount * 100, RegisterPurchase("a buyer", "an item", order.Amount, false), false, true)) else {
            return
        }
        post(Describe(order, "the shop at the end of the street", "the seller who never sleeps").: Describe(order, "", ""))
    } catch (e) {
        post(e)
    }
}

func<string, void> onPurchaseConfirmedByTheServer = func(string buyerName) -> void {
    post(Text.padLeft(buyerName, 20, "."))
}

auto handlers = array<func<string, number, bool, void>>()
push(handlers, func(string nameOfTheBuyerWhoPaid, number amountOfItemsPurchased, bool wasThePurchaseGifted) -> void {
    post(RegisterPurchase(nameOfTheBuyerWhoPaid, "an item with a long name", amountOfItemsPurchased, wasThePurchaseGifted))
})
onPurchaseConfirmedByTheServer("Ana")
Retry(MakeOrder("Ana"))
