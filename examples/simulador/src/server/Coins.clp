<< As moedas do chão: nascem num quadrado que dá para alcançar, e só valem
<< para quem está perto.
!server
link @roblox.Players as Players
link @clpp.math as Math
link "../shared/Board.clp" as Board
link "../shared/Map.clp" as Map
link "../shared/Remotes.flare" as Remotes
link "./PlayerData.clp" as PlayerData

const number MAX_COINS = 40
const float REACH = 10.0

def Coin {
    number Id
    Board.Cell Cell
    number Worth
}

dictionary<number, Coin> alive = {}
array<Board.Cell> spots = {}
array<Remotes.Coin> added = {}
array<u16> removed = {}
number nextId = 0

Remotes.Coin Pack(Board.Board board, Coin coin) {
    return Remotes.Coin { id = coin.Id, cell = board.Index(coin.Cell), worth = coin.Worth }
}

void Drop(Board.Board board) {
    nextId = (nextId + 1) % 65536
    Coin coin = Coin { Id = nextId, Cell = spots[Math.randomInt(0, len(spots) - 1)], Worth = Math.randomInt(1, 10) }
    alive[coin.Id] = coin
    push(added, Pack(board, coin))
}

bool IsNear(Player player, Vector3 position) {
    optional<Model> character = player.Character
    guard (character) else {
        return false
    }
    return (character.GetPivot().Position - position).Magnitude <= REACH
}

export void Start(Board.Board board) {
    array<i16> distance = board.Flood(Board.Cell {})
    for (number i in 0 .. len(distance)) {
        if (distance[i] > 4) {
            push(spots, board.At(i))
        }
    }
    Remotes.Collect.Connect(func(Player player, Remotes.Collect message) {
        guard (find(alive, message.id)) else {
            return
        }
        Coin coin = alive[message.id]
        guard (IsNear(player, Map.ToWorld(board, coin.Cell))) else {
            return
        }
        remove(alive, message.id)
        push(removed, message.id)
        PlayerData.Add(player, coin.Worth)
    })
    << Quem entra recebe todas de uma vez.
    Players.PlayerAdded.Connect(func(Player player) {
        array<Remotes.Coin> all = {}
        for (number id in alive) {
            push(all, Pack(board, alive[id]))
        }
        Remotes.CoinsChanged.Fire(player, Remotes.CoinsChanged { added = all, removed = {} })
    })
    spawn(func() {
        while (true) {
            if (len(alive) < MAX_COINS) {
                Drop(board)
            }
            if (len(added) > 0 or len(removed) > 0) {
                Remotes.CoinsChanged.FireAll(Remotes.CoinsChanged { added = added, removed = removed })
                added = {}
                removed = {}
            }
            wait(0.25)
        }
    })
}
