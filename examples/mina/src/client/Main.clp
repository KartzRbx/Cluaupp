<< Monta as telas e liga o teclado: B abre a loja, e M a mochila.
!client
link @roblox.Players as Players
link @roblox.UserInputService as UserInputService
link "./Bag.clp" as Bag
link "./Hud.clp" as Hud
link "./Kit.clp" as Kit
link "./Pick.clp" as Pick
link "./Shop.clp" as Shop

<< Uma janela por vez.
void Open(Kit.Window window, Kit.Window other) {
    other.Root.Visible = false
    window.Toggle()
}

void ToggleShop() {
    Open(Shop.WINDOW, Bag.WINDOW)
}

void ToggleBag() {
    Open(Bag.WINDOW, Shop.WINDOW)
}

PlayerGui gui = Players.LocalPlayer.WaitForChild("PlayerGui")
Hud.Start(gui)
Shop.Start()
Bag.Start()
Pick.Start()

ScreenGui {
    Name = "Janelas",
    ResetOnSpawn = false,
    Parent = gui,
    Children = {
        Frame {
            Name = "Menu",
            AnchorPoint = Vector2(0, 0.5),
            Position = UDim2(0, 16, 0.5, 0),
            Size = UDim2.fromOffset(110, 90),
            BackgroundTransparency = 1,
            Children = {
                UIListLayout { Padding = UDim(0, 10) },
                Kit.Button("Loja", "Loja [B]", Kit.GREEN, ToggleShop),
                Kit.Button("Mochila", "Mochila [M]", Kit.PANEL, ToggleBag)
            }
        },
        Shop.WINDOW.Root,
        Bag.WINDOW.Root
    }
}

UserInputService.InputBegan.Connect(func(InputObject input, bool processed) {
    if (processed) {
        return
    }
    match (input.KeyCode) {
        Enum.KeyCode::B => ToggleShop()
        Enum.KeyCode::M => ToggleBag()
        _ => {}
    }
})
