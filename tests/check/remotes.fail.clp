!client
link "./contrato_ok.flare" as Remotes

Remotes.Buy order = Remotes.Buy { item = "a" }
Remotes.Buy.Fire(order)
Remotes.Buy.Fire() << expect: Buy.Fire recebe 1 valor(es), veio 0
Remotes.Buy.Fire(Remotes.Notice { text = "a" }) << expect: Buy.Fire espera Buy, veio Notice
Remotes.Buy.Connect(func(Player player, Remotes.Buy sent) { post(sent.item) }) << expect: Buy.Connect só vale no servidor
Remotes.Notice.FireAll(Remotes.Notice { text = "a" }) << expect: Notice.FireAll só vale no servidor
Remotes.Notice.Connect(func(Remotes.Notice notice) { post(notice.text) })
Remotes.Notice.Connect(func(Player player, Remotes.Notice notice) { post(notice.text) }) << expect: Notice.Connect entrega 1 valor(es), mas a função recebe 2
Remotes.Notice.Connect(func(Remotes.Buy notice) { post(notice.item) }) << expect: Notice.Connect: o valor 1 é Notice, mas a função recebe Buy
Remotes.Notice.Send(order) << expect: Notice não tem 'Send': use
post(Remotes.Total.Invoke())
Remotes.Nada.Fire(order) << expect: 'Nada'
