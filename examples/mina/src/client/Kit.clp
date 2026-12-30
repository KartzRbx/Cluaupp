<< As peças que todas as telas usam. Um componente é uma função que devolve a
<< instância pronta.
!client
!as Kit

export const Color3 INK = Color3.fromRGB(28, 26, 40)
export const Color3 PANEL = Color3.fromRGB(44, 41, 62)
export const Color3 GOLD = Color3.fromRGB(255, 205, 60)
export const Color3 GREEN = Color3.fromRGB(80, 190, 110)
export const Color3 RED = Color3.fromRGB(225, 85, 85)
export const Color3 WHITE = Color3(1, 1, 1)

export UICorner Round(number radius) {
    return UICorner { CornerRadius = UDim(0, radius) }
}

export TextLabel Label(string name, string text, UDim2 size, number textSize) {
    return TextLabel {
        Name = name,
        Text = text,
        Size = size,
        BackgroundTransparency = 1,
        TextColor3 = WHITE,
        TextSize = textSize,
        TextWrapped = true,
        FontFace = Font.fromEnum(Enum.Font::GothamBold)
    }
}

export TextButton Button(string name, string text, Color3 color, func<void> onClick) {
    return TextButton {
        Name = name,
        Text = text,
        Size = UDim2(0, 110, 0, 40),
        BackgroundColor3 = color,
        TextColor3 = WHITE,
        TextSize = 16,
        FontFace = Font.fromEnum(Enum.Font::GothamBold),
        Children = Round(10),
        Activated = onClick
    }
}

<< Uma linha das listas: texto à esquerda, botão à direita.
export Frame Row(string name, string title, string detail, Color3 color, TextButton button) {
    button.AnchorPoint = Vector2(1, 0.5)
    button.Position = UDim2(1, -10, 0.5, 0)
    return Frame {
        Name = name,
        Size = UDim2(1, -8, 0, 60),
        BackgroundColor3 = PANEL,
        Children = {
            Round(10),
            Frame { Name = "Faixa", Size = UDim2(0, 6, 1, 0), BackgroundColor3 = color, BorderSizePixel = 0 },
            TextLabel {
                Name = "Texto",
                Text = `${title}\n${detail}`,
                Position = UDim2.fromOffset(18, 0),
                Size = UDim2(1, -150, 1, 0),
                BackgroundTransparency = 1,
                TextColor3 = WHITE,
                TextSize = 15,
                TextXAlignment = Enum.TextXAlignment::Left,
                FontFace = Font.fromEnum(Enum.Font::GothamMedium)
            },
            button
        }
    }
}

<< Uma janela no meio da tela, com uma lista que rola. Começa fechada.
export def Window {
    Frame Root
    ScrollingFrame List
    << Cria as linhas com o que o jogador tem agora.
    func<array<Frame>> Rows

    void Toggle() {
        @Root.Visible = not @Root.Visible
        @Refresh()
    }

    << Troca tudo que está na lista; fechada, espera abrir.
    void Refresh() {
        guard (@Root.Visible) else {
            return
        }
        for (Instance child in @List.GetChildren()) {
            if (child:is<Frame>) {
                child.Destroy()
            }
        }
        number order = 0
        for (Frame row in @Rows()) {
            row.LayoutOrder = order
            row.Parent = @List
            order++
        }
    }
}

export Window CreateWindow(string name, string title, func<array<Frame>> rows) {
    ScrollingFrame list = ScrollingFrame {
        Name = "Lista",
        Position = UDim2.fromOffset(12, 52),
        Size = UDim2(1, -24, 1, -64),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        CanvasSize = UDim2(),
        AutomaticCanvasSize = Enum.AutomaticSize::Y,
        ScrollBarThickness = 6,
        Children = {
            UIListLayout { Padding = UDim(0, 8), SortOrder = Enum.SortOrder::LayoutOrder }
        }
    }
    Frame root = Frame {
        Name = name,
        AnchorPoint = Vector2(0.5, 0.5),
        << Um pouco para baixo: em cima ficam as moedas e a corrida.
        Position = UDim2(0.5, 0, 0.5, 30),
        Size = UDim2.fromOffset(440, 420),
        BackgroundColor3 = INK,
        Visible = false,
        Children = {
            Round(16),
            Label("Titulo", title, UDim2(1, 0, 0, 48), 22),
            list
        }
    }
    root.AddTag("Janela")
    return Window { Root = root, List = list, Rows = rows }
}
