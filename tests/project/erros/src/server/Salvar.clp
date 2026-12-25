!server
link "pkg:cluaupp/Keep.clp" as Keep

def Tree {
    optional<Tree> Left = null
    Part Body
    func<void> Act
    dictionary<bool, number> Flags
}

Keep.Store<Tree> trees = { Name = "x" }
Keep.Store<number> numbers = { Name = "y" }
