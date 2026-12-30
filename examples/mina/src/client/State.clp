<< O que o servidor contou por último. As telas leem daqui e se redesenham
<< quando `Changed` avisa.
!client
!as State
link "pkg:cluaupp/Signal.clp" as Signal
link "../shared/Catalog.clp" as Catalog
link "../shared/Remotes.flare" as Remotes

export def Wallet {
    number Coins
    string Pickaxe = Catalog.FIRST_PICKAXE
    dictionary<string, number> Items = {}
    array<Remotes.PetView> Pets
    dictionary<Remotes.Upgrade, number> Levels = {}
    optional<float> Boost = null

    number Level(Remotes.Upgrade upgrade) {
        return find(@Levels, upgrade) ? @Levels[upgrade] : 0
    }

    number Count(string id) {
        return find(@Items, id) ? @Items[id] : 0
    }
}

export const Signal.Signal<Wallet> Changed = {}

Wallet current = {}

export Wallet Current() {
    return current
}

Remotes.WalletChanged.Connect(func(Remotes.WalletChanged news) {
    dictionary<Remotes.Upgrade, number> levels = {}
    for (Remotes.Level item in news.levels) {
        levels[item.upgrade] = item.level
    }
    current = Wallet {
        Coins = news.coins,
        Pickaxe = news.pickaxe,
        Items = news.items,
        Pets = news.pets,
        Levels = levels,
        Boost = news.boost
    }
    Changed.Fire(current)
})
