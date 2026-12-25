--!strict
-- Gerado pelo Cluaupp a partir de roblox_mola.clp. Não edite: edite o .clp.

----- Constants -----
const STIFF = 3.0

----- Types -----
export type Spring = {
	Target: Vector3,
	Frame: CFrame,
	Speed: number,
	Force: number,
}

----- Definitions -----
const Spring = {}
Spring.__index = Spring
Spring.__name = "Spring"

function Spring.default_Force(): any
	return STIFF
end

return {
	Spring = Spring,
}
