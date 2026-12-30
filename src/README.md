# src/: o Cluaupp, escrito em CL++

O caminho de um arquivo, de cima para baixo:

| Pasta | O que faz |
| --- | --- |
| `cluaupp.clp` | a linha de comando: `init`, `build`, `serve`, `check`, `emit`, `trace`, `api` |
| `cli/` | `init` e leitura e gravação de arquivos |
| `clpp/` | chama o lexer, o parser e o checker da CL++, resolve os `link` e, no `hints.clp`, diz como se escreve em CL++ uma linha que parece Luau |
| `api/` | lê o dump da Roblox e responde sobre classes, membros, serviços e enums |
| `target/` | o que o Roblox proíbe (`rules.clp`), o aviso da lambda que muda só uma cópia (`captures.clp`), o que está obsoleto ou é do outro lado (`uses.clp`) e o `trace` de um erro (`trace.clp`) |
| `flare/` | lê os contratos `.flare` e gera os dois lados |
| `emit/` | a árvore vira Luau |
| `utils/` | `cluaupp.toml`, a árvore do Rojo e onde cada arquivo fica no jogo |

`emit.clp`, na raiz, é o ponto de entrada que os testes usam para gerar um
arquivo só, sem projeto.

## `emit/`: as camadas

Cada camada herda da anterior e só cuida de um assunto. O que uma camada usa de
outra mais acima aparece no começo dela, em "de cima".

| Arquivo | O que faz |
| --- | --- |
| `writer.clp` | escrever linhas, os escopos e o `Ex` (código, precedência e tipo) |
| `resolver.clp` | de nomes a tipos: os da CL++, os de outros arquivos e os do Roblox |
| `buffers.clp` | textos, e listas de tipos compactos guardadas em buffers |
| `splits.clp` | value defs que viram variáveis soltas, sem tabela |
| `expressions.clp` | cada expressão vira um `Ex` |
| `calls.clp` | chamadas: funções nativas, métodos, remotes |
| `objects.clp` | criar objetos e instâncias, e a descrição de um def para salvar |
| `statements.clp` | funções, comandos, laços, `try`, `defer` e `match` |
| `emitter.clp` | as declarações e o arquivo inteiro |

Ao lado delas: `types.clp` (os tipos como texto), `names.clp` (nomes e aspas),
`natives.clp` (a tabela da biblioteca padrão), `resizes.clp` (laços que mudam a
lista que percorrem) e `layout.clp` (quebra as linhas longas).

## Regras

- `emit/` recebe a árvore e devolve texto: não lê nem grava arquivos.
- `utils/` e `cli/` cuidam de arquivos: não geram Luau.
- O parser e o checker são os da CL++. Mudança de sintaxe acontece lá.
- Todo código daqui é `.clp`. Luau só em `runtime/`, que vai junto com o jogo.
