<< As pedras da mina: onde ficam, quanto aguentam e quanto pagam.
!server
!as Rocks
link @clpp.math as Math
link "pkg:cluaupp/Janitor.clp" as Janitor
link "../shared/Catalog.clp" as Catalog
link "../shared/Remotes.flare" as Remotes
link "./Sessions.clp" as Sessions

const number COLUMNS = 6
const number ROWS = 5
const float SPACING = 14.0
const float REACH = 14.0
const float RESPAWN_TIME = 5.0
<< O cliente bate no ritmo dele, e a rede atrasa um pouco.
const float TOLERANCE = 0.05

def Rock {
    number Index
    Part Body
    Catalog.OreInfo Ore
    number Health

    bool IsStanding() {
        return @Health > 0
    }

    void Restore() {
        @Health = @Ore.Health
        @Body.Transparency = 0.0
        @Body.CanCollide = true
    }

    void Break() {
        @Body.Transparency = 0.8
        @Body.CanCollide = false
        delay(RESPAWN_TIME, func() {
            @Restore()
        })
    }
}

array<Rock> rocks = {}
<< Quanto a corrida do ouro multiplica; 1.0 fora dela.
float rushMultiplier = 1.0
<< O que a corrida pôs na mina, tirado de uma vez quando ela acaba.
Janitor.Janitor rushCleaner = {}

<< Uma linha de cada minério, o melhor no fundo.
Rock Create(number index, Folder folder) {
    number row = index / COLUMNS
    Catalog.OreInfo ore = Catalog.ORES[Math.min(row / 2, len(Catalog.ORES) - 1)]
    Part body = Part {
        Name = ore.Name,
        Anchored = true,
        Size = Vector3(6, 6, 6),
        Position = Vector3((index % COLUMNS) * SPACING, 3, row * SPACING + 20),
        Color = ore.Color,
        Material = ore.Material,
        Parent = folder
    }
    << O cliente lê daqui qual pedra o jogador mirou.
    body.SetAttribute("Rock", index)
    return Rock { Index = index, Body = body, Ore = ore, Health = ore.Health }
}

export void Build() {
    Folder folder = Folder { Name = "Mina", Parent = Workspace }
    for (number i in 0 .. COLUMNS * ROWS) {
        push(rocks, Create(i, folder))
    }
}

export void StartRush(float multiplier) {
    rushMultiplier = multiplier
    rushCleaner.Add(func() {
        rushMultiplier = 1.0
    }, true, null)
    for (Rock rock in rocks) {
        rushCleaner.Add(Highlight { FillColor = Color3.fromRGB(255, 205, 60), FillTransparency = 0.6, Parent = rock.Body }, "Destroy", null)
    }
}

export void EndRush() {
    rushCleaner.Cleanup()
}

bool IsNear(Player player, Part body) {
    optional<Model> character = player.Character
    guard (character) else {
        return false
    }
    return (character.GetPivot().Position - body.Position).Magnitude <= REACH
}

<< Um golpe: só vale numa pedra em pé, por perto e depois da recarga.
export void Hit(Sessions.Session session, number index, float now) {
    guard (index < len(rocks) and now >= session.ReadyAt - TOLERANCE) else {
        return
    }
    Rock rock = rocks[index]
    guard (rock.IsStanding() and IsNear(session.Owner, rock.Body)) else {
        return
    }
    auto data = session.Data()
    session.ReadyAt = now + data.Cooldown()
    number damage = Math.min(data.Power(), rock.Health)
    rock.Health -= damage
    float multiplier = session.Multiplier(now) * rushMultiplier
    Catalog.Gain gain = data.Reward(damage, multiplier, Math.random())
    if (not rock.IsStanding()) {
        rock.Break()
        gain = gain + data.Reward(rock.Ore.Coins, multiplier, Math.random())
    }
    data.Earn(gain.Coins)
    if (rushMultiplier > 1.0) {
        session.RushCoins += gain.Coins
    }
    Remotes.Mined.Fire(session.Owner, { rock = index, coins = gain.Coins, critical = gain.IsCritical })
    session.Refresh()
    Sessions.Changed.Fire()
}
