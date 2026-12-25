<< Value defs que viram variáveis soltas, e cada caso em que a tabela fica.
link @clpp.math as Math
link @clpp.text as Text

const number SIDE = 10
const number ZERO = 0

value def Cell {
    i16 X
    i16 Y = 7

    Cell operator +(Cell other) {
        return Cell { X = @X + other.X, Y = @Y + other.Y }
    }

    Cell operator -(Cell other) {
        return Cell { X = @X - other.X, Y = @Y - other.Y }
    }

    number Distance(Cell other) {
        return Math.abs(@X - other.X) + Math.abs(@Y - other.Y)
    }

    Cell Turned() {
        return Cell { X = -@Y, Y = @X }
    }

    Cell Same() {
        return @this
    }

    number Loud() {
        post("Loud " .: @X)
        return @X
    }
}

value def Tag {
    string Name
    optional<string> Note
    array<number> Marks = {}
    bool On
}

value def Wide {
    number A
    number B
    number C
    number D
    number E
}

value def Half {
    float V
}

def Holder {
    optional<Cell> Kept = null
    any Loose = null
}

number calls = 0

number Next(number n) {
    calls++
    post("Next " .: n)
    return n
}

<< Usa o parâmetro duas vezes: o argumento só pode rodar uma.
Cell At(number index) {
    return Cell { X = index % SIDE, Y = index / SIDE }
}

<< Um `float` que recebe um número inteiro: a divisão continua de float.
Half HalfOf(float v) {
    return Half { V = v / 2 }
}

Cell Make(number x, number y) {
    return Cell { X = x, Y = y }
}

number Index(Cell cell) {
    return cell.Y * SIDE + cell.X
}

bool Has(Cell cell) {
    return cell.X >= 0 and cell.Y >= 0 and cell.X < SIDE and cell.Y < SIDE
}

number SideTimes(Cell cell) {
    return cell.X * SIDE
}

<< ------------------------------------------------- viram variáveis

void Reads() {
    Cell a = Cell { X = 3 }
    post(a.X .: " " .: a.Y)
    Cell b = a + Cell { X = 1, Y = 1 }
    post(b.X .: " " .: b.Y)
    const Cell c = Make(Next(5), Next(6))
    post(c.X * 2 - (c.Y - c.X))
    Cell d = At(Next(47))
    post(d.X .: "," .: d.Y .: " " .: Index(d) .: " " .: Has(d) .: " " .: not Has(d))
    Cell e = At(-47)
    post(e.X .: "," .: e.Y .: " " .: Has(e))
    Cell step = Cell { X = 1, Y = 0 }
    Cell near = d + step
    post(near.Distance(step) * 2 .: " " .: d.Distance(near) .: " " .: (10 - near.Distance(d)))
    Cell turned = near.Turned()
    post(turned.X .: " " .: turned.Y)
    auto f = Cell { X = 8 }
    post(f.X + f.Y)
}

void Wraps() {
    << Os campos dão a volta como na tabela.
    Cell big = Cell { X = 32767, Y = -32768 }
    Cell one = Cell { X = 1, Y = -1 }
    Cell sum = big + one
    post(sum.X .: " " .: sum.Y)
    Half h = HalfOf(5.0)
    post(h.V)
    Half k = Half { V = 3 }
    post(k.V .: " " .: k.V / 2)
}

void Shadow() {
    << O mesmo nome num bloco de dentro é outra variável.
    Cell cell = Cell { X = 1, Y = 2 }
    if (cell.X == 1) {
        Cell cell = Cell { X = cell.X + 10, Y = 0 }
        post(cell.X)
    }
    post(cell.X)
}

void Taken() {
    << `aX` e `SIDE` já são de outros.
    Cell a = Cell { X = 1, Y = 2 }
    number aX = 50
    post(a.X + aX)
    number SIDE = 3
    Cell b = Cell { X = 2, Y = 2 }
    post(SideTimes(b) .: " " .: SIDE)
}

void Fields() {
    Tag tag = Tag { Name = "x", On = true }
    if (tag.Note == null and tag.On) {
        post(tag.Name .: len(tag.Marks))
    }
    Tag other = Tag { Name = "y", Note = "nota", Marks = { 1, 2 } }
    push(other.Marks, 3)
    optional<string> note = other.Note
    if (note != null) {
        post(Text.upper(note) .: other.Marks)
    }
    Wide wide = Wide { A = 1, E = 5 }
    post(wide.A + wide.B + wide.E)
}

number Loop(array<Cell> cells) {
    number total = 0
    for (Cell item in cells) {
        if (item.X == 2) {
            continue
        }
        total += item.X * 10 + item.Y
    }
    for (Cell item in cells) {
        total += item.Distance(Cell { X = 0, Y = 0 })
    }
    return total
}

<< ------------------------------------------------- a tabela fica

Cell Returned() {
    Cell a = Cell { X = 1, Y = 1 }
    post(a.X)
    return a
}

void Escapes() {
    Holder holder = Holder {}
    Cell stored = Cell { X = 1, Y = 2 }
    holder.Kept = stored
    post(stored.X)
    Cell listed = Cell { X = 3, Y = 4 }
    array<Cell> list = { listed }
    push(list, listed)
    post(listed.X + len(list) + list[1].Y)
    Cell compared = Cell { X = 1, Y = 2 }
    post(compared == stored)
    post(compared != listed)
    Cell passed = Cell { X = 9, Y = 9 }
    post(Loud(passed) .: " " .: passed.X)
    Cell noisy = Cell { X = 4, Y = 4 }
    post(noisy.Loud() .: noisy.X)
    Cell itself = Cell { X = 5, Y = 5 }
    post(itself.Same().X)
    Cell copied = Cell { X = 6, Y = 6 }
    Cell copy = copied
    post(copy.X + copied.Y)
    Cell changed = Cell { X = 1, Y = 1 }
    for (number i in 0 .. 3) {
        changed = changed + Cell { X = i, Y = 1 }
    }
    post(changed.X .: " " .: changed.Y)
    Cell seen = Cell { X = 7, Y = 8 }
    func<number> read = func() -> number {
        return seen.X + seen.Y
    }
    post(read())
    Cell chosen = seen.X > 1 ? stored : listed
    post(chosen.X)
    Cell printed = Cell { X = 1, Y = 5 }
    post(printed)
    Cell loose = Cell { X = 2, Y = 5 }
    holder.Loose = loose
    any open = loose
    try {
        open.X = 9
        post("mudou")
    } catch (e) {
        post("não muda")
    }
}

number Loud(Cell cell) {
    post("passou")
    return cell.X
}

<< Um método que outro def troca não entra na conta.
def Grid {
    number Width = 10

    number Slot(Cell cell) {
        return cell.Y * @Width + cell.X
    }

    number Read() {
        Cell cell = Cell { X = 1, Y = 2 }
        return @Slot(cell)
    }
}

def Tall:Grid {
    number Slot(Cell cell) {
        return cell.X * @Width + cell.Y
    }
}

void Guarded() {
    Cell cell = Cell { X = 4, Y = 0 }
    try {
        post(cell.X / cell.Y)
    } catch (e) {
        post(e)
    }
    defer post("fim " .: cell.X)
    post("antes")
}

Reads()
Wraps()
Shadow()
Taken()
Fields()
post(Loop({ Cell { X = 1, Y = 2 }, Cell { X = 2, Y = 2 }, Cell { X = 3, Y = -4 } }))
post(Returned().Y)
Escapes()
post(Grid {}.Read() .: " " .: Tall {}.Read())
Guarded()
post(calls)
