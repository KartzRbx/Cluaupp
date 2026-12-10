# src/emit/ — gerador de Luau

Recebe a árvore já checada e escreve Luau legível, com anotações de tipo do
Luau. Não lê nem grava arquivos: devolve texto. Um arquivo por família de
nós (expressões, comandos, `def`, enums e `match`).

Etapa 2 (núcleo da linguagem) e etapa 3 (chamadas da API: `.` vira `:`).
