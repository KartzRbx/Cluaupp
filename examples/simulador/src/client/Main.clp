!client
link @roblox.Players as Players
link @roblox.UserInputService as UserInputService
link "../shared/Board.clp" as Board
link "../shared/Remotes.flare" as Remotes
link "./Camera.clp" as Camera
link "./Coins.clp" as Coins
link "./Hud.clp" as Hud
link "./Pets.clp" as Pets
link "./Trail.clp" as Trail

Board.Board board = Board.Generate(Remotes.World.Invoke())
Hud.Hud hud = Hud.Create()
Trail.Trail trail = { Board = board }
bool isTrailOn = true

Camera.Start()
Pets.Start()
Coins.Start(board)

UserInputService.InputBegan.Connect(func(InputObject input, bool isHandled) {
    if (isHandled) {
        return
    }
    if (input.UserInputType == Enum.UserInputType::MouseButton1 or input.UserInputType == Enum.UserInputType::Touch) {
        Remotes.Click.Fire()
        Camera.Shake(3.0)
        return
    }
    match (input.KeyCode) {
        Enum.KeyCode::E, Enum.KeyCode::ButtonX => Remotes.Click.Fire()
        Enum.KeyCode::R => Remotes.Rebirth.Fire()
        Enum.KeyCode::T => isTrailOn = not isTrailOn
        Enum.KeyCode::One => Remotes.Buy.Fire(Remotes.Buy { upgrade = Remotes.Upgrade::Power })
        _ => {}
    }
})

spawn(func() {
    while (true) {
        hud.ShowRanking()
        wait(5.0)
    }
})

while (true) {
    wait(0.5)
    Pets.Of(Players.LocalPlayer).Resize(hud.Progress.PetSlots())
    optional<Model> character = Players.LocalPlayer.Character
    if (character == null or not isTrailOn) {
        continue
    }
    Vector3 position = character.GetPivot().Position
    optional<Board.Cell> goal = Coins.Nearest(position)
    if (goal != null) {
        trail.Show(position, goal)
    }
}
