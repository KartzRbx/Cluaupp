# Cluaupp

**Jogos de Roblox em [CL++](https://github.com/KartzRbx/CLpp).** Você escreve
CL++, o Cluaupp confere com os tipos da Roblox e gera Luau para o Rojo.

> **Branch `refactor/total`: refatoração completa em andamento.** O Cluaupp foi
> reescrito do zero em CL++. O antigo (1.5.1, Node/TypeScript) continua na
> branch `main` até a versão 2.0.0.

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
| [`docs/comecar.md`](docs/comecar.md) | instalar, criar um jogo e o primeiro script |
| [`docs/plano.md`](docs/plano.md) | as etapas, o que cada uma entrega e como é testada |
| [`docs/arquitetura.md`](docs/arquitetura.md) | o caminho de um arquivo `.clp` até o Studio |
| [`docs/decisoes.md`](docs/decisoes.md) | as decisões de sintaxe e as que ainda estão em aberto |
| [`docs/sintaxe.md`](docs/sintaxe.md) | cada recurso da CL++ e do Roblox, e o Luau que ele gera |
| [`docs/libs.md`](docs/libs.md) | Signal (sinais), Janitor (limpeza) e DataServiceV2 (dados salvos) |
| [`docs/promise.md`](docs/promise.md) | Promise (valores que ainda vão chegar) |
| [`docs/saida-luau.md`](docs/saida-luau.md) | como o Luau gerado é organizado e formatado |
| [`src/`](src/README.md) | o Cluaupp, em CL++ |
| [`libs/`](libs/README.md) | as libs que vão com ele, em CL++ |
| `runtime/` | os módulos Luau que o jogo gerado usa |
| [`api/`](api/README.md) | os dados da API da Roblox |
| [`templates/`](templates/README.md) | o que o `init` copia |
| [`tests/`](tests/README.md) | os testes de cada etapa |
| `tools/pacote.clp` | monta o Cluaupp que roda sem a CL++ instalada (testado por `tests/pacote.sh`) |

## O executável

```
clpp-boot --no-check tools/pacote.clp <clpp-boot> <pasta std da CL++> <saída>
```

A pasta de saída tem tudo e pode ir para qualquer lugar: ponha-a no `PATH` e use
`cluaupp init`, `cluaupp build`, `cluaupp serve`...

## Rodar pelo código

Precisa da [CL++ 0.1.3+](https://github.com/KartzRbx/CLpp/releases), que ainda não
saiu: até lá, compile o `bootstrap/` do repositório dela.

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
