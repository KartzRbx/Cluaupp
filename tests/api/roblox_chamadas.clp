!server
link @roblox.Players as Players
link @roblox.TweenService as TweenService

<< Chamadas que parecem erradas e não são: nenhuma pode ser recusada.
template<T> T Same(T value) {
    return value
}

void Show(any value) {
    post(value)
}

void OnTouched(BasePart hit) {
    post(hit.Name)
}

RemoteEvent remote = RemoteEvent { Name = "R" }
Part part = Part { Name = "A" }
any loose = 5

<< Opcionais, null e o que se repete no fim.
part.FindFirstChild("A")
part.FindFirstChild("A", true)
part.FindFirstChild("A", null)
part.WaitForChild("A")
part.WaitForChild("A", 5)
part.SetAttribute("Coins", null)
part.SetAttribute(loose, part.Position)
part.SetAttribute(Same("Coins"), 1)
wait()
wait(1)
spawn(Show, 1)
spawn(func() { post("a") })
delay(1, Show, "b")
thread later = delay(0.5, func() { post("c") })
cancel(later)
spawn(Coroutine.running())

<< Uma classe filha, um Instance que é um Player, um int num float.
for (Instance player in Players.GetPlayers()) {
    remote.FireClient(player)
    remote.FireClient(player, 1, "a", true)
}
Tween tween = TweenService.Create(part, TweenInfo(1), { Size = Vector3(1, 2, 3) })
tween.Play()
TweenService.Create(part, TweenInfo(0.5, Enum.EasingStyle::Quad), {})

<< Construtores com mais de um jeito de chamar.
array<CFrame> frames = {
    CFrame(), CFrame(Vector3(1, 2)), CFrame(Vector3(), Vector3.one), CFrame(1, 2, 3),
    CFrame(0, 0, 0, 0, 0, 0, 1), CFrame(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
}
array<UDim2> sizes = { UDim2(), UDim2(1, 0, 1, 0), UDim2(UDim(0, 1), UDim(0.5, 2)), UDim2.fromOffset(1.5, 2) }
array<Color3> colors = { Color3(), Color3(1, 0.5, 0), Color3.fromRGB(255, 0, 0) }
array<NumberSequence> fades = {
    NumberSequence(1), NumberSequence(0, 1), NumberSequence({ NumberSequenceKeypoint(0, 1), NumberSequenceKeypoint(1, 0, 0.5) })
}
array<ColorSequence> tints = { ColorSequence(Color3()), ColorSequence(Color3(), Color3(1, 1, 1)) }
array<BrickColor> bricks = { BrickColor("Bright red"), BrickColor(194), BrickColor(Color3()), BrickColor(1, 0, 0) }
Random dice = Random()
post(dice.NextNumber() + dice.NextNumber(1, 2) + dice.NextInteger(1, 6))
Vector3 top = Vector3(1, 2).Max(Vector3.one, Vector3.zero)
RaycastParams params = RaycastParams()
params.AddToFilter(part)
array<Instance> ignored = { part }
params.AddToFilter(ignored)

<< Quem escuta pode querer menos, ou any.
part.Touched.Connect(OnTouched)
part.Touched.Connect(func() { post("tocou") })
part.Touched.Once(Show)
remote.OnServerEvent.Connect(func(Player player) { post(player.Name) })
remote.OnServerEvent.Connect(func(Player player, string item, number count) { post(item .: count) })
Player first = Players.PlayerAdded.Wait()
post(first.Name)
post(frames[0])
post(len(sizes) + len(colors) + len(fades) + len(tints) + len(bricks))
post(top)
