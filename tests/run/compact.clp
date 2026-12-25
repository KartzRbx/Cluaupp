<< Números com tamanho: em arrays e em value defs eles moram num buffer.
link @clpp.table as Table

array<i16> heights = { 10, -5, 32767 }
post(heights)
push(heights, 40000)
heights[0] = 70000
heights[1] += 7
heights[2]++
post(heights)
post(len(heights) .: " " .: heights[3] .: " " .: find(heights, 2))
insert(heights, 1, 99)
post(remove(heights, 0))
post(pop(heights))
sort(heights)
post(heights)
post(heights[0 .. 2])

array<u8> bytes = {}
for (number i in 0 .. 10) {
    push(bytes, i * 30)
}
number sum = 0
for (u8 b in bytes) {
    if (b == 30) {
        continue
    }
    sum += b
}
post(sum)
post(bytes)

array<i8> tiny = { 127, -128 }
tiny[0]++
tiny[1]--
post(tiny)
array<u16> wide = { 65535 }
wide[0] += 2
post(wide)
array<i32> big = { 2147483647 }
big[0] += 1
post(big)
array<u32> ids = { 4294967295 }
post(ids[0])
array<f32> weights = { 0.1, 0.5, 2.0 }
weights[2] = 0.3
post(weights)
post(weights[0])

u8 level = 250
level += 10
post(level)
i16 Clamp(i16 value) {
    if (value > 100) {
        return 100
    }
    return value
}
post(Clamp(300i16))

<< Um value def só com campos compactos.
value def Cell {
    u8 Kind
    i16 Height
    bool IsSolid

    number Score() {
        return @Kind + @Height
    }
}
array<Cell> cells = {}
push(cells, Cell { Kind = 1, Height = -300, IsSolid = true })
push(cells, Cell { Kind = 2, Height = 500 })
cells[1] = Cell { Kind = 7, Height = 12, IsSolid = cells[0].IsSolid }
post(cells[0].Height .: " " .: cells[1].Kind .: " " .: cells[1].IsSolid)
for (Cell c in cells) {
    post(c.Score())
}
post(cells[0] == Cell { Kind = 1, Height = -300, IsSolid = true })
post(len(cells))

<< Um código genérico recebe os dois tipos de array.
template<typename T> T Last(array<T> items) {
    return items[len(items) - 1]
}
template<typename T> void AddTwice(array<T> items, T value) {
    push(items, value)
    push(items, value)
}
post(Last(bytes))
post(Last({ "a", "b" }))
AddTwice(tiny, 5i8)
post(tiny)

def Chunk {
    array<u8> Blocks = {}
    array<array<i16>> Rows = {}
}
Chunk chunk = {}
push(chunk.Blocks, 3)
array<i16> row = { 1, 2 }
push(chunk.Rows, row)
chunk.Rows[0][1] = 9
post(chunk.Blocks .: " " .: chunk.Rows)

freeze(row)
post(isfreeze(row))

<< Arredondar para f32 e f16: empates vão para o par, o que passa do maior vira
<< infinito e o que é pequeno demais vira 0.
array<float> hard = { 16777217.0, 16777219.0, 65519.0, 65520.0, 0.00000001, 0.00006, 2049.0, 2051.0, -2049.0, 0.1 }
for (float value in hard) {
    f32 single = value
    f16 half = value
    float wideSingle = single
    float wideHalf = half
    post((wideSingle == value) .: " " .: (wideSingle - value) .: " " .: (wideHalf - value))
}
array<number> repeated = { 3, 1, 3, 2, 1 }
post(repeated[1 .. 4])

<< As funções prontas recebem uma tabela comum.
array<i16> mixed = { 3, -1, 2 }
post(Table.sorted(mixed))
post(Table.sum(mixed))
