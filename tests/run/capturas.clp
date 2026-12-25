<< Só uma lambda usa a variável: vai a própria, sem cópia. Se mais alguém a usa,
<< ou se um laço cria várias lambdas, cada uma leva a sua cópia.
void Try(func<void> f) {
    f()
    f()
}
void Once() {
    bool taken = false
    Try(func() -> void {
        if (taken) { return }
        taken = true
        post("uma vez")
    })
}
Once()
Once()
void Twice() {
    number count = 0
    for (number i in 0 .. 2) {
        Try(func() -> void {
            count += 1
            post(count)
        })
    }
}
Twice()
void Nested() {
    number count = 0
    func<void> outer = func() -> void {
        func<void> inner = func() -> void {
            count += 1
            post(count)
        }
        inner()
        inner()
    }
    outer()
    outer()
}
Nested()
void Later() {
    number count = 0
    func<void> add = func() -> void {
        count += 1
        post(count)
    }
    count = 10
    add()
    post(count)
}
Later()
dictionary<string, number> bag = {}
if (not find(bag, "a")) {
    post("vazio")
}
bool same = true == not find(bag, "a")
post(same)
void Two() {
    number n = 0
    array<func<void>> made = {}
    push(made, func() -> void { n += 1; post(n) })
    push(made, func() -> void { n += 1; post(n) })
    made[0]()
    made[1]()
}
Two()
