--!strict
-- Gerado pelo Cluaupp a partir de roblox_ui.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Clpp = require("./Clpp")

----- State -----
local playerGui: PlayerGui

----- Definitions -----
const Module = {}

const function Buy()
	print("comprou")
end

const function Title(text: string): TextLabel
	return Clpp.create("TextLabel", { Text = text }) :: TextLabel
end

const function Card(name: string, isNew: boolean): Frame
	const frame = Instance.new("Frame")
	frame.Name = name

	const uiCorner = Instance.new("UICorner")
	uiCorner.Parent = frame

	Title(name).Parent = frame
	Title("!").Parent = frame

	if isNew then
		const newBadge = Instance.new("TextLabel")
		newBadge.Name = "New Badge"
		newBadge.Text = "novo"
		newBadge.Parent = frame
	end

	return frame
end

const function Mount(frame: Frame)
	frame.Parent = playerGui
end

const function Pick(first: Frame, second: Frame): Frame
	return second
end

const function Refresh(text: string)
	local again = Instance.new("TextButton")
	again.Text = text
	again.Activated:Connect(function()
		Refresh("de novo")
	end)
	again.Parent = playerGui
	const frame = Instance.new("Frame")

	again.Parent = frame

	Mount(frame)
end

----- Main -----
playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
local isVip: boolean = true
local cards: { Frame } = {}
do
	const screenGui = Instance.new("ScreenGui")

	Title("Menu").Parent = screenGui

	screenGui.Parent = playerGui

	Module.menu = screenGui
end
do
	const shop = Instance.new("ScreenGui")
	shop.Name = "Shop"

	const frame = Instance.new("Frame")
	frame.Size = UDim2.new(0.4, 0, 0.5, 0)

	const textLabel = Instance.new("TextLabel")
	textLabel.Text = "Loja"
	textLabel.Parent = frame

	const buyButton = Instance.new("TextButton")
	buyButton.Name = "Buy Button"
	buyButton.Text = "Comprar"
	buyButton.Activated:Connect(function()
		Buy()
	end)
	buyButton.Parent = frame

	const textButton = Instance.new("TextButton")
	textButton.Activated:Connect(Buy)
	textButton.MouseEnter:Connect(function(x: number, y: number)
		print(x + y)
	end)
	textButton.Parent = frame

	const textButton2 = Instance.new("TextButton")
	textButton2.Parent = frame

	frame.Parent = shop

	shop.Parent = playerGui
end
local hud = Instance.new("ScreenGui")
hud.Name = "HUD"
do
	for _, child in cards do
		child.Parent = hud
	end

	if isVip then
		Card("vip", true).Parent = hud
	else
		Title("a").Parent = hud
		Title("b").Parent = hud
	end
end
hud.ChildAdded:Connect(function(child: Instance)
	print(child.Name)
end)
hud.Parent = playerGui
do
	const frame = Instance.new("Frame")

	Title("x").Parent = frame

	Mount(frame)
end
for i = 0, 2 do
	const frame = Instance.new("Frame")
	frame.Name = `Card{i}`

	const uiCorner = Instance.new("UICorner")
	uiCorner.Parent = frame

	table.insert(cards, frame)
end
Mount(Pick(Card("a", false), (function(): Frame
	const frame = Instance.new("Frame")

	Title("b").Parent = frame

	return frame
end)()))
do
	const frame = Instance.new("Frame")
	frame.MouseEnter:Connect(function(x: number, y: number)
		print(x)
	end)

	cards[1] = frame
end
local extra: Frame? = if isVip then (function(): Frame
	const frame = Instance.new("Frame")

	const uiCorner = Instance.new("UICorner")
	uiCorner.Parent = frame

	const uiCorner2 = Instance.new("UICorner")
	uiCorner2.Parent = frame

	return frame
end)() else nil
do
	const frame = Instance.new("Frame")

	if extra then
		extra.Parent = frame
	end

	const instance = hud:FindFirstChild("Old")
	if instance then
		instance.Parent = frame
	end

	hud:WaitForChild("Fixed").Parent = frame
	cards[1]:Clone().Parent = frame

	if not isVip then
		const textLabel = Instance.new("TextLabel")
		textLabel.Name = "Preço"
		textLabel.Parent = frame
	end

	frame.Parent = hud
end

return Module
