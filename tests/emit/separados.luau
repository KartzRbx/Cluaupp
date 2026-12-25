--!strict
-- Gerado pelo Cluaupp a partir de separados.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Constants -----
const SIDE = 48

----- Types -----
type Cell = typeof(setmetatable(
	{} :: {
		X: number,
		Y: number,
		Distance: (self: any, other: Cell) -> number,
	},
	{} :: {
		__add: (a: Cell, b: Cell) -> Cell,
	}
))

type Board = {
	Tiles: Clpp.Packed<number>,
	Index: (self: any, cell: Cell) -> number,
	At: (self: any, index: number) -> Cell,
	Has: (self: any, cell: Cell) -> boolean,
	IsOpen: (self: any, cell: Cell) -> boolean,
	Around: (self: any, queue: { number }, goal: Cell) -> number,
	Best: (self: any, found: Clpp.Packed<Cell>) -> Cell,
}

----- State -----
local STEPS: Clpp.Packed<Cell>

----- Definitions -----
const Cell = {}
Cell.__index = Cell
Cell.__name = "Cell"
Cell.__layout = Clpp.layout(Cell, { { "X", "i16" }, { "Y", "i16" } })

const Board = {}
Board.__index = Board
Board.__name = "Board"

function Cell.__add(self: Cell, other: Cell): Cell
	return table.freeze(setmetatable({ X = Clpp.i16(self.X + other.X), Y = Clpp.i16(self.Y + other.Y) }, Cell)) :: any
end

function Cell.Distance(self: Cell, other: Cell): number
	return math.abs(self.X - other.X) + math.abs(self.Y - other.Y)
end

function Cell.__eq(a: any, b: any): boolean
	return a.X == b.X and a.Y == b.Y
end

function Board.Index(_self: Board, cell: Cell): number
	return cell.Y * SIDE + cell.X
end

function Board.At(_self: Board, index: number): Cell
	return table.freeze(
		setmetatable({ X = math.fmod(index, SIDE) + 0, Y = Clpp.i16(math.modf(index / SIDE) + 0) }, Cell)
	) :: any
end

function Board.Has(_self: Board, cell: Cell): boolean
	return cell.X >= 0 and cell.Y >= 0 and cell.X < SIDE and cell.Y < SIDE
end

function Board.IsOpen(self: Board, cell: Cell): boolean
	return self:Has(cell) and buffer.readu8(self.Tiles.data, self:Index(cell)) == 0
end

function Board.Around(self: Board, queue: { number }, goal: Cell): number
	local cellIndex: number = queue[1]
	local cellX: number, cellY: number = math.fmod(cellIndex, SIDE) + 0, Clpp.i16(math.modf(cellIndex / SIDE) + 0)
	local total: number = 0
	for _i = 0, STEPS.count - 1 do
		const stepX, stepY = buffer.readi16(STEPS.data, _i * 4), buffer.readi16(STEPS.data, _i * 4 + 2)
		local nearX: number, nearY: number = Clpp.i16(cellX + stepX), Clpp.i16(cellY + stepY)
		if
			nearX >= 0
			and nearY >= 0
			and nearX < SIDE
			and nearY < SIDE
			and buffer.readu8(self.Tiles.data, nearY * SIDE + nearX) == 0
		then
			total += (math.abs(nearX - goal.X) + math.abs(nearY - goal.Y)) * 10
		end
	end
	return total
end

function Board.Best(self: Board, found: Clpp.Packed<Cell>): Cell
	local first: Cell = self:At(0)
	local second: Cell = self:At(1)
	Clpp.push(found, first)
	return if second == first then first else second
end

----- Main -----
STEPS = Clpp.packed(Cell.__layout, {
	table.freeze(setmetatable({ X = 1, Y = 0 }, Cell)) :: any,
	table.freeze(setmetatable({ X = 0, Y = 1 }, Cell)) :: any,
})

return {}
