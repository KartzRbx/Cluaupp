# Plano da refatoração total

O Cluaupp volta a ser o jeito de fazer jogos de Roblox em CL++, agora com a
CL++ self-hosted (KartzRbx/CLpp) e escrito na própria CL++.

- Branch: `refactor/total`. Vai para a `main` só quando a etapa 8 fechar.
- Cada etapa termina com seus testes passando no CI. Etapa sem teste não
  fecha.
- A próxima etapa começa pela primeira que não está marcada como feita.

| Etapa | O que entrega | Estado |
| --- | --- | --- |
| 0 | Piso: pastas, plano, CI, ponto de entrada | feita |
| 1 | `cluaupp check`: o checker da CL++ com o alvo Roblox | |
| 2 | Gerador de Luau para o núcleo da linguagem | |
| 3 | Tipos da API da Roblox | |
| 4 | Projeto e Rojo: `init`, `build`, `serve` | feita |
| 5 | Editor: o servidor de linguagem conhece o Roblox | feita |
| 6 | Remotes tipados: contratos `.flare` | feita |
| 7 | CluauppLibs revisadas | |
| 8 | Exemplos, documentação, release e merge na `main` | |

---

## Etapa 0: o piso

**Entrega**
- Branch `refactor/total` com o host antigo inteiro em `legacy/`.
- As pastas novas, cada uma com um README dizendo o que vai ter e quando.
- Este plano, `arquitetura.md` e `decisoes.md`.
- `src/cluaupp.clp`: ponto de entrada que mostra os comandos planejados.
- CI que baixa a CL++ da release e roda os testes do piso.

**Testes**: `tests/piso/` confere que as pastas e os documentos existem e
que o ponto de entrada roda.

## Etapa 1: `cluaupp check`

**Entrega**
- O Cluaupp usa o front-end da CL++ (lexer, parser, checker) sem copiar
  código. Depende da decisão D1 (`decisoes.md`).
- A ponte com o front-end em `src/clpp/`.
- Regras do alvo Roblox em `src/target/`:
  - erro ao usar `@clpp.fs`, `@clpp.sys`, `@clpp.process`, `@clpp.notify`,
    `@clpp.net`, `extern`;
  - `!server`, `!client`, `!module` no topo do arquivo (padrão: `!module`);
  - números com tamanho aceitos, conferidos na compilação.
- `cluaupp check <arquivo ou pasta>` com as mensagens no formato da CL++.

**Testes**
- `tests/check/target.fail.clp`: cada módulo proibido com o erro esperado.
- Um arquivo válido de cada tipo (`!server`, `!client`, `!module`) passa.

## Etapa 2: o gerador de Luau (núcleo)

**Entrega**: `src/emit/` transforma a árvore checada em Luau legível, com
tipos do Luau, seguindo `sintaxe.md` (o que vira o quê) e `saida-luau.md`
(como sai). Ordem, do mais simples ao mais complexo:

1. valores, variáveis, `const`, operadores (`.:` vira `..`, `not`, `and`)
2. `if`, `guard`, `while`, `for in`, intervalos `a .. b` (fim exclusivo)
3. funções, lambdas, `func<...>`, closures
4. `array`, `dictionary`, `optional` (com `null` vira `nil`)
5. `def` com campos e métodos (metatabela), `@`, herança, `!private`
6. enums com dados (tabela com tag) e `match` (cadeia de `if`)
7. `:is<T>` e `:isnt<T>` com estreitamento
8. `post` vira `print`, `warn` vira `warn`, `@clpp.math` vira `math`,
   `@clpp.text` vira `string`/`utf8`
9. `link` vira `require`, um módulo por arquivo

**Testes**
- `tests/emit/`: um par `.clp` + `.luau` por item acima.
- `tests/run/`: o Luau gerado roda no **Lune** (Luau fora do Roblox) e a
  saída tem de ser igual à do `clpp-boot` rodando o mesmo `.clp`. É o mesmo
  princípio do golden da CL++ (interpretador contra VM).

## Etapa 3: tipos da API da Roblox

**Entrega**
- `src/api/` lê o API dump fixado em `api/dump/` mais os overrides e gera
  `declarations/roblox.d.clp`.
- O checker passa a conhecer: classes e herança (`Part` é `BasePart` é
  `Instance`), propriedades, métodos, eventos, `Enum.X::Y`, tipos de dados
  (`Vector3`, `CFrame`, `Color3`, `UDim2`…) com operadores.
- Serviços por `link @roblox.Players as Players`, que vira `GetService`.
- Métodos sempre com `.` na CL++; o gerador escreve `:` onde a API diz.
- `FindFirstChild` e `WaitForChild` pegam o tipo da variável à esquerda e
  geram o `IsA`.
- Criar instância com `Part { Size = ..., Parent = Workspace }`, com o
  `Parent` sempre por último na saída.

**Testes**
- `tests/api/`: declarações geradas do dump pequeno, comparadas com o
  esperado.
- `tests/emit/`: chamadas da API, eventos, `FindFirstChild`, criação.
- `tests/check/`: propriedade que não existe, método do lado errado,
  `FindFirstChild` sem tratar o `null`.

## Etapa 4: projeto e Rojo

**Entrega**
- `cluaupp.toml` (nome e pastas).
- `cluaupp init <nome>`: copia `templates/game/`.
- `cluaupp build`: compila todos os `.clp`, escolhe Script, LocalScript ou
  ModuleScript e lê o `default.project.json` do Rojo, que é do usuário, para
  saber onde cada pasta fica no jogo (`src/utils/`).
- O módulo `Clpp` (`saida-luau.md`, seção 5) vai para o projeto.
- `out/.trace`, o mapa de linhas, e `cluaupp trace` (`src/target/trace.clp`).
- `cluaupp serve`: `build` + `rojo serve`, recompilando ao salvar.

**Testes**
- `tests/project/`: projetos pequenos; `cluaupp build` e `rojo build`
  passam no CI.

## Etapa 5: editor

**Entrega**: o servidor de linguagem da CL++ lê `.cluaupp/roblox.api`
(gravado pelo `cluaupp`) quando a pasta tem `cluaupp.toml`, e dá autocomplete, hover e erros do Roblox ao
vivo. A mudança mora no repositório da CL++ (o LSP é dela).

**Testes**: testes do LSP no repositório da CL++ com um projeto Cluaupp de
exemplo.

## Etapa 6: remotes tipados

**Entrega**: `src/flare/`. Um contrato declarado uma vez gera os dois lados,
com a validação no servidor gerada (tipos, faixas dos números com tamanho, limite
de chamadas por jogador).

**Testes**
- `tests/project/rede`: o contrato e o Luau gerado dos dois lados.
- `tests/flare/`: os dois lados rodando no `luau`, com clientes que mentem.
- `tests/check/*.fail.flare`: cada erro na linha dele.

## Etapa 7: CluauppLibs

**Entrega**: as bibliotecas de `legacy/runtime/` voltam para `libs/` uma a
uma, revisadas e com declarações de tipo para a CL++. Começar pelas que o
resto usa: Spark (sinais), Sweep (limpeza), Keep (dados).

**Testes**: cada lib com testes no Lune.

## Etapa 8: release

**Entrega**: exemplos em `examples/` (reescritos dos antigos), site de
documentação, `cluaupp.exe` na release do GitHub, `legacy/` removida, merge
na `main` e a versão 2.0.0.

**Testes**: os exemplos passam pelo `build` e pelo `rojo build` no CI.

---

## O que vem do legado

| De `legacy/` | Para | Como |
| --- | --- | --- |
| `api/overrides/*.json` | `api/overrides/` | revisar na etapa 3 |
| `api/fixtures/roblox/mini/` | `api/fixtures/` | copiar na etapa 3 |
| `runtime/*` (Luau) | `libs/` | uma lib por vez, etapa 7 |
| `examples/`, `templates/` | `examples/`, `templates/` | reescrever na sintaxe nova |
| `docs/` (site Astro) | ideias e textos | reescrever na etapa 8 |
| `src/*.ts` | `src/*.clp` | mesma árvore; destino de cada arquivo em `src/README.md` |

## Fora do escopo por enquanto

- Ler a árvore do jogo no Studio para saber que `Workspace.Map.Door` é uma
  `Part` (fica para depois da etapa 8).
- Plugin do Studio.
- Publicar no npm: o Cluaupp passa a ser um executável.
