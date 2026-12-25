<< `/` e `%` com sinal: truncam, nunca dão -0, e dividir por zero é um erro.
const number THREE = 3
const array<number> VALUES = { -100, -7, -6, -3, -2, -1, 0, 1, 2, 3, 6, 7, 100 }

void Literals(number n) {
    number by = n / 3
    number rest = n % 3
    post(n .: ": " .: by .: " " .: rest .: " " .: n / THREE .: " " .: n % THREE .: " " .: (n - 1) / 2 * 3 .: " " .: (0 - n % 4) .: " " .: (1 - n / 2))
    << Um -0 apareceria aqui.
    post(1.0 / (n / 200 + 1) .: " " .: n / 200 .: " " .: n % 1)
}

void Signed(number a, number b) {
    try {
        post(a / b .: " " .: a % b)
    } catch (e) {
        post(e)
    }
}

void Never(u16 n) {
    << Quem nasce sem sinal e não muda segue sem sinal.
    number half = n / 2
    number third = half / 3
    post(half .: " " .: third .: " " .: third % 5)
    number moved = n / 2
    moved -= 100
    post(moved / 3 .: " " .: moved % 3)
    moved /= 4
    post(moved)
    moved %= 3
    post(moved)
}

void Sizes(number n) {
    i8 small = n % 100
    i8 wraps = n % 1000
    u8 unsigned = n % 100
    post(small .: " " .: wraps .: " " .: unsigned)
}

for (number value in VALUES) {
    Literals(value)
    for (number by in { -3, 0, 2 }) {
        Signed(value, by)
    }
}
Never(9)
Never(500)
Sizes(-555)
Sizes(555)
Sizes(-99)
