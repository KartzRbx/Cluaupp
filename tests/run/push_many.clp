<< push com vários valores guarda todos, na ordem.
number calls = 0
number Next() {
    calls += 1
    return calls
}

array<number> list = {}
push(list, Next(), Next(), Next())
post(list)

array<u8> bytes = {}
push(bytes, 7, 8)
post(len(bytes))
if (calls == 3) { push(list, 4, 5) }
post(list)
