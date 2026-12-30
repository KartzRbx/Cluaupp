# api/: dados da API da Roblox

| | |
| --- | --- |
| `dump/` | a lista de classes, baixada com `cluaupp api` (fora do git) |
| `overrides/types.api` | o que o dump não traz: `Vector3`, `CFrame`, `task`, operadores |
| `fixtures/mini.json` | um dump pequeno, para os testes |

O `init`, `build`, `serve` e `check` gravam essa lista no jogo, em
`.cluaupp/roblox.api`. É de lá que o editor da CL++ tira o autocomplete e os
erros da Roblox (`bootstrap/runtime/roblox.rs`, no repositório da CL++).

Em `types.api`, uma linha `x` é um jeito de chamar um membro (`new` é o
construtor), para o `check` conferir os argumentos: `x NextNumber float float`.
Várias linhas são várias formas, `A|B` aceita os dois e `...` se repete. Um
bloco `forms Classe` faz o mesmo para uma classe do dump, que não diz que o
tempo do `WaitForChild` pode faltar nem separa `...` de "qualquer valor". Sem
linha `x`, valem os parâmetros do dump; um construtor sem ela não é conferido.

Mais duas linhas falam de um membro que já existe (`*` é a própria classe):

- `d Velocity AssemblyLinearVelocity`: obsoleto, e o que usar no lugar. O
  `cluaupp api` escreve essas linhas com o que o dump diz; em `types.api` ficam
  só os substitutos que faltam nele e que a documentação da Roblox dá. Sem
  certeza do substituto, a linha fica sem ele.
- `w client LocalPlayer`: só vale naquele lado. O dump não conta; só entra aqui
  o que a documentação diz ou o que foi testado no Studio.

Uma lista baixada antes disso continua servindo, mas quase não tem avisos de
coisa obsoleta: rode `cluaupp api` de novo.
