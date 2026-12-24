Projetos pequenos completos, conferidos por `tests/run/equivalence.py`:

- `loja/`: `cluaupp build` gera os arquivos de `loja.esperado.luau` (todos num
  arquivo só), e `rojo build` e o `luau-lsp` com o sourcemap passam. O `trace` de cada texto com # de
  `Linhas.clp` precisa voltar à linha dele, e o `serve` gerar de novo quando
  um arquivo muda.
- `erros/`: `cluaupp build` recusa com exatamente os erros de
  `erros.esperado.txt` e não grava nada.

O jogo de `cluaupp init` passa pelo mesmo teste.
