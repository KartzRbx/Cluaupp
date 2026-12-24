<< Um módulo do cliente: !client com export.
!client
link "../shared/Preco.clp" as Preco

export void Mostrar() {
    post(Preco.MOEDAS[0])
}
