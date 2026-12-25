<< Avisos que sobem na tela e somem, com som e cor pelo tom.
!client
link @roblox.TweenService as TweenService
link "../shared/Remotes.flare" as Remotes

const number MAX_SHOWN = 4
const TweenInfo SHOW = TweenInfo(0.25, Enum.EasingStyle::Back, Enum.EasingDirection::Out)
const TweenInfo HIDE = TweenInfo(0.4, Enum.EasingStyle::Quad, Enum.EasingDirection::In)

Color3 ColorOf(Remotes.Tone tone) {
    << O `_` é o Special: ver Wire.clp.
    match (tone) {
        Remotes.Tone::Good => return Color3.fromRGB(90, 200, 120)
        Remotes.Tone::Bad => return Color3.fromRGB(230, 90, 90)
        _ => return Color3.fromRGB(255, 200, 60)
    }
}

array<TextLabel> shown = {}

void Dismiss(TextLabel label) {
    number at = find(shown, label)
    guard (at >= 0) else {
        return
    }
    remove(shown, at)
    Tween fade = TweenService.Create(label, HIDE, { TextTransparency = 1, BackgroundTransparency = 1 })
    fade.Completed.Once(func(any _) {
        label.Destroy()
    })
    fade.Play()
}

export void Show(Frame list, Remotes.Notice notice) {
    TextLabel label = TextLabel {
        Text = notice.text,
        Size = UDim2.fromScale(1, 0),
        BackgroundColor3 = ColorOf(notice.tone),
        BackgroundTransparency = 0.1,
        TextColor3 = Color3(1, 1, 1),
        TextScaled = true,
        FontFace = Font.fromEnum(Enum.Font::GothamBold),
        Parent = list
    }
    UICorner { CornerRadius = UDim(0, 10), Parent = label }
    push(shown, label)
    if (len(shown) > MAX_SHOWN) {
        Dismiss(shown[0])
    }
    TweenService.Create(label, SHOW, { Size = UDim2(1, 0, 0, 36) }).Play()
    delay(3.0, func() {
        Dismiss(label)
    })
}
