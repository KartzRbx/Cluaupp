<< A função de um evento: cada erro mostra o que o evento entrega.
!server
link @roblox.Players as Players
link @roblox.RunService as RunService

void Dois(BasePart a, BasePart b) {
    post(a.Name)
}

Part part = Part {
    Touched = func(BasePart hit, string how) {          << expect: Touched entrega 1 valor(es), mas a função recebe 2: o evento chama func(BasePart)
        post(how)
    }
}
part.Touched.Connect(Dois)                              << expect: Touched entrega 1 valor(es), mas a função recebe 2: o evento chama func(BasePart)
part.Touched.Once(func(string hit) { post(hit) })       << expect: Touched: o valor 1 é BasePart, mas a função recebe string: o evento chama func(BasePart)
RunService.Heartbeat.Connect(func(bool dt) { post(dt) }) << expect: o evento chama func(float)
TextButton button = TextButton {}
button.Activated.Connect(func(InputObject input, string count) { << expect: Activated: o valor 2 é number, mas a função recebe string: o evento chama func(InputObject, number)
    post(count)
})

<< Os que não entregam nada: quem quer o valor novo lê a propriedade.
part.GetPropertyChangedSignal("Size").Connect(func(Vector3 size) { << expect: entrega 0 valor(es), mas a função recebe 1: o evento chama func()
    post(size)
})
part.Destroying.Connect(func(Part gone) { post(gone.Name) }) << expect: Destroying entrega 0 valor(es), mas a função recebe 1: o evento chama func()

<< Daqui para baixo está tudo certo.
part.Touched.Connect(func() { post("tocou") })
part.Touched.Connect(func(Part hit) { post(hit.Name) })
part.Touched.Connect(func(any hit) { post(hit) })
RunService.Heartbeat.Connect(func(number dt) { post(dt) })
Players.PlayerAdded.Connect(func(Player player) { post(player.Name) })
RemoteEvent remote = RemoteEvent { Parent = Workspace }
remote.OnServerEvent.Connect(func(Player player, string item, number count) { post(item) })
AnimationTrack track = Animator { Parent = part }.LoadAnimation(Animation {})
track.GetMarkerReachedSignal("Hit").Connect(func(string value) { post(value) })
part.GetPropertyChangedSignal("Size").Connect(func() { post(part.Size) })
