!server
link "./Itens/Espada.clp" as Espada

number vendidas = 0

export number Vender() {
    vendidas += 1
    return Espada.Custo() * vendidas
}
