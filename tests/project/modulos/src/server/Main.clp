!server
link "./Banco.luau"
link "../shared/Contador.luau" as Contador
link "../shared/Placar.clp" as Placar

auto pontos = Contador.novo(1)
pontos["aoMudar"] = func(number valor) -> void {
    post("mudou " .: valor)
}
pontos.somar(2)
<< Entre colchetes, a função guardada no campo, sem o objeto na frente.
pontos["aoMudar"](7)

number saldo = Banco.Guardar(5 * Banco.taxa())
Placar.Placar placar = Placar.Placar { Nome = "Ana" }
placar.Mudou.Ligar(func(string texto) -> void {
    post(texto)
})
placar.Marcar(saldo)
