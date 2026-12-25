<< Quem está no jogo e o progresso de cada um. A verdade é sempre a daqui.
!server
!as PlayerData
link @roblox.Players as Players
link @clpp.math as Math
link "../shared/Config.clp" as Config
link "../shared/Numbers.clp" as Numbers
link "../shared/Progress.clp" as Progress
link "../shared/Remotes.flare" as Remotes
link "../shared/Wire.clp" as Wire

def Session {
    Progress.Progress Progress = {}
    << Cliques que ainda cabem neste segundo.
    float Clicks = Config.CLICKS_PER_SECOND
    << Mudou desde o último envio.
    bool IsDirty = true
}

dictionary<Player, Session> sessions = {}

optional<Session> Find(Player player) {
    return find(sessions, player) ? sessions[player] : null
}

void Tell(Player player, string text, Remotes.Tone tone) {
    Remotes.Notice.Fire(player, Remotes.Notice { text = text, tone = tone })
}

export void Add(Player player, float coins) {
    optional<Session> session = Find(player)
    if (session != null) {
        session.Progress.Coins += coins * session.Progress.Multiplier()
        session.IsDirty = true
    }
}

void OnClick(Player player) {
    optional<Session> session = Find(player)
    guard (session != null and session.Clicks >= 1.0) else {
        return
    }
    session.Clicks -= 1.0
    session.Progress.Click(Math.random())
    session.IsDirty = true
}

void OnBuy(Player player, Remotes.Buy order) {
    optional<Session> session = Find(player)
    guard (session != null) else {
        return
    }
    Config.UpgradeKind kind = Wire.FromWire(order.upgrade)
    string title = Config.INFO[kind].Title
    match (session.Progress.Buy(kind)) {
        Progress.Purchase::Bought(level, _) => {
            session.IsDirty = true
            Tell(player, `${title} subiu para o nível ${level}`, Remotes.Tone::Good)
        }
        Progress.Purchase::TooExpensive(missing) => Tell(player, `Faltam ${Numbers.Short(missing)} moedas`, Remotes.Tone::Bad)
        Progress.Purchase::MaxLevel => Tell(player, `${title} já está no máximo`, Remotes.Tone::Bad)
    }
}

void OnRebirth(Player player) {
    optional<Session> session = Find(player)
    guard (session != null) else {
        return
    }
    if (session.Progress.Rebirth()) {
        session.IsDirty = true
        Tell(player, `Renasceu! Agora tudo vale ${session.Progress.Multiplier()}x`, Remotes.Tone::Special)
    } else {
        Tell(player, `Precisa de ${Numbers.Short(session.Progress.RebirthCost())} moedas`, Remotes.Tone::Bad)
    }
}

<< Os mais ricos primeiro.
array<Remotes.Row> Rank(number top) {
    array<Remotes.Row> rows = {}
    for (Player player in sessions) {
        Progress.Progress progress = sessions[player].Progress
        Remotes.Row row = { name = player.Name, coins = progress.Coins, rebirths = progress.Rebirths }
        number at = 0
        while (at < len(rows) and Beats(rows[at], row)) {
            at++
        }
        insert(rows, at, row)
        if (len(rows) > top) {
            pop(rows)
        }
    }
    return rows
}

bool Beats(Remotes.Row a, Remotes.Row b) {
    return a.rebirths > b.rebirths or (a.rebirths == b.rebirths and a.coins >= b.coins)
}

void Join(Player player) {
    guard (not find(sessions, player)) else {
        return
    }
    sessions[player] = Session {}
    Tell(player, `Bem-vindo, ${player.DisplayName}!`, Remotes.Tone::Good)
}

<< Uma vez por `step`: devolve os cliques e manda a carteira de quem mudou.
void Refresh(float step) {
    for (Player player in sessions) {
        Session session = sessions[player]
        session.Clicks = Math.min(session.Clicks + Config.CLICKS_PER_SECOND * step, Config.CLICKS_PER_SECOND)
        if (session.IsDirty) {
            session.IsDirty = false
            Remotes.Wallet.Fire(player, Wire.Pack(session.Progress))
        }
    }
}

export void Start() {
    Remotes.Click.Connect(OnClick)
    Remotes.Buy.Connect(OnBuy)
    Remotes.Rebirth.Connect(OnRebirth)
    Remotes.Ranking.On(func(Player player, Remotes.Ranking ask) -> array<Remotes.Row> {
        return Rank(ask.top)
    })
    Players.PlayerAdded.Connect(Join)
    Players.PlayerRemoving.Connect(func(Player player) {
        remove(sessions, player)
    })
    for (Player player in Players.GetPlayers()) {
        Join(player)
    }
    spawn(func() {
        while (true) {
            Refresh(wait(0.1))
        }
    })
}
