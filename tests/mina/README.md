# tests/mina/

`tests/run/equivalence.py` gera o jogo de `examples/mina`, junta os módulos dele
com `mina.luau` (instâncias, remotes que demoram, um DataStore e um
MarketplaceService que podem falhar) e roda tudo no `luau`: um servidor e os
clientes com as telas de verdade. O teste clica nos botões da loja e segura o
mouse, e depois manda o que a tela nunca mandaria. A saída precisa ser igual a
`mina.esperado.txt` (`--update mina` grava).

O raio, a física e o tween são de mentira: antes de uma versão, vale abrir o
jogo no Studio.
