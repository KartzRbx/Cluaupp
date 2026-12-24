!client
link @roblox.Players as Players

Color3 red = Color3.fromRGB(255, 0, 0)
UDim2 half = UDim2.fromScale(0.5, 0.5) + UDim2(0, 10, 0, 10)
Vector2 mid = Vector2(1, 2) / 2
post(red.ToHex())
post(half.X.Scale + mid.Magnitude)

Part base = Part { Name = "Base" }
Part copy = base.Clone()
copy.Parent = Workspace
optional<Humanoid> late = copy.WaitForChild("Humanoid", 5)
if (late != null) {
    post(late.Health)
}
Players.PlayerAdded.Once(func(Player player) {
    post(player.Name)
})
Vector3 back = -Vector3.zAxis * 2
number total = 0
for (Instance child in copy.GetChildren()) {
    if (child:is<BasePart>) {
        total += 1
    }
}
post(total)
post(back)
