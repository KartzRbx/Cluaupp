# src/: o Cluaupp, escrito em CL++

O caminho de um arquivo, de cima para baixo:

| Pasta | O que faz |
| --- | --- |
| `cluaupp.clp` | a linha de comando: `init`, `build`, `serve`, `check`, `emit`, `trace`, `api` |
| `cli/` | `init` e leitura e gravação de arquivos |
| `clpp/` | chama o lexer, o parser e o checker da CL++, e resolve os `link` |
| `api/` | lê o dump da Roblox e responde sobre classes, membros, serviços e enums |
| `target/` | o que o Roblox proíbe (`rules.clp`) e o `trace` de um erro (`trace.clp`) |
| `flare/` | lê os contratos `.flare` e gera os dois lados |
| `emit/` | a árvore vira Luau |
| `utils/` | `cluaupp.toml`, a árvore do Rojo e onde cada arquivo fica no jogo |

`emit.clp`, na raiz, é o ponto de entrada que os testes usam para gerar um
arquivo só, sem projeto.

## Regras

- `emit/` recebe a árvore e devolve texto: não lê nem grava arquivos.
- `utils/` e `cli/` cuidam de arquivos: não geram Luau.
- O parser e o checker são os da CL++. Mudança de sintaxe acontece lá.
- Todo código daqui é `.clp`. Luau só em `runtime/`, que vai junto com o jogo.
