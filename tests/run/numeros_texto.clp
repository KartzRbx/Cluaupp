<< O texto dos números: nenhum inteiro sai "-0", e Math.min, max e clamp com
<< number e float misturados saem do tipo de quem ganhou.
link @clpp.math as Math

const number SIDE = 3
number zero = 0
number two = 2
float half = 0.5
float twoFloat = 2.0

post(-zero)
post(-SIDE)
post(-0)
post("" .: -zero)
post(`${-zero} ${-two}`)
post(zero * -5)
post(-two * zero)
post("x" .: zero * -5)
post(-(zero * 3))
post(0 - zero)
post(two + -zero)
post(-zero == 0)
post(two > -two)
array<number> list = { -zero, zero * -1 }
post(list)
push(list, -list[0])
post(-list[0])
post(list)
any loose = -zero
post(loose)
for (number i in -zero .. 2) {
    post(i)
}

post(-zero * SIDE)
post(-zero - zero)
post(Math.max(-zero, zero * -1))

void Steps(number from, number side) {
    number turned = -from
    post(turned)
    for (number i in -from .. 1) {
        post(`i ${i}`)
    }
    number product = from * side
    post(product)
    post("p " .: product)
    auto other = side * from
    post(other)
}
Steps(0, -4)
Steps(2, -4)

<< Um float tem o sinal, nos dois.
float none = 0.0
post(-none)
post(none * -5.0)
post(Math.floor(-none))
post(Math.fract(-1.0))
post(Math.fract(-1.25))
post(Math.round(-0.2))
post(-1 / two)

post(Math.min(1, 2.5))
post(Math.min(3, 2.5))
post(Math.max(two, 1.5))
post("" .: Math.max(two, 1.5))
post(`${Math.min(two, twoFloat)} ${Math.min(twoFloat, two)}`)
post(Math.max(two, twoFloat))
post(Math.max(twoFloat, two))
post(Math.min(1.5, half))
post(Math.min(zero, -two))
post(Math.clamp(half, 0, 100))
post(Math.clamp(half - 3.0, 0, 100))
post(Math.clamp(half * 1000.0, 0, 100))
post(Math.clamp(twoFloat, 0, 100))
post(Math.clamp(5, 0.5, 2.5))
post(Math.clamp(1, 0, 3))
post("vida: " .: Math.clamp(twoFloat * 100.0, 0, 100) .: "%")
post(two > 1 ? 1 : 2.5)
post(two < 1 ? 1 : 2.0)
post("t " .: (two < 1 ? 1 : 2.0))
post(two > 1 ? Math.min(two, twoFloat) : 1)
