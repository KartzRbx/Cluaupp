<< O tabuleiro onde as moedas nascem: um chão de quadrados com alturas e
<< paredes, guardado em buffers. O servidor e o cliente fazem o mesmo mapa a
<< partir da mesma semente.
link @clpp.math as Math
link @clpp.table as Table

export const number SIDE = 48
export const u8 FLOOR = 0
export const u8 WALL = 1
export const u8 WATER = 2

const i16 UNSEEN = -1
const number STRAIGHT = 10

export value def Cell {
    i16 X
    i16 Y

    Cell operator +(Cell other) {
        return Cell { X = @X + other.X, Y = @Y + other.Y }
    }

    number Distance(Cell other) {
        return Math.abs(@X - other.X) + Math.abs(@Y - other.Y)
    }
}

const array<Cell> STEPS = { Cell { X = 1 }, Cell { X = -1 }, Cell { Y = 1 }, Cell { Y = -1 } }

<< Os mesmos quatro lados, em índices.
const array<number> OFFSETS = { 1, -1, SIDE, -SIDE }

<< Um nó da fila do A*: o heap mora num buffer só.
value def Node {
    i32 Score
    i32 Index
}

<< Um gerador simples e igual nos dois lados (o Math.random não tem semente
<< própria).
def Dice {
    number State

    number Roll(number sides) {
        @State = (@State * 16807) % 2147483647
        return @State % sides
    }
}

export def Board {
    array<u8> Tiles = {}
    array<i16> Heights = {}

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
        return @Has(cell) and @Tiles[@Index(cell)] == FLOOR
    }

    << Quantos quadrados dá para alcançar a partir de `start`, e a distância de
    << cada um (-1: não alcança). Passa pelo mapa inteiro: usa só índices, sem
    << criar um Cell por passo.
    array<i16> Flood(Cell start) {
        array<i16> distance = Table.fill(len(@Tiles), UNSEEN)
        guard (@IsOpen(start)) else {
            return distance
        }
        array<i32> queue = { @Index(start) }
        distance[@Index(start)] = 0
        number head = 0
        while (head < len(queue)) {
            number index = queue[head]
            head++
            number x = index % SIDE
            number next = distance[index] + 1
            for (number side in 0 .. 4) {
                if ((side == 0 and x == SIDE - 1) or (side == 1 and x == 0)) {
                    continue
                }
                number at = index + OFFSETS[side]
                if (at < 0 or at >= len(@Tiles)) {
                    continue
                }
                if (@Tiles[at] == FLOOR and distance[at] == UNSEEN) {
                    distance[at] = next
                    push(queue, at)
                }
            }
        }
        return distance
    }

    << O caminho mais barato (subir custa), sem o começo; vazio se não houver.
    array<Cell> Path(Cell start, Cell goal) {
        array<Cell> path = {}
        guard (@IsOpen(start) and @IsOpen(goal)) else {
            return path
        }
        array<i32> cost = Table.fill(len(@Tiles), -1)
        array<i32> from = Table.fill(len(@Tiles), -1)
        number first = @Index(start)
        number last = @Index(goal)
        Heap open = {}
        cost[first] = 0
        open.Push(Node { Score = start.Distance(goal) * STRAIGHT, Index = first })
        while (not open.IsEmpty()) {
            number index = open.Pop().Index
            if (index == last) {
                break
            }
            Cell cell = @At(index)
            for (Cell step in STEPS) {
                Cell near = cell + step
                if (not @IsOpen(near)) {
                    continue
                }
                number at = @Index(near)
                number climb = Math.abs(@Heights[at] - @Heights[index])
                number total = cost[index] + STRAIGHT + climb * 4
                if (cost[at] < 0 or total < cost[at]) {
                    cost[at] = total
                    from[at] = index
                    open.Push(Node { Score = total + near.Distance(goal) * STRAIGHT, Index = at })
                }
            }
        }
        if (cost[last] < 0) {
            return path
        }
        number walk = last
        while (walk != first) {
            insert(path, 0, @At(walk))
            walk = from[walk]
        }
        return path
    }
}

<< Fila com o menor Score na frente.
def Heap {
    array<Node> Nodes = {}

    bool IsEmpty() {
        return len(@Nodes) == 0
    }

    void Push(Node node) {
        array<Node> nodes = @Nodes
        push(nodes, node)
        number at = len(nodes) - 1
        while (at > 0) {
            number parent = (at - 1) / 2
            if (nodes[parent].Score <= node.Score) {
                break
            }
            nodes[at] = nodes[parent]
            at = parent
        }
        nodes[at] = node
    }

    Node Pop() {
        array<Node> nodes = @Nodes
        Node top = nodes[0]
        Node moved = pop(nodes)
        number size = len(nodes)
        if (size == 0) {
            return top
        }
        number at = 0
        while (true) {
            number child = at * 2 + 1
            if (child >= size) {
                break
            }
            if (child + 1 < size and nodes[child + 1].Score < nodes[child].Score) {
                child++
            }
            if (nodes[child].Score >= moved.Score) {
                break
            }
            nodes[at] = nodes[child]
            at = child
        }
        nodes[at] = moved
        return top
    }
}

export Board Generate(number seed) {
    Board board = {}
    Dice dice = { State = seed }
    for (number i in 0 .. SIDE * SIDE) {
        number roll = dice.Roll(100)
        u8 tile = FLOOR
        if (roll < 18) {
            tile = WALL
        } else if (roll < 23) {
            tile = WATER
        }
        push(board.Tiles, tile)
        push(board.Heights, dice.Roll(4))
    }
    << O canto de onde todos saem fica livre.
    for (number y in 0 .. 3) {
        for (number x in 0 .. 3) {
            board.Tiles[y * SIDE + x] = FLOOR
        }
    }
    return board
}
