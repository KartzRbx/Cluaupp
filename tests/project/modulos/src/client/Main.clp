!client
link "./Tela.lua" as Tela
link "../../Packages/Sinal.lua" as Sinal
link "../shared/Placar.clp" as Placar

auto sinal = Sinal.novo()
sinal.Ligar(Tela.mostrar)
sinal.Avisar(Placar.Resumo({ "Ana", "Bia" }))
