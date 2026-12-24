number vida = "cem"                   << expect: number
string Nome() {
    return 3                          << expect: string
}
post(vida .: Nome())
post(sobra)                           << expect: sobra
