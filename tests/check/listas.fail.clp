<< Listas que o Luau não sabe ordenar, contar ou salvar, e um def genérico escrito
<< como uma função.
link @clpp.table as Table
link @clpp.json as Json

template<T> def Caixa {                       << expect: num def o tipo vai depois do nome: def Caixa<T>
    array<T> Itens
}
def Linha {
    number Pontos
}
def Ordenada {
    number Pontos

    bool operator <(Ordenada other) {
        return @Pontos < other.Pontos
    }
}
array<Linha> linhas = {}
sort(linhas)                                  << expect: falta o operator < em Linha
array<Ordenada> certas = {}
sort(certas)
array<optional<number>> vagas = { 1, null }
sort(vagas)                                   << expect: sort põe em ordem números e textos
sort(linhas, func(Linha a, Linha b) -> bool { return a.Pontos > b.Pontos })
sort(linhas, 1)                               << expect: sort precisa de uma função que diz quem vem primeiro
sort(vagas, func(optional<number> a, optional<number> b) -> bool { return a == null })   << expect: sort não funciona com uma lista que pode ter null
post(Table.sum(vagas))                        << expect: @clpp.table.sum não funciona com uma lista que pode ter null
post(Table.contains(vagas, null))
post(Json.stringify(vagas))                   << expect: uma lista com null no meio
