# src/flare/: remotes tipados

Guia de uso: [docs/flare.md](../../docs/flare.md).

| Arquivo | O que faz |
| --- | --- |
| `parse.clp` | lê e confere o `.flare`, e o traduz para `def`s da CL++, linha por linha |
| `emit.clp` | a seção `Contract` do Luau gerado, e os métodos que cada mensagem ganha |
| `runtime/Flare.luau` | codecs, envio por quadro, validação e limites |

`tests/flare/` roda os dois lados com clientes que mentem.
