<< Módulos Luau ligados: quem recebe o objeto na chamada, e quem não.
link "./luau/Caixa.luau" as Caixa
link "./luau/Grupo"

def Loja {
    any Estoque = Caixa.nova("estoque")

    string Guardar(string item) {
        @Estoque.Por(item)
        return @Estoque.Texto()
    }
}

<< Função do módulo com `.`, método do objeto com `:`, um depois do outro.
auto caixa = Caixa.nova("caixa")
post(caixa.Por("maçã").Por("pão").Texto())
post(caixa.dono.nome)
post(caixa.itens[0])

Loja loja = Loja {}
post(loja.Guardar("espada"))

<< `function Grupo:Somar` no arquivo: a chamada leva o módulo.
Grupo.Somar(2)
post(Grupo.Somar(3))
post(Grupo.dobro(4))
post(Grupo.Texto.repetir("ab", 2))

<< Uma função guardada num campo: entre colchetes, sem o objeto.
any botao = { ["clicar"] = func(string quem) -> void { post("clicou " .: quem) } }
botao["clicar"]("Bia")

<< O mesmo método, escolhido por extenso.
post(caixa["Texto"](caixa))

<< Uma classe do Luau aponta para si mesma: o texto dela tem fim.
post(Caixa)
