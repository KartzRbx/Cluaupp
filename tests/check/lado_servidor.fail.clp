<< O que só existe no cliente, usado no servidor.
!server
link @roblox.Players as Players
link @roblox.RunService as RunService
link @roblox.DataStoreService as Stores
link @roblox.ServerStorage as Storage

post(Players.LocalPlayer.Name)                          << expect: Players.LocalPlayer só vale no cliente
RunService.RenderStepped.Connect(func(float dt) {       << expect: RunService.RenderStepped só vale no cliente
    post(dt)
})
RemoteEvent remote = RemoteEvent { Parent = Workspace }
remote.FireServer("oi")                                 << expect: RemoteEvent.FireServer só vale no cliente
remote.OnClientEvent.Connect(func(any text) {           << expect: RemoteEvent.OnClientEvent só vale no cliente
    post(text)
})

<< O lado certo.
remote.FireAllClients("oi")
remote.OnServerEvent.Connect(func(Player player, any text) { post(player.Name) })
RunService.Heartbeat.Connect(func(float dt) { post(dt) })
post(Stores.Name)
post(Storage.Name)
