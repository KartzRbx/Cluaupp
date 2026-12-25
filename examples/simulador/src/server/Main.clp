!server
link @roblox.Players as Players
link @roblox.RunService as RunService
link @clpp.math as Math
link "../shared/Board.clp" as Board
link "../shared/Remotes.flare" as Remotes
link "./Coins.clp" as Coins
link "./PlayerData.clp" as PlayerData
link "./World.clp" as World

const number seed = Math.randomInt(1, 1_000_000)
Board.Board board = Board.Generate(seed)

World.Build(board)
World.PlaceSpawn(board)
PlayerData.Start()
Coins.Start(board)
Remotes.World.On(func(Player player) -> number {
    return seed
})

<< Para onde cada jogador vai, para os mascotes dos outros seguirem.
float sinceLast = 0.0
RunService.Heartbeat.Connect(func(float step) {
    sinceLast += step
    guard (sinceLast >= 0.1) else {
        return
    }
    sinceLast = 0.0
    for (Player player in Players.GetPlayers()) {
        optional<Model> character = player.Character
        if (character == null) {
            continue
        }
        optional<BasePart> root = character.PrimaryPart
        if (root != null) {
            Vector3 velocity = root.AssemblyLinearVelocity
            Remotes.PetsMoved.FireExcept(player, Remotes.PetsMoved {
                owner = player,
                heading = Math.atan2(-velocity.X, -velocity.Z),
                speed = Math.min(velocity.Magnitude, 200.0)
            })
        }
    }
})
