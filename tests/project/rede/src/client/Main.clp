!client
link @roblox.Players as Players
link "../shared/Remotes.flare" as Remotes

Remotes.Notice.Connect(func(Remotes.Notice notice) {
    post("aviso: " .: notice.text)
})
Remotes.Effect.Once(func(Remotes.Effect effect) {
    post("efeito em " .: effect.at.X .: " com " .: effect.power)
})

Remotes.Ready.Fire()
if (Players.LocalPlayer.Name == "Ana") {
    Remotes.BuyItem buy = Remotes.BuyItem { item = "poção", amount = 3, slot = Remotes.Slot::Body, codes = { -5, 300 }, price = 1.5 }
    Remotes.BuyItem.Fire(buy)
    << O servidor recebe a compra antes da pergunta.
    post("total: " .: Remotes.Total.Invoke())
    optional<Remotes.Item> sword = Remotes.Price.Invoke(Remotes.Price { item = "espada" })
    if (sword != null) {
        post("espada " .: sword.id .: " " .: sword.tags .: " com peça " .: sword.parts[0].id .: " " .: sword.parts[0].tags)
    }
    post(Remotes.Price.Invoke(Remotes.Price { item = "nada" }) == null)
    Remotes.Give.Fire(Remotes.Give { target = Players.LocalPlayer, where = Vector3(0, 9, 0), stock = { ["ouro"] = 40 }, fast = true })

    << Errado aqui mesmo: o erro aparece em quem enviou.
    buy.amount = 100
    try {
        Remotes.BuyItem.Fire(buy)
    } catch (problem) {
        post(problem)
    }
}
