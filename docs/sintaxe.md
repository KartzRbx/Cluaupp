# Sintaxe: da CL++ para o Luau do Roblox

Cada recurso da CL++, o que ele vira no Luau, e cada recurso do Luau e do
Roblox, como se escreve em CL++. Este é o contrato do gerador (`src/emit/`):
cada linha das tabelas vira um teste em `tests/emit/` e, quando dá para rodar
fora do Studio, em `tests/run/`.

Regras que valem para tudo:

1. **A CL++ não muda para caber no Roblox.** O programa faz a mesma coisa no
   `clpp-boot` e no Roblox. Onde o Luau se comporta diferente (índice a partir
   de 1, divisão, texto), o gerador corrige, e isso está escrito aqui.
2. **O Roblox entra pela CL++.** Os nomes da API ficam iguais aos do Studio;
   a forma de escrever é a da CL++ (`.` nos métodos, `::` nos enums, tipo na
   variável).
3. **O que não existe no Roblox é erro no `cluaupp check`,** nunca um Luau que
   quebra rodando.

Fontes conferidas: luau.org (sintaxe, tipos, biblioteca, desempenho),
create.roblox.com (API e guias), e o comportamento real do `clpp-boot` 0.1.2
para cada caso marcado com *(medido)*.

Legenda do estado: **decidido**, **proposto** (falta o seu ok), **aberto**
(há opções; ver `decisoes.md`).

---

## 1. Arquivos e scripts

| CL++ | Luau gerado | Estado |
| --- | --- | --- |
| arquivo `Main.clp` | `Main.luau` (ou `Main.server.luau` / `Main.client.luau`) | decidido |
| `!server` no topo, sem `export` | Script (`.server.luau`) | decidido (S7) |
| `!server` com `export` | ModuleScript que só o servidor pode ligar | decidido (S7) |
| `!client` no topo, sem `export` | LocalScript (`.client.luau`) | decidido (S7) |
| `!client` com `export` | ModuleScript que só o cliente pode ligar | decidido (S7) |
| `!module` ou nada | ModuleScript (`.luau`) | decidido (S7) |
| `!as Nome` | nome do ModuleScript no Rojo | decidido |
| `!native` no topo | `--!native` | proposto |
| código solto no arquivo | roda quando o script começa (Script) ou no primeiro `require` (módulo), igual ao Luau | decidido |
| todo arquivo gerado | começa com `--!strict` | decidido |

`--!native` só ajuda em scripts de servidor (e clientes Android): o checker
avisa quando aparece num `!client`.

## 2. Comentários

| CL++ | Luau | Estado |
| --- | --- | --- |
| `<< nota` | não vai para a saída | proposto |
| `<<[ ... ]>>` | não vai para a saída | proposto |
| `<<{ documentação }>>` sobre uma declaração | `--[=[ documentação ]=]` sobre a função ou tipo (formato que o Studio e o Moonwave leem) | proposto |

A saída não leva os comentários comuns porque ela é gerada, não lida para
manutenção; quem lê o código lê o `.clp`. A documentação vai junto porque o
autocomplete do Studio mostra.

## 3. Tipos

| CL++ | Luau | Observação |
| --- | --- | --- |
| `number` | `number` | inteiro; o Luau só tem double: exato até 2^53 |
| `float` | `number` | |
| `i8`..`i64`, `u8`..`u64`, `f16`, `f32` | `number`, mantido na faixa do tipo; dentro de um array, um `buffer` | ver `saida-luau.md`, 5.1. `i64`/`u64` só até 2^53 no Roblox |
| `f16`, `f32`, `f64` | `number` | |
| `string` | `string` | |
| `bool` | `boolean` | |
| `void` | `()` no retorno | |
| `auto` | o tipo inferido, escrito por extenso | |
| `any` | `any` | |
| `optional<T>` | `T?` | |
| `array<T>` | `{ T }` | |
| `array<optional<T>>` | `Clpp.Sparse<T?>` | guarda a quantidade: o Luau perde a conta quando há um `nil` no meio (`saida-luau.md`, 5.3) |
| `dictionary<K, V>` | `{ [K]: V }` | |
| `func` | `(...any) -> ...any` | |
| `func<A, B, R>` | `(A, B) -> R` | `func<void>` vira `() -> ()` |
| `def X` | `type X` exportado + tabela de classe (seção 9) | |
| `enum class E` | `type E` união com tag (seção 10) | |
| `def Money = number` | `type Money = number` | |
| `Base & { ... }` | `Base & { ... }` | o Luau tem interseção igual |
| `template<T>` | genérico `<T>` | |

Os números com tamanho não "dão a volta" nem na CL++ *(medido:
`(u8 250) + (u8 10)` dá `260`)*, então viram `number` sem custo. A faixa é
conferida na compilação e na validação dos remotes (seção 18).

## 4. Valores

| CL++ | Luau | Estado |
| --- | --- | --- |
| `42`, `0xFF`, `0b101`, `1_000` | igual | decidido |
| `255u8`, `0.5f32` | `255`, `0.5` | decidido |
| `2.5` | `2.5` | decidido |
| `"texto"`, `'texto'` | `"texto"` | decidido |
| `` `x=${x}` `` | `` `x={x}` `` (com a conversão da seção 6 quando precisa) | decidido |
| `true`, `false` | igual | decidido |
| `null` | `nil` | decidido |
| `{ 1, 2, 3 }` | `{ 1, 2, 3 }` | decidido |
| `array<number>(1, 2)` | `{ 1, 2 }` | decidido |
| `{ a = 1, ["b c"] = 2 }` | `{ a = 1, ["b c"] = 2 }` | decidido |
| `comptime { ... }` | o valor já calculado, escrito como literal | decidido |
| `(f32 x)` | `x` | decidido |
| `(number f)` com `f` float | `Clpp.whole(f)` (erro se tiver fração, como na CL++) | proposto |

*(medido)* `(number -2.7)` é erro na CL++, não arredonda: o gerador mantém.

## 5. Operadores

| CL++ | Luau | Observação |
| --- | --- | --- |
| `+ - *` | igual | |
| `/` entre `float` | `/` | |
| `/` entre `number` | `a // b` se `a` nunca é negativo (`u8`..`u64`, `len`, contas só com eles) e `b` é um número positivo escrito ou `const`; `math.modf(a / 3) + 0` se só `b` é; senão `Clpp.idiv(a, b)` | a CL++ trunca para zero *(medido: `-7 / 2` = `-3`)*, o `//` do Luau arredonda para baixo (`-4`) |
| `%` entre `number` | `a % b` e `math.fmod(a, 3) + 0` nos mesmos casos; senão `Clpp.imod(a, b)`. O `+ 0` tira o sinal do zero | *(medido: `-7 % 2` = `-1` na CL++, `1` no Luau)* |
| `-x` e `a * b` entre `number` | igual; só ao virar texto, `-x + 0` e `a * b + 0`, quando podem dar `-0` | na CL++ nenhum inteiro é `-0`. O que sobra: um `-0` guardado num campo, numa variável do arquivo ou numa que muda, ou que passou por uma função, e só depois escrito, aparece `-0`; e `-a * r`, com `a` 0 e `r` float, aparece `-0.0` |
| `== != < <= > >=` | `== ~= < <= > >=` | |
| `and or not` (`!`) | `and or not` | |
| `.:` | `..` (seção 6) | |
| `& \| ^` | `bit32.band`, `bit32.bor`, `bit32.bxor` | 32 bits no Roblox: o check recusa constantes maiores |
| `shl`, `shr` | `bit32.lshift`, `bit32.rshift` | idem |
| `c ? a : b` | `if c then a else b` | |
| `x += 1` (e `-= *= /= %=`) | `x += 1` | o Luau tem os mesmos |
| `x++`, `x--` | `x += 1`, `x -= 1` | só como comando |
| `a .. b` (intervalo) | só dentro de `for` (seção 8) | fim exclusivo |
| `x:is<T>`, `x:isnt<T>` | seção 11 | |

## 6. Texto

| CL++ | Luau | Observação |
| --- | --- | --- |
| `"a" .: b` com `b` string | `"a" .. b` | |
| `"a" .: n` com `n` number | `"a" .. n` | inteiros saem iguais (`3`) |
| `"a" .: f` com `f` float | `"a" .. Clpp.text(f)` | *(medido)* a CL++ escreve `2.0`, o Luau `2` |
| `Math.min(1, f)`, `max` e `clamp` com `number` e `float` juntos | `Clpp.chosen("min", "nf", 1, f)`; o valor sozinho quando os floats são escritos com fração | *(medido)* a CL++ responde o próprio valor escolhido: `1`, não `1.0` |
| `ok ? 1 : 2.0` | `if ok then 1 else Clpp.float(2.0)` | cada lado sai do jeito dele |
| `.:` com `bool`, `null`, array, def, enum | `Clpp.text(v)` | a CL++ escreve `{1, 2}`, `E::A(3)`, `null` |
| `` `${x}` `` | `` `{x}` `` ou `` `{Clpp.text(x)}` `` | mesma regra |
| `len(s)` | `utf8.len(s)` | *(medido)* `len("ação")` = 4: conta letras, não bytes |
| `s[i]` | `Clpp.char(s, i)` | letra, a partir de 0 |
| `Text.upper(s)`, `lower` | `string.upper(s)`, `string.lower(s)` | |
| `Text.split(s, ",")` | `string.split(s, ",")` | o retorno vira array da CL++ (já começa em 1 no Luau, índices corrigidos no uso) |
| demais funções de `@clpp.text` | uma por uma no `src/emit/README.md`, na etapa 2 | |

O tipo é conhecido na compilação, então o `Clpp.text` só aparece onde é
preciso: texto com texto e texto com inteiro saem como `..` puro.

## 7. Variáveis e constantes

| CL++ | Luau |
| --- | --- |
| `number x = 1` | `local x: number = 1` |
| `auto x = 1` | `local x = 1` |
| `const number MAX = 5` | `const MAX = 5` |
| `const` com array ou dicionário | `const X = table.freeze({ ... })`; sem o `freeze` se algum código muda a lista |
| variável sem valor `number x` | `local x: number = 0` (o valor padrão da CL++) |

O `const` do Luau já está ligado no Studio e nos clientes de PC, Android e iOS
*(conferido em 2026-12-24)*. O que o gerador cria e ninguém troca também sai
com `const`: serviços, `require`, funções e as tabelas dos `def`. O `local`
fica para as variáveis e para o que precisa ser declarado antes de ter valor.

## 8. Controle de fluxo

| CL++ | Luau |
| --- | --- |
| `if (c) { } else if (d) { } else { }` | `if c then elseif d then else end` |
| `guard (c) else { return }` | `if not c then return end` |
| `while (c) { }` | `while c do end` |
| `do { } while (c)` | `repeat until not (c)` |
| `for (number i in 0 .. n)` | `for i = 0, n - 1 do` |
| `for (number i in a .. b)` com expressões | `for i = a, b - 1 do` |
| `for (T v in lista)` | `for _, v in lista do` |
| `for (T v in lista)`, quando o corpo (ou uma função que ele chama) muda o tamanho da lista | `for _, v in table.clone(lista) do`: a CL++ percorre a lista como ela era no começo |
| `for (K k in dicionario)` | `for k in dicionario do` (sem ordem garantida: decisão S9); com `table.clone(dicionario)` quando o corpo põe ou tira chaves |
| o mesmo laço começando com `V v = dicionario[k]` | `for k, v in dicionario do` |
| `break`, `continue` | `break`, `continue` |
| `match` | cadeia de `if` (seção 10) |
| `defer x` | seção 13 |
| `return x` | `return x` |

O intervalo da CL++ exclui o fim *(medido)*, por isso o `- 1`. Com constante
o gerador já faz a conta: `0 .. 5` vira `for i = 0, 4 do`.

## 9. Funções e `def`

### Funções

| CL++ | Luau |
| --- | --- |
| `number Add(number a, number b) { }` | `const function Add(a: number, b: number): number end` |
| `export number Add(...)` | função do módulo, no `return` final |
| `template<T> T Last(array<T> v)` | `const function Last<T>(v: { T }): T` |
| `func (number x) -> number { }` | `function(x: number): number end` |
| closure (usa variável de fora) | closure do Luau; se a variável muda e mais alguém a usa, a closure leva uma cópia dela, como na CL++ |
| `!deprecated("motivo")` | `@deprecated` na função |
| `!test` / `void TestX()` | não vai para o build; roda no `cluaupp test` |

Uma lambda que muda uma variável da função onde nasceu muda só a cópia dela. O
`check`, o `build` e o `serve` avisam quando alguém de fora conta com a mudança:

```clpp
void Slider(TextButton knob) {
    bool isHeld = false
    knob.MouseButton1Down.Connect(func() {
        isHeld = true          << warning: 'isHeld' muda só dentro desta lambda
    })
    UserInputService.InputChanged.Connect(func(InputObject input) {
        if (isHeld) { }        << continua false
    })
}
```

O que se divide fica num campo de um def, que todas veem. Uma variável do
arquivo, fora de qualquer função ou bloco, também não é copiada:

```clpp
def Drag {
    bool IsHeld = false
}

void Slider(TextButton knob) {
    Drag drag = {}
    knob.MouseButton1Down.Connect(func() {
        drag.IsHeld = true
    })
    UserInputService.InputChanged.Connect(func(InputObject input) {
        if (drag.IsHeld) { }   << true depois do clique
    })
}
```

Os nomes ficam como foram escritos: `Add` continua `Add`. Nome que é palavra
do Luau (`end`, `local`, `then`, `elseif`, `repeat`, `until`, `function`,
`nil`) ganha `_` no fim.

### `def`

```clpp
def Hero {
    string Name
    number Health = 100

    void Hit(number damage) {
        @Health -= damage
    }
}

Hero ada = Hero { Name = "Ada" }
ada.Hit(30)
```

```lua
export type Hero = {
	Name: string,
	Health: number,
	Hit: (self: Hero, damage: number) -> (),
}

local Hero = {}
Hero.__index = Hero

function Hero.Hit(self: Hero, damage: number)
	self.Health -= damage
end

local ada: Hero = setmetatable({ Name = "Ada", Health = 100 }, Hero) :: any
ada:Hit(30)
```

| CL++ | Luau |
| --- | --- |
| `Hero { Name = "Ada" }` | `setmetatable({ Name = "Ada", Health = 100 }, Hero)`: todos os campos, sempre na ordem da declaração |
| `@Health` | `self.Health` |
| `@this` | `self` |
| `ada.Hit(30)` | `ada:Hit(30)` |
| `def Boss:Hero` | `setmetatable(Boss, { __index = Hero })` e o tipo `Hero & { ... }` |
| `abstract def`, `final def` | igual a `def`; a regra é só do check |
| `value def` | tabela congelada (`table.freeze`) e `__eq` comparando os campos; variáveis soltas quando só os campos são lidos (saida-luau.md, 5.2) |
| `!private` | campo normal; a regra é só do check |
| `operator +` (e `- * / % == <`) | `__add`, `__sub`, `__mul`, `__div`, `__mod`, `__eq`, `__lt` |

Um campo sem padrão começa com o valor inicial do tipo: `0`, `""`, `false`, uma
coleção vazia, ou `null` numa `optional`. Um def, um enum, uma instância e uma
`func` não têm um: na CL++ o campo ficaria `null` *(medido)* e o erro só viria no
uso, longe dali. O `check` recusa e diz o que falta:

```clpp
def Hero {
    string Name
    Weapon Held
}

Hero ada = { Name = "Ada" }     << error: falta o campo Held de Hero
```

Há quatro saídas: escrever `Held = ...`, dar um padrão no def (`Weapon Held = { }`),
preencher logo depois, no mesmo bloco (`ada.Held = sword`), ou, se o campo pode
mesmo não ter nada, `optional<Weapon> Held`.

Criar o objeto com todos os campos de uma vez, sempre na mesma ordem, dá a
todos os objetos o mesmo formato de tabela: é o que o guia de desempenho do
Luau pede.

## 10. Enums e `match`

```clpp
enum class Shape {
    Circle(float r),
    Rect(float w, float h),
    Point
}
```

```lua
export type Shape =
	{ kind: "Circle", r: number }
	| { kind: "Rect", w: number, h: number }
	| { kind: "Point" }

local Shape = {
	Circle = function(r: number): Shape return { kind = "Circle", r = r } end,
	Rect = function(w: number, h: number): Shape return { kind = "Rect", w = w, h = h } end,
	Point = table.freeze({ kind = "Point" }) :: Shape,
}
```

| CL++ | Luau |
| --- | --- |
| `Shape::Circle(2.0)` | `Shape.Circle(2.0)` |
| `Shape::Point` | `Shape.Point` (uma tabela só, congelada) |
| `match (s) { Shape::Circle(r) => ... }` | `if s.kind == "Circle" then local r = s.r ... elseif ...` |
| `_ =>` | `else` |
| `A, B =>` | `if s.kind == "A" or s.kind == "B" then` |
| `match` sobre número ou texto | `if v == 1 then ... elseif v == 2 then` |

O `match` da CL++ é um comando, não um valor: `string s = match (x) { ... }` não
existe *(medido)*. Cada caso muda a variável ou, numa função, dá o `return`:

```clpp
string NameOf(Shape shape) {
    match (shape) {
        Shape::Circle(r) => return "círculo de " .: r
        _ => return "outro"
    }
}
```

Para dois casos, `x == 1 ? "a" : "b"` é um valor.

O formato `{ kind = "..." }` é a "união com tag" do próprio Luau: o checker
do Studio entende e estreita o tipo dentro de cada `if`.

## 11. `optional`, `null` e testes de tipo

| CL++ | Luau |
| --- | --- |
| `optional<Part> p = null` | `local p: Part? = nil` |
| `if (p != null)` / `if (p)` | `if p ~= nil then` / `if p then` |
| `guard (p) else { return }` | `if not p then return end` |
| `x:is<string>` | `type(x) == "string"` |
| `x:is<number>` | `type(x) == "number" and x % 1 == 0` |
| `x:is<float>` | `type(x) == "number"` |
| `x:is<Vector3>` (tipo de dado do Roblox) | `typeof(x) == "Vector3"` |
| `x:is<Part>` (instância) | `typeof(x) == "Instance" and x:IsA("Part")` |
| `x:is<Hero>` (def) | `Clpp.isDef(x, Hero)` (sobe a herança) |
| `x:is<A \| B>` | os testes unidos por `or` |
| `x:isnt<T>` | `not (...)` |

## 12. Coleções

| CL++ | Luau | Observação |
| --- | --- | --- |
| `a[i]` | `a[i + 1]` | a CL++ começa em 0; com constante, `a[0]` vira `a[1]` |
| `len(a)` | `#a` | |
| `len(d)`, dicionário | `Clpp.size(d)` | conta as chaves: o `#` erra com a chave 0 ou com um buraco |
| `push(a, v)` | `table.insert(a, v)` | `push(a, x, y)` vira um `table.insert` para cada valor |
| `pop(a)` | `table.remove(a)` | |
| `insert(a, i, v)` | `table.insert(a, i + 1, v)` | |
| `remove(a, i)` | `table.remove(a, i + 1)` | |
| `find(a, v)` | `(table.find(a, v) or 0) - 1` | *(medido)* a CL++ devolve o índice ou `-1` |
| `find(d, k)` (dicionário) | `d[k] ~= nil` | devolve `bool` |
| `sort(a)` | `table.sort(a)` | |
| `sort(a, func(T x, T y) -> bool { ... })` | `Clpp.sortBy(a, function(x, y) ... end)` | a função diz se `x` vem antes de `y`; quem empata continua na ordem em que estava, o que o `table.sort` não garante |
| `freeze(x)`, `unfreeze`, `isfreeze` | `table.freeze(x)`, `table.clone(x)`, `table.isfrozen(x)` | |
| `d[k]` (leitura) | `d[k]`; no build de depuração `Clpp.get(d, k)` | ver abaixo |

Chave de dicionário: `string`, número, `bool`, instância ou enum sem dados. Um
`value def` ou um enum com dados é erro no check: a CL++ compara pelo conteúdo,
o Luau pela tabela, e dois iguais seriam chaves diferentes.

Um dicionário não guarda `null` no Roblox: na CL++ a chave continua lá, com
`null`; no Luau, guardar `nil` tira a chave. O check recusa
`dictionary<K, optional<V>>` ao criar e ao guardar um `null`. Use
`dictionary<K, V>` e deixe de fora o que não tem valor:

| Em vez de | Escreva |
| --- | --- |
| `dictionary<string, optional<number>> best = {}` | `dictionary<string, number> best = {}` |
| `best["ana"] = null` | `remove(best, "ana")` |
| `best["ana"] != null` | `find(best, "ana")` |

*(medido)* Ler uma chave que não existe, ou um índice fora do array, é erro na
CL++. O Luau devolve `nil` em silêncio. Proposta: `cluaupp build` gera o
acesso direto (rápido), `cluaupp build --debug` e os testes geram o acesso
conferido, que dá o mesmo erro da CL++. Ver D6.

## 13. Erros

| CL++ | Luau |
| --- | --- |
| `report("texto")` | `error("texto", 0)` |
| `report(NotFound { ... })` | `error(setmetatable({ ... }, NotFound), 0)` |
| `try { A } catch (NotFound e) { B } catch (e) { C }` | `local ok, err = pcall(function() A end)` e, se falhou, `if Clpp.isDef(err, NotFound) then B else C end` |
| `catch (any e) { ... }` | pega qualquer erro, com o valor como foi lançado: `local e: any = err` |
| `return`, `break`, `continue` dentro do `try` | o gerador devolve um marcador do `pcall` e repete a ação fora dele |
| `defer x` | o corpo da função vai para um `pcall`, e o `x` roda depois, com erro ou sem |
| `assert(c, "msg")` | `assert(c, "msg")` |

O `try` e o `defer` são os únicos pontos em que a saída precisa de mais de
uma linha por linha da CL++. O formato exato fica em `saida-luau.md`.

## 14. Módulos

| CL++ | Luau |
| --- | --- |
| `link "./Enemies.clp" as Enemies` | `const Enemies = require(script.Parent.Enemies)` (caminho calculado pelo `default.project.json`) |
| `link "../Shared/Util.clp" as Util` | `require(script.Parent.Parent.Shared.Util)` |
| `export` | a declaração entra na tabela do `return` do módulo (o `export function` do Luau ainda está desligado na Roblox) |
| sem `export` | `local`, invisível fora |
| `link @roblox.Players as Players` | `const Players = game:GetService("Players")` |
| `link @clpp.math as Math` | nada: as chamadas viram `math.*` direto (seção 15) |

Um `require` por arquivo, sempre no topo, na ordem dos `link`.

### Módulos Luau que já existem

Fusion, React ou qualquer módulo em Luau entra com o mesmo `link`:

| CL++ | O que liga |
| --- | --- |
| `link "./Contador.luau" as Contador` | um arquivo `.luau` ou `.lua` |
| `link "./Lista" as Lista` | uma pasta com `init.luau` (ou `init.lua`) |
| `link "../../Packages/Fusion.lua" as Fusion` | um pacote do Wally |

- O arquivo não é traduzido nem conferido. O módulo, e tudo que sai dele, é
  `any`: dá para chamar, ler campos e usar `[ ]`. Um tipo dele
  (`Fusion.Scope x`) também vale como `any`.
- Todo `.luau` e `.lua` da pasta `source` é copiado para `output` sem mudar,
  mesmo sem `link`, porque um módulo pode precisar do vizinho. Apagou o
  original, a cópia sai no próximo build (menos se você a mudou à mão).
- O que está fora da `source` não é copiado: precisa de um `$path` no
  `default.project.json`, como `"Packages": { "$path": "Packages" }` dentro do
  `ReplicatedStorage`.
- Vale a regra dos lados: um `.server.luau` ou `.client.luau` é um script e não
  pode ser ligado, e o cliente não enxerga o que está numa pasta do servidor.

O Luau separa `.` (função) de `:` (método, que recebe o objeto); a CL++ escreve
sempre `.`. Num valor `any`, o gerador escolhe assim:

| CL++ | Luau | Regra |
| --- | --- | --- |
| `Contador.novo(1)`, `React.Children.map(...)` | `Contador.novo(1)`, `React.Children.map(...)` | escrito a partir do nome do link: função |
| `Banco.Guardar(5)` | `Banco:Guardar(5)` | o arquivo ligado tem `function Banco:Guardar(` e termina em `return Banco` |
| `contador.somar(2)`, `@Pontos.somar(2)` | `contador:somar(2)`, `self.Pontos:somar(2)` | qualquer outro valor `any`: método |
| `props["aoClicar"](2)` | `props["aoClicar"](2)` | entre colchetes: a função do campo, sem o objeto |
| `Pacote.Abrir(Pacote, 5)` | `Pacote.Abrir(Pacote, 5)` | o mesmo que `Pacote:Abrir(5)`, para um pacote que é o próprio objeto |

Cuidado com uma função guardada num campo de um `any`, como o
`props.aoClicar()` de uma tela: sem os colchetes ela recebe `props` como
primeiro valor. Com o tipo escrito (um `def` com o campo `func`), o gerador
sabe que é um campo e o `.` basta.

## 15. Biblioteca padrão da CL++ no Roblox

| Módulo | No Roblox | Vira |
| --- | --- | --- |
| `@clpp.math` | sim | `math.*` (`sqrt`, `floor`, `max`, `clamp`, `round`…) e `math.pi` |
| `@clpp.text` | sim | `string.*`, `utf8.*` |
| `@clpp.table` | sim | `table.*` |
| `@clpp.random` | sim | `Random.new()` do Roblox |
| `@clpp.json` | sim | `HttpService:JSONEncode` / `JSONDecode`, com um `GetService` só por arquivo; `Json.pretty` arruma as linhas com `Clpp.prettyJson` |
| `@clpp.time` | em parte | `Time.clock()` → `os.clock()`; `Time.now()` → `os.time()`; `Time.sleep` é erro: use `wait` |
| `@clpp.vec` | sim | `Vec3` → `Vector3`, `Vec2` → `Vector2` |
| `@clpp.collections` | sim | gerado do próprio `.clp` |
| `@clpp.tasks` | não | o Roblox tem o `task` de verdade (seção 17) |
| `@clpp.fs`, `path`, `io`, `env`, `process`, `sys`, `notify`, `net`, `https`, `crypto`, `regex` | não | erro no check, com a alternativa na mensagem |
| `extern "c"` | não | erro no check |
| `post(x)` | sim | `print(x)` (com `Clpp.text` se `x` não for texto ou inteiro) |
| `warn(x)` | sim | `warn(x)` |
| `args()` | não | erro no check |

Num JSON só cabem textos, números, `bool`, `null`, listas e dicionários com
chave `string`: um `def`, um enum, uma instância ou uma função é erro no
`cluaupp check`. Duas coisas são do Roblox e não têm conserto: a ordem das
chaves não é a escrita, e um dicionário vazio sai `[]`.

## 16. A API do Roblox

### Serviços e globais

| Luau | CL++ |
| --- | --- |
| `game:GetService("Players")` | `link @roblox.Players as Players` |
| `game` | `Game` |
| `workspace` | `Workspace` |
| `script` | `Script` |
| `Enum.Material.Neon` | `Enum.Material::Neon` |

### Instâncias

| Luau | CL++ |
| --- | --- |
| `Instance.new("Part")` + propriedades + `Parent` | `Part p = Part { Size = Vector3(4, 1, 2), Parent = Workspace }` |
| `part.Name` | `part.Name` |
| `(hit.Parent :: Instance).Name`: `Parent`, `Character`, `PrimaryPart`... podem ser nil | `hit.Parent.Name`; com `if (hit.Parent != null)` antes, sai sem a conversão |
| `part.Parent :: Model` | `Model m = part.Parent`; com `optional<Model>`, o que não é Model vira `null` |
| `part:Destroy()` | `part.Destroy()` |
| `part:Clone()` | `Part copia = part.Clone()` |
| `x:IsA("Part")` | `x:is<Part>` |
| `obj:FindFirstChild("Door")` | `optional<Part> door = obj.FindFirstChild("Door")` (S4) |
| `obj:WaitForChild("Door")` | `Part door = obj.WaitForChild("Door")` |
| `obj:WaitForChild("Door", 5)` | `optional<Part> door = obj.WaitForChild("Door", 5)` |
| `obj:FindFirstChildOfClass("Humanoid")` | `optional<Humanoid> h = obj.FindFirstChildOfClass("Humanoid")` (o tipo vem do texto) |
| `Workspace:Raycast(...)`, `Players:GetPlayerFromCharacter(m)`... podem devolver nil | só numa `optional<...>`, comparada com `null` antes de usar; sem isso, um erro |
| `obj:GetChildren()` | `array<Instance> filhos = obj.GetChildren()` |
| `obj:GetAttribute("Hp")` | `optional<number> hp = obj.GetAttribute("Hp")` (gera a conferência do tipo) |
| `obj:SetAttribute("Hp", 10)` | `obj.SetAttribute("Hp", 10)` |
| `obj:GetAttributeChangedSignal("Hp")` | `obj.GetAttributeChangedSignal("Hp").Connect(func() -> void { ... })` |

Um atributo pode faltar ou ser de outro tipo: nos dois casos vem `null` (um
`1.5` também não é um `number`, só um `float`). Por isso `number hp =
obj.GetAttribute("Hp")` é erro: use `optional<number>`, e
`hp != null ? hp : 100` para um valor padrão.

Criando com `Part { ... }`, a saída é sempre:

```lua
local p = Instance.new("Part")
p.Size = Vector3.new(4, 1, 2)
p.Parent = workspace
```

com o `Parent` por último, como a Roblox recomenda (evita replicação e
eventos repetidos), não importa a ordem em que foi escrito.

### Árvores de instâncias

Uma tela inteira cabe numa expressão. Os filhos vão em `Children`, e o nome de
um evento liga a função a ele:

```clpp
ScreenGui {
    Parent = playerGui,
    Name = "Shop",
    Children = {
        Frame {
            Size = UDim2(0.4, 0, 0.5, 0),
            Children = {
                TextLabel { Text = "Loja" },
                TextButton {
                    Text = "Comprar",
                    Activated = func() { Buy() }
                }
            }
        }
    }
}
```

| CL++ | Luau |
| --- | --- |
| `Children = { Frame { ... }, titulo }` | cada filho criado e, já pronto, `titulo.Parent = shop` |
| `Children = Titulo("Loja")` | um filho só não precisa das chaves |
| um `array` de instâncias entre os filhos | `for _, child in cards do child.Parent = shop end` |
| `ok ? TextLabel { ... } : null` | `if ok then ... end`: só é criado quando vale |
| um filho `optional` | `if found then found.Parent = shop end` |
| `Activated = func() { ... }`, `Activated = Buy` | `buyButton.Activated:Connect(...)` |

- A ordem é sempre propriedades, filhos, eventos e `Parent`: a árvore só entra
  no jogo pronta. Os filhos não têm `Parent`; o check recusa.
- Vale em qualquer lugar: sozinha num comando, numa variável, no `return`, como
  argumento (`push(cards, Frame { ... })`).
- Os filhos precisam do `Children =`: na CL++, um valor solto dentro de
  `Tipo { }` não existe.
- Um componente é uma função que devolve a instância, como o `Titulo` acima.

O Luau que sai: [saida-luau.md](saida-luau.md), seção 7.

### Tipos de dados

| Luau | CL++ |
| --- | --- |
| `Vector3.new(1, 2, 3)` | `Vector3(1, 2, 3)` |
| `Vector3.zero`, `Vector3.yAxis` | igual |
| `CFrame.new(pos)`, `CFrame.Angles(0, math.pi, 0)` | `CFrame(pos)`, `CFrame.Angles(0, Math.pi, 0)` |
| `cf:Inverse()` | `cf.Inverse()` |
| `Color3.fromRGB(255, 0, 0)` | `Color3.fromRGB(255, 0, 0)` |
| `UDim2.fromScale(1, 1)` | `UDim2.fromScale(1, 1)` |
| `a + b`, `cf * cf`, `v * 2` | igual: os operadores vêm das declarações |
| `v.X`, `v.Magnitude`, `v.Unit` | igual |

Regra: `Tipo(...)` é o construtor (`.new`); funções estáticas continuam com
`.` também no Luau; métodos de um valor viram `:`.

### Eventos

| Luau | CL++ |
| --- | --- |
| `sig:Connect(function(hit) end)` | `sig.Connect(func(BasePart hit) { })` (S2) |
| `sig:Once(fn)` | `sig.Once(fn)` |
| `sig:Wait()` | `auto hit = sig.Wait()` |
| `sig:ConnectParallel(fn)` | `sig.ConnectParallel(fn)` (só em script sob um `Actor`) |
| `conn:Disconnect()` | `conn.Disconnect()` |

Proposto (S8): nos lugares em que o tipo da função já é conhecido, como no
`Connect`, os tipos dos parâmetros podem ser omitidos:
`part.Touched.Connect(func(hit) { })`, com `hit` sendo `BasePart`. É uma
mudança na CL++ (repositório CLpp), útil fora do Roblox também.

A função pode receber menos do que o evento entrega, nunca mais, e cada
parâmetro precisa aceitar o que chega. O erro mostra a forma certa:

```
error: Porta.clp:8: Touched entrega 1 valor(es), mas a função recebe 2: o evento chama func(BasePart)
```

O `GetPropertyChangedSignal` e o `GetAttributeChangedSignal` não entregam nada:
o valor novo se lê na propriedade.

### O que existe mas não serve

| Situação | O que o `check` diz |
| --- | --- |
| classe, membro ou evento obsoleto | aviso, com o substituto quando se sabe: `Part.Velocity está obsoleto na Roblox: use AssemblyLinearVelocity` |
| algo do servidor num arquivo do cliente, ou o contrário | erro: `Players.LocalPlayer só vale no cliente, e este arquivo roda no servidor` |
| propriedade que um script não muda (só leitura, ou só pelo Studio) | erro: `Workspace.StreamingEnabled não pode ser mudado` |

O lado do arquivo vem do `!server` ou `!client` e, num projeto, também da pasta.
Um módulo que os dois lados ligam pode usar o que é de um só: ele escolhe na
hora, e o `check` fica calado. O que é obsoleto sai do dump da Roblox; o que só
vale de um lado está em `api/overrides/types.api`.

## 17. Esperar e rodar em paralelo

| Luau | CL++ |
| --- | --- |
| `task.wait(1)` | `wait(1.0)` |
| `task.spawn(fn)` | `spawn(fn)` |
| `task.defer(fn)` | `Task.defer(fn)` |
| `task.delay(2, fn)` | `delay(2.0, fn)` |
| `task.cancel(t)` | `cancel(t)` |
| `task.desynchronize()`, `task.synchronize()` | `Task.desynchronize()`, `Task.synchronize()` |

`wait`, `spawn`, `delay` e `cancel` são da linguagem, como `push` e `pop`: sem
`link`, e uma função sua com o mesmo nome vale no lugar. Viram sempre as do
`task`, nunca as antigas do Roblox. O resto fica em `Task`, que também já existe
em todo arquivo, como `Game`, `Workspace`, `Script` e `Coroutine` (`defer` é
palavra da CL++). O check recusa `require` (um `link` usado) dentro de um trecho
dessincronizado.

## 18. Remotes

O jeito básico (o `RemoteEvent` do Roblox) funciona desde a etapa 3,
com a API normal:

```clpp
RemoteEvent buy = Storage.WaitForChild("BuyItem")
buy.OnServerEvent.Connect(func(Player player, any itemId) {
    guard (itemId:is<string>) else {
        return
    }
})
```

O jeito tipado é um contrato `.flare`, com os dois lados e a validação gerados:
[flare.md](flare.md).

Sinais, limpeza e dados salvos vêm prontos: [libs.md](libs.md).

## 19. O que o Luau tem e a CL++ ainda não

| Luau | Decisão |
| --- | --- |
| várias respostas: `local ok, err = pcall(f)`, `local x, y, z = cf:ToEulerAnglesXYZ()` | aberto (D7) |
| funções com `...` (vários argumentos) | as da API funcionam (as declarações sabem); a CL++ não ganha `...` por enquanto |
| metatabelas livres, `__index` como função | não exposto; o `def` cobre o uso normal |
| `coroutine` | `Coroutine`, sem `link`: só `running`, `yield`, `status` e `close`; no resto, `Task` |
| `buffer` | ainda não exposto; os `array` de números com tamanho já viram buffer |
| `vector` (o tipo nativo) | não exposto; no Roblox se usa `Vector3` |
| `string.format`, padrões do Lua (`gsub`, `match`) | ainda não exposto; `@clpp.text` cobre o uso normal |
| `getfenv`, `setfenv`, `loadstring` | nunca: atrapalham as otimizações do Luau |

## 20. Fora do alvo Roblox

Recusado no `cluaupp check`, com a mensagem dizendo o que usar:
`extern`, `args()`, `Time.sleep`, os módulos de sistema (`fs`, `path`, `io`,
`env`, `process`, `sys`, `notify`, `net`, `https`, `crypto`, `regex`),
`@clpp.tasks` e constantes de bits acima de 32.
