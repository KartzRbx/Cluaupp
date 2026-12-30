<< Liga tudo: jogadores, loja, pedras e a corrida do ouro.
!server
link @roblox.Players as Players
link @clpp.math as Math
link @clpp.text as Text
link @clpp.time as Time
link "../shared/Ranking.clp" as Ranking
link "../shared/Remotes.flare" as Remotes
link "../shared/Rounds.clp" as Rounds
link "./Rocks.clp" as Rocks
link "./Sessions.clp" as Sessions
link "./Shop.clp" as Shop

const float STEP = 0.1
const number RUSH_PRIZE = 100

Rounds.RoundMachine round = {}
<< O placar vai no máximo uma vez por passo, por mais golpes que tenha.
bool isRankingOld = false

Remotes.RoundChanged Describe(Rounds.Phase phase) {
    Remotes.PhaseName name = Remotes.PhaseName::Waiting
    match (phase) {
        Rounds.Phase::Waiting => name = Remotes.PhaseName::Waiting
        Rounds.Phase::Countdown => name = Remotes.PhaseName::Countdown
        Rounds.Phase::Rush => name = Remotes.PhaseName::Rush
        Rounds.Phase::Results => name = Remotes.PhaseName::Results
    }
    return { phase = name, seconds = Math.max(0.0, round.Remaining(Time.clock())) }
}

<< Num empate, os dois ganham o prêmio.
void Announce(array<Ranking.Score> winners) {
    array<number> ids = {}
    array<string> names = {}
    for (Ranking.Score score in winners) {
        push(ids, score.UserId)
        push(names, score.Name)
    }
    for (Sessions.Session session in Sessions.All()) {
        if (len(winners) == 0) {
            session.Tell("Ninguém minerou na corrida do ouro", Remotes.Tone::Bad)
        } else if (find(ids, session.Owner.UserId) >= 0) {
            session.Data().Earn(RUSH_PRIZE)
            session.Tell(`Você venceu a corrida do ouro: +${RUSH_PRIZE} moedas!`, Remotes.Tone::Special)
            session.Refresh()
        } else {
            session.Tell(`Corrida do ouro: ${Text.join(names, " e ")} em primeiro`, Remotes.Tone::Good)
        }
    }
}

round.Changed.Connect(func(Rounds.Phase phase) {
    Remotes.RoundChanged.FireAll(Describe(phase))
    match (phase) {
        Rounds.Phase::Rush => {
            for (Sessions.Session session in Sessions.All()) {
                session.RushCoins = 0
            }
            Rocks.StartRush(Rounds.RUSH_MULTIPLIER)
        }
        Rounds.Phase::Results(winners, _) => {
            Rocks.EndRush()
            Announce(winners)
        }
        << Todos saíram no meio da corrida.
        Rounds.Phase::Waiting => Rocks.EndRush()
        _ => {}
    }
})

void SendRanking() {
    array<Remotes.Row> rows = {}
    for (Ranking.Score score in Sessions.Richest()) {
        push(rows, Remotes.Row { place = score.Place, name = score.Name, coins = score.Coins })
    }
    Remotes.RankingChanged.FireAll({ rows = rows })
}

void OnPlayer(Player player) {
    Remotes.RoundChanged.Fire(player, Describe(round.Current))
    Sessions.Open(player)
}

Rocks.Build()
Shop.Start()
Sessions.Changed.Connect(func() {
    isRankingOld = true
})
Remotes.Mine.Connect(func(Player player, Remotes.Mine ask) {
    optional<Sessions.Session> session = Sessions.Get(player)
    if (session != null) {
        Rocks.Hit(session, ask.rock, Time.clock())
    }
})

Players.PlayerAdded.Connect(OnPlayer)
Players.PlayerRemoving.Connect(Sessions.Close)
for (Player player in Players.GetPlayers()) {
    spawn(OnPlayer, player)
}

spawn(func() {
    while (true) {
        wait(STEP)
        round.Step(Time.clock(), len(Sessions.All()), Sessions.RushWinners)
        if (isRankingOld) {
            isRankingOld = false
            SendRanking()
        }
    }
})
