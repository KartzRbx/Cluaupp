--!strict
-- Gerado pelo Cluaupp a partir de roblox_ui_def.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Clpp = require("./Clpp")

----- Types -----
type View = {
	Gui: ScreenGui,
	Title: TextLabel,
	Count: number,
}

----- State -----
local playerGui: PlayerGui

----- Definitions -----
const View = {}
View.__index = View
View.__name = "View"

const function Create(text: string): View
	local title = Instance.new("TextLabel")
	title.Text = text
	local view: View
	do
		const shop = Instance.new("ScreenGui")
		shop.Name = "Shop"

		title.Parent = shop

		const frame = Instance.new("Frame")

		const uiCorner = Instance.new("UICorner")
		uiCorner.Parent = frame

		frame.Parent = shop

		view = setmetatable({ Gui = shop, Title = title, Count = 1 }, View) :: any
	end
	view.Gui.Parent = playerGui
	return view
end

----- Main -----
playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
local main: View
do
	const screenGui = Instance.new("ScreenGui")

	const textLabel = Instance.new("TextLabel")
	textLabel.Text = "b"
	textLabel.Parent = screenGui

	screenGui.Parent = playerGui

	main = setmetatable({
		Gui = screenGui,
		Title = Clpp.create("TextLabel", { Text = "a" }) :: TextLabel,
		Count = 0,
	}, View) :: any
end
print(main.Count + Create("Loja").Count)
