!client

number total = 3
array<string> names = { "a" }
any thing = Workspace

def Pair {
    number First
}

void Nothing() {
}

Frame {
    Colour = 1,                                         << expect: Frame não tem 'Colour'
    Activated = Nothing,                                << expect: Frame não tem 'Activated'
    Kids = { TextLabel { } },                           << expect: os filhos vão em Children = { ... }
    MouseEnter = total,                                 << expect: Frame.MouseEnter é um evento: dê uma função
    Children = {
        TextLabel { Text = "ok" },
        total,                                          << expect: um filho tem de ser uma instância, e este valor é number
        names,                                          << expect: um filho tem de ser uma instância
        TextLable { },                                  << expect: 'TextLable' não é uma classe da Roblox
        Pair { },                                       << expect: e este valor é Pair
        "texto",                                        << expect: e este valor é string
        thing,                                          << expect: não dá para saber se este filho é uma instância
        Nothing(),                                      << expect: e este valor é void
        { Name = "a" },                                 << expect: um filho tem de ser uma instância
        UDim2(0, 0, 0, 0),                              << expect: e este valor é UDim2
        Player { },                                     << expect: Player não pode ser criado
        TextLabel {
            Text = "x",
            Parent = Workspace                          << expect: tire o Parent
        },
        TextLabel {
            Txt = "x"                                   << expect: TextLabel não tem 'Txt'
        }
    }
}
Player { Children = { } }                               << expect: Player não pode ser criado
TextButton {
    Children = { },
    Activated = func(string who) { post(who) }          << expect: Activated: o valor 1 é InputObject, mas a função recebe string
}
