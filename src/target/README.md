# src/target/: o alvo Roblox

As regras que o Roblox acrescenta ao checker da CL++ e as análises do projeto
inteiro. Vem de `legacy/src/target/` (mapa arquivo a arquivo em
`src/README.md`).

- Etapa 1: módulos proibidos (`roblox.clp`), `!server` / `!client`
  (`context.clp`), mensagens (`diagnostics.clp`).
- Etapa 3: serviços (`services.clp`), trechos paralelos (`parallel.clp`).
- Etapa 4: árvore do jogo (`datamodel.clp`), mapa de linhas
  (`source-map.clp`), cache (`cache.clp`).
- Etapa 6: autoridade do servidor e segurança dos remotes.
