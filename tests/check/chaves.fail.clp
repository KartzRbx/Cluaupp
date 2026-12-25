<< O Luau compara a chave pela identidade da tabela: dois valores iguais seriam
<< chaves diferentes, sem erro nenhum.
value def Cell {
    number X
    number Y
}
enum class Prize { Coins(number amount), Nothing }
enum class Side { Left, Right }

dictionary<Cell, number> costs = {}
costs[Cell { X = 1, Y = 2 }] = 5      << expect: Cell não pode ser chave
dictionary<Prize, number> won = {}
post(find(won, Prize::Coins(3)))      << expect: Prize não pode ser chave
dictionary<Side, number> doors = {}
doors[Side::Left] = 1
