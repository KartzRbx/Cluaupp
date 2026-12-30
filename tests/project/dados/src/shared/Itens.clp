<< O que aparece dentro dos dados salvos, num arquivo à parte.
export enum class Rank {
    Novice,
    Hero(string title, u8 stars)
}

export enum class Element { Fire, Ice }

export def Item {
    string Name
    u16 Power = 1
}

<< Vai para um buffer quando está num array.
export value def Spot {
    i16 X
    i16 Y
}
