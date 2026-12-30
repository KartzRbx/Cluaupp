!server
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2

def Tree {
    optional<Tree> Left = null
    Part Body
    func<void> Act
    dictionary<bool, number> Flags
}

enum class Rank { Bronze, Silver }

def Save {
    number Coins
    Rank Best
}

DataServiceV2.ProfileStore<Tree> trees = { Name = "x" }
DataServiceV2.ProfileStore<number> numbers = { Name = "y" }
DataServiceV2.ProfileStore<Save> saves = { Name = "z" }
