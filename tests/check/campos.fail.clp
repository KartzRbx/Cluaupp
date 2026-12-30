<< Os campos de um `{ ... }` onde se espera um def, em qualquer lugar.
!server
link "./contrato_ok.flare" as Remotes
link "./lib/Itens.clp" as Itens

enum class Mood { Calm, Angry }

def Stats {
    number Hp
    Mood Mood = Mood::Calm
    optional<string> Title = null

    void Copy(Stats other) {
        @Hp = other.Hp
    }
}

def Boss:Stats {
    array<Stats> Minions
}

void Show(Stats stats) {
    post(stats.Hp)
}

Stats a = { Hp = 1, Mood = Mood::Angry, Title = "Rei" }
Boss b = { Hp = 1, Title = null, Minions = { a, { Hp = 2 } } }
Stats c = { Hpp = 1 } << expect: has no field 'Hpp'
Show({ Hpp = 1 }) << expect: Stats não tem o campo 'Hpp'
Show({ Hp = "muita" }) << expect: o campo Hp de Stats é number, veio string
Show({ Mood = 3 }) << expect: o campo Mood de Stats é Mood, veio number
Show({ Title = 3 }) << expect: o campo Title de Stats é optional<string>, veio number
a.Copy({ Hpp = 1 }) << expect: Stats não tem o campo 'Hpp'

array<Stats> all = { a, { Hpp = 1 } } << expect: Stats não tem o campo 'Hpp'
push(all, { Hp = 1 })
push(all, b)
push(all, { Hpp = 1 }) << expect: Stats não tem o campo 'Hpp'
array<Itens.Item> items = { { Nome = "x" } } << expect: Item não tem o campo 'Nome'

Stats Make() {
    return { Hpp = 1 } << expect: Stats não tem o campo 'Hpp'
}

void Tell(any loose) {
    Remotes.Notice.FireAll({ text = "oi" })
    Remotes.Notice.FireAll({ text = loose })
    Remotes.Notice.FireAll({ txt = "oi" }) << expect: Notice não tem o campo 'txt'
    Remotes.Notice.FireAll({ text = 5 }) << expect: o campo text de Notice é string, veio number
    Remotes.Notice.FireAll(Remotes.Notice { text = 5 }) << expect: o campo text de Notice é string, veio number
}
