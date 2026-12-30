<< A loja: melhorias em cima, itens embaixo.
!client
!as Shop
link "../shared/Catalog.clp" as Catalog
link "../shared/Remotes.flare" as Remotes
link "./Hud.clp" as Hud
link "./Kit.clp" as Kit
link "./State.clp" as State

export const Kit.Window WINDOW = Kit.CreateWindow("Loja", "Loja", Rows)

void Show(Remotes.Receipt receipt) {
    Hud.Notify(receipt.text, receipt.done ? Remotes.Tone::Good : Remotes.Tone::Bad)
}

Color3 PriceColor(number price) {
    return State.Current().Coins >= price ? Kit.GREEN : Kit.RED
}

Frame UpgradeRow(Remotes.Upgrade upgrade) {
    Catalog.UpgradeInfo info = Catalog.UPGRADES[upgrade]
    number level = State.Current().Level(upgrade)
    bool isMax = level >= info.MaxLevel
    number price = Catalog.UpgradePrice(upgrade, level)
    TextButton button = Kit.Button("Comprar", isMax ? "Máximo" : `$ ${price}`, PriceColor(price), func() {
        Show(Remotes.BuyUpgrade.Invoke({ upgrade = upgrade }))
    })
    return Kit.Row(info.Name, `${info.Icon} ${info.Name}`, `Nível ${level} de ${info.MaxLevel}`, Kit.GOLD, button)
}

Color3 StripeOf(Catalog.ItemInfo item) {
    match (item.Kind) {
        Catalog.ItemKind::Pet(_, rarity) => return Catalog.ColorOf(rarity)
        _ => return Kit.WHITE
    }
}

Frame ItemRow(Catalog.ItemInfo item) {
    bool isOwned = Catalog.IsPickaxe(item) and State.Current().Count(item.Id) > 0
    TextButton button = Kit.Button("Comprar", isOwned ? "Comprado" : `$ ${item.Price}`, PriceColor(item.Price), func() {
        Show(Remotes.BuyItem.Invoke({ item = item.Id }))
    })
    return Kit.Row(item.Id, `${item.Icon} ${item.Name}`, Catalog.Describe(item), StripeOf(item), button)
}

array<Frame> Rows() {
    array<Frame> rows = {}
    for (Remotes.Upgrade upgrade in { Remotes.Upgrade::Power, Remotes.Upgrade::Luck, Remotes.Upgrade::Kennel }) {
        push(rows, UpgradeRow(upgrade))
    }
    for (Catalog.ItemInfo item in Catalog.ITEMS) {
        push(rows, ItemRow(item))
    }
    return rows
}

export void Start() {
    State.Changed.Connect(func(State.Wallet wallet) {
        WINDOW.Refresh()
    })
}
