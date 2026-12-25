<< As moedas do chão, do lado do cliente: aparecem, giram e somem quando
<< alguém pega.
!client
link @roblox.RunService as RunService
link @roblox.Players as Players
link @clpp.math as Math
link "../shared/Board.clp" as Board
link "../shared/Map.clp" as Map
link "../shared/Remotes.flare" as Remotes

const float REACH = 5.0

def Coin {
    number Id
    Part Body
    Vector3 Home
    Board.Cell Cell
    bool IsAsked
}

dictionary<number, Coin> coins = {}

void Add(Board.Board board, Remotes.Coin info) {
    << Quem entra recebe todas, e uma recém-criada pode chegar de novo.
    Remove(info.id)
    Board.Cell cell = board.At(info.cell)
    Vector3 home = Map.ToWorld(board, cell) + Vector3(0, 2, 0)
    Part body = Part {
        Name = "Moeda",
        Shape = Enum.PartType::Cylinder,
        Size = Vector3(0.4, 1.0 + info.worth * 0.2, 1.0 + info.worth * 0.2),
        Color = Color3.fromRGB(255, 205, 60),
        Material = Enum.Material::Neon,
        Anchored = true,
        CanCollide = false,
        Position = home,
        Parent = Workspace
    }
    ProximityPrompt prompt = ProximityPrompt {
        ActionText = "Pegar",
        ObjectText = `${info.worth} moedas`,
        MaxActivationDistance = 9,
        RequiresLineOfSight = false,
        Parent = body
    }
    prompt.Triggered.Connect(func(Player _) {
        Remotes.Collect.Fire(Remotes.Collect { id = info.id })
    })
    coins[info.id] = Coin { Id = info.id, Body = body, Home = home, Cell = cell }
}

void Remove(number id) {
    if (find(coins, id)) {
        coins[id].Body.Destroy()
        remove(coins, id)
    }
}

<< A moeda mais perto, em linha reta.
export optional<Board.Cell> Nearest(Vector3 position) {
    optional<Board.Cell> best = null
    float bestDistance = Math.huge
    for (number id in coins) {
        float distance = (coins[id].Home - position).Magnitude
        if (distance < bestDistance) {
            best = coins[id].Cell
            bestDistance = distance
        }
    }
    return best
}

export void Start(Board.Board board) {
    Remotes.CoinsChanged.Connect(func(Remotes.CoinsChanged change) {
        for (u16 id in change.removed) {
            Remove(id)
        }
        for (Remotes.Coin info in change.added) {
            Add(board, info)
        }
    })
    float angle = 0.0
    RunService.PreRender.Connect(func(float step) {
        angle += step * 2.0
        CFrame spin = CFrame.Angles(0, angle, 0)
        optional<Model> character = Players.LocalPlayer.Character
        for (number id in coins) {
            Coin coin = coins[id]
            coin.Body.CFrame = CFrame(coin.Home) * spin
            if (character != null and not coin.IsAsked) {
                if ((character.GetPivot().Position - coin.Home).Magnitude < REACH) {
                    coin.IsAsked = true
                    Remotes.Collect.Fire(Remotes.Collect { id = id })
                }
            }
        }
    })
}
