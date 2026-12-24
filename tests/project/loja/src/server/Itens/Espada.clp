!server
link "../../shared/Preco.clp" as Preco

export number Custo() {
    return Preco.Total(10)
}
