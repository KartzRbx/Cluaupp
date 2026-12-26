<< Chaves novas e valores trocados no meio de um laço sobre o dicionário.
dictionary<string, number> d = { ["a"] = 1, ["b"] = 2 }
number soma = 0
for (string k in d) {
    d["a"] = 10
    d["b"] = 20
    d["novo"] = 5
    soma += d[k]
}
post(soma)
post(len(d))
dictionary<number, number> n = { [0] = 1, [1] = 2, [2] = 3 }
number total = 0
for (number k in n) {
    for (number j in n) { n[j] = 7 }
    total += n[k]
}
post(total)
dictionary<string, array<optional<number>>> l = { ["x"] = { null, 1 } }
for (string k in l) {
    push(l[k], null)
    l["y"] = { null }
}
post(len(l["x"]))
post(len(l))
array<dictionary<number, string>> m = { { [1] = "a\"b" } }
post(m)
