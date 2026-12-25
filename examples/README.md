# examples/: jogos de exemplo

Projetos completos em CL++. A suíte (`tests/run/equivalence.py`) monta cada um,
confere no Rojo e no luau-lsp, e roda `tests/*.clp` na CL++ e no Luau.

| Jogo | O que mostra |
| --- | --- |
| `simulador/` | clicker com melhorias e renascimento, mascotes com molas, tabuleiro em buffers com busca de caminho, câmera, HUD e remotes em `.flare` |

Os testes usam `api/fixtures/exemplos.api`, o pedaço da API da Roblox que os
exemplos citam. Ao usar uma classe nova, rode `cluaupp api` e depois
`python tests/run/api_dos_exemplos.py`.
