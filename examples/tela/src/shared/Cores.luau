--!strict
local Cores = { Principal = Color3.fromRGB(80, 160, 255) }
function Cores.clarear(cor: Color3, quanto: number): Color3
	return cor:Lerp(Color3.new(1, 1, 1), quanto)
end
return Cores
