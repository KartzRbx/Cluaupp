<< Promise, chamada pelo tests/libs/promise.luau: cada função é um caso.
!server
link "pkg:cluaupp/Promise.clp" as Promise
link "../shared/Tipos.clp" as Tipos

string Show(any value) {
    if (value:is<Promise.Error>) {
        Promise.Error problem = value
        string text = problem.kind .: " " .: problem.error
        if (problem.context != "") {
            text = text .: " (" .: problem.context .: ")"
        }
        return text
    }
    return "" .: value
}

<< Uma promise que resolve depois de um tempo e conta se for cancelada.
Promise.Promise<string> Later(string name, float seconds) {
    return Promise.new(func(func<string, void> resolve, func<any, void> reject, func<func<void>, bool> onCancel) -> void {
        onCancel(func() -> void {
            post(name .: " cancelada")
        })
        wait(seconds)
        resolve(name)
    })
}

Promise.Promise<string> Fails(string reason, float seconds) {
    return Promise.new(func(auto resolve, auto reject, auto onCancel) {
        wait(seconds)
        reject(reason)
    })
}

export void Resolucao() {
    Promise.Promise<number> now = Promise.new(func(func<number, void> resolve, func<any, void> reject, func<func<void>, bool> onCancel) -> void {
        post("a função roda na hora")
        resolve(7)
        resolve(8)
        reject("tarde demais")
    })
    post(now.getStatus())
    now.andThen(func(number n) -> void {
        post("valor " .: n)
    })
    post(now.getStatus() == Promise.Status.Resolved)
    Promise.Promise<string> later = Later("a", 1.0)
    post(later.getStatus())
    post(later.expect())
    post(later.getStatus())
    Promise.Promise<Tipos.Save> save = Promise.resolve(Tipos.Save { Name = "Ana", Coins = 5 })
    post(save.expect().Name)
    Promise.Promise<any> inner = Promise.resolve(Later("de dentro", 0.5))
    post("resolver com promise: " .: inner.getStatus() .: " " .: inner.expect())
    post(Promise.is(save))
    post(Promise.is(3))
    Promise.Promise<float> waited = Promise.delay(2.0)
    post("esperou " .: waited.expect())
}

export void Rejeicao() {
    auto settled = Fails("sem sinal", 0.5).await()
    post(settled.Success)
    post(settled.Status)
    post(settled.Error)
    Promise.new(func(auto resolve, auto reject, auto onCancel) {
        report("quebrou")
    }).catch_(func(any reason) -> void {
        post(Show(reason))
    })
    Promise.reject("x").catch_(func(any reason) -> string {
        return "tratou " .: reason
    }).andThen(func(any value) -> void {
        post(value)
    })
    try {
        Fails("do expect", 0.1).expect()
    } catch (reason) {
        post("erro: " .: reason)
    }
    post(Promise.try_(func() -> number {
        return 4
    }).expect())
    Promise.try_(func() -> number {
        report("no try_")
        return 4
    }).catch_(func(any reason) -> void {
        post(Show(reason))
    })
    << Um def lançado chega inteiro, também depois de um finally e do expect.
    Promise.Promise<any> typed = Promise.resolve(1).andThen(func(number _) -> void {
        report(Tipos.Save { Name = "Bia", Coins = 3 })
    }).finally(func(string _) -> void {
        post("limpou")
    })
    try {
        typed.expect()
    } catch (Tipos.Save save) {
        post("def: " .: save.Name .: " " .: save.Coins)
    }
    Promise.resolve(1).finally(func(string _) -> void {
        report(Tipos.Save { Name = "Caio", Coins = 4 })
    }).catch_(func(any reason) -> void {
        post(reason:is<Tipos.Save>)
    })
}

export void Encadeamento() {
    Promise.Promise<number> start = Promise.delay(0.5).andThenReturn(10)
    Promise.Promise<string> text = start.andThen(func(number n) -> number {
        return n * 2
    }).andThen(func(number n) -> any {
        wait(0.5)
        return Later("n=" .: n, 1.0)
    })
    post(text.expect())
    Promise.resolve(1).andThen(func(number n) -> void {
        report("no meio")
    }).andThen(func(any _) -> void {
        post("nunca")
    }).catch_(func(any reason) -> string {
        post(Show(reason))
        return "recuperou"
    }).andThen(func(any value) -> void {
        post(value)
    })
    Promise.andThen(Promise.resolve(2), func(number n) -> void {
        report("em success")
    }, func(any reason) -> void {
        post("nunca: failure não pega o erro de success")
    }).catch_(func(any reason) -> void {
        post(Show(reason))
    })
    Promise.andThen(Promise.reject("y"), func(any n) -> void {
        post("nunca")
    }, func(any reason) -> void {
        post("failure " .: reason)
    })
    post(Promise.resolve(3).tap(func(number n) -> Promise.Promise<string> {
        post("tap " .: n)
        return Later("ignorado", 0.2)
    }).expect())
}

export void Finalmente() {
    Promise.resolve(1).finally(func(string status) -> void {
        post(status)
    }).andThen(func(number n) -> void {
        post("segue com " .: n)
    })
    Promise.reject("ruim").finally(func(string status) -> void {
        post(status)
    }).catch_(func(any reason) -> void {
        post("segue com " .: reason)
    })
    Promise.Promise<string> stopped = Later("b", 5.0)
    Promise.Promise<string> after = stopped.finally(func(string status) -> void {
        post(status)
    })
    stopped.cancel()
    post(after.getStatus())
    Promise.Promise<number> slow = Promise.resolve(2).finally(func(string status) -> Promise.Promise<string> {
        return Later("limpeza", 1.0)
    })
    post(slow.getStatus())
    post(slow.expect())
    auto broken = Promise.resolve(2).finally(func(string status) -> Promise.Promise<string> {
        return Fails("a limpeza falhou", 0.1)
    }).await()
    post(broken.Error)
    << O finally não segura a promise: sem mais ninguém, ela é cancelada.
    Promise.Promise<string> held = Later("c", 5.0)
    held.finally(func(string status) -> void {
        post("finally do c")
    })
    held.andThen(func(string _) -> void {
        post("nunca")
    }).cancel()
    post(held.getStatus())
}

export void Cancelamento() {
    Promise.Promise<string> source = Later("fonte", 1.0)
    Promise.Promise<any> first = source.andThen(func(string _) -> void {
        post("nunca")
    })
    Promise.Promise<any> second = source.andThen(func(string _) -> void {
        post("nunca")
    })
    first.cancel()
    post(source.getStatus())
    second.cancel()
    post(source.getStatus())
    Promise.Promise<string> up = Later("cima", 1.0)
    Promise.Promise<any> down = up.andThen(func(string _) -> void {
        post("nunca")
    })
    up.cancel()
    up.cancel()
    post(down.getStatus())
    post(up.andThen(func(string _) -> void {
        post("nunca")
    }).getStatus())
    Promise.Promise<string> waiting = Later("esperada", 1.0)
    delay(0.2, func() {
        waiting.cancel()
    })
    auto settled = waiting.await()
    post(settled.Success .: " " .: settled.Status)
    try {
        waiting.expect()
    } catch (Promise.Error problem) {
        post(Show(problem))
    }
    << O handler que está esperando também para.
    Promise.Promise<any> working = Promise.resolve(1).andThen(func(number _) -> void {
        post("começou")
        wait(1.0)
        post("nunca")
    })
    working.cancel()
    << A promise devolvida por um handler é cancelada junto.
    Promise.Promise<any> outer = Promise.resolve(1).andThen(func(number _) -> any {
        return Later("a devolvida", 1.0)
    })
    outer.cancel()
    << Cancelar a si mesma, de dentro.
    array<Promise.Promise<any>> itself = {}
    push(itself, Promise.new(func(auto resolve, auto reject, func<func<void>, bool> onCancel) {
        wait(0.1)
        itself[0].cancel()
        bool isCancelled = onCancel(func() -> void {
            post("o hook tardio roda na hora")
        })
        post("já cancelada: " .: isCancelled)
        resolve(1)
    }))
    wait(2.0)
    post(itself[0].getStatus())
    << Quem esperava foi cancelado antes de a promise terminar.
    Promise.Promise<string> alone = Later("sozinha", 0.5)
    thread waiter = spawn(func() {
        alone.await()
        post("nunca")
    })
    cancel(waiter)
    wait(1.0)
    post(alone.getStatus())
}

export void Tempo() {
    Promise.Promise<string> slow = Later("lenta", 5.0)
    slow.timeout(1.0).catch_(func(any reason) -> void {
        post(Show(reason))
    })
    wait(2.0)
    post(slow.getStatus())
    post(Later("rápida", 0.5).timeout(1.0).expect())
    Promise.timeout(Later("outra", 5.0), 1.0, "cansei").catch_(func(any reason) -> void {
        post(reason)
    })
    wait(2.0)
    Promise.Promise<string> stopped = Later("parada", 5.0)
    Promise.Promise<string> limited = stopped.timeout(3.0)
    stopped.cancel()
    post(Show(limited.await().Error))
    << Cancelar o delay tira ele do agendador.
    Promise.Promise<float> timer = Promise.delay(1.0)
    timer.cancel()
    wait(2.0)
    post(timer.getStatus())
    post(Promise.resolve(9).now().expect())
    post(Show(Promise.delay(1.0).now().await().Error))
    post(Promise.now(Promise.delay(1.0), "ainda não").await().Error)
}

export void Varias() {
    post(Promise.all({ Later("x", 1.0), Later("y", 0.2), Promise.resolve("z") }).expect())
    array<Promise.Promise<string>> none = {}
    post(len(Promise.all(none).expect()))
    post(Promise.all({ Later("perdedora", 5.0), Fails("uma falhou", 0.5) }).await().Error)
    Promise.Promise<string> shared = Later("dividida", 1.0)
    Promise.Promise<any> other = shared.andThen(func(string name) -> void {
        post("ainda chega: " .: name)
    })
    post(Promise.race({ shared, Later("primeira", 0.3) }).expect())
    other.expect()
    post(Promise.race({ Later("tarde", 1.0), Fails("rejeitou antes", 0.3) }).await().Error)
    post(Promise.any({ Fails("e1", 0.1), Later("salvou", 0.5), Later("sobra", 3.0) }).expect())
    post(Promise.any({ Fails("e2", 0.5), Fails("e1", 0.1) }).await().Error)
    post(Promise.some({ Later("s1", 1.0), Later("s2", 0.1), Later("s3", 0.5) }, 2).expect())
    Promise.Promise<string> dead = Later("morta", 5.0)
    dead.cancel()
    post(Promise.allSettled({ Later("ok", 0.5), Fails("não", 0.1), dead }).expect())
    post(Show(Promise.all({ Later("espera", 1.0), dead }).await().Error))
    Promise.all({ Later("p", 5.0), Later("q", 5.0) }).cancel()
    Promise.allSettled({ Later("r", 5.0) }).cancel()
}

def Counter {
    number Calls
}

export void Tentativas() {
    Counter counter = {}
    post(Promise.retry(func() -> Promise.Promise<string> {
        counter.Calls += 1
        if (counter.Calls < 3) {
            return Fails("tentativa " .: counter.Calls, 0.1)
        }
        return Promise.resolve("na " .: counter.Calls .: "a vez")
    }, 5).expect())
    counter.Calls = 0
    auto failed = Promise.retryWithDelay(func() -> Promise.Promise<string> {
        counter.Calls += 1
        return Fails("tentativa " .: counter.Calls, 0.1)
    }, 3, 1.0).await()
    post(failed.Error .: " em " .: counter.Calls .: " chamadas")
    counter.Calls = 0
    func<Promise.Promise<string>> always = func() -> Promise.Promise<string> {
        counter.Calls += 1
        return Fails("sempre", 0.1)
    }
    post(Promise.retry(always, 3).await().Error .: " em " .: counter.Calls .: " chamadas")
    counter.Calls = 0
    post(Promise.retry(always, 0).await().Error .: " em " .: counter.Calls .: " chamada")
    Promise.Promise<string> stopped = Promise.retry(func() -> Promise.Promise<string> {
        return Later("tentativa", 5.0)
    }, 3)
    stopped.cancel()
}

<< O evento vem de fora: um de mentira, com Connect como os da Roblox.
export void Evento(any event) {
    Promise.Promise<number> next = Promise.fromEvent(event, null)
    Promise.Promise<number> big = Promise.fromEvent(event, func(number n) -> bool {
        return n > 5
    })
    Promise.Promise<number> never = Promise.fromEvent(event, null)
    never.cancel()
    post("primeiro " .: next.expect())
    post("maior que 5: " .: big.expect())
}

export void SemTratar() {
    func<void> stop = Promise.onUnhandledRejection(func(Promise.Promise<any> promise, any reason) -> void {
        post("avisado: " .: promise.getStatus() .: " " .: Show(reason))
    })
    Promise.reject("ninguém viu")
    Promise.resolve(1).andThen(func(number _) -> void {
        report("nem este")
    })
    Promise.reject("visto").catch_(func(any _) -> void {
        post("tratado")
    })
    Promise.Promise<any> late = Promise.reject("tratado no mesmo quadro")
    late.catch_(func(any _) -> void {
        post("tratado depois")
    })
    << O finally não trata: a rejeição segue nele.
    Promise.reject("passou pelo finally").finally(func(string _) -> void {
        post("finally")
    })
    wait(0.5)
    stop()
    Promise.reject("só o aviso")
}
