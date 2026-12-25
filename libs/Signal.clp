<<[ Sinais com tipo: um módulo avisa, e quem se conectou recebe.

    A API é a de Signal, de sleitnick (https://github.com/Sleitnick/RbxUtil),
    que segue a do GoodSignal, de stravant
    (https://github.com/stravant/goodsignal). O código é do Cluaupp. O que
    muda está em docs/libs.md.

    Signal<T> leva um valor (para levar vários, use um def); Event não leva
    nada. Recebe primeiro quem se conectou primeiro, e cada um roda na própria
    tarefa: um erro ou um wait num deles não atrasa os outros.
]>>
!as Signal

export def Connection<T> {
    bool Connected = true
    << Daqui para baixo é interno: a lista ligada que o sinal percorre.
    func<T, void> Handler
    bool IsOnce
    number Order
    optional<Signal<T>> Owner = null
    optional<Connection<T>> Next = null
    optional<Connection<T>> Previous = null

    << Quem se desconecta no meio de um Fire não recebe mais nada dele.
    void Disconnect() {
        optional<Signal<T>> owner = @Owner
        @Connected = false
        @Owner = null
        if (owner != null) {
            owner.Unlink(@this)
        }
    }

    << O mesmo que Disconnect: é o que o Janitor chama.
    void Destroy() {
        @Disconnect()
    }
}

export def Signal<T> {
    << Tudo aqui é interno.
    bool IsDestroyed
    << Quantas conexões já foram feitas: a ordem da próxima.
    number Made
    optional<Connection<T>> First = null
    optional<Connection<T>> Last = null
    << As tarefas paradas num Wait.
    array<thread> Waiting
    << O evento do Roblox de um Wrap.
    optional<RBXScriptConnection> Source = null

    Connection<T> Connect(func<T, void> handler) {
        return @Add(handler, false)
    }

    << Recebe só a próxima vez.
    Connection<T> Once(func<T, void> handler) {
        return @Add(handler, true)
    }

    Connection<T> Add(func<T, void> handler, bool isOnce) {
        Connection<T> made = Connection<T> { Handler = handler, IsOnce = isOnce, Order = @Made, Connected = not @IsDestroyed }
        if (@IsDestroyed) {
            return made
        }
        made.Owner = @this
        made.Previous = @Last
        optional<Connection<T>> last = @Last
        if (last == null) {
            @First = made
        } else {
            last.Next = made
        }
        @Last = made
        @Made += 1
        return made
    }

    << A conexão que sai continua sabendo a próxima: um Fire que está nela
    << segue em frente.
    void Unlink(Connection<T> item) {
        optional<Connection<T>> before = item.Previous
        optional<Connection<T>> after = item.Next
        if (before == null) {
            @First = after
        } else {
            before.Next = after
        }
        if (after == null) {
            @Last = before
        } else {
            after.Previous = before
        }
    }

    << Avisa todos. Quem se conectar durante o aviso só recebe o próximo.
    void Fire(T value) {
        number made = @Made
        optional<Connection<T>> item = @First
        while (item != null) {
            if (item.Order >= made) {
                break
            }
            if (item.Connected) {
                if (item.IsOnce) {
                    item.Disconnect()
                }
                spawn(item.Handler, value)
            }
            item = item.Next
        }
        array<thread> waiting = @TakeWaiting()
        for (thread waiter in waiting) {
            spawn(waiter, value)
        }
    }

    << Como o Fire, mas cada um só roda no fim do quadro (Task.defer).
    void FireDeferred(T value) {
        optional<Connection<T>> item = @First
        while (item != null) {
            if (item.IsOnce) {
                item.Disconnect()
            }
            Task.defer(item.Handler, value)
            item = item.Next
        }
        array<thread> waiting = @TakeWaiting()
        for (thread waiter in waiting) {
            Task.defer(waiter, value)
        }
    }

    array<thread> TakeWaiting() {
        array<thread> waiting = @Waiting
        if (len(waiting) > 0) {
            @Waiting = {}
        }
        return waiting
    }

    << Para a tarefa até o próximo Fire e devolve o valor dele.
    T Wait() {
        if (@IsDestroyed) {
            report("Signal: Wait num sinal destruído nunca terminaria")
        }
        push(@Waiting, Coroutine.running())
        return Coroutine.yield()
    }

    << Desconecta todos e cancela quem estava num Wait.
    void DisconnectAll() {
        optional<Connection<T>> item = @First
        while (item != null) {
            optional<Connection<T>> next = item.Next
            item.Disconnect()
            item = next
        }
        array<thread> waiting = @TakeWaiting()
        for (thread waiter in waiting) {
            cancel(waiter)
        }
    }

    << Desconecta todos e não aceita mais ninguém.
    void Destroy() {
        @IsDestroyed = true
        @DisconnectAll()
        optional<RBXScriptConnection> source = @Source
        if (source != null) {
            source.Disconnect()
            @Source = null
        }
    }
}

<< Um sinal sem valor.
export def Event {
    Signal<bool> Inner = Signal<bool> {}

    Connection<bool> Connect(func<void> handler) {
        return @Inner.Connect(func(bool _) -> void {
            handler()
        })
    }

    Connection<bool> Once(func<void> handler) {
        return @Inner.Once(func(bool _) -> void {
            handler()
        })
    }

    void Fire() {
        @Inner.Fire(true)
    }

    void FireDeferred() {
        @Inner.FireDeferred(true)
    }

    void Wait() {
        @Inner.Wait()
    }

    void DisconnectAll() {
        @Inner.DisconnectAll()
    }

    void Destroy() {
        @Inner.Destroy()
    }
}

<< Se o valor é um sinal.
export bool Is(any object) {
    return object:is<Signal> or object:is<Event>
}

<< Um sinal que repete um evento do Roblox (só o primeiro valor dele). O
<< Destroy solta o evento.
export template<T> Signal<T> Wrap(any rbxScriptSignal) {
    Signal<T> made = Signal<T> {}
    made.Source = rbxScriptSignal.Connect(func(T value) -> void {
        made.Fire(value)
    })
    return made
}
