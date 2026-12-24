!as Preco
link @clpp.vec as Vec

export const number IMPOSTO = 2
export const array<string> MOEDAS = { "ouro", "prata" }

export number Total(number valor) {
    const number taxa = valor * IMPOSTO
    return valor + taxa
}

export float Longe() {
    return Vec.Vec2 { X = 3.0, Y = 4.0 }.Length()
}
