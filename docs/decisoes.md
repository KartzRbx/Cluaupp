# Decisões

## Tomadas

**S1. Os nomes da Roblox ficam iguais.** `Workspace`, `Humanoid`,
`Enum.Material`, `Vector3`. Quem vem do Studio reconhece tudo.

**S2. Eventos com `.Connect`.** Sem palavra nova:

```clpp
part.Touched.Connect(func(BasePart hit) {
    post(hit.Name)
})
```

**S3. Métodos sempre com `.`.** `part.Destroy()` na CL++; o gerador escreve
`part:Destroy()` porque a API diz que é método. O `:` da CL++ continua
livre para o `:is<T>`.

**S4. O tipo vem da esquerda no `FindFirstChild`.**

```clpp
optional<Humanoid> hum = character.FindFirstChild("Humanoid")
```

Gera o `IsA("Humanoid")` e obriga a tratar o `null`. O
`FindFirstChild<Humanoid>(...)` fica só para quando não há variável.

**S5. Criar instância como um `def`.** `Part { Size = ..., Parent = Workspace }`,
com o `Parent` sempre por último no Luau gerado.

**S6. Serviços por `link`.** `link @roblox.Players as Players` vira
`game:GetService("Players")`.

**S7. Onde o arquivo roda.** `!server` (Script), `!client` (LocalScript),
`!module` (ModuleScript, o padrão). Com `export`, um `!server` ou `!client`
também é um ModuleScript, mas só daquele lado: o check recusa quem ligar do
outro.

**S8 (proposta). Tipos dos parâmetros opcionais onde já são conhecidos.**
`part.Touched.Connect(func(hit) { })`, com `hit` virando `BasePart` pelo
tipo do evento. Mudança na CL++ (repositório CLpp), útil fora do Roblox.

**S9. Dicionário não tem ordem no Luau.** Na CL++ ele guarda a ordem de
inserção. Manter isso custaria uma segunda tabela em todo dicionário, então o
`for` anda na ordem do Luau e o texto (`post(d)`) sai em ordem alfabética.

**S10. Tipos compactos viram `buffer`.** Arrays de `i8`..`f64` e de `value def`
compactos moram num buffer; a variável solta fica `number` (os números que
levaram a isso estão em `saida-luau.md`, 5.1). Com isso o tipo vale sempre: a
CL++ de hoje deixa um `array<u8>` guardar 300 e um parâmetro `i16` receber
60000, e o Luau gerado dá a volta nos dois. Vale corrigir na CL++ também.

**S11. O módulo `Clpp` é o centro.** Tudo que a CL++ tem e o Luau não mora
nele; o resto da saída usa as formas mais novas do Luau.

**S12. Um dicionário não guarda `null`.** Guardar os `null` pediria um valor
especial em cada leitura e escrita (`if v == Clpp.null then nil else v`) ou uma
segunda tabela, e o `d[k]` deixaria de ser um acesso direto. O `check` recusa e
manda usar `remove` e `find`, que dizem a mesma coisa. Uma lista
(`array<optional<T>>`) é diferente: um lugar vazio no meio dela não tem outro
jeito de ser escrito, e por isso ela tem o `Clpp.Sparse`.

**A1. O Cluaupp é escrito em CL++** e usa o front-end da CL++.

**A2. Só CL++ no repositório.** O código antigo em TypeScript foi apagado; quem
precisar consultar usa a `main` ou o histórico do git. As pastas de `src/` estão
em `src/README.md`.

**A3. A saída é o contrato.** `sintaxe.md` diz o que cada coisa vira e
`saida-luau.md` como o arquivo sai; os testes de `tests/emit/` comparam letra
por letra.

**D1. O parser da CL++ entra como pacote.** `link "pkg:clpp/parser/parser.clp"`,
com `clpp_packages/clpp.path` apontando para a pasta `src` da CL++ (ou
`compiler/` da release). O arquivo é de cada máquina e não vai para o git.

**D3. Os testes usam o `luau` de linha de comando e o `luau-lsp`.** Os dois
vêm pelo rokit; o Lune só volta se os testes precisarem de `task`.

## Em aberto

**D2. Formato do arquivo do projeto.** `cluaupp.toml` (a CL++ já lê TOML)
ou `cluaupp.json`. Feito com TOML, a recomendação; ainda dá para trocar. O
lugar de cada pasta no jogo não está nele: vem do `default.project.json`.

**D4. Versão.** O Cluaupp antigo está na 1.5.1. A refatoração sai como
2.0.0.

**D5. Como se declara um remote tipado (Flare).** Decidido em 2026-12-25: um
arquivo `.flare` com linguagem própria, como no Flare antigo. As outras opções
eram `!remote` em cima de um `def` e uma função `!remote` sem corpo. O contrato
vira `def`s da CL++ por dentro, então os tipos são conferidos como os outros.
Guia: [flare.md](flare.md).

**D6. Leitura de chave ou índice que não existe.** Na CL++ é erro; no Luau é
`nil`. Recomendação: `build` normal gera o acesso direto (rápido) e
`build --debug` e os testes geram o acesso conferido (`Clpp.get`), com o
mesmo erro da CL++.

**D7. Funções com várias respostas** (`pcall`, `cf:ToEulerAnglesXYZ()`,
`string.find`). A CL++ não tem tuplas. Opções: (a) as declarações juntam as
respostas num `value def` (`Euler e = cf.ToEulerAnglesXYZ()`, depois `e.X`),
e o gerador desfaz em `local x, y, z = ...`; (b) a CL++ ganha
desestruturação (`auto (x, y, z) = ...`). Recomendação: (a) agora, que não
mexe na linguagem; (b) se fizer falta.
