<< O estado de cada jogador na partida: vida, inventário, moedas e placar.
!server
link "../shared/Combat.clp" as Combat
link "../shared/Inventory.clp" as Inventory
link "../shared/Items.clp" as Items
link "../shared/Remotes.flare" as Remotes

const number WALK_SPEED = 16
const number START_COINS = 60
const number KILL_REWARD = 15
const number ASSIST_REWARD = 5

<< O leaderstats que a Roblox mostra no canto da tela.
def Board {
    IntValue Coins
    IntValue Kills
}

export def Session:Combat.Fighter {
    Player Owner
    Board Stats
    Inventory.Inventory Bag
    Combat.Cooldowns Cooldowns = {}
    string Weapon = "sword"
    optional<Humanoid> Body = null

    number Coins() {
        return @Stats.Coins.Value
    }

    void Pay(number amount) {
        @Stats.Coins.Value += amount
    }

    bool Charge(number price) {
        guard (@Coins() >= price) else {
            return false
        }
        @Stats.Coins.Value -= price
        return true
    }

    void OnHurt(number damage) {
        if (@Body != null) {
            @Body.Health = @Health
        }
        optional<Model> character = @Owner.Character
        if (character != null) {
            Remotes.Damaged.FireAll(Remotes.Damaged { target = character, amount = damage })
        }
    }

    void OnDeath(Combat.Death death) {
        Credit(death)
    }

    << A velocidade segue os efeitos: lento, atordoado...
    void Refresh() {
        optional<Humanoid> body = @Body
        if (body != null) {
            body.WalkSpeed = WALK_SPEED * @SpeedFactor()
            body.Health = @Health
        }
    }

    << O personagem de verdade; null enquanto não nasceu.
    optional<BasePart> Root() {
        optional<Model> character = @Owner.Character
        guard (character) else {
            return null
        }
        optional<BasePart> root = character.FindFirstChild("HumanoidRootPart")
        return root
    }
}

dictionary<Player, Session> sessions = {}

export optional<Session> Get(Player player) {
    if (find(sessions, player)) {
        return sessions[player]
    }
    return null
}

export array<Session> All() {
    array<Session> all = {}
    for (Player player in sessions) {
        push(all, sessions[player])
    }
    return all
}

optional<Session> ByName(string name) {
    for (Session session in All()) {
        if (session.Name == name) {
            return session
        }
    }
    return null
}

export number Alive() {
    number count = 0
    for (Session session in All()) {
        if (session.IsAlive()) {
            count += 1
        }
    }
    return count
}

<< Paga quem derrotou e quem ajudou, e conta para todos.
export void Credit(Combat.Death death) {
    optional<Session> killer = ByName(death.Killer)
    if (killer != null) {
        killer.Pay(KILL_REWARD)
        killer.Stats.Kills.Value++
    }
    for (string name in death.Assists) {
        optional<Session> helper = ByName(name)
        if (helper != null) {
            helper.Pay(ASSIST_REWARD)
        }
    }
    Remotes.Feed.FireAll(Remotes.Feed { text = `${death.Killer} derrotou ${death.Victim}` })
}

Board CreateBoard(Player player) {
    Folder stats = Folder { Name = "leaderstats" }
    IntValue coins = IntValue { Name = "Moedas", Value = START_COINS, Parent = stats }
    IntValue kills = IntValue { Name = "Derrotas", Parent = stats }
    stats.Parent = player
    return Board { Coins = coins, Kills = kills }
}

void SendBag(Session session) {
    array<Remotes.SlotView> slots = {}
    for (Inventory.Stack stack in session.Bag.Slots) {
        push(slots, Remotes.SlotView { item = stack.Item, count = stack.Count })
    }
    Remotes.BagChanged.Fire(session.Owner, Remotes.BagChanged { slots = slots })
}

void OnCharacter(Session session, Model character) {
    Humanoid body = character.WaitForChild("Humanoid")
    body.MaxHealth = session.MaxHealth
    session.Body = body
    session.Revive()
    session.Refresh()
}

export Session Open(Player player) {
    Session session = Session {
        Name = player.Name,
        Owner = player,
        Stats = CreateBoard(player),
        Bag = Inventory.Inventory { MaxSlots = 8 }
    }
    sessions[player] = session
    session.Bag.OnChange = func(string item, number count) -> void {
        SendBag(session)
    }
    session.Bag.Add("sword", 1)
    session.Bag.Add("potion", 2)
    player.CharacterAdded.Connect(func(Model character) {
        OnCharacter(session, character)
    })
    optional<Model> character = player.Character
    if (character != null) {
        OnCharacter(session, character)
    }
    return session
}

export void Close(Player player) {
    remove(sessions, player)
}

<< A arma na mão, com os números dela.
export Items.ItemInfo WeaponOf(Session session) {
    return Items.Get(session.Weapon)
}
