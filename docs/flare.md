# Contratos `.flare`: remotes com tipo

Um arquivo `.flare` diz o que passa entre o cliente e o servidor. O `cluaupp`
gera os dois lados: quem envia escreve num buffer pequeno, e quem recebe já
encontra os dados conferidos. Ninguém cria `RemoteEvent` à mão.

```
<< src/shared/Remotes.flare
enum Slot { Head, Body }

struct Item {
    id: u16
    tags: array<string(1..20)>(0..8)
}

event BuyItem {
    from: Client
    rate: 10
    data: { item: string(1..40), amount: u8(1..99), slot: optional<Slot> }
}

event Notice {
    from: Server
    data: { text: string }
}

query Price {
    data: { item: string }
    returns: optional<Item>
}
```

O arquivo fica onde os dois lados veem (`src/shared`) e é ligado como qualquer
outro. `Remotes.BuyItem` é o tipo da mensagem e também quem a envia:

```clpp
!server
link "../shared/Remotes.flare" as Remotes

Remotes.BuyItem.Connect(func(Player player, Remotes.BuyItem order) {
    post(player.Name .: " quer " .: order.amount .: " " .: order.item)
    Remotes.Notice.Fire(player, Remotes.Notice { text = "comprado" })
})

Remotes.Price.On(func(Player player, Remotes.Price ask) -> optional<Remotes.Item> {
    return null
})
```

```clpp
!client
link "../shared/Remotes.flare" as Remotes

Remotes.Notice.Connect(func(Remotes.Notice notice) {
    post(notice.text)
})
Remotes.BuyItem.Fire(Remotes.BuyItem { item = "espada", amount = 2 })
optional<Remotes.Item> sword = Remotes.Price.Invoke(Remotes.Price { item = "espada" })
```

O tipo da mensagem pode ficar de fora: `Remotes.BuyItem.Fire({ item = "espada",
amount = 2 })` é o mesmo, e os campos são conferidos do mesmo jeito.

## Blocos

| Bloco | O que é | Opções |
| --- | --- | --- |
| `event` | uma mensagem, sem resposta | `from`, `data`, `rate`, `reliable` |
| `query` | uma pergunta do cliente, com resposta | `data`, `returns`, `rate` |
| `struct` | campos usados dentro de outros | os campos |
| `enum` | uma lista de opções | os nomes |

- `from: Client` ou `from: Server`: quem envia. Obrigatório num `event`.
- `rate: 10`: quantas por segundo cada jogador pode enviar (padrão 60). O que
  passa disso é descartado.
- `reliable: false`: pode se perder no caminho, mas chega mais rápido. Para
  efeitos e posições; até 900 bytes.
- Sem `data`, a mensagem é só o aviso: `Remotes.Ready.Fire()`.
- A vírgula é opcional no fim da linha, e `<<` começa um comentário.

## Métodos

| Contrato | No cliente | No servidor |
| --- | --- | --- |
| `event`, `from: Client` | `Fire(msg)` | `Connect(fn)`, `Once(fn)`, com `fn(player, msg)` |
| `event`, `from: Server` | `Connect(fn)`, `Once(fn)`, com `fn(msg)` | `Fire(player, msg)`, `FireAll(msg)`, `FireList(players, msg)`, `FireExcept(player, msg)` |
| `query` | `Invoke(msg)`, que espera a resposta | `On(fn)`, com `fn(player, msg)` devolvendo a resposta |

Usar um método do lado errado, passar o tipo errado ou uma função que não
combina é erro no `check`.

`Connect` e `Once` devolvem uma conexão com `Connected` e `Disconnect()`.

## Tipos

| Tipo | Bytes |
| --- | --- |
| `u8` `i8` `bool` | 1 |
| `u16` `i16` | 2 |
| `u32` `i32` `f32` | 4 |
| `number` (inteiro), `f64`, `float` | 8 |
| `string` | 1 ou 2, mais o texto |
| `Vector2` / `Vector3` / `CFrame` / `Color3` | 8 / 12 / 24 / 3 |
| `Enum.Material` e os outros da Roblox | 2 |
| `Player`, `Part` e qualquer classe | vai ao lado do buffer |
| `array<T>`, `dictionary<K, V>` | 1 ou 2, mais os itens |
| `optional<T>` | 1, mais o valor |
| `enum` do contrato | 1 |

Um limite vai entre parênteses, com os dois lados incluídos: `u8(1..99)` limita
o valor, `string(1..40)` as letras e `array<u16>(0..20)` a quantidade. Sem
limite, textos e listas vão até 1000.

`array<u16>` e as outras listas de números com tamanho já são um buffer no
jogo: os bytes são copiados direto.

## O que o servidor confere

O cliente pode mentir; o módulo `Flare` não acredita nele. Antes de o seu código
rodar, a mensagem é recusada se:

- não é um buffer, acaba no meio ou tem um número que não existe;
- um valor sai do limite, ou é `NaN` ou infinito;
- um texto não é UTF-8, ou uma opção não é do enum;
- a instância não é da classe pedida;
- o jogador passou do `rate`, ou de 256 KB por segundo somando tudo.

Cada recusa vira um aviso no Output do servidor, uma vez por jogador e mensagem.

O que ele **não** sabe é a regra do jogo: se o jogador tem moedas, se está perto
da loja, se o item existe. Isso continua sendo do seu `Connect`.

## Como viaja

Tudo que é enviado num quadro vai junto, num buffer por jogador, no fim do
quadro. A ordem é mantida, e uma pergunta sai depois do que já foi enviado. O que
chega antes do primeiro `Connect` fica guardado (até 256 mensagens).

Um contrato tem até 255 eventos e perguntas. O cliente espera 30 segundos pelos
remotes: se nenhum arquivo do servidor liga o `.flare`, o erro diz isso.
