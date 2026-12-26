!server
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2

def Tree {
    optional<Tree> Left = null
    Part Body
    func<void> Act
    dictionary<bool, number> Flags
}

DataServiceV2.ProfileStore<Tree> trees = { Name = "x" }
DataServiceV2.ProfileStore<number> numbers = { Name = "y" }
