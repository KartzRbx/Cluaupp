<< O HUD, criado por código: moedas, melhorias, renascimento e ranking.
!client
link @roblox.Players as Players
link @roblox.TweenService as TweenService
link @clpp.math as Math
link "../shared/Config.clp" as Config
link "../shared/Numbers.clp" as Numbers
link "../shared/Progress.clp" as Progress
link "../shared/Remotes.flare" as Remotes
link "../shared/Wire.clp" as Wire
link "./Notices.clp" as Notices

const Color3 INK = Color3.fromRGB(30, 28, 45)
const TweenInfo COUNT = TweenInfo(0.35, Enum.EasingStyle::Quad)

void Round(GuiObject target, number radius) {
    UICorner { CornerRadius = UDim(0, radius), Parent = target }
}

TextButton Button(Frame parent, string text, Color3 color, func<void> onClick) {
    TextButton button = TextButton {
        Text = text,
        Size = UDim2(1, 0, 0, 44),
        BackgroundColor3 = color,
        TextColor3 = Color3(1, 1, 1),
        TextSize = 18,
        FontFace = Font.fromEnum(Enum.Font::GothamBold),
        AutoButtonColor = true,
        Parent = parent
    }
    Round(button, 12)
    button.Activated.Connect(func() {
        onClick()
    })
    return button
}

Frame Column(ScreenGui screen, string name, Vector2 anchor, UDim2 place, UDim2 size) {
    Frame frame = Frame {
        Name = name,
        AnchorPoint = anchor,
        Position = place,
        Size = size,
        BackgroundTransparency = 1,
        Parent = screen
    }
    UIListLayout {
        Padding = UDim(0, 8),
        SortOrder = Enum.SortOrder::LayoutOrder,
        Parent = frame
    }
    return frame
}

export def Hud {
    Progress.Progress Progress = {}
    ScreenGui Screen
    Frame Notices
    TextLabel Coins
    TextButton Rebirth
    TextLabel Ranking
    dictionary<Config.UpgradeKind, TextButton> Buttons = {}
    << O número na tela corre até o de verdade.
    NumberValue Shown

    void Refresh() {
        for (Config.UpgradeKind kind in Config.UPGRADES) {
            Config.UpgradeInfo info = Config.INFO[kind]
            TextButton button = @Buttons[kind]
            float cost = @Progress.Cost(kind)
            button.Text = `${info.Icon} ${info.Title} ${@Progress.Level(kind)} · ${Numbers.Short(cost)}`
            button.BackgroundTransparency = @Progress.Coins >= cost ? 0.0 : 0.5
        }
        @Rebirth.Text = `Renascer · ${Numbers.Short(@Progress.RebirthCost())}`
        TweenService.Create(@Shown, COUNT, { Value = @Progress.Coins }).Play()
    }

    void OnWallet(Remotes.Wallet wallet) {
        Wire.Unpack(wallet, @Progress)
        @Refresh()
    }

    void ShowRanking() {
        array<Remotes.Row> rows = Remotes.Ranking.Invoke(Remotes.Ranking { top = 5 })
        string text = "RANKING"
        number place = 1
        for (Remotes.Row row in rows) {
            text = text .: `\n${place}. ${row.name} · ${Numbers.Short(row.coins)} (${row.rebirths})`
            place++
        }
        @Ranking.Text = text
    }
}

export Hud Create() {
    PlayerGui gui = Players.LocalPlayer.WaitForChild("PlayerGui")
    ScreenGui screen = ScreenGui { Name = "Hud", ResetOnSpawn = false, Parent = gui }
    Frame menu = Column(screen, "Menu", Vector2(0, 0.5), UDim2(0, 16, 0.5, 0), UDim2(0, 260, 0, 260))
    TextLabel coins = TextLabel {
        Name = "Moedas",
        AnchorPoint = Vector2(0.5, 0),
        Position = UDim2(0.5, 0, 0, 12),
        Size = UDim2.fromOffset(240, 48),
        BackgroundColor3 = INK,
        TextColor3 = Color3.fromRGB(255, 220, 90),
        TextSize = 28,
        FontFace = Font.fromEnum(Enum.Font::GothamBlack),
        Text = "0",
        Parent = screen
    }
    Round(coins, 14)
    TextLabel ranking = TextLabel {
        Name = "Ranking",
        AnchorPoint = Vector2(1, 0),
        Position = UDim2(1, -16, 0, 12),
        Size = UDim2.fromOffset(220, 160),
        BackgroundColor3 = INK,
        BackgroundTransparency = 0.3,
        TextColor3 = Color3(1, 1, 1),
        TextSize = 15,
        TextYAlignment = Enum.TextYAlignment::Top,
        FontFace = Font.fromEnum(Enum.Font::GothamMedium),
        Text = "RANKING",
        Parent = screen
    }
    Round(ranking, 14)
    Hud hud = Hud {
        Screen = screen,
        Notices = Column(screen, "Avisos", Vector2(0.5, 1), UDim2(0.5, 0, 1, -110), UDim2(0, 320, 0, 170)),
        Coins = coins,
        Ranking = ranking,
        Rebirth = Button(menu, "Renascer", Color3.fromRGB(170, 90, 230), func() {
            Remotes.Rebirth.Fire()
        }),
        Shown = NumberValue {}
    }
    for (Config.UpgradeKind kind in Config.UPGRADES) {
        hud.Buttons[kind] = Button(menu, "", Color3.fromRGB(70, 120, 230), func() {
            Remotes.Buy.Fire(Remotes.Buy { upgrade = Wire.ToWire(kind) })
        })
    }
    hud.Shown.Changed.Connect(func(any value) {
        hud.Coins.Text = `$ ${Numbers.Short(hud.Shown.Value)}`
    })
    Remotes.Wallet.Connect(func(Remotes.Wallet wallet) {
        hud.OnWallet(wallet)
    })
    Remotes.Notice.Connect(func(Remotes.Notice notice) {
        Notices.Show(hud.Notices, notice)
    })
    hud.Refresh()
    return hud
}
