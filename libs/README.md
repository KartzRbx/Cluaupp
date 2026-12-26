# libs/: Signal, Janitor e ProfileStore

As libs que vão com o Cluaupp, em CL++, com a API das originais do Roblox. Como
usar e o que muda: [docs/libs.md](../docs/libs.md).

| Arquivo | |
| --- | --- |
| `Signal.clp` | sinais com tipo |
| `Janitor.clp` | limpeza de conexões, instâncias e tarefas |
| `ProfileStore.clp` | dados salvos no DataStore |
| `Schema.clp` | um def em tabelas simples e de volta; o gerador preenche (`SchemaOf`, em `src/emit/objects.clp`) |

Um arquivo novo aqui precisa entrar em `LIBS`, no `src/cluaupp.clp`. Os testes
estão em [`tests/libs`](../tests/libs/README.md).
