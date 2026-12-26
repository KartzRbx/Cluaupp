<< Listas com null: copiar, congelar, guardar em any e num dicionário.
link @clpp.table as Table
def Item { string Name }
array<optional<number>> a = { 1, null, 3 }
array<optional<number>> b = Table.copy(a)
b[1] = 2
post(a)
post(b)
b[0] = null
array<optional<number>> frio = { 1, null }
freeze(frio)
post(isfreeze(frio))
post(len(frio))
post(len(b))
const array<optional<string>> C = { null, "x", null }
post(len(C))
post(C)
for (optional<string> s in C) { post(s == null ? "nada" : s) }
array<any> livre = { 1 }
push(livre, null)
push(livre, "fim")
post(len(livre))
post(livre)
dictionary<string, array<optional<number>>> d = {}
d["k"] = { null, 5 }
push(d["k"], null)
post(len(d["k"]))
template<T> array<T> Mesma(array<T> x) { return x }
array<u8> bytes = { 1, 2 }
array<u8> outra = Mesma(bytes)
push(outra, 3)
post(bytes)
