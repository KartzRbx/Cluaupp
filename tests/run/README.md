# Equivalência

    python tests/run/equivalence.py --strict

Traduz os programas de `tests/golden` da CL++ e os desta pasta, roda no `luau`
e compara com a saída da CL++. Com `--strict`, o `luau-lsp` também não pode
apontar nada. Precisa do `luau`, do `luau-lsp` (rokit) e do repositório da
CL++ ao lado (ou `--clpp PASTA`).

Os programas daqui rodam duas vezes: com `--checked` (índices conferidos) e
sem, que é o código que vai para o jogo.

`diferencas/` guarda a saída esperada onde o Luau é diferente de propósito; o
motivo de cada uma está no README de lá.
