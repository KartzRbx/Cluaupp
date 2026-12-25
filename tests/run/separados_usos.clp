<< Laços, blocos, erros e nomes em volta de value defs que viram variáveis.
value def Cell {
    i16 X
    i16 Y

    Cell operator +(Cell other) {
        return Cell { X = @X + other.X, Y = @Y + other.Y }
    }

    number Sum() {
        return @X + @Y
    }
}

value def Pair {
    Cell A
    Cell B
}

template<T> T Same(T value) {
    return value
}

number Deep(Cell cell) {
    return cell.Sum() * 2
}

array<Cell> cells = { Cell { X = 1, Y = 2 }, Cell { X = 3, Y = 4 } }

void Lists(array<Cell> given) {
    array<Cell> list = given
    for (Cell item in list) {
        if (item.X == 1) {
            list = { Cell { X = 100, Y = 100 } }
        }
        post(item.X .: " " .: item.Y)
    }
    for (Cell item in cells) {
        post(Deep(item))
    }
    for (Cell item in cells) {
        post(item)
    }
}

void Swap() {
    Cell a = Cell { X = 1, Y = 2 }
    Cell b = Cell { X = a.Y, Y = a.X }
    Cell c = Same(b)
    post(c.X .: " " .: c.Y .: " " .: Deep(a))
    Pair pair = Pair { A = a, B = b }
    post(pair.A.X + pair.B.X)
    match (a.X) {
        1 => post("um " .: a.Y)
        _ => post("outro")
    }
    number n = 0
    while (n < 3) {
        Cell step = Cell { X = n, Y = n * 2 }
        n++
        if (step.X == 1) {
            continue
        }
        post(`${step.X}/${step.Y} ${step.Sum()} ${a.X > 0 ? step.X : a.Y}`)
    }
    number x = 5
    Cell held = Cell { X = x, Y = x }
    x = 9
    post(held.X + x)
    func<void> later = func() -> void {
        Cell inside = Cell { X = 4, Y = 5 }
        post(inside.Sum() .: x)
    }
    later()
    Cell unused = Cell { X = 1 }
    Cell half = Cell { X = 7 / 2, Y = -7 / 2 }
    post(-half.Y .: half.X * half.Y .: half.Sum())
    try {
        Cell bad = Cell { X = 1 / (x - 9) }
        post("nunca")
    } catch (e) {
        post(e)
    }
}
Lists(cells)
Swap()
void Unused(number n) {
    Cell bad = Cell { X = n / (n - 1), Y = 0 }
    post("nunca")
}
void Many(number n) {
    Cell c1 = Cell { X = n }
    Cell c2 = Cell { Y = n / (n - 5) }
    post(c1.X)
}
Many(3)
try { Unused(1) } catch (e) { post(e) }
