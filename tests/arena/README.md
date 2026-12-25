# tests/arena/

`tests/run/equivalence.py` gera o jogo de `examples/arena`, junta os módulos
dele com o começo de `tests/flare/mundo.luau` e com `arena.luau` (partes,
Humanoid que anda e a partida) e roda tudo no `luau`. A saída precisa ser igual
a `arena.esperado.txt` (`--update arena` grava).

A física, a câmera e o raio são de mentira: antes de uma versão, vale abrir o
jogo no Studio.
