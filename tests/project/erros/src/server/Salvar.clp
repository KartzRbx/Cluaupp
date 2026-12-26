!server
link "pkg:cluaupp/ProfileStore.clp" as ProfileStore

def Tree {
    optional<Tree> Left = null
    Part Body
    func<void> Act
    dictionary<bool, number> Flags
}

ProfileStore.ProfileStore<Tree> trees = { Name = "x" }
ProfileStore.ProfileStore<number> numbers = { Name = "y" }
