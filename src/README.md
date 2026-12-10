# src/ — o Cluaupp, escrito em CL++

Todo o código do Cluaupp é CL++ e roda com o `clpp-boot` da CL++. Na
distribuição vira um executável só (`clpp-boot build --exe`).

| Pasta | O que faz | Etapa |
| --- | --- | --- |
| `cluaupp.clp` | ponto de entrada da linha de comando | 0 |
| `cli/` | os comandos: `init`, `check`, `build`, `serve` | 1, 4 |
| `target/` | as regras do alvo Roblox no checker (módulos proibidos, servidor e cliente) | 1 |
| `emit/` | o gerador de Luau: recebe a árvore checada e escreve `.luau` | 2 |
| `api/` | lê o API dump da Roblox e gera as declarações de tipos | 3 |
| `project/` | o projeto: `cluaupp.toml`, pastas, tipo de script, mapa do Rojo | 4 |
| `remotes/` | remotes tipados com validação gerada no servidor | 6 |

Regra: cada pasta só conversa com as vizinhas pelo que exporta. O
`emit/` não lê arquivos, o `project/` não gera Luau.
