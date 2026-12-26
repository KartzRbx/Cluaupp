<< Arredondar nunca dá "-0", e um enum compara as listas que guarda por
<< identidade, como o `==` de fora.
link @clpp.math as Math

def Item {
    string Name = "x"
}

value def Point {
    number X = 0
}

enum class Inner {
    One(number n),
    Many(array<number> items)
}

enum class Data {
    List(array<number> items),
    Table(dictionary<string, number> values),
    Object(Item item),
    Place(Point at),
    Nested(Inner inner),
    Pair(number n, string s)
}

post(Math.round(-0.4))
post(Math.ceil(-0.5))
post(Math.round(-2.6) * 2)
post(10 - Math.round(2.4))
post("dano: " .: Math.round(-0.2))

Item one = {}
array<number> list = { 1 }
post(Data::List({ 1 }) == Data::List({ 1 }))
post(Data::List(list) == Data::List(list))
post(Data::Table({ ["a"] = 1 }) == Data::Table({ ["a"] = 1 }))
post(Data::Object(one) == Data::Object(one))
post(Data::Object(Item {}) != Data::Object(Item {}))
post(Data::Place(Point { X = 1 }) == Data::Place(Point { X = 1 }))
post(Data::Nested(Inner::One(1)) == Data::Nested(Inner::One(1)))
post(Data::Nested(Inner::Many({ 1 })) == Data::Nested(Inner::Many({ 1 })))
post(Data::Pair(1, "a") == Data::Pair(1, "a"))
post(Data::Pair(1, "a") == Data::Pair(2, "a"))
array<Data> all = { Data::List({ 1 }), Data::Pair(1, "a") }
post(find(all, Data::Pair(1, "a")))
post(find(all, Data::List({ 1 })))
