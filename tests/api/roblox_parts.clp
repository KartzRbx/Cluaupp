!server
link @roblox.task as Task

Part door = Part {
    Parent = Workspace,
    Name = "Door",
    Anchored = true,
    Size = Vector3(4, 8, 1),
    Material = Enum.Material::Neon
}
Vector3 up = Vector3.yAxis * 3 + Vector3.zero
door.Position = door.Position + up
door.CFrame = CFrame.Angles(0, 1.5, 0) * CFrame(up)
post("altura " .: door.Position.Y .: " de " .: door.Name)

string Describe(BasePart part) {
    match (part.Material) {
        Enum.Material::Neon => return "brilha"
        _ => return "comum"
    }
}

optional<Part> handle = door.FindFirstChild("Handle")
if (handle) {
    handle.Anchored = false
    post(Describe(handle))
}
Humanoid hum = door.WaitForChild("Humanoid")
hum.Health -= 10

for (Instance child in Workspace.GetChildren()) {
    if (child:is<Part>) {
        child.Anchored = true
    }
}

array<Part> made = {}
for (number i in 0 .. 3) {
    push(made, Part { Name = "P" .: i, Parent = Workspace })
}

RBXScriptConnection link1 = door.Touched.Connect(func(BasePart hit) -> void {
    post(hit.Name)
    Task.wait(1.5)
    hit.Destroy()
})
BasePart first = door.Touched.Wait()
post(first.Name)
Task.spawn(func() -> void {
    link1.Disconnect()
})
