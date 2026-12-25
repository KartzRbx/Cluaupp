<< Spark e Sweep, chamados pelo tests/libs/dados.luau.
!server
link "pkg:cluaupp/Spark.clp" as Spark
link "pkg:cluaupp/Sweep.clp" as Sweep
link @roblox.Players as Players
link @roblox.task as Task

export void TestSpark() {
    Spark.Signal<number> coins = {}
    auto first = coins.Connect(func(number n) -> void {
        post("primeiro " .: n)
    })
    coins.Once(func(number n) -> void {
        post("uma vez " .: n)
    })
    coins.Connect(func(number n) -> void {
        if (n == 1) {
            first.Disconnect()
            coins.Connect(func(number late) -> void {
                post("chegou no meio " .: late)
            })
        }
        post("terceiro " .: n)
    })
    Task.spawn(func() {
        post("esperou " .: coins.Wait())
    })
    coins.Fire(1)
    post("conectados " .: coins.Count)
    coins.Fire(2)
    coins.Connect(func(number n) -> void {
        report("um defeito")
    })
    coins.Connect(func(number n) -> void {
        post("depois do defeito " .: n)
    })
    coins.Fire(3)
    coins.Destroy()
    coins.Fire(4)
    auto dead = coins.Connect(func(number n) -> void {
        post("nunca")
    })
    post("depois do Destroy: " .: coins.Count .: " " .: dead.Connected)
    Spark.Event opened = {}
    opened.Once(func() -> void {
        post("evento")
    })
    opened.Fire()
    opened.Fire()
}

export void TestSweep() {
    Sweep.Sweep sweep = {}
    Spark.Signal<string> chat = {}
    sweep.Add(func() -> void {
        post("limpou 1")
    })
    sweep.Add(func() -> void {
        report("defeito na limpeza")
    })
    sweep.Add(chat.Connect(func(string text) -> void {
        post("chat " .: text)
    }))
    sweep.Add(Players.PlayerAdded.Connect(func(Player p) {
        post("nunca")
    }))
    sweep.Add(Task.delay(5.0, func() {
        post("nunca")
    }))
    sweep.Set("alvo", func() -> void {
        post("alvo antigo")
    })
    sweep.Set("alvo", func() -> void {
        post("alvo novo")
    })
    chat.Fire("oi")
    sweep.Clean()
    chat.Fire("ninguém")
    post("sobrou " .: len(sweep.Items) .: " " .: chat.Count)
    Sweep.Sweep inner = {}
    inner.Add(func() -> void {
        post("o de dentro")
    })
    sweep.Add(inner)
    sweep.Destroy()
    sweep.Add(func() -> void {
        post("atrasado, limpo na hora")
    })
}
