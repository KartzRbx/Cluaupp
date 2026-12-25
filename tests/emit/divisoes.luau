--!strict
-- Gerado pelo Cluaupp a partir de divisoes.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Constants -----
const SIDE = 48

----- Definitions -----
const function Signed(n: number): number
	local row: number = math.modf(n / SIDE) + 0
	return row * 3 + (math.fmod(n, SIDE) + 0)
end

const function Unsigned(n: number): number
	local row: number = n // SIDE
	return row // 2 + n % SIDE
end

const function Unknown(a: number, b: number): number
	return Clpp.idiv(a, b) + Clpp.imod(a, b)
end

const function Fits(n: number): number
	return math.fmod(n, 100) + 0
end

const function Changed(n: number): number
	local left: number = n // 2
	left -= 10
	return math.modf(left / 2) + 0
end

return {}
