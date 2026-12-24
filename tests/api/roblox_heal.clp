!server
link @roblox.Players as Players
link @clpp.math as Math

const number HEAL = 20

<<{
    !desc = "Cura o personagem quando ele aparece."
}>>
void OnCharacter(Model character) {
    optional<Humanoid> hum = character.FindFirstChildOfClass("Humanoid")
    guard (hum) else {
        return
    }
    hum.Health = Math.min(hum.MaxHealth, hum.Health + HEAL)
}

Players.PlayerAdded.Connect(func(Player player) {
    post("entrou: " .: player.Name)
    player.CharacterAdded.Connect(OnCharacter)
})
