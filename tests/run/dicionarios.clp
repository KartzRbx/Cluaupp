<< Dicionários com chaves de número não são listas, e o que muda no meio de um
<< for não entra nele.
link @clpp.table as Table

dictionary<number, string> names = {}
names[0] = "zero"
names[1] = "um"
names[2] = "dois"
post(len(names))
remove(names, 1)
post(len(names))
dictionary<number, string> empty = {}
post(len(empty) .: " " .: empty)

<< No texto, a chave aparece.
dictionary<number, number> one = { [1] = 10 }
post(one)
post(`${one}`)
array<dictionary<number, bool>> listed = { { [1] = true } }
post(listed)
dictionary<number, dictionary<number, string>> deep = { [1] = { [1] = "a" } }
post(deep)
enum class Shape { Slots(dictionary<number, number> at), Named(string name) }
post(Shape::Slots({ [1] = 2 }))
post(Shape::Named("a\"b"))
post(Table.copy(one))
def Bag { dictionary<number, number> Items = {} }
Bag bag = {}
bag.Items[1] = 5
bag.Items[2] = 6
post(len(bag.Items))

<< Aspas, barras e quebras de linha dentro de uma coleção.
array<string> escaped = { "a\"b", "c\\d", "e\nf", "t\tg" }
post(escaped)
dictionary<string, array<number>> quoted = { ["x\"y"] = { 1 } }
post(quoted)

<< Chaves novas dentro do laço ficam para a próxima vez.
dictionary<number, string> marks = {}
for (number i in 0 .. 5) {
    marks[i] = "v" .: i
}
for (number key in marks) {
    marks[key + 100] = "novo"
}
post(len(marks))
for (number key in marks) {
    if (key >= 100) {
        remove(marks, key)
    }
}
post(len(marks))

<< O mesmo quando quem muda é uma função guardada.
def Bus {
    dictionary<number, func<number, void>> Handlers = {}
    number Next
    number Seen

    number On(func<number, void> handler) {
        @Next++
        @Handlers[@Next] = handler
        return @Next
    }

    void Fire(number value) {
        for (number id in @Handlers) {
            @Handlers[id](value)
        }
    }
}
Bus bus = {}
bus.On(func(number value) {
    bus.Seen += 1
    bus.On(func(number other) { bus.Seen += 10 })
})
bus.Fire(1)
post(bus.Seen .: " " .: len(bus.Handlers))
bus.Fire(1)
post(bus.Seen .: " " .: len(bus.Handlers))
