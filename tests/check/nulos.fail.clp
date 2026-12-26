<< Respostas da Roblox que podem ser null.
!server
link @roblox.Players as Players

Part lava = Part { Name = "Lava" }
RaycastResult hit = Workspace.Raycast(Vector3(), Vector3(), RaycastParams())  << expect: use optional<RaycastResult>
Humanoid body = lava.FindFirstChildOfClass("Humanoid")  << expect: use optional<Humanoid>
Player owner = Players.GetPlayerFromCharacter(Workspace)  << expect: use optional<Player>
post(Players.GetPlayerFromCharacter(Workspace).Name)    << expect: compare com null antes de usar 'Name'
optional<Humanoid> found = lava.FindFirstChildOfClass("Humanoid")
post(found.Health)                                      << expect: 'Health' is read from a value that may be null
if (found != null and found.Health > 0) {
    post(found.Health)
}

void Hurt(optional<Humanoid> target) {
    guard (target != null) else {
        return
    }
    target.Health = 0
}

Player Owner(Model character) {
    return Players.GetPlayerFromCharacter(character)    << expect: use optional<Player>
}
Hurt(body)
post(Owner(Workspace))
