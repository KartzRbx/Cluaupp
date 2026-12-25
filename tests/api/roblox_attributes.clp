<< O tipo de um atributo vem da variável, e é conferido quando o jogo roda.
!server
Part part = Part { Name = "A" }
optional<number> maybe = part.GetAttribute("Level")
optional<u8> small = part.GetAttribute("Small")
optional<f32> speed = part.GetAttribute("Speed")
optional<Color3> tint = part.GetAttribute("Tint")
optional<Enum.Material> look = part.GetAttribute("Look")
number level = maybe != null ? maybe : 1
auto x = part.GetAttribute("Level")
if (level == part.GetAttribute("Level")) {
    post("igual")
}
void Show(optional<string> name) {
    post(name)
}
Show(part.GetAttribute("Name"))
part.GetAttributeChangedSignal("Level").Connect(func() -> void { post("mudou") })
part.SetAttribute("Level", level + 1)
post(x)
post(small)
post(speed)
post(tint)
post(look)
