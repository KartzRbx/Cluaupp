<< Os campos de um def são calculados na ordem em que foram escritos, não na do
<< def.
def Pair {
    number A
    number B
}

number Take(string who, number value) {
    post(who)
    return value
}

array<number> bag = { 1, 2, 3 }
Pair popped = Pair { B = pop(bag), A = pop(bag) }
post(popped.A .: " " .: popped.B)
Pair taken = Pair { B = Take("b", 1), A = Take("a", 2) }
post(taken.A .: " " .: taken.B)

Pair Make() {
    return Pair { B = Take("depois", 3), A = Take("antes", 4) }
}
post(Make().A)
