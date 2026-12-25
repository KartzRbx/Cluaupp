<< Liga tudo: jogadores, remotes e o laço da partida.
!server
link @roblox.Players as Players
link @clpp.time as Time
link "../shared/Rounds.clp" as Rounds
link "../shared/Remotes.flare" as Remotes
link "./Enemies.clp" as Enemies
link "./Sessions.clp" as Sessions
link "./Shop.clp" as Shop
link "./Weapons.clp" as Weapons

const float STEP = 0.1

Rounds.RoundMachine round = {}

Remotes.PhaseName NameOf(Rounds.Phase phase) {
    match (phase) {
        Rounds.Phase::Waiting => return Remotes.PhaseName::Waiting
        Rounds.Phase::Countdown => return Remotes.PhaseName::Countdown
        Rounds.Phase::Playing => return Remotes.PhaseName::Playing
        Rounds.Phase::Ending => return Remotes.PhaseName::Ending
    }
    return Remotes.PhaseName::Waiting
}

round.OnChange(func(Rounds.Phase phase) -> void {
    Remotes.RoundChanged.FireAll(Remotes.RoundChanged { phase = NameOf(phase), text = Rounds.Label(phase, Time.clock()) })
})

round.OnChange(func(Rounds.Phase phase) -> void {
    match (phase) {
        Rounds.Phase::Countdown => {
            for (Sessions.Session session in Sessions.All()) {
                session.Revive()
            }
        }
        Rounds.Phase::Playing(_, wave) => Enemies.SpawnWave(Rounds.WaveSize(wave), wave)
        Rounds.Phase::Ending => Enemies.Clear()
        _ => {}
    }
})

void OnPlayer(Player player) {
    Sessions.Open(player)
    post(player.Name .: " entrou")
}

Players.PlayerAdded.Connect(OnPlayer)
for (Player player in Players.GetPlayers()) {
    spawn(OnPlayer, player)
}
Players.PlayerRemoving.Connect(Sessions.Close)

Remotes.Attack.Connect(func(Player player, Remotes.Attack ask) {
    optional<Sessions.Session> session = Sessions.Get(player)
    if (session != null) {
        Weapons.Attack(session, ask.direction, Time.clock())
    }
})

Remotes.UseItem.Connect(func(Player player, Remotes.UseItem ask) {
    optional<Sessions.Session> session = Sessions.Get(player)
    if (session != null) {
        Weapons.Use(session, ask.item, ask.at, Time.clock())
    }
})

Remotes.MoveSlot.Connect(func(Player player, Remotes.MoveSlot ask) {
    optional<Sessions.Session> session = Sessions.Get(player)
    guard (session) else {
        return
    }
    session.Bag.Move(ask.from, ask.to)
})

Remotes.Buy.On(func(Player player, Remotes.Buy ask) -> string {
    optional<Sessions.Session> session = Sessions.Get(player)
    guard (session) else {
        return "Espere entrar na partida"
    }
    return Shop.Buy(session, ask.item, ask.amount)
})

spawn(func() {
    while (true) {
        wait(STEP)
        float now = Time.clock()
        for (Sessions.Session session in Sessions.All()) {
            session.Step(now)
            session.Refresh()
        }
        Enemies.Step(now)
        round.Step(now, len(Players.GetPlayers()), Sessions.Alive(), len(Enemies.Living()))
    }
})
