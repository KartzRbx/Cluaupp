# Cluaupp

**Jogos de Roblox em [CL++](https://github.com/KartzRbx/CLpp).** Você escreve
CL++, o Cluaupp confere com os tipos da Roblox e gera Luau para o Rojo.

> **Branch `refactor/total`: refatoração completa em andamento.** O Cluaupp
> está sendo reescrito em CL++ para a CL++ self-hosted. O host antigo (1.5.1,
> Node/TypeScript) está em [`legacy/`](legacy/LEGACY.md) só para consulta.

```clpp
!server
link @roblox.Players as Players

Players.PlayerAdded.Connect(func(Player player) {
    post("entrou: " .: player.Name)
})
```

## Onde está cada coisa

| | |
| --- | --- |
| [`docs/plano.md`](docs/plano.md) | as etapas, o que cada uma entrega e como é testada |
| [`docs/arquitetura.md`](docs/arquitetura.md) | o caminho de um arquivo `.clp` até o Studio |
| [`docs/decisoes.md`](docs/decisoes.md) | as decisões de sintaxe e as que ainda estão em aberto |
| [`docs/sintaxe.md`](docs/sintaxe.md) | cada recurso da CL++ e do Roblox, e o Luau que ele gera |
| [`docs/saida-luau.md`](docs/saida-luau.md) | como o Luau gerado é organizado e formatado |
| [`src/`](src/README.md) | o Cluaupp, em CL++ |
| [`tests/`](tests/README.md) | os testes de cada etapa |

## Rodar

Precisa da [CL++ 0.1.2+](https://github.com/KartzRbx/CLpp/releases).

```
clpp-boot --no-check src/cluaupp.clp api                 baixa a lista de classes da Roblox (uma vez)
clpp-boot --no-check src/cluaupp.clp init meu-jogo       cria um jogo
clpp-boot --no-check src/cluaupp.clp build meu-jogo      gera o Luau dele
clpp-boot --no-check src/cluaupp.clp serve meu-jogo      gera, abre o `rojo serve` e gera de novo ao salvar
clpp-boot --no-check src/cluaupp.clp trace "<erro>" meu-jogo   mostra a linha do .clp de um erro do Roblox
clpp-boot --no-check src/cluaupp.clp check src/Server    confere uma pasta ou um arquivo
clpp-boot --no-check src/cluaupp.clp emit Heal.clp       mostra o Luau gerado
```

`clpp_packages/clpp.path` diz onde está a pasta `src` da CL++, e a variável
`CLPP_STD` onde está a pasta `std`.

Testes: `python tests/run/equivalence.py --strict` (com `ROBLOX_TYPES`
apontando para o `globalTypes.d.luau` do luau-lsp) e
`clpp-boot test tests/piso`.
