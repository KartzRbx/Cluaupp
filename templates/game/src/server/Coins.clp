<< As moedas de cada jogador. Com !server e export, é um módulo que só o
<< servidor enxerga.
!server
link @roblox.Players as Players
link "../shared/Config.clp" as Config

dictionary<Player, number> coins = {}

export number Get(Player player) {
    if (find(coins, player)) {
        return coins[player]
    }
    return Config.START_COINS
}

export void Add(Player player, number amount) {
    coins[player] = Get(player) + amount
}

Players.PlayerRemoving.Connect(func(Player player) {
    remove(coins, player)
})
