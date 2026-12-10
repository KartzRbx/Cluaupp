# src/: o Cluaupp, escrito em CL++

A árvore segue a do Cluaupp antigo (`legacy/src`): os mesmos nomes de pasta,
com o código reescrito em CL++. A única pasta nova é `emit/`, porque agora é o
Cluaupp quem gera o Luau (antes era o compilador `clpp` antigo).

| Pasta | O que faz | Etapa |
| --- | --- | --- |
| `cluaupp.clp` | ponto de entrada da linha de comando | 0 |
| `cli/` | os comandos: `check`, `init`, `build`, `serve`, `test`, `api` | 1, 4 |
| `clpp/` | a ponte com a CL++: front-end, links, caminhos | 1 |
| `target/` | as regras do Roblox no checker e as análises do projeto | 1, 3, 4 |
| `emit/` | o gerador de Luau | 2, 3 |
| `api/` | a API da Roblox: fontes, modelo e geradores de declarações | 3 |
| `utils/` | projeto, árvore do Rojo e caminhos | 4 |
| `flare/` | remotes tipados | 6 |

Regra: `emit/` recebe árvore e devolve texto, sem tocar em arquivos;
`utils/` cuida de arquivos e do Rojo, sem gerar Luau.

## De onde vem cada arquivo antigo

Cada `.ts` do legado tem um destino: **vira** (um `.clp` com o mesmo papel),
**entra em** (junta com outro), ou **sai** (não faz mais sentido). Quando o
`.clp` novo existe e tem testes, o `.ts` antigo é apagado do `legacy/`.

### Raiz

| Antigo | Destino | Por quê |
| --- | --- | --- |
| `cli.ts` | vira `cluaupp.clp` + `cli/` | |
| `api-cli.ts` | vira `cli/api.clp` | |
| `compile.ts`, `transpile.ts` | entram em `cli/build.clp` | o pipeline agora é: front-end, `target/`, `emit/`, `utils/` |
| `preprocess.ts` | sai | os macros da CL++ já fazem isso |
| `types.ts` | entra em `target/` | |
| `system-understander.ts` | entra em `target/project-graph.clp` | |
| `libs.ts` | vira `utils/libs.clp` | copia as CluauppLibs para o projeto |
| `lsp.ts`, `intellisense.ts`, `editor-install.ts` | saem | o editor é o da CL++ (etapa 5, no repositório CLpp) |
| `package-info.ts` | sai | a versão fica em `cluaupp.clp` |
| `api.ts`, `api.generated.js` | saem | geração antiga; ver `api/` |

### `clpp/` (a ponte com a CL++)

| Antigo | Destino |
| --- | --- |
| `runner.ts` | vira `clpp/frontend.clp`: chama o lexer, o parser e o checker da CL++ (D1) |
| `modules.ts`, `paths.ts` | viram `clpp/modules.clp`, `clpp/paths.clp`: resolver os `link` |
| `contract.ts` | vira `clpp/contract.clp`: a versão mínima da CL++ aceita |
| `format-luau.ts` | entra em `emit/writer.clp` |
| `postprocess.ts`, `rewrite-janitor.ts` | saem | consertavam o Luau do compilador antigo; o `emit/` já gera certo |
| `index.ts` | sai |

### `api/`

| Antigo | Destino |
| --- | --- |
| `loader.ts`, `normalize.ts`, `merge.ts`, `model.ts`, `registry.ts`, `resolver.ts` | viram `api/` com os mesmos nomes `.clp` |
| `validate.ts`, `overrides-validate.ts`, `type-parse.ts`, `identifier.ts` | viram `api/` com os mesmos nomes |
| `cache.ts`, `diff.ts`, `release.ts`, `build-profile.ts` | viram `api/` (atualizar a versão da API e ver o que mudou) |
| `coverage.ts`, `perf.ts`, `ide.ts`, `understander.ts`, `studio-smoke.ts` | ficam para depois da etapa 8 |
| `sources/mini-dump.ts`, `studio-api.ts`, `studio-full-api.ts`, `studio-apiv2.ts` | viram `api/sources/` |
| `sources/creator-docs.ts`, `luau-types.ts`, `aux-types-diff.ts`, `client-tracker.ts` | `api/sources/`, depois da etapa 3 |
| `generators/luau-defs.ts` | sai | o tipo do Luau sai do `emit/` |
| `generators/clpp-headers.ts` | vira `api/generators/declarations.clp` | o `roblox.d.clp` |
| `generators/lsp-index.ts`, `docs-reference.ts` | `api/generators/`, etapas 5 e 8 |

### `target/`

| Antigo | Destino | Etapa |
| --- | --- | --- |
| `roblox.ts`, `capabilities.ts`, `capability-profile.ts` | `target/roblox.clp`: módulos permitidos e proibidos | 1 |
| `context-check.ts` | `target/context.clp`: `!server` / `!client` | 1 |
| `diagnostics.ts` | `target/diagnostics.clp` | 1 |
| `get-service.ts` | `target/services.clp`: `link @roblox.X` | 3 |
| `datamodel.ts`, `datamodel-check.ts`, `datamodel-generate.ts` | `target/datamodel.clp` | 4 |
| `gen-rojo-tree.ts` | entra em `utils/rojo.clp` | 4 |
| `source-map.ts` | `target/source-map.clp`: erro do Roblox apontando a linha do `.clp` | 4 |
| `build-cache.ts`, `luau-stamp.ts` | `target/cache.clp`: só recompila o que mudou | 4 |
| `project-graph.ts` | `target/project-graph.clp` | 4 |
| `authority-check.ts`, `authority-graph.ts` | `target/authority.clp`: estado do jogo só muda no servidor | 6 |
| `security-check.ts` | `target/security.clp`: remotes sem validação | 6 |
| `parallel-check.ts` | `target/parallel.clp`: `require` em trecho paralelo | 3 |
| `lifetime-check.ts` | `target/lifetime.clp`: conexões nunca desconectadas | depois da 8 |
| `optimizer-advise.ts`, `optimizer-apply.ts`, `optimizer-soa.ts`, `pgo.ts` | `target/optimizer/` | depois da 8 |
| `component-contracts.ts`, `flare-version.ts` | `flare/` | 6 |
| `doctor.ts` | `cli/doctor.clp`: confere CL++, Rojo e o projeto | 4 |
| `project-docs.ts`, `studio-bridge.ts` | depois da 8 | |

### `flare/`, `utils/`, `native/`

| Antigo | Destino |
| --- | --- |
| `flare/*` | `flare/` com os mesmos nomes; a linguagem do contrato é decidida em D5 |
| `utils/project.ts` | `utils/project.clp`: lê o `cluaupp.toml` |
| `utils/rojo-mapper.ts` | `utils/rojo.clp` |
| `utils/safe-paths.ts` | `utils/paths.clp` |
| `utils/process-orchestrator.ts` | `utils/process.clp`: roda o Rojo |
| `native/index.ts` | entra em `utils/libs.clp` |
