<<[ Sinais com tipo: um módulo avisa, e quem se conectou recebe.

    Signal<T> leva um valor (para levar vários, use um def); Event não leva
    nada. Recebe primeiro quem se conectou primeiro, e cada um roda na própria
    tarefa: um erro ou um Task.wait num deles não atrasa os outros.
]>>
!as Spark

link @roblox.coroutine as Coroutine
link @roblox.task as Task

export def Connection<T> {
    bool Connected = true
    << Daqui para baixo é do Spark: a lista ligada que o sinal percorre.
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

    << O mesmo que Disconnect.
    void Destroy() {
        @Disconnect()
    }
}

export def Signal<T> {
    << Quantos estão conectados.
    number Count
    bool IsDestroyed
    << Quantas conexões já foram feitas: a ordem da próxima.
    number Made
    optional<Connection<T>> First = null
    optional<Connection<T>> Last = null
    << As tarefas paradas num Wait.
    array<thread> Waiting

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
        @Count += 1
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
        @Count -= 1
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
                Task.spawn(item.Handler, value)
            }
            item = item.Next
        }
        @Wake(value)
    }

    void Wake(T value) {
        array<thread> waiting = @Waiting
        if (len(waiting) > 0) {
            @Waiting = {}
            for (thread waiter in waiting) {
                Task.spawn(waiter, value)
            }
        }
    }

    << Para a tarefa até o próximo Fire e devolve o valor dele.
    T Wait() {
        if (@IsDestroyed) {
            report("Spark: Wait num sinal destruído nunca terminaria")
        }
        push(@Waiting, Coroutine.running())
        return Coroutine.yield()
    }

    void DisconnectAll() {
        optional<Connection<T>> item = @First
        while (item != null) {
            optional<Connection<T>> next = item.Next
            item.Disconnect()
            item = next
        }
    }

    << Desconecta todos, cancela quem estava num Wait e não aceita mais ninguém.
    void Destroy() {
        @IsDestroyed = true
        @DisconnectAll()
        for (thread waiter in @Waiting) {
            Task.cancel(waiter)
        }
        @Waiting = {}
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
