<< sort com uma função: um placar de jogadores e uma lista em buffer.
link @roblox.Players as Players

def Linha {
    string Nome
    number Pontos
}

export array<Linha> Placar(dictionary<string, number> pontos) {
    array<Linha> linhas = {}
    for (Player player in Players.GetPlayers()) {
        push(linhas, Linha { Nome = player.Name, Pontos = pontos[player.Name] })
    }
    sort(linhas, func(Linha a, Linha b) -> bool {
        return a.Pontos > b.Pontos
    })
    return linhas
}

export array<i16> Maiores(array<i16> alturas) {
    sort(alturas, func(i16 a, i16 b) -> bool { return a > b })
    return alturas
}
