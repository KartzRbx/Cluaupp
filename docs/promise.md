# Promise: valores que ainda vão chegar

Uma promise é um valor que chega depois, e que pode falhar ou ser cancelado. A
API segue a [roblox-lua-promise](https://eryn.io/roblox-lua-promise), de Eryn
L. K. (evaera), licença MIT. O código é nosso; os nomes e o comportamento são
os dela, menos o que está em [O que muda](#o-que-muda-em-relação-ao-original).

```clpp
link "pkg:cluaupp/Promise.clp" as Promise

Promise.Promise<string> LoadName(number id) {
    return Promise.new(func(func<string, void> resolve, func<any, void> reject, func<func<void>, bool> onCancel) -> void {
        onCancel(func() -> void {
            post("ninguém precisa mais")
        })
        wait(1.0)
        if (id == 0) {
            reject("sem id")
            return
        }
        resolve("Ana")
    })
}

LoadName(1).timeout(5.0).andThen(func(string name) -> void {
    post("oi, " .: name)
}).catch_(func(any reason) -> void {
    warn("não deu: " .: reason)
})
```

A função roda na hora, na própria tarefa: pode usar `wait`. Um erro dentro dela
vira rejeição. Sem querer escrever os tipos, use
`func(auto resolve, auto reject, auto onCancel) { ... }`.

## Criar

| | |
| --- | --- |
| `Promise.new(função)` | a função recebe `resolve`, `reject` e `onCancel` |
| `Promise.resolve(valor)`, `Promise.reject(motivo)` | já terminada |
| `Promise.try_(função)` | chama agora; o retorno, ou o erro, é a promise |
| `Promise.delay(segundos)` | resolve com o tempo que passou |
| `Promise.fromEvent(evento, predicate)` | o próximo disparo que passar no `predicate`; `null` aceita qualquer um |

O evento pode ser do Roblox ou qualquer objeto com `Connect`.

## Usar

| | |
| --- | --- |
| `andThen(função)` | roda com o valor; se devolver uma promise, espera por ela |
| `catch_(função)` | roda com o motivo da rejeição |
| `finally(função)` | roda sempre, com o status; o resultado segue igual |
| `tap(função)` | olha o valor e deixa passar o mesmo |
| `andThenReturn(valor)` | troca o valor |
| `timeout(segundos)` | rejeita com `TimedOut`, e cancela, se demorar |
| `now()` | rejeita com `NotResolvedInTime` se ainda não resolveu |
| `cancel()` | desiste |
| `getStatus()` | um texto de `Promise.Status`: `Started`, `Resolved`, `Rejected` ou `Cancelled` |
| `await()` | para a tarefa; devolve `Success`, `Status`, `Value` e `Error` |
| `awaitStatus()` | para a tarefa; devolve só o status |
| `expect()` | para a tarefa; devolve o valor, ou dá erro |

## Várias de uma vez

| | |
| --- | --- |
| `Promise.all(lista)` | todos os valores, na ordem da lista; rejeita na primeira rejeição |
| `Promise.race(lista)` | termina como a primeira que terminar |
| `Promise.any(lista)` | o primeiro que resolver; rejeita se todas rejeitarem |
| `Promise.some(lista, quantos)` | os primeiros valores, na ordem em que chegaram |
| `Promise.allSettled(lista)` | espera todas e devolve o status de cada uma |
| `Promise.retry(função, vezes)` | chama até `vezes` vezes, até a promise resolver |
| `Promise.retryWithDelay(função, vezes, segundos)` | o mesmo, com espera entre as tentativas |

As que sobram são canceladas, se ninguém mais depender delas.

## Cancelar

- O `onCancel` roda, a tarefa da promise é fechada e quem vinha depois dela
  também é cancelado. `andThen` e `catch_` não rodam; `finally` roda.
- Uma promise com vários `andThen` só é cancelada quando todos forem. `finally`
  e `await` não contam: não seguram a promise.
- `await()` numa cancelada devolve `Success` falso e `Status` `Cancelled`.

## Erros

O motivo da rejeição é o que foi passado para `reject`, ou o `def` lançado com
`report`. Quando é um texto do `report`, um erro do código ou da própria lib, vem
num `Promise.Error`, com `error` (o texto), `kind` e `context`:

```clpp
link "pkg:cluaupp/Promise.clp" as Promise

Promise.delay(10.0).timeout(1.0).catch_(func(any reason) -> void {
    if (reason:is<Promise.Error>) {
        if (reason.kind == Promise.ErrorKind.TimedOut) {
            post("demorou demais")
        }
    }
})
```

Uma rejeição sem `catch_` vira um aviso no Output no quadro seguinte. Para
mandar para outro lugar, `Promise.onUnhandledRejection(função)` recebe a promise
e o motivo, e devolve a função que desfaz.

## Tipos

`Promise<T>` guarda o tipo do valor, mas na CL++ um método não pode criar um
tipo novo: `andThen`, `catch_` e `andThenReturn` devolvem `Promise<any>`. Dê o
tipo na variável:

```clpp
link "pkg:cluaupp/Promise.clp" as Promise

Promise.Promise<number> coins = Promise.resolve(10)
Promise.Promise<string> text = coins.andThen(func(number n) -> string {
    return "moedas: " .: n
})
```

Nem esse tipo nem o do parâmetro da função são conferidos com o valor que chega.

## O que muda em relação ao original

| Original | Aqui | Por quê |
| --- | --- | --- |
| `:catch`, `Promise.try` | `catch_`, `try_` | palavras da CL++ |
| `Promise.Error.Kind.TimedOut` | `Promise.ErrorKind.TimedOut` | um `def` não guarda outro dentro |
| `Promise.Error.is(x)` | `x:is<Promise.Error>` | já existe na linguagem |
| vários valores | um só; para mais, use um `def` | a CL++ devolve um valor |
| `ok, valor = p:await()` | um `Settled` com `Success`, `Status`, `Value`, `Error` | idem |
| `status, valor = p:awaitStatus()` | só o status | idem |
| `p:andThen(success, failure)` | `Promise.andThen(p, success, failure)` | não há argumento opcional |
| `p:timeout(s, motivo)` | `Promise.timeout(p, s, motivo)` | idem |
| `p:now(motivo)` | `Promise.now(p, motivo)` | idem |
| `Promise.fromEvent(evento)` | `Promise.fromEvent(evento, null)` | idem |
| argumentos extras em `try` e `retry` | use as variáveis de fora na função | não há `...` |

No comportamento:

- **`fromEvent`** guarda só o primeiro valor do evento.
- **Promise cancelada numa lista** conta como rejeitada, com `AlreadyCancelled`;
  no `timeout`, idem. No original ela é ignorada, e o resultado pode nunca chegar.
- **`some`** com mais do que a lista tem rejeita na hora.
- **`all` e `some`** deixam de fora os valores `null`.
- **`retry`** conta a primeira chamada: `3` são três chamadas no
  total. A documentação do original não diz se conta.
- **`resolve` e `reject`** valem uma vez: depois da primeira chamada, as outras
  são ignoradas, mesmo que ela espere outra promise.
- **Um handler parado num `wait`** também é fechado quando a promise dele é
  cancelada. O de `finally` vai até o fim.
- **`Promise.Error`** não tem `trace`, `parent`, `extend` nem `getErrorChain`.
- **`is`** só reconhece as desta lib.

Ficaram de fora: `defer` (palavra da CL++), `promisify`, `each`, `fold`,
`andThenCall`, `finallyCall` e `finallyReturn`. Os três últimos são um `andThen`
ou `finally` com uma função.
