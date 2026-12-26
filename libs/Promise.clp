<<[ Promises: um valor que ainda vai chegar, e que pode falhar ou ser cancelado.

    A API segue a roblox-lua-promise, de Eryn L. K. (evaera), licença MIT:
    https://eryn.io/roblox-lua-promise. O código é nosso, escrito a partir do
    comportamento dela. O que muda está em docs/promise.md.
]>>
!as Promise

link @clpp.time as Time

def StatusNames {
    string Started = "Started"
    string Resolved = "Resolved"
    string Rejected = "Rejected"
    string Cancelled = "Cancelled"
}

<< Como uma promise está: `promise.getStatus() == Promise.Status.Resolved`.
export const StatusNames Status = StatusNames {}

def KindNames {
    << Um erro dentro de uma função que a promise chamou.
    string ExecutionError = "ExecutionError"
    << Precisava de uma promise que foi cancelada.
    string AlreadyCancelled = "AlreadyCancelled"
    << O now() numa promise que ainda não resolveu.
    string NotResolvedInTime = "NotResolvedInTime"
    << O timeout() passou do tempo.
    string TimedOut = "TimedOut"
}

<< Os valores de `kind` num Error.
export const KindNames ErrorKind = KindNames {}

export def Error {
    string error
    string kind = "ExecutionError"
    string context
}

<< O que await() devolve.
export def Settled<T> {
    << Verdadeiro só quando resolveu.
    bool Success
    string Status = "Started"
    optional<T> Value = null
    << O motivo da rejeição.
    any Error
}

<< O que tem Connect: um evento da Roblox ou um sinal escrito em CL++.
def Connectable = {
    any Connect(func<any, void> handler)
}

def Disconnectable = {
    void Disconnect()
}

export def Promise<T> {
    << Os campos são da lib: use getStatus() e await().
    string State = "Started"
    << O valor, ou o motivo da rejeição.
    any Result
    << Já chamou resolve ou reject, mesmo que ainda espere outra promise.
    bool IsLocked
    << Alguém ficou de olho nela: uma rejeição não vira aviso.
    bool IsHandled
    optional<func<void>> Hook = null
    << A tarefa da função que ela está rodando.
    optional<thread> Thread = null
    << Promises de outro tipo ficam como any: o Luau não aceita um Promise<any>
    << dentro do próprio Promise<T>.
    any Parent
    << Quem depende dela: quando todos são cancelados, ela também é.
    array<any> Consumers
    << Chamados quando ela termina, de qualquer jeito.
    array<func<void>> Waiting

    << As funções são `func`, sem tipos: assim podem devolver algo ou não.

    << Roda quando a promise resolve. Se devolver outra promise, espera por ela.
    auto andThen(func success) {
        return Chain(@this, success, null)
    }

    << Roda quando a promise é rejeitada; o que devolver vira o valor.
    auto catch_(func failure) {
        return Chain(@this, null, failure)
    }

    << Olha o valor e deixa passar o mesmo.
    Promise<T> tap(func handler) {
        return Chain(@this, func(any value) -> any {
            any out = handler(value)
            if (out:is<Promise>) {
                Promise<any> inner = out
                return inner.andThenReturn(value)
            }
            return value
        }, null)
    }

    auto andThenReturn(any value) {
        return Chain(@this, func(any _) -> any {
            return value
        }, null)
    }

    << Roda sempre, até no cancelamento. A promise devolvida termina como esta.
    Promise<T> finally(func handler) {
        Promise<T> made = {}
        made.Parent = @this
        @IsHandled = true
        @Watch(func() -> void {
            string state = @State
            any result = @Result
            << Sem guardar a tarefa em made: uma limpeza começada vai até o fim.
            spawn(func() -> void {
                try {
                    any out = handler(state)
                    if (out:is<Promise>) {
                        Promise<any> inner = out
                        made.Hook = func() -> void {
                            inner.cancel()
                        }
                        Settled<any> settled = inner.await()
                        if (settled.Status == Status.Rejected) {
                            made.Settle(Status.Rejected, settled.Error)
                        }
                    }
                } catch (any problem) {
                    made.Settle(Status.Rejected, Reason(problem))
                }
                made.Settle(state, result)
            })
        })
        return made
    }

    << Nada mais dela roda. Não faz nada se ela já terminou.
    void cancel() {
        if (@State != Status.Started) {
            return
        }
        @State = Status.Cancelled
        optional<func<void>> hook = @Hook
        if (hook != null) {
            spawn(hook)
        }
        << Uma tarefa que está cancelando a si mesma não pode ser fechada.
        optional<thread> running = @Thread
        if (running != null) {
            if (Coroutine.status(running) == "suspended") {
                cancel(running)
            }
        }
        if (@Parent != null) {
            Promise<any> parent = @Parent
            parent.Release(@this)
        }
        array<any> consumers = @Consumers
        @Consumers = {}
        for (any item in consumers) {
            Promise<any> consumer = item
            consumer.cancel()
        }
        @Finish()
    }

    string getStatus() {
        return @State
    }

    << Para a tarefa até a promise terminar e diz como terminou.
    string awaitStatus() {
        @IsHandled = true
        if (@State == Status.Started) {
            thread waiter = Coroutine.running()
            push(@Waiting, func() -> void {
                << A tarefa pode ter sido cancelada enquanto esperava.
                if (Coroutine.status(waiter) == "suspended") {
                    spawn(waiter)
                }
            })
            Coroutine.yield()
        }
        return @State
    }

    << Para a tarefa até a promise terminar.
    Settled<T> await() {
        string status = @awaitStatus()
        Settled<T> settled = { Status = status, Success = status == Status.Resolved }
        if (status == Status.Resolved) {
            settled.Value = @Result
        } else {
            settled.Error = @Result
        }
        return settled
    }

    << Para a tarefa e devolve o valor; é erro se a promise não resolver.
    T expect() {
        string status = @awaitStatus()
        if (status == Status.Cancelled) {
            report(Cancelled())
        }
        if (status == Status.Rejected) {
            report(@Result)
        }
        return @Result
    }

    << Rejeita com um Error TimedOut, e cancela esta, se passar do tempo.
    Promise<T> timeout(float seconds) {
        return timeout(@this, seconds, null)
    }

    << Rejeita com um Error NotResolvedInTime se ainda não tiver resolvido.
    Promise<T> now() {
        return now(@this, null)
    }

    << ---- Daqui para baixo é da lib ----

    void Fulfil(any value) {
        if (@IsLocked or @State != Status.Started) {
            return
        }
        @IsLocked = true
        if (value:isnt<Promise>) {
            @Settle(Status.Resolved, value)
            return
        }
        << Resolver com outra promise é terminar como ela.
        Promise<any> inner = value
        inner.IsHandled = true
        @Parent = inner
        if (inner.State == Status.Started) {
            push(inner.Consumers, @this)
        }
        inner.Watch(func() -> void {
            @Settle(inner.State, inner.Result)
        })
    }

    void Reject(any reason) {
        if (not @IsLocked) {
            @IsLocked = true
            @Settle(Status.Rejected, reason)
        }
    }

    void Settle(string state, any result) {
        if (@State != Status.Started) {
            return
        }
        if (state == Status.Cancelled) {
            @cancel()
            return
        }
        @State = state
        @Result = result
        @Finish()
        if (state == Status.Rejected and not @IsHandled) {
            << Um quadro de folga para alguém conectar um catch_.
            Task.delay(0.0, func() -> void {
                if (not @IsHandled) {
                    Unhandled(@this, result)
                }
            })
        }
    }

    << Solta tudo o que ela segurava e avisa quem esperava.
    void Finish() {
        array<func<void>> waiting = @Waiting
        @Waiting = {}
        @Consumers = {}
        @Parent = null
        @Hook = null
        @Thread = null
        for (func<void> callback in waiting) {
            callback()
        }
    }

    << Chama quando terminar, ou agora se já terminou.
    void Watch(func<void> callback) {
        if (@State == Status.Started) {
            push(@Waiting, callback)
        } else {
            callback()
        }
    }

    << Quem dependia dela não precisa mais.
    void Release(any consumer) {
        if (@State != Status.Started) {
            return
        }
        number at = find(@Consumers, consumer)
        if (at >= 0) {
            remove(@Consumers, at)
        }
        if (len(@Consumers) == 0) {
            @cancel()
        }
    }

    << Roda na própria tarefa; um erro lá dentro vira rejeição.
    void Run(func<void> body) {
        spawn(func() -> void {
            @Thread = Coroutine.running()
            try {
                body()
            } catch (any problem) {
                @Reject(Reason(problem))
            }
        })
    }

    << O onCancel da função de Promise.new.
    bool SetHook(func<void> hook) {
        if (@State == Status.Cancelled) {
            spawn(hook)
            return true
        }
        if (@State == Status.Started) {
            @Hook = hook
        }
        return false
    }
}

<< Uma promise nova que continua a primeira.
Promise<any> Chain(Promise<any> source, optional<func> success, optional<func> failure) {
    Promise<any> made = {}
    source.IsHandled = true
    if (source.State == Status.Cancelled) {
        made.State = Status.Cancelled
        return made
    }
    if (source.State == Status.Started) {
        made.Parent = source
        push(source.Consumers, made)
    }
    source.Watch(func() -> void {
        if (made.State != Status.Started) {
            return
        }
        any value = source.Result
        optional<func> handler = failure
        if (source.State == Status.Resolved) {
            handler = success
        }
        if (handler == null) {
            made.Settle(source.State, value)
            return
        }
        func chosen = handler
        made.Run(func() -> void {
            any out = chosen(value)
            made.Fulfil(out)
        })
    })
    return made
}

<< O que foi lançado com report(um def) segue como é; um texto vira um Error.
any Reason(any problem) {
    if (problem:is<string>) {
        return Error { error = problem }
    }
    return problem
}

Error Cancelled() {
    return Error { error = "a promise foi cancelada", kind = ErrorKind.AlreadyCancelled }
}

<< Quem pediu para saber das rejeições que ninguém tratou.
array<func<Promise<any>, any, void>> listeners = {}

void Unhandled(Promise<any> promise, any reason) {
    string text = ""
    if (reason:is<Error>) {
        Error problem = reason
        text = problem.error
        if (problem.context != "") {
            text = text .: " (" .: problem.context .: ")"
        }
    } else {
        text = "" .: reason
    }
    warn("Promise: rejeição sem catch_: " .: text)
    array<func<Promise<any>, any, void>> current = {}
    for (func<Promise<any>, any, void> listener in listeners) {
        push(current, listener)
    }
    for (func<Promise<any>, any, void> listener in current) {
        spawn(func() -> void {
            listener(promise, reason)
        })
    }
}

<< Chama a função a cada rejeição sem catch_. Devolve a função que desfaz.
export func<void> onUnhandledRejection(func<Promise<any>, any, void> callback) {
    push(listeners, callback)
    return func() -> void {
        number at = find(listeners, callback)
        if (at >= 0) {
            remove(listeners, at)
        }
    }
}

<< ---- Criar ----

<< A função recebe resolve, reject e onCancel, e começa na hora.
export template<typename T> Promise<T> new(func<func<T, void>, func<any, void>, func<func<void>, bool>, void> executor) {
    Promise<T> made = {}
    made.Run(func() -> void {
        executor(func(T value) -> void {
            made.Fulfil(value)
        }, func(any reason) -> void {
            made.Reject(reason)
        }, func(func<void> hook) -> bool {
            return made.SetHook(hook)
        })
    })
    return made
}

export template<typename T> Promise<T> resolve(T value) {
    Promise<T> made = {}
    made.Fulfil(value)
    return made
}

export Promise<any> reject(any reason) {
    Promise<any> made = {}
    made.Reject(reason)
    return made
}

<< Chama a função agora; o que ela devolver, ou o erro dela, é a promise.
export template<typename T> Promise<T> try_(func<T> callback) {
    Promise<T> made = {}
    made.Run(func() -> void {
        any out = callback()
        made.Fulfil(out)
    })
    return made
}

<< Resolve com os segundos que passaram de verdade.
export Promise<float> delay(float seconds) {
    Promise<float> made = {}
    float start = Time.clock()
    thread timer = Task.delay(seconds, func() -> void {
        made.Fulfil(Time.clock() - start)
    })
    made.Hook = func() -> void {
        cancel(timer)
    }
    return made
}

<< Resolve na próxima vez que o evento disparar (e passar no predicate).
export template<typename T> Promise<T> fromEvent(any event, optional<func<T, bool>> predicate) {
    Promise<T> made = {}
    Connectable source = event
    Disconnectable connection = source.Connect(func(any value) -> void {
        if (made.State != Status.Started) {
            return
        }
        if (predicate != null) {
            made.Run(func() -> void {
                if (predicate(value)) {
                    made.Fulfil(value)
                }
            })
            return
        }
        made.Fulfil(value)
    })
    made.Watch(func() -> void {
        connection.Disconnect()
    })
    return made
}

export bool is(any object) {
    return object:is<Promise>
}

<< ---- Os métodos com todos os argumentos do original ----

<< Um erro em success não passa por failure.
export template<typename T> Promise<any> andThen(Promise<T> promise, func success, func failure) {
    return Chain(promise, success, failure)
}

<< Rejeita com rejectionValue se passar do tempo.
export template<typename T> Promise<T> timeout(Promise<T> promise, float seconds, any rejectionValue) {
    any reason = rejectionValue
    if (reason == null) {
        reason = Error {
            error = "a promise passou do tempo",
            kind = ErrorKind.TimedOut,
            context = "timeout de " .: seconds .: " segundos"
        }
    }
    Promise<any> timer = delay(seconds).andThen(func(float _) -> any {
        return reject(reason)
    })
    array<Promise<any>> both = { timer, promise }
    return race(both)
}

export template<typename T> Promise<T> now(Promise<T> promise, any rejectionValue) {
    if (promise.State == Status.Resolved) {
        return resolve(promise.Result)
    }
    if (rejectionValue != null) {
        return reject(rejectionValue)
    }
    return reject(Error { error = "a promise ainda não resolveu", kind = ErrorKind.NotResolvedInTime })
}

<< ---- Várias de uma vez ----

<< Depende de cada promise da lista até made terminar. Uma que foi cancelada
<< conta como rejeitada: esperar por ela não acabaria nunca.
void Attach(Promise<any> made, array<Promise<any>> list, func<number, any, void> resolved, func<any, void> rejected) {
    array<Promise<any>> links = {}
    for (number index in 0 .. len(list)) {
        Promise<any> item = list[index]
        push(links, Chain(item, func(any value) -> any {
            resolved(index, value)
            return null
        }, func(any reason) -> any {
            rejected(reason)
            return null
        }))
        item.Watch(func() -> void {
            if (item.State == Status.Cancelled) {
                rejected(Cancelled())
            }
        })
    }
    made.Watch(func() -> void {
        for (Promise<any> each in links) {
            each.cancel()
        }
    })
}

def Tally {
    dictionary<number, any> Values
    << Os valores na ordem em que chegaram.
    array<any> Arrived
    any Last
    number Resolved
    number Rejected
}

<< Espera `needed` resolverem; rejeita assim que isso ficar impossível.
void Gather(Promise<any> made, array<Promise<any>> list, number needed, func<Tally, any> finish) {
    Tally tally = Tally {}
    if (needed <= 0) {
        made.Fulfil(finish(tally))
        return
    }
    number total = len(list)
    if (needed > total) {
        made.Reject(Error { error = "pediu " .: needed .: " promises de uma lista com " .: total })
        return
    }
    Attach(made, list, func(number index, any value) -> void {
        tally.Resolved += 1
        if (tally.Resolved > needed) {
            return
        }
        tally.Values[index] = value
        tally.Last = value
        push(tally.Arrived, value)
        if (tally.Resolved == needed) {
            made.Fulfil(finish(tally))
        }
    }, func(any reason) -> void {
        tally.Rejected += 1
        if (total - tally.Rejected < needed) {
            made.Reject(reason)
        }
    })
}

<< Todos os valores, na ordem da lista. Rejeita na primeira rejeição.
export template<typename T> Promise<array<T>> all(array<Promise<T>> promises) {
    Promise<array<T>> made = {}
    number total = len(promises)
    Gather(made, promises, total, func(Tally tally) -> any {
        array<any> values = {}
        for (number index in 0 .. total) {
            if (find(tally.Values, index)) {
                push(values, tally.Values[index])
            }
        }
        return values
    })
    return made
}

<< Os primeiros `count` valores, na ordem em que chegaram.
export template<typename T> Promise<array<T>> some(array<Promise<T>> promises, number count) {
    Promise<array<T>> made = {}
    Gather(made, promises, count, func(Tally tally) -> any {
        return tally.Arrived
    })
    return made
}

<< O primeiro que resolver. Só rejeita se todos rejeitarem.
export template<typename T> Promise<T> any(array<Promise<T>> promises) {
    Promise<T> made = {}
    if (len(promises) == 0) {
        made.Fulfil(null)
        return made
    }
    Gather(made, promises, 1, func(Tally tally) -> any {
        return tally.Last
    })
    return made
}

<< Termina como a primeira que terminar.
export template<typename T> Promise<T> race(array<Promise<T>> promises) {
    Promise<T> made = {}
    Attach(made, promises, func(number _, any value) -> void {
        made.Fulfil(value)
    }, func(any reason) -> void {
        made.Reject(reason)
    })
    return made
}

<< Espera todas terminarem e diz como cada uma terminou. Nunca rejeita.
export template<typename T> Promise<array<string>> allSettled(array<Promise<T>> promises) {
    Promise<array<string>> made = {}
    Tally tally = Tally {}
    number total = len(promises)
    func<void> finish = func() -> void {
        if (tally.Resolved == total) {
            array<string> states = {}
            for (Promise<T> item in promises) {
                push(states, item.State)
            }
            made.Fulfil(states)
        }
    }
    made.Hook = func() -> void {
        for (Promise<T> item in promises) {
            item.Release(made)
        }
    }
    finish()
    for (Promise<T> item in promises) {
        item.IsHandled = true
        item.Watch(func() -> void {
            tally.Resolved += 1
            finish()
        })
    }
    return made
}

<< ---- Tentar de novo ----

<< Chama a função e, enquanto a promise dela for rejeitada, tenta de novo até
<< `times` vezes: são no máximo `times + 1` chamadas.
export template<typename T> Promise<T> retry(func<Promise<T>> callback, number times) {
    return retryWithDelay(callback, times, 0.0)
}

<< O mesmo, com uma espera entre as tentativas.
export template<typename T> Promise<T> retryWithDelay(func<Promise<T>> callback, number times, float seconds) {
    Promise<T> made = {}
    made.Run(func() -> void {
        number retries = 0
        while (made.State == Status.Started) {
            Promise<any> current = callback()
            made.SetHook(func() -> void {
                current.cancel()
            })
            string status = current.awaitStatus()
            if (status != Status.Rejected or retries >= times) {
                made.Settle(status, current.Result)
                return
            }
            retries += 1
            if (seconds > 0.0) {
                wait(seconds)
            }
        }
    })
    return made
}
