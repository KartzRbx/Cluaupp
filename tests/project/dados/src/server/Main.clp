!server
link "pkg:cluaupp/Keep.clp" as Keep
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
    return out .: ", casa " .: data.Home.Y
}

Dados.PLAYERS.Loaded.Connect(func(Keep.Profile<Dados.PlayerData> profile) {
    post(profile.Owner.Name .: " abriu: " .: Describe(profile.Data))
    Dados.PlayerData data = profile.Data
    data.Coins += 50
    push(data.Items, Itens.Item { Name = "espada", Power = 300 })
    push(data.Scores, -7)
    push(data.Path, Itens.Spot { X = 3, Y = -4 })
    data.Levels[7] = true
    data.Speeds["run"] = 1.5
    data.Guild = "Lobos"
    data.Rank = Itens.Rank::Hero("Rei", 5)
    data.Home = Vector3(1, 9, 2)
})
Dados.PLAYERS.Leaving.Connect(func(Keep.Profile<Dados.PlayerData> profile) {
    post(profile.Owner.Name .: " saindo com " .: profile.Data.Coins)
    profile.Data.Title = "visto"
})
Dados.PLAYERS.Start()
