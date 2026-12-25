--!strict
-- Gerado pelo Cluaupp a partir de roblox_chamadas.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

----- Dependencies -----
const Clpp = require("./Clpp")

----- Definitions -----
const function Same<T>(value: T): T
	return value
end

const function Show(value: any)
	print(Clpp.text(value))
end

const function OnTouched(hit: BasePart)
	print(hit.Name)
end

----- Main -----
local remote = Instance.new("RemoteEvent")
remote.Name = "R"
local part = Instance.new("Part")
part.Name = "A"
local loose: any = 5
part:FindFirstChild("A")
part:FindFirstChild("A", true)
part:FindFirstChild("A", nil)
part:WaitForChild("A")
const _ = Clpp.cast(part:WaitForChild("A", 5), "Instance") :: Instance?
part:SetAttribute("Coins", nil)
part:SetAttribute(loose, part.Position)
part:SetAttribute(Same("Coins"), 1)
task.wait()
task.wait(1)
task.spawn(Show, 1)
task.spawn(function()
	print("a")
end)
task.delay(1, Show, "b")
local later: thread = task.delay(0.5, function()
	print("c")
end)
task.cancel(later)
task.spawn(coroutine.running())
for _, player in Players:GetPlayers() do
	remote:FireClient(player :: Player)
	remote:FireClient(player :: Player, 1, "a", true)
end
local tween: Tween = TweenService:Create(part, TweenInfo.new(1), { Size = Vector3.new(1, 2, 3) })
tween:Play()
TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {})
local frames: { CFrame } = {
	CFrame.new(),
	CFrame.new(Vector3.new(1, 2)),
	CFrame.new(Vector3.new(), Vector3.one),
	CFrame.new(1, 2, 3),
	CFrame.new(0, 0, 0, 0, 0, 0, 1),
	CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1),
}
local sizes: { UDim2 } = {
	UDim2.new(),
	UDim2.new(1, 0, 1, 0),
	UDim2.new(UDim.new(0, 1), UDim.new(0.5, 2)),
	UDim2.fromOffset(1.5, 2),
}
local colors: { Color3 } = { Color3.new(), Color3.new(1, 0.5, 0), Color3.fromRGB(255, 0, 0) }
local fades: { NumberSequence } = {
	NumberSequence.new(1),
	NumberSequence.new(0, 1),
	NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0, 0.5) }),
}
local tints: { ColorSequence } = {
	ColorSequence.new(Color3.new()),
	ColorSequence.new(Color3.new(), Color3.new(1, 1, 1)),
}
local bricks: { BrickColor } = {
	BrickColor.new("Bright red"),
	BrickColor.new(194),
	BrickColor.new(Color3.new()),
	BrickColor.new(1, 0, 0),
}
local dice: Random = Random.new()
print(Clpp.float(dice:NextNumber() + dice:NextNumber(1, 2) + dice:NextInteger(1, 6)))
local top: Vector3 = Vector3.new(1, 2):Max(Vector3.one, Vector3.zero)
local params: RaycastParams = RaycastParams.new()
params:AddToFilter(part)
local ignored: { Instance } = { part }
params:AddToFilter(ignored)
part.Touched:Connect(OnTouched)
part.Touched:Connect(function()
	print("tocou")
end)
part.Touched:Once(Show)
remote.OnServerEvent:Connect(function(player: Player)
	print(player.Name)
end)
remote.OnServerEvent:Connect(function(player: Player, item: string, count: number)
	print(item .. count)
end)
local first: Player = Players.PlayerAdded:Wait()
print(first.Name)
print(Clpp.text(frames[1]))
print(#sizes + #colors + #fades + #tints + #bricks)
print(Clpp.text(top))
