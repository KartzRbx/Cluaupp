<< Um value def que só é lido pelos campos vira variáveis; os outros seguem
<< como tabelas.
link @clpp.math as Math

const number SIDE = 48

value def Cell {
    i16 X
    i16 Y

    Cell operator +(Cell other) {
        return Cell { X = @X + other.X, Y = @Y + other.Y }
    }

    number Distance(Cell other) {
        return Math.abs(@X - other.X) + Math.abs(@Y - other.Y)
    }
}

const array<Cell> STEPS = { Cell { X = 1 }, Cell { Y = 1 } }

def Board {
    array<u8> Tiles = {}

    number Index(Cell cell) {
        return cell.Y * SIDE + cell.X
    }

    Cell At(number index) {
        return Cell { X = index % SIDE, Y = index / SIDE }
    }

    bool Has(Cell cell) {
        return cell.X >= 0 and cell.Y >= 0 and cell.X < SIDE and cell.Y < SIDE
    }

    bool IsOpen(Cell cell) {
        return @Has(cell) and @Tiles[@Index(cell)] == 0
    }

    number Around(array<number> queue, Cell goal) {
        Cell cell = @At(queue[0])
        number total = 0
        for (Cell step in STEPS) {
            Cell near = cell + step
            if (@IsOpen(near)) {
                total += near.Distance(goal) * 10
            }
        }
        return total
    }

    << Guardada, devolvida ou comparada: a tabela fica.
    Cell Best(array<Cell> found) {
        Cell first = @At(0)
        Cell second = @At(1)
        push(found, first)
        return second == first ? first : second
    }
}
