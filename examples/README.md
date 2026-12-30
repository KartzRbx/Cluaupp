# examples/: jogos de exemplo

Projetos completos em CL++. A suíte (`tests/run/equivalence.py`) monta cada um
e confere no Rojo e no luau-lsp.

| Jogo | O que mostra |
| --- | --- |
| `arena/` | ondas de inimigos: partida, inventário, combate com efeitos, NPCs, loja, leaderstats e remotes `.flare` |
| `mina/` | simulador completo: dados salvos com DataServiceV2, loja conferida no servidor, mascotes, poções, corrida do ouro numa máquina de estados, placar com empates e telas declarativas |
| `simulador/` | clicker com melhorias e renascimento, mascotes com molas, tabuleiro em buffers com busca de caminho, câmera, HUD e remotes em `.flare` |
| `tela/` | uma loja em interface declarativa (`Children`, `Activated`), com cores de um módulo Luau comum |

    cluaupp build examples/arena
    rojo serve examples/arena

O `arena` precisa de dois jogadores para começar (`MIN_PLAYERS`, em
`src/shared/Rounds.clp`). No Studio: Test, com 2 clientes. As regras dele rodam
na CL++ e no Luau (`tests/run/arena.clp`), e uma partida inteira roda num Roblox
simulado (`tests/arena/`). O `mina` roda do servidor às telas em `tests/mina/`. As contas do `simulador` estão em `tests/contas.clp`.

Os testes usam `api/fixtures/exemplos.api`, o pedaço da API da Roblox que os
exemplos citam. Ao usar uma classe nova, rode `cluaupp api` e depois
`python tests/run/api_dos_exemplos.py`.
