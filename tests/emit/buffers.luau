--!strict
-- Gerado pelo Cluaupp a partir de buffers.clp. Não edite: edite o .clp.

----- Dependencies -----
local Clpp = require("./Clpp")

----- Types -----
type Voxel = {
	Block: number,
	Height: number,
}

type Chunk = {
	Blocks: Clpp.Packed<number>,
	Voxels: Clpp.Packed<Voxel>,
	Total: (self: any) -> number,
}

----- State -----
local heights: Clpp.Packed<number>

----- Definitions -----
local Voxel = {}
Voxel.__index = Voxel
Voxel.__name = "Voxel"
Voxel.__layout = Clpp.layout(Voxel, { { "Block", "u8" }, { "Height", "i16" } })

local Chunk = {}
Chunk.__index = Chunk
Chunk.__name = "Chunk"

function Voxel.__eq(a: any, b: any): boolean
	return a.Block == b.Block and a.Height == b.Height
end

function Chunk.Total(self: Chunk): number
	local voxels: Clpp.Packed<Voxel> = self.Voxels
	local total: number = 0
	for i = 0, voxels.count - 1 do
		total += buffer.readi16(voxels.data, i * 3 + 1)
	end
	for _, block in self.Blocks:iter() do
		total += block
	end
	return total
end

local function Raise(heights: Clpp.Packed<number>, by: number)
	for i = 0, heights.count - 1 do
		buffer.writei16(heights.data, i * 2, buffer.readi16(heights.data, i * 2) + by)
	end
end

local function Sum(heights: Clpp.Packed<number>): number
	local sum: number = 0
	for _i = 0, heights.count - 1 do
		local height = buffer.readi16(heights.data, _i * 2)
		sum += height
	end
	return sum
end

----- Main -----
heights = Clpp.packed("i16", { 10, 20, 30 })
Raise(heights, 5)
print(`sum {Sum(heights)}`)
local chunk: Chunk = setmetatable({ Blocks = Clpp.packed("u8"), Voxels = Clpp.packed(Voxel.__layout) }, Chunk) :: any
chunk.Voxels:push(table.freeze(setmetatable({ Block = 1, Height = -4 }, Voxel)) :: any)
print(chunk:Total())

return {}
