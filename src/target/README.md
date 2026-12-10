# src/target/ — o alvo Roblox no checker

O que muda quando o código vai para o Roblox:

- módulos que não existem lá viram erro (`@clpp.fs`, `@clpp.sys`,
  `@clpp.process`, `@clpp.notify`, `extern`);
- `!server`, `!client` e `!module` dizem onde o arquivo roda, e o checker
  recusa API do lado errado (DataStore no cliente, PlayerGui no servidor);
- números com tamanho (`u8`, `i32`) viram `number`, com a faixa conferida.

Etapa 1.
