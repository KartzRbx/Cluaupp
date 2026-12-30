<< O que fica sempre na tela: moedas, corrida do ouro, placar e avisos.
!client
!as Hud
link @roblox.RunService as RunService
link @roblox.TweenService as TweenService
link @clpp.math as Math
link @clpp.time as Time
link "../shared/Remotes.flare" as Remotes
link "./Kit.clp" as Kit
link "./State.clp" as State

const TweenInfo COUNT = TweenInfo(0.35, Enum.EasingStyle::Quad)
const float NOTICE_TIME = 3.5

<< O número na tela corre até o de verdade.
NumberValue shown = NumberValue {}

TextLabel coins = TextLabel {
    Name = "Moedas",
    AnchorPoint = Vector2(0.5, 0),
    Position = UDim2(0.5, 0, 0, 12),
    Size = UDim2.fromOffset(220, 46),
    BackgroundColor3 = Kit.INK,
    TextColor3 = Kit.GOLD,
    TextSize = 26,
    FontFace = Font.fromEnum(Enum.Font::GothamBlack),
    Text = "0",
    Children = Kit.Round(14)
}

TextLabel round = Kit.Label("Corrida", "", UDim2.fromOffset(480, 28), 18)

TextLabel ranking = TextLabel {
    Name = "Placar",
    AnchorPoint = Vector2(1, 0),
    Position = UDim2(1, -16, 0, 12),
    Size = UDim2.fromOffset(230, 0),
    AutomaticSize = Enum.AutomaticSize::Y,
    BackgroundColor3 = Kit.INK,
    BackgroundTransparency = 0.25,
    TextColor3 = Kit.WHITE,
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment::Left,
    FontFace = Font.fromEnum(Enum.Font::GothamMedium),
    Text = "PLACAR",
    Children = {
        Kit.Round(12),
        UIPadding { PaddingLeft = UDim(0, 12), PaddingTop = UDim(0, 10), PaddingBottom = UDim(0, 10) }
    }
}

Frame notices = Frame {
    Name = "Avisos",
    AnchorPoint = Vector2(0.5, 1),
    Position = UDim2(0.5, 0, 1, -100),
    Size = UDim2.fromOffset(380, 160),
    BackgroundTransparency = 1,
    Children = UIListLayout {
        Padding = UDim(0, 6),
        SortOrder = Enum.SortOrder::LayoutOrder,
        VerticalAlignment = Enum.VerticalAlignment::Bottom
    }
}

Remotes.PhaseName phase = Remotes.PhaseName::Waiting
float phaseEndsAt = 0.0

Color3 ColorOf(Remotes.Tone tone) {
    match (tone) {
        Remotes.Tone::Good => return Kit.GREEN
        Remotes.Tone::Bad => return Kit.RED
        Remotes.Tone::Special => return Kit.GOLD
    }
}

string RoundText() {
    number seconds = Math.max(0, Math.ceil(phaseEndsAt - Time.clock()))
    match (phase) {
        Remotes.PhaseName::Waiting => return ""
        Remotes.PhaseName::Countdown => return `Corrida do ouro em ${seconds} s`
        Remotes.PhaseName::Rush => return `CORRIDA DO OURO! Tudo em dobro: ${seconds} s`
        Remotes.PhaseName::Results => return "Acabou a corrida!"
    }
}

export void Notify(string text, Remotes.Tone tone) {
    TextLabel notice = TextLabel {
        Name = "Aviso",
        Text = text,
        Size = UDim2(1, 0, 0, 34),
        BackgroundColor3 = ColorOf(tone),
        TextColor3 = Kit.INK,
        TextSize = 16,
        FontFace = Font.fromEnum(Enum.Font::GothamBold),
        Children = Kit.Round(10),
        Parent = notices
    }
    delay(NOTICE_TIME, func() {
        Tween fade = TweenService.Create(notice, COUNT, { TextTransparency = 1, BackgroundTransparency = 1 })
        fade.Completed.Once(func() {
            notice.Destroy()
        })
        fade.Play()
    })
}

void ShowRanking(array<Remotes.Row> rows) {
    string text = "PLACAR"
    for (Remotes.Row row in rows) {
        text = text .: `\n${row.place}. ${row.name} · ${row.coins}`
    }
    ranking.Text = text
}

export void Start(PlayerGui gui) {
    round.AnchorPoint = Vector2(0.5, 0)
    round.Position = UDim2(0.5, 0, 0, 64)
    round.TextStrokeTransparency = 0.4
    ScreenGui {
        Name = "Hud",
        ResetOnSpawn = false,
        << Os avisos aparecem por cima da loja.
        DisplayOrder = 1,
        Parent = gui,
        Children = { coins, round, ranking, notices }
    }
    shown.Changed.Connect(func(float value) {
        coins.Text = `$ ${Math.round(value)}`
    })
    State.Changed.Connect(func(State.Wallet wallet) {
        TweenService.Create(shown, COUNT, { Value = wallet.Coins }).Play()
        coins.TextColor3 = wallet.Boost != null ? Kit.GREEN : Kit.GOLD
    })
    Remotes.RoundChanged.Connect(func(Remotes.RoundChanged news) {
        phase = news.phase
        phaseEndsAt = Time.clock() + news.seconds
    })
    Remotes.RankingChanged.Connect(func(Remotes.RankingChanged news) {
        ShowRanking(news.rows)
    })
    Remotes.Notice.Connect(func(Remotes.Notice notice) {
        Notify(notice.text, notice.tone)
    })
    RunService.Heartbeat.Connect(func() {
        round.Text = RoundText()
    })
}
