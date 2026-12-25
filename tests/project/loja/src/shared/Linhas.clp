<< Cada texto com # confere a linha que o `cluaupp trace` devolve.
link "./Preco.clp" as Preco

enum class Pedido {
    Compra(number valor),
    Troca(string nome),
    Nada
}

export string Tipo(number n) {
    if (n > 10) {
        return "#grande"
    } else if (n > 5) {
        return "#medio"
    } else {
        return "#pequeno"
    }
}

export void Atende(number n) {
    Pedido pedido = Pedido::Compra(n)
    match (pedido) {
        Pedido::Compra(valor) => post(Preco.Total(valor) .: "#compra")
        Pedido::Troca(nome) => {
            post(nome .: "#troca")
        }
        Pedido::Nada => post("#nada")
    }
    auto avisa = func(string texto) -> void {

        post(texto .: "#dentro")
    }
    avisa("#chama")
    try {
        report("#falha")
    } catch (problema) {
        post(problema .: "#pegou")
    }
    array<string> lista = {
        "um texto comprido para a tabela quebrar em varias linhas no Luau",
        "outro texto comprido para a tabela quebrar em varias linhas"
    }
    for (string item in lista) {
        post(item .: "#item")
    }
    while (n > 0) {
        n -= 1
        post("#volta")
    }
}

export def Conta {
    number Saldo

    void Mostra() {
        post(@Saldo .: "#saldo")
    }
}

export void Mostra(Instance onde) {
    ScreenGui {
        Parent = onde,
        Name = "#tela",
        Children = {
            TextButton {
                Text = "#botao",
                Activated = func() {
                    post("#clique")
                }
            },
            TextLabel {
                Text = "#texto"
            }
        }
    }
}
