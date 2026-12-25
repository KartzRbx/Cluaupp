<< Uma global com um def do mesmo arquivo, usada por uma função: o valor só
<< pode ser criado depois da definição do def.
def Coin {
    number Value = 1

    string Show() {
        return "moeda " .: @Value
    }
}

Coin First = { Value = 5 }
const Coin Second = {}
array<Coin> Many = { Coin { Value = 7 }, Coin {} }
array<Coin> Empty = {}

void ShowAll() {
    post(First.Show())
    post(Second.Show())
    for (Coin coin in Many) {
        post(coin.Show())
    }
    push(Empty, First)
    post(len(Empty))
}

ShowAll()
