!server
link "../shared/Remotes.flare" as Remotes

number sold = 0

Remotes.BuyItem.Connect(func(Player player, Remotes.BuyItem order) {
    string slot = "sem lugar"
    optional<Remotes.Slot> chosen = order.slot
    if (chosen != null) {
        match (chosen) {
            Remotes.Slot::Head => slot = "cabeça"
            Remotes.Slot::Body => slot = "corpo"
        }
    }
    sold += order.amount
    post(player.Name .: " comprou " .: order.amount .: " " .: order.item .: ", " .: slot .: ", " .: order.codes .: ", " .: order.price)
    Remotes.Effect.Fire(player, Remotes.Effect { at = Vector3(1, 2, 3), power = 0.5 })
    Remotes.Notice.FireExcept(player, Remotes.Notice { text = player.Name .: " foi às compras" })
})

Remotes.Give.Connect(func(Player player, Remotes.Give gift) {
    post(player.Name .: " deu " .: gift.stock["ouro"] .: " a " .: gift.target.Name .: " em " .: gift.where.Y .: ", " .: gift.fast)
})

Remotes.Ready.Connect(func(Player player) {
    post(player.Name .: " chegou")
    Remotes.Notice.FireAll(Remotes.Notice { text = "olá, " .: player.Name })
})

Remotes.Price.On(func(Player player, Remotes.Price ask) -> optional<Remotes.Item> {
    if (ask.item != "espada") {
        return null
    }
    Remotes.Item handle = Remotes.Item { id = 8, tags = { "cabo" } }
    return Remotes.Item { id = 7, tags = { "aço", "raro" }, parts = { handle } }
})

Remotes.Total.On(func(Player player) -> number {
    return sold
})
