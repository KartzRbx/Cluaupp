<< Todos os itens do jogo: o que fazem, quanto empilham e quanto custam.
!as Items

export enum class ItemKind {
    Weapon(number damage, float cooldown, float range),
    Bomb(number damage, float radius),
    Potion(number heal),
    Material
}

export def ItemInfo {
    string Id
    string Name
    ItemKind Kind = ItemKind::Material
    number MaxStack = 1
    number Price
}

export def UnknownItem {
    string Id
}

export const dictionary<string, ItemInfo> CATALOG = {
    ["sword"] = ItemInfo { Id = "sword", Name = "Espada", Kind = ItemKind::Weapon(20, 0.6, 8.0), Price = 50 },
    ["fire_sword"] = ItemInfo { Id = "fire_sword", Name = "Espada de fogo", Kind = ItemKind::Weapon(15, 0.8, 8.0), Price = 120 },
    ["bomb"] = ItemInfo { Id = "bomb", Name = "Bomba", Kind = ItemKind::Bomb(40, 12.0), MaxStack = 5, Price = 25 },
    ["potion"] = ItemInfo { Id = "potion", Name = "Poção", Kind = ItemKind::Potion(35), MaxStack = 10, Price = 10 },
    ["bone"] = ItemInfo { Id = "bone", Name = "Osso", MaxStack = 99 }
}

export optional<ItemInfo> Find(string id) {
    if (find(CATALOG, id)) {
        return CATALOG[id]
    }
    return null
}

<< Para ids escritos no código; os que vêm do cliente passam por Find.
export ItemInfo Get(string id) {
    optional<ItemInfo> info = Find(id)
    guard (info) else {
        report(UnknownItem { Id = id })
    }
    return info
}

export string Describe(ItemInfo info) {
    match (info.Kind) {
        ItemKind::Weapon(damage, cooldown, _) => return `${info.Name}: ${damage} de dano a cada ${cooldown} s`
        ItemKind::Bomb(damage, radius) => return `${info.Name}: ${damage} de dano em ${radius} studs`
        ItemKind::Potion(heal) => return `${info.Name}: cura ${heal}`
        ItemKind::Material => return info.Name
    }
    return info.Name
}
