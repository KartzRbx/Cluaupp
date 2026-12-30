<< O placar: quem ganhou mais primeiro. Empatados dividem o lugar (1, 1, 3) e
<< ficam em ordem de nome.
!as Ranking

export def Score {
    << Dois jogadores podem ter o mesmo nome; o UserId é de um só.
    number UserId
    string Name
    number Coins
    number Place
}

<< Põe a lista em ordem, com o lugar de cada um.
export void Order(array<Score> scores) {
    sort(scores, func(Score a, Score b) -> bool {
        return a.Coins != b.Coins ? a.Coins > b.Coins : a.Name < b.Name
    })
    for (number i in 0 .. len(scores)) {
        bool isTied = i > 0 and scores[i - 1].Coins == scores[i].Coins
        scores[i].Place = isTied ? scores[i - 1].Place : i + 1
    }
}

<< Quem está em primeiro: mais de um quando empatam, ninguém numa lista vazia.
export array<Score> Leaders(array<Score> scores) {
    Order(scores)
    array<Score> first = {}
    for (Score score in scores) {
        if (score.Place == 1) {
            push(first, score)
        }
    }
    return first
}
