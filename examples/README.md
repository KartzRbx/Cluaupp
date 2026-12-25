# examples/: jogos de exemplo

Projetos completos em CL++, que o CI também monta.

| Pasta | O que é |
| --- | --- |
| `arena/` | ondas de inimigos: partida, inventário, combate com efeitos, NPCs, loja, leaderstats e remotes `.flare` |

    cluaupp build examples/arena
    rojo serve examples/arena

O `arena` precisa de dois jogadores para começar (`MIN_PLAYERS`, em
`src/shared/Rounds.clp`). No Studio: Test, com 2 clientes.

Os testes também usam o `arena`: as regras dele rodam na CL++ e no Luau
(`tests/run/arena.clp`), e uma partida inteira roda num Roblox simulado
(`tests/arena/`).
