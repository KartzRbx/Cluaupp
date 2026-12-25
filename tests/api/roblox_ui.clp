!client
link @roblox.Players as Players

PlayerGui playerGui = Players.LocalPlayer.WaitForChild("PlayerGui")
bool isVip = true
array<Frame> cards = {}
export ScreenGui menu = ScreenGui { Children = Title("Menu"), Parent = playerGui }

void Buy() {
    post("comprou")
}

TextLabel Title(string text) {
    return TextLabel { Text = text }
}

<< No return, as variáveis da árvore ficam direto na função.
Frame Card(string name, bool isNew) {
    return Frame {
        Name = name,
        Children = {
            UICorner {},
            Title(name),
            Title("!"),
            isNew ? TextLabel { Name = "New Badge", Text = "novo" } : null
        }
    }
}

void Mount(Frame frame) {
    frame.Parent = playerGui
}

Frame Pick(Frame first, Frame second) {
    return second
}

void Refresh(string text) {
    TextButton again = TextButton {
        Parent = playerGui,
        Text = text,
        Activated = func() { Refresh("de novo") }
    }
    << O último comando da função não precisa do bloco.
    Mount(Frame { Children = { again } })
}

<< O Parent vai para o fim, não importa onde foi escrito.
ScreenGui {
    Parent = playerGui,
    Name = "Shop",
    Children = {
        Frame {
            Size = UDim2(0.4, 0, 0.5, 0),
            Children = {
                TextLabel { Text = "Loja" },
                TextButton {
                    Name = "Buy Button",
                    Text = "Comprar",
                    Activated = func() { Buy() }
                },
                TextButton {
                    Activated = Buy,
                    MouseEnter = func(number x, number y) -> void { post(x + y) }
                },
                TextButton {}
            }
        }
    }
}

<< Uma variável, uma chamada, um array, uma condição.
ScreenGui hud = ScreenGui {
    Name = "HUD",
    Parent = playerGui,
    ChildAdded = func(Instance child) { post(child.Name) },
    Children = { cards, isVip ? Card("vip", true) : { Title("a"), Title("b") } }
}

<< Dentro de uma chamada a árvore vem antes; onde a ordem mudaria, uma função.
Mount(Frame { Children = Title("x") })
for (number i in 0 .. 3) {
    push(cards, Frame { Name = "Card" .: i, Children = { UICorner {} } })
}
Mount(Pick(Card("a", false), Frame { Children = { Title("b") } }))
cards[0] = Frame { MouseEnter = func(number x, number y) { post(x) } }
optional<Frame> extra = isVip ? Frame { Children = { UICorner {}, UICorner {} } } : null
Frame {
    Parent = hud,
    Children = { extra, hud.FindFirstChild("Old"), hud.WaitForChild("Fixed"), cards[0].Clone(), null, isVip ? null : TextLabel { Name = "Preço" } }
}
