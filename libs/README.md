# libs/: Signal, Janitor, DataServiceV2 e Promise

As libs que vão com o Cluaupp, em CL++, com a API das originais do Roblox. Como
usar e o que muda: [docs/libs.md](../docs/libs.md).

| Arquivo | |
| --- | --- |
| `Signal.clp` | sinais com tipo |
| `Janitor.clp` | limpeza de conexões, instâncias e tarefas |
| `DataServiceV2.clp` | dados salvos no DataStore |
| `Promise.clp` | valores que ainda vão chegar ([docs/promise.md](../docs/promise.md)) |
| `Schema.clp` | um def em tabelas simples e de volta; o gerador preenche (`SchemaOf`, em `src/emit/objects.clp`) |

Um arquivo novo aqui precisa entrar em `LIBS`, no `src/cluaupp.clp`. Os testes
estão em [`tests/libs`](../tests/libs/README.md).
