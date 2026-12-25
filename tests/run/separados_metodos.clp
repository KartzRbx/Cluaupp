<< Métodos curtos que entram na conta, e os que mudam algo e não podem entrar.
value def Cell {
    i16 X
    i16 Y
    number Sum() { return @X + @Y }
    number Get(number selfy) { return selfy - @X }
    bool Under(Cell cell) { return cell.X < @X }
    number Pick(bool first) { return first ? @X : @Y }
    string Label(string text) { return text .: @X }
}
def Live {
    number Total = 5
    array<Cell> Cells = {}
    number Grow() { @Total += 1
        return @Total }
    number With(Cell cell) { return cell.X * @Total }
    number Bad(Cell cell) { return cell.X * @Grow() }
}
number count = 0
number Tick() { count += 1
    return count }
number Mixed(Cell cell) { return cell.X * count }
void Run(Live live) {
    Cell a = Cell { X = 4, Y = 9 }
    Cell cell = Cell { X = 2, Y = 3 }
    number X = 70
    post(a.Get(X) .: " " .: a.Under(cell))
    post(a.Pick(true) .: " " .: a.Label("t") .: " " .: a.Pick(false))
    post(live.With(a) .: " " .: a.Get(X) .: " " .: cell.Get(a.X))
    Cell b = Cell { X = Tick(), Y = Tick() }
    post(b.X .: b.Y .: Mixed(b))
    Cell g = Cell { X = 3, Y = 3 }
    post(live.Bad(g) .: " " .: live.Bad(g))
    post(`${-a.Sum() * 2} ${100 - a.Sum()} ${a.Sum() % 5} ${a.Sum() / 2}`)
    for (Cell c in live.Cells) {
        post(c.Sum())
    }
    Cell w = live.Cells[0]
    live.Cells[0] = Cell { X = 50, Y = 50 }
    post(w.X)
    Cell late = Cell { X = 1, Y = 1 }
    {

        Cell lower = Cell { X = 0, Y = 0 }
        post(late.Under(lower) .: lower.Under(late) .: late.Sum())
    }
    {
        Live other = Live { Total = 100 }
        post(other.With(late))
    }
}
Live live = Live { Cells = { Cell { X = 1, Y = 1 }, Cell { X = 2, Y = 6 } } }
Run(live)
