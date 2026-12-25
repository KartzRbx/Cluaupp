<< Um módulo da CL++ que guarda um objeto de um módulo Luau.
link "./Contador.luau" as Contador
link "./Lista" as Lista
link "../../Packages/Sinal.lua" as Sinal

export def Placar {
    string Nome
    any Pontos = Contador.novo(0)
    any Mudou = Sinal.novo()

    void Marcar(number quanto) {
        number total = @Pontos.somar(quanto)
        @Mudou.Avisar(@Nome .: ": " .: total)
    }
}

export string Resumo(array<string> nomes) {
    number quantos = Lista.tamanho(nomes)
    string juntos = Lista.Texto.juntar(nomes, ", ")
    return quantos .: " de " .: Contador.LIMITE .: ": " .: juntos
}
