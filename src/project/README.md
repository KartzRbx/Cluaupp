# src/project/ — o projeto do jogo

Lê o `cluaupp.toml`, encontra os arquivos `.clp`, decide o tipo de cada
script (`!server` → Script, `!client` → LocalScript, `!module` →
ModuleScript), transforma `link` em `require` e escreve o
`default.project.json` do Rojo.

Etapa 4.
