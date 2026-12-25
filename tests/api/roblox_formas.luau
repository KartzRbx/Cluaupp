--!strict
-- Gerado pelo Cluaupp a partir de roblox_formas.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Mola = require("./u1")
const Clpp = require("./Clpp")

----- Constants -----
const UP = Vector3.new(0, 4, 0)
const RED = Color3.fromRGB(255, 0, 0)
const HEIGHT = 2.5
const TOP = UP * HEIGHT

----- State -----
local marks: { [Player]: Part } = {}

----- Definitions -----
const function Mark(player: Player)
	const part = Instance.new("Part")
	part.Name = player.Name
	part.Position = TOP
	part.Parent = workspace
	const part2 = Instance.new("Part")
	part2.Name = "Sombra"
	part2.Parent = workspace
	marks[player] = Clpp.create("Part", { Name = "Marca", Position = UP }) :: Part
end

const function Clear()
	for _, mark in marks do
		mark:Destroy()
	end
	for player, mark in marks do
		mark.Name = player.Name
	end
	if not marks[Players.LocalPlayer] then
		return
	end
	marks[Players.LocalPlayer] = nil
end

const function Check(part: Part)
	print(`{part.Material.Name} {Enum.Material.Neon.Value}`)
	const _subject = part.Material
	if _subject == Enum.Material.Neon then
		const _subject2 = part.Name
		if _subject2 == "Sol" then
			print("sol")
		end
	end
end

----- Main -----
local spring: Mola.Spring = setmetatable({
	Target = Vector3.zero,
	Frame = CFrame.new(0, 1, 0),
	Speed = 2.0,
	Force = Mola.Spring.default_Force(),
}, Mola.Spring) :: any
print(Clpp.text(spring.Target))
Players.PlayerAdded:Connect(Mark)
Players.PlayerRemoving:Connect(function(player: Player)
	Clear()
end)
local sun = Instance.new("Part")
sun.Name = "Sol"
sun:GetPropertyChangedSignal("Name"):Connect(function()
	print("mudou")
end)
Check(sun)
