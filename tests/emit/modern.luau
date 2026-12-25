--!strict
-- Gerado pelo Cluaupp a partir de modern.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Types -----
type Shape =
	{ kind: "Circle", radius: number }
	| { kind: "Square", side: number }
	| { kind: "Empty" }

type Vec = typeof(setmetatable(
	{} :: {
		X: number,
		Y: number,
	},
	{} :: {
		__add: (a: Vec, b: Vec) -> Vec,
	}
))

----- Definitions -----
const Shape = {}
Shape.__enum = {
	name = "Shape",
	Circle = { { name = "radius", shape = "float" } } :: { any },
	Square = { { name = "side", shape = "float" } } :: { any },
	Empty = {} :: { any },
}

function Shape.Circle(radius: number): Shape
	return { kind = "Circle", radius = radius }
end

function Shape.Square(side: number): Shape
	return { kind = "Square", side = side }
end
Shape.Empty = table.freeze({ kind = "Empty" } :: any) :: Shape

const Vec = {}
Vec.__index = Vec
Vec.__name = "Vec"

function Vec.__add(self: Vec, other: Vec): Vec
	return table.freeze(setmetatable({ X = self.X + other.X, Y = self.Y + other.Y }, Vec)) :: any
end

function Vec.__eq(a: any, b: any): boolean
	return a.X == b.X and a.Y == b.Y
end

const function Area(shape: Shape): number
	if shape.kind == "Circle" then
		local r = shape.radius
		return math.pi * r * r
	elseif shape.kind == "Square" then
		local s = shape.side
		return s * s
	else
		return 0.0
	end
end

const function Pick<T>(first: boolean, a: T, b: T): T
	return if first then a else b
end

const function Safe(divisor: number): string
	do
		const _ok, _result, _value = pcall(function(): ...any
			return "return", `result {Clpp.idiv(100, divisor)}`
		end)
		if not _ok then
			local e = Clpp.message(_result)
			return `error: {e}`
		elseif _result == "return" then
			return _value
		end
	end
	return nil :: any
end

const function Counter(): () -> number
	local count: number = 0
	return (function()
		local count = count
		return function(): number
			count += 1
			return count
		end
	end)()
end

----- Main -----
local sum: Vec = (table.freeze(setmetatable({ X = 1.0, Y = 2.0 }, Vec)) :: any)
	+ (table.freeze(setmetatable({ X = 0.5, Y = 0.5 }, Vec)) :: any)
print(`{Clpp.float(sum.X)}, {Clpp.float(sum.Y)}`)
print(Clpp.float(Area(Shape.Square(3.0))))
print(Pick(true, "a", "b") .. Safe(0))
local names: { string } = { "Ada", "Bob" }
for _, name in names do
	if name == "Bob" then
		continue
	end
	print(name)
end
print(Counter()())

return {}
