<< Funções e defs genéricos com listas de u8 e listas que podem ter null.
template<T> array<T> Where(array<T> list, func<T, bool> test) {
    array<T> out = {}
    for (T item in list) {
        if (test(item)) { push(out, item) }
    }
    return out
}
template<T> T First(array<T> list) { return list[0] }
array<u8> bytes = { 1, 200, 3 }
array<u8> big = Where(bytes, func(u8 b) -> bool { return b > 2 })
push(big, 7)
post(big)
post(First(big))
array<optional<string>> names = { null, "a", null }
array<optional<string>> only = Where(names, func(optional<string> n) -> bool { return n != null })
push(only, null)
Names again = only
post(again)
post(len(only))
array<optional<string>> nulls = Where(names, func(optional<string> n) -> bool { return n == null })
post(len(nulls))
dictionary<string, array<optional<number>>> grid = { ["a"] = { null, 2 } }
push(grid["a"], null)
post(len(grid["a"]))
grid["a"][0] = 4
post(grid["a"])
def Names = array<optional<string>>

def Pool<T> {
    array<optional<T>> Slots
    number Put(T item) {
        number free = find(@Slots, null)
        if (free < 0) { 
 push(@Slots, item)
 return len(@Slots) - 1
 }
        @Slots[free] = item
        return free
    }
}
Pool<string> pool = {}
pool.Put("x")
pool.Put("y")
pool.Slots[0] = null
post(pool.Put("z"))
post(pool.Slots)
array<optional<number>> Make(number n) {
    array<optional<number>> made = {}
    for (number i in 0 .. n) { push(made, i % 2 == 0 ? null : i) }
    return made
}
post(Make(4))
number best = 0
for (optional<number> v in Make(4)) { if (v != null and v > best) { best = v } }
post(best)
post(big[0])
post(len(big))
def Box<T> {
    array<T> Items
    array<T> All() { return @Items }
    number Count() { return len(@Items) }
    void Add(T item) { push(@Items, item) }
}
Box<u8> box = {}
box.Add(9)
array<u8> inside = box.All()
post(inside[0])
Box<optional<number>> holes = {}
holes.Add(null)
holes.Add(3)
post(holes.Count())
