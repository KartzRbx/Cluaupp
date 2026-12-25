<< Uma loja em interface declarativa: a árvore da tela está escrita como aparece.
!client
link @roblox.Players as Players
link @clpp.json as Json
link "../shared/Cores.luau" as Cores

def Item {
    string Name
    number Price
}

array<Item> items = {
    Item { Name = "Espada", Price = 10 },
    Item { Name = "Escudo", Price = 25 },
    Item { Name = "Poção", Price = 5 }
}
number coins = 40
number bought = 0

TextLabel balance = TextLabel {
    Name = "Saldo", Text = "40 moedas", Size = UDim2.fromScale(1, 0.2), LayoutOrder = 0,
    BackgroundTransparency = 1.0, TextScaled = true, TextColor3 = Color3(1, 1, 1)
}

void Buy(Item item) {
    guard (coins >= item.Price) else {
        balance.Text = "Faltam moedas"
        return
    }
    coins -= item.Price
    bought += 1
    balance.Text = coins .: " moedas"
    balance.SetAttribute("Bought", bought)
    post("comprou " .: item.Name)
}

TextButton Row(Item item, number order) {
    return TextButton {
        Name = item.Name,
        Text = item.Name .: " · " .: item.Price,
        Size = UDim2.fromScale(1, 0.2),
        LayoutOrder = order,
        TextScaled = true,
        BackgroundColor3 = Cores.clarear(Cores.Principal, order * 0.15),
        Children = { UICorner { CornerRadius = UDim(0, 8) } },
        Activated = func() {
            Buy(item)
        }
    }
}

array<TextButton> rows = {}
for (Item item in items) {
    push(rows, Row(item, len(rows) + 1))
}

ScreenGui {
    Name = "Loja",
    Parent = Players.LocalPlayer.WaitForChild("PlayerGui"),
    Children = {
        Frame {
            Name = "Janela",
            AnchorPoint = Vector2(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(0.3, 0.5),
            BackgroundColor3 = Color3.fromRGB(30, 30, 45),
            Children = {
                UIListLayout { SortOrder = Enum.SortOrder::LayoutOrder, Padding = UDim(0.03, 0) },
                balance,
                rows
            }
        }
    }
}
post(Json.stringify(dictionary<string, any>({ ["coins"] = coins, ["items"] = len(items) })))
