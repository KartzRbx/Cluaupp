<< Uma lista que pode ter null: no Luau um nil no meio de uma tabela não conta.
link @clpp.table as Table

def Item { string Name }
enum class Gem { Red, Blue(number size) }
def Bag {
    array<optional<Item>> Slots
    array<optional<i16>> Small = { 1, null, 3 }
    void Each() {
        for (optional<Item> slot in @Slots) {
            post(slot == null ? "-" : slot.Name)
        }
        for (number i in 0 .. len(@Slots)) {
            optional<Item> slot = @Slots[i]
            if (slot == null) { continue }
            post(`${i}: ${slot.Name}`)
        }
    }
}
Bag bag = {}
for (number _ in 0 .. 4) { push(bag.Slots, null) }
post(len(bag.Slots))
bag.Slots[2] = Item { Name = "Espada" }
bag.Each()
post(find(bag.Slots, null))
bag.Slots[find(bag.Slots, null)] = Item { Name = "Arco" }
bag.Each()
post(bag.Small)
bag.Small[1] = 7
bag.Small[0] = null
post(bag.Small)

array<optional<string>> names = { "a", null, "c", null }
post(names)
post(len(names))
for (optional<string> name in names) {
    post(name != null ? name : "vazio")
}
insert(names, 1, null)
insert(names, 0, "z")
post(names)
post(remove(names, 2))
post(names)
post(pop(names))
post(names)
push(names, "fim")
post(names[1 .. 4])
array<optional<string>> copy = Table.copy(names)
copy[0] = null
post(names[0])
post(copy)
post(Table.contains(names, null))
post(Table.indexOf(names, "c"))
post(Table.isEmpty(names))
post(Table.copy(names))
array<optional<Gem>> gems = { Gem::Red, null, Gem::Blue(3) }
post(gems)
post(find(gems, Gem::Blue(3)))
array<optional<number>> filled = Table.fill(3, null)
post(len(filled))
filled[1] = 5
post(filled)
filled[1] = null
post(filled)

template<T> number Count(array<T> list) {
    number total = 0
    for (T item in list) { total++ }
    return total
}
template<T> void Swap(array<T> list, number a, number b) {
    T saved = list[a]
    list[a] = list[b]
    list[b] = saved
}
post(Count(names))
Swap(names, 0, 1)
post(names)
for (optional<string> name in names) {
    if (name == null) { push(names, "novo") }
}
post(names)
array<array<optional<number>>> grid = { { null, 1 }, { 2, null } }
grid[0][0] = 9
grid[1][1] = null
post(grid)
post(len(grid[1]))
array<optional<number>> empty = {}
post(empty)
array<optional<number>> other = { null }
post(other == empty)
array<i16> small = { 1, 2 }
for (i16 n in small) {
    n += 1
    post(n)
}
post(small)
