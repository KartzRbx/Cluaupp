# api/: dados da API da Roblox

| | |
| --- | --- |
| `dump/` | a lista de classes, baixada com `cluaupp api` (fora do git) |
| `overrides/types.api` | o que o dump não traz: `Vector3`, `CFrame`, `task`, operadores |
| `fixtures/mini.json` | um dump pequeno, para os testes |

O `init`, `build`, `serve` e `check` gravam essa lista no jogo, em
`.cluaupp/roblox.api`. É de lá que o editor da CL++ tira o autocomplete e os
erros da Roblox (`bootstrap/runtime/roblox.rs`, no repositório da CL++).
