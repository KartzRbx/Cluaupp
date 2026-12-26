# Primeiros passos

## 1. Instalar

1. Baixe o pacote do seu sistema na
   [página de releases](https://github.com/KartzRbx/Cluaupp/releases), descompacte
   e ponha a pasta `cluaupp` no `PATH`. (Até a 2.0.0 sair, monte o pacote pelo
   código: veja o [README](../README.md#o-executável).)
2. Instale o [Rojo](https://rojo.space/) e o plugin dele no Studio.
3. No VS Code, a extensão da [CL++](https://github.com/KartzRbx/CLpp/releases)
   dá cores, autocomplete e erros enquanto você escreve.

```
cluaupp version
```

## 2. Criar um jogo

```
cluaupp init meu-jogo
cd meu-jogo
cluaupp serve
```

O `serve` gera o Luau, abre o `rojo serve` e gera de novo a cada vez que você
salva. No Studio, conecte o plugin do Rojo e aperte Play.

| Pasta | Onde fica no jogo |
| --- | --- |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayerScripts.Client` |
| `src/shared` | `ReplicatedStorage.Shared` |

O que está em `out/` é gerado: não edite. Para mudar o lugar de cada pasta,
edite o `default.project.json`.

## 3. Onde um arquivo roda

A primeira linha decide:

- `!server` é um Script, e `!client` um LocalScript;
- sem nenhum dos dois, é um ModuleScript que os dois lados podem ligar;
- com `export`, um `!server` ou `!client` também é um ModuleScript, mas só
  daquele lado.

## 4. Um exemplo

Em `src/server/Lava.clp`, uma peça que machuca quem encosta:

```clpp
!server

Part lava = Part {
    Name = "Lava",
    Anchored = true,
    Size = Vector3(20, 1, 20),
    Position = Vector3(0, 1, 30),
    Color = Color3.fromRGB(255, 80, 0),
    Parent = Workspace
}

lava.Touched.Connect(func(BasePart hit) {
    guard (hit.Parent != null) else {
        return
    }
    optional<Humanoid> humanoid = hit.Parent.FindFirstChildOfClass("Humanoid")
    if (humanoid != null) {
        humanoid.TakeDamage(10)
    }
})
```

O que mudou em relação ao Luau:

- os métodos usam `.`, e o Cluaupp escreve o `:` quando precisa;
- uma instância é criada com `{ }`, e o `Parent` sempre é posto por último;
- o que pode não existir é `optional`, e o `check` só deixa usar depois de
  comparar com `null`.

## 5. Quando algo dá errado

```
cluaupp check src            os erros, sem gerar nada
cluaupp emit src/server/Lava.clp    o Luau de um arquivo
cluaupp trace "ServerScriptService.Server.Lava:21: attempt to index nil"
```

O `trace` recebe a mensagem do Output do Studio e mostra a linha do `.clp`.

## Depois

- [`examples/`](../examples/README.md): três jogos completos.
- [`flare.md`](flare.md): remotes tipados entre cliente e servidor.
- [`libs.md`](libs.md): sinais, limpeza e dados salvos.
- [`sintaxe.md`](sintaxe.md): cada recurso, e o Luau que ele gera.
