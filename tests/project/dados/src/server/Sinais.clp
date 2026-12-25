<< Signal e Janitor, chamados pelo tests/libs/dados.luau.
!server
link "pkg:cluaupp/Signal.clp" as Signal
link "pkg:cluaupp/Janitor.clp" as Janitor
link @roblox.Players as Players

export void TestSignal() {
    Signal.Signal<number> coins = {}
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
    spawn(func() {
        post("esperou " .: coins.Wait())
    })
    coins.Fire(1)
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
    post("depois do Destroy: " .: dead.Connected)
    Signal.Event opened = {}
    opened.Once(func() -> void {
        post("evento")
    })
    opened.Fire()
    opened.Fire()
    post("é sinal: " .: Signal.Is(coins) .: " " .: Signal.Is(opened) .: " " .: Signal.Is(3))
    Signal.Signal<number> late = {}
    late.Connect(func(number n) -> void {
        post("adiado " .: n)
    })
    late.Once(func(number n) -> void {
        post("adiado uma vez " .: n)
    })
    late.FireDeferred(1)
    late.FireDeferred(2)
    post("antes do adiado")
    Signal.Signal<number> alone = {}
    spawn(func() {
        alone.Wait()
        post("nunca")
    })
    alone.DisconnectAll()
    alone.Fire(1)
}

export void TestWrap() {
    Signal.Signal<Player> joined = Signal.Wrap(Players.PlayerAdded)
    joined.Connect(func(Player player) -> void {
        post("sinal: entrou " .: player.Name)
        joined.Destroy()
    })
}

def Lamp {
    string Name
    void TurnOff() {
        post("apagou " .: @Name)
    }
}

export void TestJanitor(Instance part, Instance other) {
    Janitor.Janitor janitor = {}
    Signal.Signal<string> chat = {}
    janitor.Add(func() -> void {
        post("limpou 1")
    }, true, null)
    janitor.Add(func() -> void {
        report("defeito na limpeza")
    }, null, null)
    janitor.Add(chat.Connect(func(string text) -> void {
        post("chat " .: text)
    }), "Disconnect", null)
    janitor.Add(Players.PlayerAdded.Connect(func(Player p) {
        post("nunca")
    }), null, null)
    janitor.Add(delay(5.0, func() {
        post("nunca")
    }), true, null)
    Lamp lamp = janitor.Add(Lamp { Name = "sala" }, "TurnOff", null)
    post("devolveu " .: lamp.Name)
    janitor.Add(func() -> void {
        post("alvo antigo")
    }, true, "alvo")
    janitor.Add(func() -> void {
        post("alvo novo")
    }, true, "alvo")
    janitor.Add(Lamp { Name = "rua" }, "TurnOff", 1)
    Lamp street = janitor.Get(1)
    post("no índice 1: " .: street.Name .: ", no 2: " .: (janitor.Get(2) == null) .: ", todos: " .: len(janitor.GetAll()))
    janitor.RemoveNoClean(1).Remove("não existe")
    janitor.Add(Lamp { Name = "a" }, "TurnOff", "a")
    janitor.Add(Lamp { Name = "b" }, "TurnOff", "b")
    janitor.Add(Lamp { Name = "c" }, "TurnOff", "c")
    janitor.RemoveList({ "a", "b" }).RemoveListNoClean({ "c" })
    chat.Fire("oi")
    janitor.Cleanup()
    chat.Fire("ninguém")
    post("limpando: " .: janitor.CurrentlyCleaning .: ", é janitor: " .: Janitor.Is(janitor) .: " " .: Janitor.Is(chat))
    << Ligado a uma instância: limpa, e serve de novo.
    janitor.LinkToInstance(other, false)
    janitor.LinkToInstance(part, false)
    janitor.Add(func() -> void {
        post("a instância foi destruída")
    }, true, null)
    other.Destroy()
    post("a ligação trocada não limpa")
    part.Destroy()
    Janitor.Janitor links = janitor.LinkToInstances({ part, other })
    links.Cleanup()
    part.Destroy()
    Janitor.Janitor inner = {}
    inner.Add(func() -> void {
        post("o de dentro")
    }, true, null)
    janitor.Add(inner, "Destroy", null)
    janitor.Destroy()
    janitor.Add(func() -> void {
        post("atrasado, limpo na hora")
    }, true, null)
}
