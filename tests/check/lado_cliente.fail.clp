<< O que só existe no servidor, usado no cliente.
!client
link @roblox.Players as Players
link @roblox.RunService as RunService
link @roblox.DataStoreService as Stores                 << expect: DataStoreService só vale no servidor
link @roblox.ServerStorage as Storage                   << expect: ServerStorage só vale no servidor

RemoteEvent remote = Workspace.WaitForChild("Remote")
remote.FireAllClients("oi")                             << expect: RemoteEvent.FireAllClients só vale no servidor
remote.OnServerEvent.Connect(func(Player player) {      << expect: RemoteEvent.OnServerEvent só vale no servidor
    post(player.Name)
})

<< O lado certo.
remote.FireServer("oi")
remote.OnClientEvent.Connect(func(any text) { post(text) })
RunService.RenderStepped.Connect(func(float dt) { post(dt) })
post(Players.LocalPlayer.Name)
