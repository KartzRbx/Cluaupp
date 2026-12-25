# As libs: Spark, Sweep e Keep

Vêm com o Cluaupp, escritas em CL++. O `cluaupp build` copia as três para
`clpp_packages/cluaupp/`, e só as que o jogo liga viram Luau.

```clpp
link "pkg:cluaupp/Spark.clp" as Spark
link "pkg:cluaupp/Sweep.clp" as Sweep
link "pkg:cluaupp/Keep.clp" as Keep
```

O jogo precisa de um `clpp.toml` na raiz. O `init` já cria um, e o `build` cria
se faltar.

## Spark: sinais com tipo

```clpp
Spark.Signal<number> coins = {}

auto connection = coins.Connect(func(number amount) -> void {
    post("ganhou " .: amount)
})
coins.Once(func(number amount) -> void {
    post("só na primeira vez")
})

coins.Fire(10)
connection.Disconnect()
```

| | |
| --- | --- |
| `Connect(função)` | chama a função a cada `Fire`; devolve a conexão |
| `Once(função)` | só no próximo `Fire` |
| `Wait()` | pausa a tarefa até o próximo `Fire` e devolve o valor |
| `Fire(valor)` | chama todo mundo, na ordem em que conectou |
| `DisconnectAll()`, `Destroy()` | solta todos; depois do `Destroy` o sinal não aceita mais ninguém |

Um defeito numa função não impede as outras de rodar. Quem conecta durante um
`Fire` só recebe o próximo. Para mais de um valor, use um `def`. Para nenhum,
`Spark.Event`, com `Fire()` vazio.

## Sweep: limpeza

```clpp
Sweep.Sweep sweep = {}
sweep.Add(part)
sweep.Add(part.Touched.Connect(OnTouch))
sweep.Add(Task.delay(5.0, Explode))
sweep.Set("alvo", highlight)

sweep.Clean()
```

`Add` aceita instância, conexão (do Roblox ou do Spark), tarefa, função, outro
Sweep e qualquer def com `Destroy()`. A limpeza vai do último para o primeiro.

| | |
| --- | --- |
| `Set(nome, item)` | guarda com nome; o que estava nesse nome é limpo antes |
| `Remove(nome)` | limpa só aquele |
| `Clean()` | limpa tudo e pode ser usado de novo |
| `Destroy()` | limpa tudo; o que for adicionado depois é limpo na hora |
| `LinkTo(instância)` | limpa quando a instância for destruída |

## Keep: dados salvos

Só no servidor. O que é salvo é um `def` comum, e os valores dele são os de um
jogador novo:

```clpp
!server
link "pkg:cluaupp/Keep.clp" as Keep

def Item {
    string Name
    u16 Power = 1
}

def PlayerData {
    i32 Coins = 100
    array<Item> Items
    optional<string> Guild = null
}

Keep.Store<PlayerData> players = { Name = "Players" }

players.Loaded.Connect(func(Keep.Profile<PlayerData> profile) {
    profile.Data.Coins += 5
})
players.Start()
```

O `Loaded` precisa ser conectado antes do `Start`. Nos outros lugares,
`players.Get(player)` devolve o profile ou `null`, e `players.Wait(player)`
espera ele chegar.

| Campo do Store | |
| --- | --- |
| `Name` | o nome do DataStore |
| `Prefix` | começo da chave (`"Player_"`) |
| `SaveEvery` | segundos entre os salvamentos (300) |
| `IsMock` | guarda só na memória, para testar sem DataStore |
| `KickText` | o que o jogador lê quando os dados não abrem |
| `Leaving` | sinal: a última chance de mudar os dados antes de salvar |

### O que ele garante

- **Um servidor por vez.** Quem abre os dados fica com a trava. Outro servidor
  espera ela ser solta; se o primeiro caiu, assume depois de uns 40 segundos.
  O servidor que perdeu a trava não consegue mais salvar por cima.
- **Nada é apagado por engano.** Se os dados não puderem ser lidos (DataStore
  fora do ar, um campo de outro tipo), o jogador é expulso com o `KickText` e o
  que estava salvo fica como estava.
- **NaN e infinito não são salvos**: fica o último salvamento bom, com um aviso
  dizendo qual campo.
- Ao fechar, o servidor salva todos ao mesmo tempo e espera terminar.

### O que dá para salvar

Números, `string`, `bool`, `array`, `dictionary` (chave `string` ou inteira),
`optional`, `enum class`, outro `def`, `Vector3`, `Vector2`, `CFrame`, `Color3`
e `UDim2`. O resto (`Part`, funções) é erro no `build`, com o nome do campo. Um
campo `any` não é conferido.

### Mudar o formato

Um campo novo não precisa de nada: quem já tinha dados recebe o valor padrão.
Para renomear ou mudar o tipo, adicione um passo no fim da lista:

```clpp
players.Steps = {
    func(any old) -> any {
        old["Coins"] = old["Money"]
        old["Money"] = null
        return old
    }
}
```

Cada passo roda uma vez por jogador. Nunca apague nem troque a ordem dos
antigos. Um servidor com a versão velha do jogo recusa dados da versão nova.

### O que ele não faz

Mostrar os dados ao cliente (use um [contrato .flare](flare.md)), trocas entre
jogadores e placares ordenados.
