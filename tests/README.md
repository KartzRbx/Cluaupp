# tests/ — testes

| Pasta | O que confere | Como roda | Etapa |
| --- | --- | --- | --- |
| `piso/` | a estrutura do repositório | `clpp-boot test tests/piso` | 0 |
| `check/` | erros esperados (`<< expect: ...`) | `run/equivalence.py` | 1 |
| `emit/` | Luau gerado igual ao esperado (`x.clp` + `x.luau`) | runner do Cluaupp | 2, 3 |
| `run/` | o Luau gerado roda e imprime o mesmo que a CL++ | `run/equivalence.py` | 2 |
| `luau/` | o mesmo, com módulos Luau ligados (só o Cluaupp os entende) | `run/equivalence.py` | F35 |
| `api/` | código com a API da Roblox (`x.clp` + `x.luau`), usando o dump pequeno | `run/equivalence.py` | 3 |
| `project/` | `build` completo + `rojo build` sem erro | CI | 4 |
| `arena/` | uma partida do jogo de `examples/arena` num Roblox simulado | `run/equivalence.py` | F35 |
| `mina/` | o jogo de `examples/mina`, do servidor às telas: loja, dados salvos, corrida, empates e um cliente que mente | `run/equivalence.py` | F35 |

Regra: toda etapa só fecha com os testes dela no CI.
