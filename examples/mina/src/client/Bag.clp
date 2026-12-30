<< O inventário: o que dá para usar, e os mascotes.
!client
!as Bag
link "../shared/Catalog.clp" as Catalog
link "../shared/Remotes.flare" as Remotes
link "./Kit.clp" as Kit
link "./State.clp" as State

export const Kit.Window WINDOW = Kit.CreateWindow("Mochila", "Mochila", Rows)

<< null para o que o jogador não tem, e para os mascotes, que vêm um por um.
optional<Frame> ItemRow(State.Wallet wallet, Catalog.ItemInfo item) {
    number count = wallet.Count(item.Id)
    guard (count > 0) else {
        return null
    }
    string title = `${item.Icon} ${item.Name}`
    match (item.Kind) {
        Catalog.ItemKind::Pickaxe => {
            bool isInHand = wallet.Pickaxe == item.Id
            return Kit.Row(item.Id, title, Catalog.Describe(item), Kit.WHITE, Kit.Button("Usar", isInHand ? "Na mão" : "Equipar", Kit.GREEN, func() {
                Remotes.Equip.Fire({ item = item.Id })
            }))
        }
        Catalog.ItemKind::Potion => return Kit.Row(item.Id, `${title} x${count}`, Catalog.Describe(item), Kit.GREEN, Kit.Button("Usar", "Beber", Kit.GREEN, func() {
            Remotes.DrinkPotion.Fire({ item = item.Id })
        }))
        Catalog.ItemKind::Pet => return null
    }
}

optional<Frame> PetRow(Remotes.PetView pet, number index) {
    optional<Catalog.ItemInfo> item = Catalog.Find(pet.id)
    guard (item) else {
        return null
    }
    match (item.Kind) {
        Catalog.ItemKind::Pet(_, rarity) => return Kit.Row("Mascote" .: index, `${item.Icon} ${item.Name} nv. ${pet.level}`, Catalog.Describe(item), Catalog.ColorOf(rarity), Kit.Button("Usar", pet.equipped ? "Guardar" : "Levar", pet.equipped ? Kit.RED : Kit.GREEN, func() {
            Remotes.TogglePet.Fire({ index = index })
        }))
        _ => return null
    }
}

array<Frame> Rows() {
    State.Wallet wallet = State.Current()
    array<Frame> rows = {}
    for (Catalog.ItemInfo item in Catalog.ITEMS) {
        optional<Frame> row = ItemRow(wallet, item)
        if (row != null) {
            push(rows, row)
        }
    }
    for (number i in 0 .. len(wallet.Pets)) {
        optional<Frame> row = PetRow(wallet.Pets[i], i)
        if (row != null) {
            push(rows, row)
        }
    }
    return rows
}

export void Start() {
    State.Changed.Connect(func(State.Wallet wallet) {
        WINDOW.Refresh()
    })
}
