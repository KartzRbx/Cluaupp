<< Com !server e sem export, é um Script.
!server
link @roblox.Players as Players
link "./Coins.clp" as Coins
link "../shared/Config.clp" as Config

void OnPlayer(Player player) {
    Coins.Add(player, 10)
    post(Config.Welcome(player.Name, Coins.Get(player)))
}

Players.PlayerAdded.Connect(OnPlayer)
for (Player player in Players.GetPlayers()) {
    OnPlayer(player)
}
