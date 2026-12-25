# libs/ — Spark, Sweep e Keep

As libs que vão com o Cluaupp, em CL++. Como usar: [docs/libs.md](../docs/libs.md).

| Arquivo | |
| --- | --- |
| `Spark.clp` | sinais com tipo |
| `Sweep.clp` | limpeza de conexões, instâncias e tarefas |
| `Keep.clp` | dados dos jogadores no DataStore |
| `Promise.clp` | valores que ainda vão chegar ([docs/promise.md](../docs/promise.md)) |
| `Schema.clp` | um def em tabelas simples e de volta; o gerador preenche (`SchemaOf`, em `src/emit/emitter.clp`) |

Um arquivo novo aqui precisa entrar em `LIBS`, no `src/cluaupp.clp`. Os testes
estão em [`tests/libs`](../tests/libs/README.md).
