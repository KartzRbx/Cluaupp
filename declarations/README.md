# declarations/ — a API da Roblox no editor

O editor da CL++ não lê nada desta pasta. O `cluaupp init`, `build`, `serve` e
`check` gravam a lista de classes no próprio jogo, em `.cluaupp/roblox.api`
(fora do git), e o servidor de linguagem da CL++ lê de lá quando a pasta tem um
`cluaupp.toml`. Se o arquivo faltar, ele procura em `CLUAUPP_HOME`; sem nenhum
dos dois, avisa e confere só a sintaxe.

Com a lista, o editor:

- completa classes, membros, eventos, `Enum.X::Y` e os serviços, já com o
  `link @roblox.X` abaixo do `!server`;
- mostra a assinatura ao passar o mouse e ao abrir o parêntese;
- aponta membro, classe, serviço ou enum que não existe, valor do tipo errado,
  propriedade só de leitura, classe que scripts não criam e função que não
  combina com o evento.

O código fica em `bootstrap/runtime/roblox.rs`, no repositório da CL++.
