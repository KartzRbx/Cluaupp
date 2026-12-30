<< O que é salvo de cada jogador.
!server
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2
link "../shared/Itens.clp" as Itens

export def PlayerData {
    i32 Coins = 100
    string Title = "novo"
    array<Itens.Item> Items
    array<i16> Scores
    array<Itens.Spot> Path
    dictionary<number, bool> Levels
    dictionary<string, float> Speeds
    dictionary<Itens.Element, u8> Runes
    optional<string> Guild = null
    Itens.Rank Rank = Itens.Rank::Novice
    Vector3 Home = Vector3(0, 5, 0)
}

export const DataServiceV2.ProfileStore<PlayerData> PLAYERS = { Name = "Players" }
