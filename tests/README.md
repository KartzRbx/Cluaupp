# tests/ — testes

| Pasta | O que confere | Como roda | Etapa |
| --- | --- | --- | --- |
| `piso/` | a estrutura do repositório | `clpp-boot test tests/piso` | 0 |
| `check/` | erros esperados do alvo Roblox | `clpp-boot check --expect` | 1 |
| `emit/` | Luau gerado igual ao esperado (`x.clp` + `x.luau`) | runner do Cluaupp | 2, 3 |
| `run/` | o Luau gerado roda e imprime o esperado | Lune | 2 |
| `api/` | declarações geradas a partir do dump pequeno | runner do Cluaupp | 3 |
| `project/` | `build` completo + `rojo build` sem erro | CI | 4 |

Regra: toda etapa só fecha com os testes dela no CI.
