# Diferenças aceitas

Estes programas saem diferentes da CL++ de propósito. Cada `.out` é a saída
certa no Luau.

| Programa | Motivo |
| --- | --- |
| `big_dicts`, `collections`, `edge_cases`, `objects` | Um dicionário do Luau não guarda a ordem de inserção (decisão S9). Ao virar texto, as chaves saem em ordem alfabética. |
| `comptime`, `freeze`, `vm_fast_paths` | O erro de mudar algo congelado vem do Luau, que não diz se era array, dicionário ou objeto: a mensagem fala em "frozen value". |
| `state_machine` | O JSON do Roblox não guarda a ordem das chaves. |
| `compact` | Um `array<u8>` da CL++ aceita guardar 300; no Luau ele é um buffer de bytes e o valor dá a volta (decisão S10). |

Programas pulados: `ffi` e `ffi_structs` (extern), `sys_machine` (`@clpp.sys`),
`tasks` e `tasks_wait` (F25), `time_json` (`Time.sleep`), `target_typing` (cria
um def sem um campo que não pode ser null: o `check` recusa; o resto dele está
em `tipos_do_alvo.clp`). O JSON é testado em
`json.clp` e no `state_machine`, com o HttpService de mentira de `http.luau`.
