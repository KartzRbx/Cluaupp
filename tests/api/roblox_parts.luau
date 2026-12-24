--!strict
-- Gerado pelo Cluaupp a partir de roblox_parts.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Definitions -----
const function Describe(part: BasePart): string
	do
		const _subject = part.Material
		if _subject == Enum.Material.Neon then
			return "brilha"
		else
			return "comum"
		end
	end
end

----- Main -----
local door = Instance.new("Part")
door.Name = "Door"
door.Anchored = true
door.Size = Vector3.new(4, 8, 1)
door.Material = Enum.Material.Neon
door.Parent = workspace
local up: Vector3 = Vector3.yAxis * 3 + Vector3.zero
door.Position = door.Position + up
door.CFrame = CFrame.Angles(0, 1.5, 0) * CFrame.new(up)
print(`altura {Clpp.float(door.Position.Y)} de {door.Name}`)
local handle: Part? = Clpp.cast(door:FindFirstChild("Handle"), "Part") :: Part?
if handle then
	handle.Anchored = false
	print(Describe(handle))
end
local hum: Humanoid = door:WaitForChild("Humanoid") :: Humanoid
hum.Health -= 10
for _, child in workspace:GetChildren() do
	if child:IsA("Part") then
		child.Anchored = true
	end
end
local made: { Part } = {}
for i = 0, 2 do
	table.insert(made, Clpp.create("Part", { Name = `P{i}` }, workspace) :: Part)
end
local link1: RBXScriptConnection = door.Touched:Connect(function(hit: BasePart)
	print(hit.Name)
	task.wait(1.5)
	hit:Destroy()
end)
local first: BasePart = door.Touched:Wait()
print(first.Name)
task.spawn(function()
	link1:Disconnect()
end)
