<< Uma árvore dentro de um def: ela é criada antes dele, sem função em volta.
!client
link @roblox.Players as Players

def View {
    ScreenGui Gui
    TextLabel Title
    number Count
}

PlayerGui playerGui = Players.LocalPlayer.WaitForChild("PlayerGui")

View Create(string text) {
    TextLabel title = TextLabel { Text = text }
    View view = View {
        Title = title,
        Gui = ScreenGui {
            Name = "Shop",
            Children = { title, Frame { Children = { UICorner {} } } }
        },
        Count = 1
    }
    view.Gui.Parent = playerGui
    return view
}

View main = View {
    Gui = ScreenGui { Children = { TextLabel { Text = "b" } }, Parent = playerGui },
    Title = TextLabel { Text = "a" }
}
post(main.Count + Create("Loja").Count)
