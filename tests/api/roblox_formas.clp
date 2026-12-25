<< O Luau que um dev escreveria: constantes no topo, instâncias soltas com
<< nome, `for k, v` e o match sem um bloco a mais.
!client
link @roblox.Players as Players
link "./roblox_mola.clp" as Mola

const Vector3 UP = Vector3(0, 4, 0)
const Color3 RED = Color3.fromRGB(255, 0, 0)
const float HEIGHT = 2.5
const Vector3 TOP = UP * HEIGHT

dictionary<Player, Part> marks = {}

void Mark(Player player) {
    Part {
        Name = player.Name,
        Position = TOP,
        Parent = Workspace
    }
    Part { Name = "Sombra", Parent = Workspace }
    marks[player] = Part { Name = "Marca", Position = UP }
}

void Clear() {
    for (Player player in marks) {
        Part mark = marks[player]
        mark.Destroy()
    }
    for (Player player in marks) {
        Part mark = marks[player]
        mark.Name = player.Name
    }
    if (not find(marks, Players.LocalPlayer)) {
        return
    }
    remove(marks, Players.LocalPlayer)
}

void Check(Part part) {
    post(part.Material.Name .: " " .: Enum.Material::Neon.Value)
    match (part.Material) {
        Enum.Material::Neon => {
            match (part.Name) {
                "Sol" => post("sol")
                _ => {}
            }
        }
        _ => {}
    }
}

Mola.Spring spring = Mola.Spring { Speed = 2.0 }
post(spring.Target)
Players.PlayerAdded.Connect(Mark)
Players.PlayerRemoving.Connect(func(Player player) {
    Clear()
})
Part sun = Part { Name = "Sol" }
sun.GetPropertyChangedSignal("Name").Connect(func() {
    post("mudou")
})
Check(sun)
