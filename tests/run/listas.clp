<< Um laço percorre a lista como ela era no começo, mesmo que outra função mude
<< o tamanho dela; e enums com dados são achados pelo que têm dentro.
link @clpp.table as Table

array<string> enemies = { "a", "b", "c" }

void Kill(string name) {
    remove(enemies, find(enemies, name))
}

<< Por dentro de duas funções.
void Hit(string name) {
    Kill(name)
}

array<string> All() {
    return enemies
}

for (string name in enemies) {
    post(name)
    Hit(name)
}
post(enemies)
push(enemies, "d")
push(enemies, "e")
for (string name in All()) {
    post(name)
    Kill(name)
}

void Clear(array<number> list) {
    while (len(list) > 0) {
        pop(list)
    }
}

def World {
    array<number> Items = { 1, 2, 3 }
    array<func<number, void>> Listeners
    array<u8> Bytes = { 4, 5 }

    void Drop(number item) {
        remove(@Items, find(@Items, item))
    }

    void Each() {
        for (number item in @Items) {
            post(item)
            @Drop(item)
        }
    }

    void Grow() {
        push(@Items, 9)
        push(@Bytes, 9)
    }

    void Tell(number n) {
        for (func<number, void> listener in @Listeners) {
            listener(n)
        }
    }
}

World world = {}
world.Each()
post(world.Items)
world.Items = { 1, 2 }
for (number item in world.Items) {
    post(item)
    if (len(world.Items) < 8) {
        world.Grow()
    }
}
for (u8 byte in world.Bytes) {
    post(byte)
    if (len(world.Bytes) < 9) {
        world.Grow()
    }
}
for (number item in world.Items) {
    if (len(world.Items) < 20) {
        push(world.Items, item)
    }
}
post(world.Items)
<< Quem escuta pode se tirar da lista no meio do aviso.
push(world.Listeners, func(number n) -> void {
    post("um " .: n)
    remove(world.Listeners, 0)
})
push(world.Listeners, func(number n) -> void {
    post("dois " .: n)
})
world.Tell(1)
world.Tell(2)
array<number> numbers = { 1, 2, 3 }
for (number n in numbers) {
    post(n)
    Clear(numbers)
}

<< ------------------------------------------------------------ enums

enum class Outer {
    In(Late what),
    Many(array<Late> all),
    Me(array<Outer> inside),
    None
}

enum class Late {
    X,
    Y(float size)
}

post(Outer::In(Late::X))
post(Outer::Many({ Late::X, Late::Y(2.0) }))
post(Outer::Me({ Outer::None, Outer::In(Late::Y(1.0)) }))

array<Late> found = { Late::Y(1.0), Late::X, Late::Y(1.0) }
post(find(found, Late::Y(1.0)) .: " " .: find(found, Late::X) .: " " .: find(found, Late::Y(3.0)))
post(Table.contains(found, Late::Y(1.0)) .: " " .: Table.contains(found, Late::Y(3.0)))
post(Table.indexOf(found, Late::Y(1.0)))
post(Table.count(found, Late::Y(1.0)))
post(Table.unique(found))
array<array<number>> rows = { { 1 } }
post(find(rows, { 1 }))

<< O `_` vazio e o guard entre inteiros.
void Show(Late late, number size) {
    guard (size >= 2) else {
        post("pequeno")
        return
    }
    match (found[size - 2]) {
        Late::Y(big) => post(big)
        _ => {}
    }
    match (late) {
        Late::X => post("x")
        _ => {}
    }
}
Show(Late::X, 1)
Show(Late::X, 2)
Show(Late::Y(1.0), 3)
