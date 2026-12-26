# tests/libs/

`tests/run/equivalence.py` gera o jogo de `tests/project/dados`, junta os
módulos dele com `dados.luau` (servidores simulados, com um DataStore e um
MessagingService só) e roda tudo no `luau`. A saída precisa ser igual a `dados.esperado.txt`
(`--update dados` grava).

O DataStore simulado demora, falha quando mandam, chama a função do
`UpdateAsync` duas vezes e recusa o que não vira JSON. Não é o do Roblox: antes
de uma versão, vale abrir o jogo no Studio.

A Promise tem o projeto dela, `tests/project/promessas`, e roda num agendador de
mentira (`promise.luau`), que fecha tarefas de verdade e acusa o que sobrar.
`--update promessas` grava `promessas.esperado.txt` e o Luau esperado.
