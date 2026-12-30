# As libs: Signal, Janitor, DataServiceV2 e Promise

Vêm com o Cluaupp, escritas em CL++, com o nome e a API das libs que a
comunidade do Roblox já usa. O código é do Cluaupp; as ideias e as APIs são de:

| Lib | Original |
| --- | --- |
| Signal | [Signal, de sleitnick](https://sleitnick.github.io/RbxUtil/api/Signal/), que segue o [GoodSignal, de stravant](https://github.com/stravant/goodsignal) |
| Janitor | [Janitor, de howmanysmall](https://howmanysmall.github.io/Janitor/) |
| DataServiceV2 | [ProfileStore, de loleris (MAD STUDIO)](https://madstudioroblox.github.io/ProfileStore/) |
| Promise | [roblox-lua-promise, de evaera](https://eryn.io/roblox-lua-promise): tem [página própria](promise.md) |

O `cluaupp build` copia as libs para `clpp_packages/cluaupp/`, e só as que o
jogo liga viram Luau.

```clpp
link "pkg:cluaupp/Signal.clp" as Signal
link "pkg:cluaupp/Janitor.clp" as Janitor
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2
link "pkg:cluaupp/Promise.clp" as Promise
```

O jogo precisa de um `clpp.toml` na raiz. O `init` já cria um, e o `build` cria
se faltar.

Três diferenças valem para todas:

- **Criar** é `{ }`, como todo `def`: `Signal.Signal<number> coins = {}` no
  lugar de `Signal.new()`. A CL++ não tem métodos estáticos.
- **Argumento opcional** é sempre escrito, com `null` quando não há:
  `janitor.Add(part, "Destroy", null)`. A CL++ confere a quantidade.
- **Vários valores** viram uma lista (`RemoveList({ "a", "b" })`) ou um `def`,
  porque a CL++ não tem `...`.

## Signal: sinais com tipo

```clpp
Signal.Signal<number> coins = {}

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
| `Fire(valor)` | chama todo mundo |
| `FireDeferred(valor)` | o mesmo, com `Task.defer` |
| `DisconnectAll()` | solta todos, e cancela quem está num `Wait` |
| `Destroy()` | solta todos, e o sinal não aceita mais ninguém |
| `Signal.Is(valor)` | se é um sinal |
| `Signal.Wrap(evento)` | um sinal que repete um evento do Roblox; o `Destroy` solta o evento |

A conexão tem `Connected` e `Disconnect()`. Um defeito numa função não impede as
outras de rodar. Quem conecta durante um `Fire` só recebe o próximo.

### O que muda do original

- Um sinal leva **um** valor. Para mais, use um `def`. Para nenhum,
  `Signal.Event`, com `Fire()` vazio: é o `Signal<()>` do original.
- Chama na ordem em que conectou; o original chama do último para o primeiro.
- Depois do `Destroy`, `Connect` devolve uma conexão já solta, e `Wait` dá erro.
- `Wrap` só passa o primeiro valor do evento, e o tipo vem da variável:
  `Signal.Signal<Player> joined = Signal.Wrap(Players.PlayerAdded)`.
- Não tem `ConnectOnce` (o original já trocou por `Once`) nem `GetConnections`.

## Janitor: limpeza

```clpp
Janitor.Janitor janitor = {}
janitor.Add(part, "Destroy", null)
janitor.Add(part.Touched.Connect(OnTouch), "Disconnect", null)
janitor.Add(delay(5.0, Explode), true, null)
janitor.Add(highlight, "Destroy", "alvo")

janitor.Remove("alvo")
janitor.Cleanup()
```

`Add(item, método, índice)` devolve o próprio item. O método é o nome do que
desfaz o item, ou `true` para chamar a função ou cancelar a tarefa. Com `null`,
ele descobre: conexão do Roblox é `Disconnect`, função e tarefa são `true`, e o
resto é `Destroy`.

| | |
| --- | --- |
| `Add(item, método, índice)` | guarda; o que estava nesse índice é limpo antes |
| `Get(índice)` | o item, ou `null` |
| `GetAll()` | uma cópia congelada dos itens com índice |
| `Remove(índice)`, `RemoveList(lista)` | limpa só esses |
| `RemoveNoClean(índice)`, `RemoveListNoClean(lista)` | esquece sem limpar |
| `Cleanup()` | limpa tudo e pode ser usado de novo |
| `Destroy()` | limpa tudo e não guarda mais nada |
| `LinkToInstance(instância, várias)` | `Cleanup` quando a instância for destruída. Uma ligação nova troca a anterior, a não ser com `true` |
| `LinkToInstances(lista)` | liga a várias; devolve um Janitor que desfaz as ligações |
| `CurrentlyCleaning` | se está limpando agora |
| `Janitor.Is(valor)` | se é um Janitor |

A limpeza vai do último para o primeiro (os com índice antes), e um item com
defeito não impede os outros: o erro vira um aviso.

### O que muda do original

- Depois do `Destroy`, o que for adicionado é limpo na hora; no original, usar o
  Janitor dá erro.
- `Add` devolve `any`: ponha numa variável com tipo.
- Não tem `AddObject` (a CL++ não passa um `def` como valor: use
  `janitor.Add(Thing { }, "Destroy", null)`), `AddPromise` (use `Add` com o nome
  do método que cancela), `janitor()` como função, `instanceof` nem
  `UnsafeThreadCleanup`.

## DataServiceV2: dados salvos

A API é a do ProfileStore, e os tipos têm os nomes dele: `DataServiceV2.ProfileStore`
é onde os dados ficam, e `DataServiceV2.Profile` são os de um jogador.

Só no servidor. O que é salvo é um `def` comum, e os valores dele são o
`template` do original: os de um jogador novo. Num arquivo, `Dados.clp`, fica o
que é salvo:

```clpp
!server
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2

export def Item {
    string Name
    u16 Power = 1
}

export def PlayerData {
    i32 Coins = 100
    array<Item> Items
    optional<string> Guild = null
}

export const DataServiceV2.ProfileStore<PlayerData> PlayerStore = { Name = "PlayerStore" }
```

E em outro, quem abre e fecha as sessões:

```clpp
!server
link @roblox.Players as Players
link "pkg:cluaupp/DataServiceV2.clp" as DataServiceV2
link "./Dados.clp" as Dados

dictionary<number, DataServiceV2.Profile<Dados.PlayerData>> Profiles = {}

void OnPlayerAdded(Player player) {
    auto profile = Dados.PlayerStore.StartSessionAsync("" .: player.UserId, {
        Cancel = func() -> bool {
            return player.Parent != Players
        }
    })
    if (profile == null) {
        player.Kick("Não deu para carregar seus dados. Entre de novo.")
        return
    }
    profile.AddUserId(player.UserId)
    profile.OnSessionEnd.Connect(func() -> void {
        remove(Profiles, player.UserId)
        player.Kick("Seus dados foram abertos em outro servidor.")
    })
    Profiles[player.UserId] = profile
    profile.Data.Coins += 5
}

Players.PlayerAdded.Connect(OnPlayerAdded)
Players.PlayerRemoving.Connect(func(Player player) {
    if (find(Profiles, player.UserId)) {
        Profiles[player.UserId].EndSession()
    }
})
for (Player player in Players.GetPlayers()) {
    spawn(OnPlayerAdded, player)
}
```

### O módulo

| | |
| --- | --- |
| `IsClosing` | o servidor está fechando |
| `IsCriticalState`, `OnCriticalToggle` | o DataStore falhou várias vezes há pouco |
| `DataStoreState` | `"NotReady"`, `"NoInternet"`, `"NoAccess"` ou `"Access"` |
| `OnError` | sinal com `Message`, `StoreName` e `ProfileKey` |
| `SetConstant(nome, valor)` | os mesmos nomes e valores do original |

### O ProfileStore

| | |
| --- | --- |
| `StartSessionAsync(chave, { Cancel, Steal })` | abre a sessão; `null` quando não deu |
| `GetAsync(chave, versão)` | lê sem abrir a sessão |
| `MessageAsync(chave, mensagem)` | manda um dicionário a um profile, aberto ou não |
| `VersionQuery(chave, ordem, de, até)` | as versões antigas, uma por `NextAsync()` |
| `RemoveAsync(chave)` | apaga |
| `Mock()` | o mesmo, só na memória do servidor |

### O Profile

| | |
| --- | --- |
| `Data` | os dados: mude os campos direto |
| `LastSavedData` | uma cópia do último `Data` que chegou ao DataStore |
| `IsActive()` | se o que mudar ainda vai ser salvo |
| `Save()` | salva agora, sem parar a tarefa |
| `EndSession()` | salva pela última vez e solta a sessão, sem parar a tarefa |
| `AddUserId(id)`, `RemoveUserId(id)`, `UserIds` | os jogadores ligados ao profile |
| `MessageHandler(função)` | recebe `(mensagem, processed)`; sem chamar `processed()`, ela volta na próxima sessão |
| `SetAsync()` | só para o profile de `GetAsync` ou `VersionQuery`: grava e acaba com a sessão de quem estiver com ela |
| `OnSave`, `OnAfterSave` | antes de cada salvamento, e depois, com o que foi salvo |
| `OnLastSave` | a última chance de mudar os dados: `"Manual"`, `"External"` ou `"Shutdown"` |
| `OnSessionEnd` | a sessão acabou: nada mais é salvo |
| `Key`, `ProfileStore`, `Session`, `FirstSessionTime`, `SessionLoadCount` | só para ler |

### O que ele garante

- **Uma sessão por vez.** Quem abre os dados fica com a sessão, e todo
  salvamento confere se ela ainda é dele. Outro servidor que peça a mesma chave
  avisa o primeiro, que salva e solta. Se ele não responde, o novo assume depois
  de 40 segundos, e o antigo não consegue mais salvar por cima.
- **Nada é apagado por engano.** Se os dados não puderem ser lidos (DataStore
  fora do ar, um campo de outro tipo), `StartSessionAsync` devolve `null` ou
  continua tentando, e o que estava salvo fica como estava.
- **NaN e infinito não são salvos**: fica o último salvamento bom, com um aviso
  dizendo qual campo.
- Ao fechar, o servidor salva todos ao mesmo tempo e espera terminar.

No Studio sem acesso ao DataStore, tudo funciona, mas só na memória: o Output
avisa.

### O que dá para salvar

Números, `string`, `bool`, `array`, `dictionary` (chave `string`, inteira ou de
um `enum class` sem dados), `optional`, `enum class`, outro `def`, `Vector3`, `Vector2`, `CFrame`, `Color3`
e `UDim2`. O resto (`Part`, funções) é erro no `build`, com o nome do campo. Um
campo `any` não é conferido.

### Mudar o formato

Um campo novo não precisa de nada: quem já tinha dados recebe o valor padrão.
Para renomear ou mudar o tipo, adicione um passo no fim da lista:

```clpp
Dados.PlayerStore.Steps = {
    func(any old) -> any {
        old["Coins"] = old["Money"]
        old["Money"] = null
        return old
    }
}
```

Cada passo roda uma vez por profile. Nunca apague nem troque a ordem dos
antigos. Um servidor com a versão velha do jogo recusa dados da versão nova.
Defina o `Steps` antes de chamar qualquer método, inclusive o `Mock()`.

### O que muda do original

- `ProfileStore.New(nome, template)` vira
  `DataServiceV2.ProfileStore<PlayerData> PlayerStore = { Name = nome }`.
- `PlayerStore.Mock` vira `PlayerStore.Mock()`: um campo da CL++ não pode ser
  criado só quando alguém lê.
- `Reconcile()` existe, mas não faz nada: um campo que falta já chega com o valor
  padrão.
- **`Steps` não existe no original.** Lá o `Data` é uma tabela solta, e o jogo
  muda o formato na mão; aqui ele tem tipo, e um campo que saiu do `def` se
  perderia antes de o jogo ver.
- Dados que não dá para ler nunca são trocados pelo `template`: por isso não tem
  `OnOverwrite`.
- `OnError` leva um valor só (um `StoreError`), e todo problema também vai para o
  Output.
- `AddUserId` guarda os ids dentro do profile, mas **não** marca a chave no
  Roblox: isso pede uma função que devolve três valores, e a CL++ devolve um. Um
  pedido de exclusão (GDPR) precisa ser atendido com `RemoveAsync`. Pelo mesmo
  motivo não tem `RobloxMetaData` nem `KeyInfo`.
- `GetAsync` devolve `null` também quando o DataStore falha por dois minutos; o
  `OnError` diz qual foi o caso.
- O formato salvo é outro: um DataStore usado pelo ProfileStore original é
  recusado, e fica intacto.

### O que ele não faz

Mostrar os dados ao cliente (use um [contrato .flare](flare.md)), trocas entre
jogadores e placares ordenados.
