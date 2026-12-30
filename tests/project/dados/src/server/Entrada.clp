!server
link @roblox.Players as Players
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2
link "../shared/Itens.clp" as Itens
link "./Dados.clp" as Dados

string Describe(Dados.PlayerData data) {
    string out = data.Coins .: " moedas, " .: data.Title .: ", " .: len(data.Items) .: " itens"
    for (Itens.Item item in data.Items) {
        out = out .: " " .: item.Name .: ":" .: item.Power
    }
    out = out .: ", pontos " .: data.Scores .: ", caminho " .: len(data.Path)
    for (Itens.Spot spot in data.Path) {
        out = out .: " " .: spot.X .: "/" .: spot.Y
    }
    match (data.Rank) {
        Itens.Rank::Novice => out = out .: ", novato"
        Itens.Rank::Hero(title, stars) => out = out .: ", " .: title .: " " .: stars
    }
    optional<string> guild = data.Guild
    if (guild != null) {
        out = out .: ", guilda " .: guild
    }
    if (find(data.Levels, 7)) {
        out = out .: ", fase 7"
    }
    if (find(data.Runes, Itens.Element::Fire)) {
        out = out .: ", runas de fogo " .: data.Runes[Itens.Element::Fire]
    }
    return out .: ", casa " .: data.Home.Y
}

<< O jeito de usar do tutorial do ProfileStore.
export dictionary<number, DataServiceV2.Profile<Dados.PlayerData>> Profiles = {}

void OnPlayerAdded(Player player) {
    auto profile = Dados.PLAYERS.StartSessionAsync("Player_" .: player.UserId, {
        Cancel = func() -> bool {
            return player.Parent != Players
        }
    })
    if (profile == null) {
        player.Kick("Não deu para carregar seus dados. Entre de novo em um minuto.")
        return
    }
    profile.AddUserId(player.UserId)
    profile.Reconcile()
    profile.OnLastSave.Connect(func(string reason) -> void {
        post(player.Name .: " saindo com " .: profile.Data.Coins .: " (" .: reason .: ")")
        profile.Data.Title = "visto"
    })
    profile.OnSessionEnd.Connect(func() -> void {
        remove(Profiles, player.UserId)
        player.Kick("Seus dados foram abertos em outro servidor.")
    })
    Profiles[player.UserId] = profile
    post(player.Name .: " abriu: " .: Describe(profile.Data))
    Dados.PlayerData data = profile.Data
    data.Coins += 50
    push(data.Items, Itens.Item { Name = "espada", Power = 300 })
    push(data.Scores, -7)
    push(data.Path, Itens.Spot { X = 3, Y = -4 })
    data.Levels[7] = true
    data.Speeds["run"] = 1.5
    data.Runes[Itens.Element::Fire] = 2
    data.Guild = "Lobos"
    data.Rank = Itens.Rank::Hero("Rei", 5)
    data.Home = Vector3(1, 9, 2)
}

export void Start() {
    Players.PlayerAdded.Connect(OnPlayerAdded)
    Players.PlayerRemoving.Connect(func(Player player) {
        if (find(Profiles, player.UserId)) {
            Profiles[player.UserId].EndSession()
        }
    })
    for (Player player in Players.GetPlayers()) {
        spawn(OnPlayerAdded, player)
    }
}
