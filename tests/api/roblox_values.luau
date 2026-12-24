--!strict
-- Gerado pelo Cluaupp a partir de roblox_values.clp. Não edite: edite o .clp.

----- Services -----
local Players = game:GetService("Players")

----- Dependencies -----
local Clpp = require("./Clpp")

----- Main -----
local red: Color3 = Color3.fromRGB(255, 0, 0)
local half: UDim2 = UDim2.fromScale(0.5, 0.5) + UDim2.new(0, 10, 0, 10)
local mid: Vector2 = Vector2.new(1, 2) / 2
print(red:ToHex())
print(Clpp.float(half.X.Scale + mid.Magnitude))
local base = Instance.new("Part")
base.Name = "Base"
local copy: Part = base:Clone() :: Part
copy.Parent = workspace
local late: Humanoid? = Clpp.cast(copy:WaitForChild("Humanoid", 5), "Humanoid") :: Humanoid?
if late ~= nil then
	print(Clpp.float(late.Health))
end
Players.PlayerAdded:Once(function(player: Player)
	print(player.Name)
end)
local back: Vector3 = -Vector3.zAxis * 2
local total: number = 0
for _, child in copy:GetChildren() do
	if child:IsA("BasePart") then
		total += 1
	end
end
print(total)
print(Clpp.text(back))
