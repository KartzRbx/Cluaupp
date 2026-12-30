<< A loja e o inventário. O cliente só pede; quem confere tudo é o servidor.
!server
!as Shop
link @clpp.time as Time
link "../shared/Catalog.clp" as Catalog
link "../shared/Progress.clp" as Progress
link "../shared/Remotes.flare" as Remotes
link "./Sessions.clp" as Sessions

<< O que o cliente mostra depois de uma compra.
Remotes.Receipt ReceiptOf(Progress.Purchase purchase) {
    match (purchase) {
        Progress.Purchase::Done(name, paid) => return { done = true, text = `${name} por ${paid} moedas` }
        Progress.Purchase::TooPoor(missing) => return { text = `Faltam ${missing} moedas` }
        Progress.Purchase::AlreadyOwned(name) => return { text = `Você já tem: ${name}` }
        Progress.Purchase::Full(name) => return { text = `${name}: já está no máximo` }
        Progress.Purchase::NotFound => return { text = "Esse item não existe" }
    }
}

Remotes.Receipt Finish(Sessions.Session session, Progress.Purchase purchase) {
    Remotes.Receipt receipt = ReceiptOf(purchase)
    if (receipt.done) {
        session.Refresh()
    }
    return receipt
}

const Remotes.Receipt LOADING = { text = "Seus dados ainda estão carregando" }

export void Start() {
    Remotes.BuyItem.On(func(Player player, Remotes.BuyItem ask) -> Remotes.Receipt {
        optional<Sessions.Session> session = Sessions.Get(player)
        guard (session) else {
            return LOADING
        }
        return Finish(session, session.Data().BuyItem(ask.item))
    })
    Remotes.BuyUpgrade.On(func(Player player, Remotes.BuyUpgrade ask) -> Remotes.Receipt {
        optional<Sessions.Session> session = Sessions.Get(player)
        guard (session) else {
            return LOADING
        }
        return Finish(session, session.Data().BuyUpgrade(ask.upgrade))
    })
    Remotes.Equip.Connect(func(Player player, Remotes.Equip ask) {
        optional<Sessions.Session> session = Sessions.Get(player)
        if (session != null and session.Data().Equip(ask.item)) {
            session.Refresh()
        }
    })
    Remotes.TogglePet.Connect(func(Player player, Remotes.TogglePet ask) {
        optional<Sessions.Session> session = Sessions.Get(player)
        guard (session) else {
            return
        }
        if (session.Data().TogglePet(ask.index)) {
            session.Refresh()
        } else {
            session.Tell("Não cabe mais um mascote", Remotes.Tone::Bad)
        }
    })
    Remotes.DrinkPotion.Connect(func(Player player, Remotes.DrinkPotion ask) {
        optional<Sessions.Session> session = Sessions.Get(player)
        guard (session) else {
            return
        }
        optional<Catalog.ItemKind> effect = session.Data().Drink(ask.item)
        guard (effect) else {
            return
        }
        match (effect) {
            Catalog.ItemKind::Potion(multiplier, seconds) => {
                session.StartBoost(multiplier, seconds, Time.clock())
                session.Refresh()
            }
            _ => {}
        }
    })
}
