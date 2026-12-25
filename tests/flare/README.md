# tests/flare/

`tests/run/equivalence.py` gera o jogo de `tests/project/rede`, junta os módulos
dele com `mundo.luau` (um servidor e dois clientes simulados) e roda tudo no
`luau`. A saída precisa ser igual a `rede.esperado.txt` (`--update rede` grava).

A segunda metade envia mensagens feitas à mão, como um cliente modificado: cada
uma tem que ser recusada sem derrubar o servidor.
