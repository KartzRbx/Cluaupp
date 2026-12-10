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

**A1. O Cluaupp é escrito em CL++** e usa o front-end da CL++.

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
