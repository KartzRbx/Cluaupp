<< As regras do jogo de examples/arena, sem o Roblox: inventário, combate e a
<< máquina da partida dão o mesmo resultado na CL++ e no Luau.
link "../../examples/arena/src/shared/Items.clp" as Items
link "../../examples/arena/src/shared/Inventory.clp" as Inventory
link "../../examples/arena/src/shared/Combat.clp" as Combat
link "../../examples/arena/src/shared/Rounds.clp" as Rounds
link "../../examples/arena/src/shared/Lists.clp" as Lists

<< ------------------------------------------------------------ itens

for (string id in { "sword", "bomb", "potion", "bone" }) {
    post(Items.Describe(Items.Get(id)))
}
post(Items.Find("nada") == null)
try {
    Items.Get("nada")
} catch (Items.UnknownItem e) {
    post("item desconhecido: " .: e.Id)
}
post(Items.Get("bomb").Kind)

<< ------------------------------------------------------------ inventário

Inventory.Inventory bag = { MaxSlots = 3 }
array<string> changes = {}
bag.OnChange = func(string item, number count) -> void {
    push(changes, `${item}=${count}`)
}
post(bag.Describe())
bag.Add("potion", 14)
post(bag.Describe() .: " cabem " .: bag.Room("potion"))
bag.Add("sword", 1)
try {
    bag.Add("bomb", 1)
} catch (Inventory.InventoryFull full) {
    post(`cheio: ${full.Missing} de ${full.Item}`)
}
post(bag.Move(0, 1) .: " " .: bag.Describe())
post(bag.Move(0, 2) .: " " .: bag.Describe())
post(bag.Move(0, 9))
post(bag.Take("potion", 12) .: " " .: bag.Describe())
post(bag.Take("potion", 12) .: " " .: bag.Has("sword", 1))
post(changes)

<< ------------------------------------------------------------ combate

def Dummy:Combat.Fighter {
    array<string> Log

    void OnHurt(number damage) {
        push(@Log, `-${damage}`)
    }

    void OnDeath(Combat.Death death) {
        push(@Log, `${death.Killer} derrotou ${death.Victim} com ajuda de ${death.Assists}`)
    }
}

Dummy slime = { Name = "Slime", Health = 60, MaxHealth = 60, Armor = 3 }
post(slime.TakeDamage(Combat.Hit { Source = "Ana", Damage = 15, Critical = 1.5 }))
slime.Apply(Combat.Effect::Shield(10), "Bia", 0.0, 5.0)
slime.Apply(Combat.Effect::Burn(4), "Bia", 0.0, 2.0)
slime.Apply(Combat.Effect::Slow(0.5), "Bia", 0.0, 1.0)
post(slime.TakeDamage(Combat.Hit { Source = "Ana", Damage = 8 }))
post(slime.Effects)
post(slime.SpeedFactor())
for (number i in 1 .. 6) {
    slime.Step(i * 0.5)
}
post(slime.Health .: " " .: slime.SpeedFactor() .: " " .: len(slime.Effects))
slime.Apply(Combat.Effect::Stun, "Bia", 3.0, 1.0)
post(slime.SpeedFactor())
slime.TakeDamage(Combat.Hit { Source = "Caio", Damage = 1 })
slime.TakeDamage(Combat.Hit { Source = "Bia", Damage = 100 })
post(slime.TakeDamage(Combat.Hit { Source = "Bia", Damage = 100 }))
slime.Heal(50)
post(slime.IsAlive() .: " " .: slime.Health)
post(slime.LastHits)
for (string line in slime.Log) {
    post(line)
}
slime.Revive()
post(slime.Health .: " " .: len(slime.LastHits) .: " " .: len(slime.DamageBy))

Combat.Cooldowns timers = {}
post(timers.Use("soco", 1.0, 0.5) .: " " .: timers.Use("soco", 1.25, 0.5) .: " " .: timers.Left("soco", 1.25) .: " " .: timers.Use("soco", 1.5, 0.5))
post(timers.Left("chute", 0.0))
for (number step in 0 .. 6) {
    post(Combat.Falloff(40, step * 2.5, 12.0))
}
Dummy bat = { Name = "Morcego", Health = 5 }
post(Combat.HitAll({ slime, bat }, Combat.Hit { Source = "Ana", Damage = 9 }))

array<Dummy> pack = { slime, bat }
optional<Dummy> strongest = Lists.Best(pack, func(Dummy d) -> float { return d.Health * 1.0 })
if (strongest != null) {
    post(strongest.Name)
}
post(len(Lists.Where(pack, func(Dummy d) -> bool { return d.IsAlive() })))
post(Lists.First({ 4, 9, 12 }, func(number n) -> bool { return n > 5 }))

<< ------------------------------------------------------------ partida

Rounds.RoundMachine round = {}
round.OnChange(func(Rounds.Phase phase) -> void {
    post("  -> " .: phase)
})
void At(float now, number players, number alive, number enemies) {
    round.Step(now, players, alive, enemies)
    post(now .: " " .: Rounds.Label(round.Current, now))
}
At(0.0, 1, 1, 0)
At(1.0, 2, 2, 0)
At(2.0, 1, 1, 0)
At(3.0, 2, 2, 0)
At(3.0, 2, 2, 0)
At(8.0, 2, 2, 3)
At(35.5, 2, 2, 0)
At(98.0, 2, 2, 1)
At(104.0, 2, 2, 0)
At(105.0, 3, 3, 0)
At(110.0, 3, 3, 0)
At(111.0, 3, 0, 4)
post(round.RoundsPlayed)
post(Rounds.Label(Rounds.Phase::Ending(Rounds.Outcome::Victory("Ana"), 1.0), 0.0))
for (number wave in 0 .. 6) {
    post(Rounds.WaveSize(wave))
}
