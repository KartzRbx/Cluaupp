<< Arrays compactos com a biblioteca padrão, value defs e campos.
link @clpp.math as Math
link @clpp.table as Table
link @clpp.text as Text
link @clpp.random as Random
array<i16> h = { 3, 1, 2 }
post(Table.sum(h) .: " " .: Table.max(h) .: " " .: Table.min(h))
post(Table.sorted(h))
post(Table.contains(h, 2))
array<i16> filled = Table.fill(4, -1)
post(filled)
array<u8> joined = Table.concat({ 1, 2 }, { 3 })
post(joined)
post(Table.isEmpty(h))
array<i16> rev = Table.reverse(h)
post(rev)
for (i16 x in Table.slice(h, 1, 3)) { post(x) }
value def Cell { i16 X
  i16 Y
  bool On }
array<Cell> cells = { Cell { X = 1, Y = 2, On = true }, Cell { X = 3 } }
cells[1] = cells[0]
cells[0] = Cell { X = 7, Y = 7 }
post(cells[1].X .: " " .: cells[1].On .: " " .: cells[0].X)
for (Cell c in cells) { post(c.X .: c.On) }
array<Cell> copy = cells
push(copy, cells[0])
post(len(cells) .: " " .: (cells[2] == cells[0]))
array<bool> flags = { true, false }
post(flags)
array<Cell> mine = {}
for (number i in 0 .. 3) { push(mine, Cell { X = i }) }
post(remove(mine, 1).X .: pop(mine).X .: len(mine))
sort(h)
post(h)
post(find(h, 3) .: find(cells, Cell { X = 1, Y = 2, On = true }))
number calls = 0
number Next() { calls += 1
  return 0 }
h[Next()] += 5
post(h)
def Holder { array<u8> Data = {}
  array<array<u8>> Rows = {} }
Holder one = {}
push(one.Data, 5)
push(one.Rows, one.Data)
one.Rows[0][0] = 200
one.Data[0] += 1
post(one.Data .: len(one.Rows[0]))
dictionary<string, array<u8>> byName = { a = { 1, 2 } }
byName["b"] = { 3 }
push(byName["a"], 4)
post(byName["a"] .: byName["b"][0])
array<u8> Make(number n) { array<u8> r = {}
  for (number i in 0 .. n) { push(r, i * i) }
  return r }
post(Make(5)[3] .: " " .: len(Make(3)))
template<T> T Last(array<T> xs) { return xs[len(xs) - 1] }
post(Last(h) .: Last(cells).X)
array<u8> slice = Make(6)[2 .. 4]
post(slice)
optional<array<u8>> maybe = null
maybe = Make(2)
if (maybe != null) { post(maybe[1]) }
