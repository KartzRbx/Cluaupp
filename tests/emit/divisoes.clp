<< `/` e `%` entre inteiros: direto quando nada é negativo, uma conta curta
<< quando o divisor é um número escrito, e o Clpp só no resto.
const number SIDE = 48

number Signed(number n) {
    number row = n / SIDE
    return row * 3 + n % SIDE
}

number Unsigned(u16 n) {
    number row = n / SIDE
    return row / 2 + n % SIDE
}

number Unknown(number a, number b) {
    return a / b + a % b
}

i8 Fits(number n) {
    return n % 100
}

number Changed(u16 n) {
    number left = n / 2
    left -= 10
    return left / 2
}
