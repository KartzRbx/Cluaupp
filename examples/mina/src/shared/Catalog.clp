<< O que existe na mina: minérios, itens da loja e melhorias. O servidor cobra
<< por estas tabelas, e o cliente mostra as mesmas.
!as Catalog
link @clpp.math as Math
link "./Remotes.flare" as Remotes

export enum class Rarity { Common, Rare, Legendary }

export enum class ItemKind {
    Pickaxe(number power, float cooldown),
    Pet(float bonus, Rarity rarity),
    Potion(float multiplier, float seconds)
}

export def ItemInfo {
    string Id
    string Name
    string Icon
    number Price
    ItemKind Kind
}

export def UpgradeInfo {
    string Name
    string Icon
    number BasePrice
    << Quanto o preço cresce por nível: 1.5 é 50%.
    float Growth
    number MaxLevel
}

export def OreInfo {
    string Name
    number Health
    number Coins
    Color3 Color
    Enum.Material Material = Enum.Material::Slate
}

<< O que um golpe rendeu. Um valor: não muda depois de pronto.
export value def Gain {
    number Coins
    bool IsCritical

    Gain operator +(Gain other) {
        return Gain { Coins = @Coins + other.Coins, IsCritical = @IsCritical or other.IsCritical }
    }
}

export const string FIRST_PICKAXE = "wood"
export const number FIRST_PET_SLOTS = 1
export const number MAX_PETS = 40

<< Na ordem em que a loja mostra.
export const array<ItemInfo> ITEMS = {
    ItemInfo { Id = "wood", Name = "Picareta de madeira", Icon = "🔨", Price = 0, Kind = ItemKind::Pickaxe(1, 0.6) },
    ItemInfo { Id = "iron", Name = "Picareta de ferro", Icon = "⛏️", Price = 60, Kind = ItemKind::Pickaxe(3, 0.5) },
    ItemInfo { Id = "ruby", Name = "Picareta de rubi", Icon = "💎", Price = 900, Kind = ItemKind::Pickaxe(12, 0.35) },
    ItemInfo { Id = "mole", Name = "Toupeira", Icon = "🐹", Price = 100, Kind = ItemKind::Pet(0.25, Rarity::Common) },
    ItemInfo { Id = "bat", Name = "Morcego", Icon = "🦇", Price = 450, Kind = ItemKind::Pet(0.6, Rarity::Rare) },
    ItemInfo { Id = "dragon", Name = "Dragão", Icon = "🐉", Price = 4000, Kind = ItemKind::Pet(2.0, Rarity::Legendary) },
    ItemInfo { Id = "tea", Name = "Chá do mineiro", Icon = "🍵", Price = 40, Kind = ItemKind::Potion(2.0, 30.0) }
}

export const dictionary<Remotes.Upgrade, UpgradeInfo> UPGRADES = {
    [Remotes.Upgrade::Power] = UpgradeInfo { Name = "Força", Icon = "💪", BasePrice = 20, Growth = 1.5, MaxLevel = 30 },
    [Remotes.Upgrade::Luck] = UpgradeInfo { Name = "Sorte", Icon = "🍀", BasePrice = 35, Growth = 1.7, MaxLevel = 20 },
    [Remotes.Upgrade::Kennel] = UpgradeInfo { Name = "Canil", Icon = "🏠", BasePrice = 200, Growth = 4.0, MaxLevel = 4 }
}

export const array<OreInfo> ORES = {
    OreInfo { Name = "Pedra", Health = 3, Coins = 4, Color = Color3.fromRGB(120, 120, 130) },
    OreInfo { Name = "Ferro", Health = 10, Coins = 18, Color = Color3.fromRGB(200, 150, 120), Material = Enum.Material::CorrodedMetal },
    OreInfo { Name = "Ouro", Health = 40, Coins = 110, Color = Color3.fromRGB(255, 205, 60), Material = Enum.Material::Metal }
}

export optional<ItemInfo> Find(string id) {
    for (ItemInfo item in ITEMS) {
        if (item.Id == id) {
            return item
        }
    }
    return null
}

export bool IsPickaxe(ItemInfo item) {
    match (item.Kind) {
        ItemKind::Pickaxe => return true
        _ => return false
    }
}

export number UpgradePrice(Remotes.Upgrade upgrade, number level) {
    UpgradeInfo info = UPGRADES[upgrade]
    return Math.floor(info.BasePrice * Math.pow(info.Growth, level))
}

export Color3 ColorOf(Rarity rarity) {
    match (rarity) {
        Rarity::Common => return Color3.fromRGB(150, 160, 180)
        Rarity::Rare => return Color3.fromRGB(90, 140, 255)
        Rarity::Legendary => return Color3.fromRGB(255, 170, 40)
    }
}

export string Describe(ItemInfo item) {
    match (item.Kind) {
        ItemKind::Pickaxe(power, cooldown) => return `Força ${power}, um golpe a cada ${cooldown} s`
        ItemKind::Pet(bonus, _) => return `+${Math.round(bonus * 100)}% de moedas`
        ItemKind::Potion(multiplier, seconds) => return `Moedas x${multiplier} por ${Math.round(seconds)} s`
    }
}
