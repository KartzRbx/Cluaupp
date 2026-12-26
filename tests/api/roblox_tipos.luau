--!strict
-- Gerado pelo Cluaupp a partir de roblox_tipos.clp. Não edite: edite o .clp.

----- Definitions -----
const function Above(point: PathWaypoint): Vector3
	return point.Position + Vector3.new(0, 3, 0)
end

const function Doors(points: { PathWaypoint }): number
	local count: number = 0
	for _, point in points do
		if point.Label == "porta" then
			count += 1
		end
	end
	return count
end

----- Main -----
local picture: Content = Content.fromAssetId(123)
print(picture.Uri ~= nil)
local corner: Vector3int16 = Vector3int16.new(1, 2, 3) + Vector3int16.new(1, 0, 0)
print(corner.X)

return {}
