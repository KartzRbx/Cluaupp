<< Propriedades que podem ser nil, classes mais específicas e os eventos que
<< vêm de um método.
!server
link @roblox.Players as Players

Part lava = Part { Name = "Lava", Parent = Workspace }
lava.Touched.Connect(func(BasePart hit) {
    optional<Humanoid> body = hit.Parent.FindFirstChildOfClass("Humanoid")
    if (body != null) {
        body.Health = 0
        optional<Player> owner = Players.GetPlayerFromCharacter(body.Parent)
        post(owner != null)
    }
})
lava.GetPropertyChangedSignal("Position").Connect(func() {
    post(lava.Position.Y)
})
lava.GetPropertyChangedSignal("Name").Wait()

<< Um teste já prova que não é nil.
if (lava.Parent != null) {
    post(lava.Parent.Name)
}
Model map = lava.Parent
optional<Model> maybe = lava.Parent
optional<Instance> any = lava.Parent
post(map == maybe and any != null)
post(lava.IsDescendantOf(map.Parent))
lava.Parent = map.Parent
for (Player player in Players.GetPlayers()) {
    optional<Model> character = player.Character
    guard (character != null and character.PrimaryPart != null) else {
        continue
    }
    post(character.PrimaryPart.Position)
}

<< O dump diz Instance; a lista já vem com a classe certa.
for (auto part in Workspace.GetPartBoundsInRadius(Vector3.zero, 10)) {
    part.Anchored = true
}
array<BasePart> parts = Workspace.GetPartBoundsInRadius(Vector3.zero, 10)
array<Instance> things = parts
post(len(things))
