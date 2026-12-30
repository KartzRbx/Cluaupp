<< Um jogador que está no jogo: os dados salvos, o que vale só agora e a
<< limpeza de tudo isso quando ele sai.
!server
!as Sessions
link @roblox.Players as Players
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2
link "pkg:cluaupp/Janitor.clp" as Janitor
link "pkg:cluaupp/Signal.clp" as Signal
link "../shared/Progress.clp" as Progress
link "../shared/Ranking.clp" as Ranking
link "../shared/Remotes.flare" as Remotes
link "./Store.clp" as Store
link "./Vip.clp" as Vip

const number RANKING_SIZE = 10
const float VIP_MULTIPLIER = 1.5

<< O efeito de uma poção.
def Boost {
    float Multiplier
    float EndsAt
}

export def Session {
    Player Owner
    DataServiceV2.Profile<Progress.PlayerData> Profile
    Janitor.Janitor Cleaner = {}
    << Quando o próximo golpe vale.
    float ReadyAt
    << Quanto ganhou nesta corrida.
    number RushCoins
    bool IsVip
    optional<Boost> Boost = null

    Progress.PlayerData Data() {
        return @Profile.Data
    }

    Ranking.Score Score(number coins) {
        return Ranking.Score { UserId = @Owner.UserId, Name = @Owner.DisplayName, Coins = coins }
    }

    << Quanto cada moeda rende agora: VIP e poção.
    float Multiplier(float now) {
        float total = @IsVip ? VIP_MULTIPLIER : 1.0
        if (@Boost != null and now < @Boost.EndsAt) {
            total *= @Boost.Multiplier
        }
        return total
    }

    void StartBoost(float multiplier, float seconds, float now) {
        @Boost = Boost { Multiplier = multiplier, EndsAt = now + seconds }
        << Com o mesmo índice, uma poção nova cancela o aviso da anterior.
        @Cleaner.Add(delay(seconds, func() {
            @Boost = null
            @Tell("O efeito da poção acabou", Remotes.Tone::Bad)
            @Refresh()
        }), true, "Boost")
    }

    void Tell(string text, Remotes.Tone tone) {
        Remotes.Notice.Fire(@Owner, { text = text, tone = tone })
    }

    << Manda ao cliente tudo que ele mostra.
    void Refresh() {
        Progress.PlayerData data = @Data()
        array<Remotes.PetView> pets = {}
        for (Progress.Pet pet in data.Pets) {
            push(pets, Remotes.PetView { id = pet.Id, level = pet.Level, equipped = pet.IsEquipped })
        }
        array<Remotes.Level> levels = {}
        for (Remotes.Upgrade upgrade in data.Levels) {
            push(levels, Remotes.Level { upgrade = upgrade, level = data.Levels[upgrade] })
        }
        Remotes.WalletChanged.Fire(@Owner, {
            coins = data.Coins,
            pickaxe = data.Pickaxe,
            items = data.Items,
            pets = pets,
            levels = levels,
            boost = @Boost != null ? @Boost.Multiplier : null
        })
    }
}

dictionary<Player, Session> sessions = {}

<< Alguém entrou, saiu ou ganhou moedas.
export const Signal.Event Changed = {}

export optional<Session> Get(Player player) {
    return find(sessions, player) ? sessions[player] : null
}

export array<Session> All() {
    array<Session> all = {}
    for (Player player in sessions) {
        push(all, sessions[player])
    }
    return all
}

export void Open(Player player) {
    auto profile = Store.PlayerStore.StartSessionAsync("Player_" .: player.UserId, {
        Cancel = func() -> bool {
            return player.Parent != Players
        }
    })
    if (profile == null) {
        player.Kick("Não deu para carregar seus dados. Entre de novo.")
        return
    }
    profile.AddUserId(player.UserId)
    << Saiu enquanto os dados carregavam.
    if (player.Parent != Players) {
        profile.EndSession()
        return
    }
    Session session = Session { Owner = player, Profile = profile }
    sessions[player] = session
    session.Cleaner.Add(profile.OnSessionEnd.Connect(func() {
        remove(sessions, player)
        session.Cleaner.Destroy()
        player.Kick("Seus dados foram abertos em outro servidor.")
        Changed.Fire()
    }), "Disconnect", null)
    session.Cleaner.Add(Vip.Check(player).andThen(func(bool isVip) {
        session.IsVip = isVip
        if (isVip) {
            session.Tell("VIP: suas moedas valem 1.5x", Remotes.Tone::Special)
        }
    }), "cancel", null)
    session.Refresh()
    Changed.Fire()
}

export void Close(Player player) {
    optional<Session> session = Get(player)
    if (session != null) {
        session.Profile.EndSession()
    }
}

<< Os primeiros por moedas ganhas desde sempre.
export array<Ranking.Score> Richest() {
    array<Ranking.Score> scores = {}
    for (Session session in All()) {
        push(scores, session.Score(session.Data().Earned))
    }
    Ranking.Order(scores)
    while (len(scores) > RANKING_SIZE) {
        pop(scores)
    }
    return scores
}

<< Quem está na frente na corrida, sem contar quem não minerou.
export array<Ranking.Score> RushWinners() {
    array<Ranking.Score> scores = {}
    for (Session session in All()) {
        if (session.RushCoins > 0) {
            push(scores, session.Score(session.RushCoins))
        }
    }
    return Ranking.Leaders(scores)
}
