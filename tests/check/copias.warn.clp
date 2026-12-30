<< Uma lambda que muda uma variável da função muda só a cópia dela.
!client
link @roblox.Players as Players

bool doArquivo = false

void Slider(TextButton knob) {
    bool isHeld = false
    knob.Activated.Connect(func() {
        isHeld = true                         << warn: 'isHeld' muda só dentro desta lambda
    })
    Players.PlayerAdded.Connect(func(Player player) {
        if (isHeld) {
            post(player.Name)
        }
    })
}

void Espera(array<Player> players) {
    number waiting = len(players)
    for (Player player in players) {
        spawn(func() {
            post(player.Name)
            waiting--                         << warn: a linha 27 não vê a mudança
        })
    }
    while (waiting > 0) {
        wait()
    }
}

<< Lida antes da lambda, mas no mesmo laço.
void Volta() {
    number vezes = 0
    while (vezes < 3) {
        spawn(func() {
            vezes += 1                        << warn: 'vezes'
        })
        wait()
    }
}

void Dentro() {
    auto fora = func() {
        number n = 0
        auto soma = func() {
            n += 1                            << warn: a linha 50 não vê a mudança
        }
        soma()
        post(n)
    }
    fora()
}

<< Daqui para baixo está tudo certo.
def Estado {
    bool IsHeld = false
}

void Certo(TextButton knob) {
    Estado estado = {}
    knob.Activated.Connect(func() {
        estado.IsHeld = true
        doArquivo = true
    })
    post(estado.IsHeld)
    post(doArquivo)

    << Só ela usa: um contador dela.
    number cliques = 0
    knob.Activated.Connect(func() {
        cliques += 1
        post(cliques)
    })

    << A cópia de propósito: cada uma fica com o seu número.
    number i = 0
    while (i < 3) {
        spawn(func() {
            post(i)
        })
        i += 1
    }

    << Lida só antes.
    number vidas = 3
    post(vidas)
    knob.Activated.Connect(func() {
        vidas -= 1
        post(vidas)
    })

    << Outra variável com o mesmo nome.
    number total = 1
    knob.Activated.Connect(func() {
        number total = 0
        total += 1
        post(total)
    })
    post(total)
}
