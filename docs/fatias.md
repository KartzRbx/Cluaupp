# As fatias

As etapas de `plano.md` cortadas em pedaços pequenos. Regra: uma fatia só é
marcada como feita quando o teste da última coluna passa. Quem retoma o
trabalho começa pela primeira sem marca.

F19 já funciona em parte; o que falta está no fim.

| # | Fatia | Etapa | Teste que fecha | Feita |
| --- | --- | --- | --- | --- |
| F01 | Ponte com o front-end da CL++ (`src/clpp/`) | 1 | lê e analisa um `.clp` | sim |
| F02 | `cluaupp check` com arquivo ou pasta | 1 | erro de sintaxe com linha | sim |
| F03 | Regras do alvo: módulos proibidos, `!server`/`!client` | 1 | `tests/check` | sim |
| F04 | Escritor: tabs, nomes reservados, seções | 2 | `tests/emit` | sim |
| F05 | Literais, operadores e precedência | 2 | `tests/emit` + `tests/run` | sim |
| F06 | Variáveis, `const`, valores padrão | 2 | idem | sim |
| F07 | `if`, `guard`, `while`, `do`, `for in`, intervalos | 2 | idem | sim |
| F08 | Funções, lambdas, captura por valor | 2 | idem | sim |
| F09 | Texto: `.:`, `post`, letras | 2 | idem | sim |
| F10 | `array`, `dictionary`, índices a partir de 0 | 2 | idem | sim |
| F11 | `def`: campos, métodos, `@` | 2 | idem | sim |
| F12 | Herança, `value def`, operadores | 2 | idem | sim |
| F13 | Enums com dados e `match` | 2 | idem | sim |
| F14 | `optional`, `:is`, `:isnt` | 2 | idem | sim |
| F15 | `try`, `catch`, `report`, `defer` | 2 | idem | sim |
| F16 | `template`, aliases de tipo, `comptime` | 2 | idem | sim |
| F17 | Biblioteca padrão: math, text, table, json, time | 2 | idem | sim |
| F18 | `link` entre arquivos e `export` | 2 | projeto de vários arquivos | sim |
| F19 | `cluaupp emit` e o executável compilado | 2 | roda fora do repositório | |
| F20 | Equivalência: os programas golden da CL++ rodando em Luau | 2 | saída igual à do `clpp-boot` | sim |
| F21 | `--!strict` sem avisos (`luau-lsp analyze`) | 2 | zero avisos | sim |
| F22 | Leitor do API dump | 3 | dump pequeno | sim |
| F23 | Modelo de classes, herança, membros, enums | 3 | `tests/api` | sim |
| F24 | Serviços, globais, propriedades, métodos com `:` | 3 | `tests/api` | sim |
| F25 | Eventos, `FindFirstChild`, `WaitForChild`, criar instância | 3 | `tests/api` | sim |
| F26 | Tipos de dados: `Vector3`, `CFrame`, `Color3`, `UDim2` | 3 | `tests/api` | sim |
| F27 | `cluaupp.toml` e `cluaupp init` | 4 | `tests/project` | sim |
| F28 | `cluaupp build`: Script/LocalScript/ModuleScript e Rojo | 4 | `rojo build` | sim |
| F29 | Mapa de linhas e `cluaupp trace` | 4 | erro aponta o `.clp` | sim |
| F30 | `cluaupp serve` | 4 | recompila ao salvar | sim |
| F31 | Editor: autocomplete e erros do Roblox | 5 | testes do LSP | sim |
| F32 | Contrato de remotes | 6 | os dois lados gerados | sim |
| F33 | Validação e limite de chamadas no servidor | 6 | dados errados recusados | sim |
| F34 | Libs: Spark, Sweep, Keep | 7 | testes em Luau | sim |
| F35 | Exemplos e documentação | 8 | `rojo build` nos exemplos | |
| F36 | Release 2.0.0 e merge | 8 | CI verde | |

## O que falta nas fatias começadas

- **F19**: `cluaupp emit` funciona; falta o executável que roda fora do
  repositório.

## O que é conferido antes de gerar

O Luau aceitaria estes enganos e só falharia rodando; cada um é um erro de uma
linha (`tests/check/enganos.fail.clp`, `src/target/declared.clp`): chamar um def,
um enum, um arquivo ou um valor; variante ou membro que não existe; mudar um
`const`, uma função ou um link; nome repetido; tipo desconhecido; valor errado
numa propriedade; conta, `[ ]` ou `for` sobre uma instância.

## O que ainda não é conferido na API

- a quantidade e o tipo dos argumentos de um método da Roblox (o editor já
  confere; o `cluaupp check` ainda não);
- `ConnectParallel` só sob um `Actor`;
- a API completa no Studio: os testes usam `api/fixtures/mini.json` e o
  `luau-lsp`.
