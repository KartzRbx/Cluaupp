# Changelog

## 2.0.0 (em preparação)

O Cluaupp foi reescrito do zero em CL++. Não precisa mais de Node: é uma pasta
com um executável.

**É outro programa.** Um jogo feito no 1.x não compila aqui sem mudanças: a
linguagem é a CL++ atual, sem `#include`, `struct` nem `.clh`.

| 1.x | 2.0 |
| --- | --- |
| `npm install -g cluaupp` | baixar o pacote da release |
| `#include <clpp/roblox.clh>` | nada: `Workspace`, `Part`, `Vector3` já existem |
| `GetService<Players>()` | `link @roblox.Players as Players` |
| `players.PlayerAdded~>Connect(...)` | `Players.PlayerAdded.Connect(...)` |
| `struct` e `void Tipo::Metodo()` | `def` com os métodos dentro |
| arquivos `.server` e `.client` | `!server` e `!client` no começo do arquivo |

O que ele faz:

- `init`, `build`, `serve`, `check`, `emit`, `trace` e `api`.
- Luau `--!strict` legível, que passa no luau-lsp sem avisos.
- Listas de `u8`, `i16`, `f32`... e de `value def`s compactos guardadas em
  `buffer`.
- Erros da API da Roblox antes de rodar: membro que não existe, argumento
  errado, código do cliente chamando o servidor.
- Remotes tipados em `.flare`, com validação e limite de chamadas no servidor.
- Interface declarativa: `Children = { ... }` e eventos dentro das chaves.
- `link` em módulos Luau que já existem.
- `sort(lista, func(T a, T b) -> bool { ... })`: qualquer lista, por qualquer
  regra. Quem empata não troca de lugar.
- Libs em CL++: Signal, Janitor e DataServiceV2, com a API do ProfileStore
  ([docs/libs.md](docs/libs.md)), e Promise ([docs/promise.md](docs/promise.md)).
- Os campos de um `{ ... }` são conferidos em qualquer lugar: argumento, item de
  lista, `return` e mensagem de um `.flare`.
- `enum class` sem dados como chave de um `dictionary` salvo no DataServiceV2.
- O `check` recusa criar um def sem um campo que ficaria `null`: um def, um enum,
  uma instância ou uma `func`.
- O `check` recusa guardar `null` num dicionário, que no Luau perderia a chave.
- Os números saem escritos como na CL++: nenhum inteiro vira `-0`, e
  `Math.min(1, 2.5)` é `1`.
- Aviso quando uma lambda muda só a cópia dela de uma variável que outros leem.
- Aviso em classe, membro ou evento obsoleto da Roblox, com o substituto quando
  se sabe. Precisa de um `cluaupp api` novo.
- Erro no que só vale do outro lado: `DataStoreService` num `!client`,
  `Players.LocalPlayer` num `!server`.
- O erro da função de um evento mostra o que ele entrega: `func(BasePart)`. Um
  `GetPropertyChangedSignal` ligado a uma função com parâmetro também é erro.
- Erro ao mudar com `++` uma propriedade só de leitura, e as que só o Studio
  muda, como `Workspace.StreamingEnabled`.
- `trace`: um erro do Output do Roblox vira a linha do `.clp`.
- Autocomplete e erros da Roblox na extensão CL++ do VS Code.
