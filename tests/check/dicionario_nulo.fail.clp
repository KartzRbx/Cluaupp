link @clpp.table as Table

<< Nenhuma destas guarda um null.
dictionary<string, array<optional<number>>> grid = { ["a"] = { null, 2 } }
dictionary<string, number> coins = { ["ana"] = 3 }
optional<number> found = find(coins, "bia") ? coins["bia"] : null
remove(coins, "ana")
post(Table.get(coins, "ana", 0))

dictionary<string, optional<number>> best = { }              << expect: um dictionary não guarda null no Roblox: a chave sumiria. Use dictionary<string, number> e deixe sem a chave o que não tem valor
dictionary<string, any> bag = { ["sword"] = 1 }
bag["sword"] = null                                          << expect: Para tirar a chave, use remove(d, k)
dictionary<string, any> made = {
    ["a"] = 1,
    ["b"] = null                                             << expect: a chave sumiria
}
<< O que é any pode ser uma tabela do Luau: ninguém sabe.
any record = bag
record["sword"] = null
void Clear(dictionary<string, optional<number>> scores, optional<number> last) {
    scores["ana"] = 3
    scores["bia"] = null                                     << expect: Use dictionary<string, number>
    scores["caio"] = last                                    << expect: Use dictionary<string, number>
}
post(len(best) .: len(made) .: (found == null))
Clear(best, 2)
