<< O que é salvo de cada jogador.
!server
link "pkg:cluaupp/ProfileStore.clp" as ProfileStore
link "../shared/Itens.clp" as Itens

export def PlayerData {
    i32 Coins = 100
    string Title = "novo"
    array<Itens.Item> Items
    array<i16> Scores
    array<Itens.Spot> Path
    dictionary<number, bool> Levels
    dictionary<string, float> Speeds
    optional<string> Guild = null
    Itens.Rank Rank = Itens.Rank::Novice
    Vector3 Home = Vector3(0, 5, 0)
}

export const ProfileStore.ProfileStore<PlayerData> PLAYERS = { Name = "Players" }
