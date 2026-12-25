--!strict
-- Gerado pelo Cluaupp a partir de roblox_nulos.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Clpp = require("./Clpp")

----- Main -----
local lava = Instance.new("Part")
lava.Name = "Lava"
lava.Parent = workspace
lava.Touched:Connect(function(hit: BasePart)
	local body: Humanoid? = (hit.Parent :: Instance):FindFirstChildOfClass("Humanoid") :: Humanoid?
	if body ~= nil then
		body.Health = 0
		local owner: Player? = Players:GetPlayerFromCharacter(body.Parent :: Model)
		print(owner ~= nil)
	end
end)
lava:GetPropertyChangedSignal("Position"):Connect(function()
	print(Clpp.float(lava.Position.Y))
end)
lava:GetPropertyChangedSignal("Name"):Wait()
if lava.Parent ~= nil then
	print(lava.Parent.Name)
end
local map: Model = lava.Parent :: Model
local maybe: Model? = Clpp.cast(lava.Parent, "Model") :: Model?
local any: Instance? = lava.Parent
print(map == maybe and any ~= nil)
print(lava:IsDescendantOf(map.Parent :: Instance))
lava.Parent = map.Parent
for _, player in Players:GetPlayers() do
	local character: Model? = player.Character
	if not (character ~= nil and character.PrimaryPart ~= nil) then
		continue
	end
	print(Clpp.text(character.PrimaryPart.Position))
end
for _, part in workspace:GetPartBoundsInRadius(Vector3.zero, 10) do
	part.Anchored = true
end
local parts: { BasePart } = workspace:GetPartBoundsInRadius(Vector3.zero, 10)
local things: { Instance } = parts :: any
print(#things)
