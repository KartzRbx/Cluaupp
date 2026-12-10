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
`!module` (ModuleScript, o padrão).

**S8 (proposta). Tipos dos parâmetros opcionais onde já são conhecidos.**
`part.Touched.Connect(func(hit) { })`, com `hit` virando `BasePart` pelo
tipo do evento. Mudança na CL++ (repositório CLpp), útil fora do Roblox.

**A1. O Cluaupp é escrito em CL++** e usa o front-end da CL++.

**A2. A árvore de `src/` segue a do Cluaupp antigo** (`api/`, `clpp/`,
`target/`, `flare/`, `utils/`), mais `emit/`. Cada arquivo antigo tem destino
em `src/README.md` e é apagado do `legacy/` quando o novo tiver testes.

**A3. A saída é o contrato.** `sintaxe.md` diz o que cada coisa vira e
`saida-luau.md` como o arquivo sai; os testes de `tests/emit/` comparam letra
por letra.

## Em aberto

**D1. Como o Cluaupp chega ao parser e ao checker da CL++.**
Recomendação: a release da CL++ já leva o compilador (`compiler/`); a CL++
ganha um link `@clpp.compiler` que aponta para ele, e o Cluaupp faz
`link @clpp.compiler as Compiler`. Mudança pequena no CLpp, feita no
começo da etapa 1.

**D2. Formato do arquivo do projeto.** `cluaupp.toml` (a CL++ já lê TOML)
ou `cluaupp.json`. Recomendação: TOML.

**D3. Runtime dos testes.** Lune para rodar o Luau gerado fora do Studio.
Alternativa: o `luau` de linha de comando. Recomendação: Lune, porque tem
`task` e mais da biblioteca do Roblox.

**D4. Versão.** O Cluaupp antigo está na 1.5.1. A refatoração sai como
2.0.0.

**D5. Como se declara um remote tipado (Flare).** Opções:
(a) `!remote` em cima de um `def` com os campos da mensagem, o que exige a
CL++ aceitar atributos acima de `def`; (b) um arquivo `.flare` com linguagem
própria, como no Flare antigo; (c) uma função `extern`-like
`!remote void BuyItem(string itemId, u8 amount)` sem corpo. Recomendação:
(a), porque reaproveita o `def` e o checker. Decidir no começo da etapa 6.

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
