# Como o Luau gerado tem de sair

O Luau que o Cluaupp escreve precisa parecer escrito por uma pessoa cuidadosa:
quem abrir o arquivo no Studio entende o que ele faz sem ver o `.clp`. Cada
regra abaixo é conferida pelos testes de `tests/emit/` (o `.luau` esperado é
comparado letra por letra).

## 1. Ordem do arquivo

Sempre a mesma, na ordem do modelo da Roblox, e cada bloco só aparece se
tiver conteúdo:

```lua
--!strict
-- Gerado pelo Cluaupp a partir de src/Server/Combat.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Weapons = require(script.Parent.Weapons)
const Clpp = require(game:GetService("ReplicatedStorage").Clpp)

----- Constants -----
const MAX_HEALTH = 100

----- Types -----
export type Hero = { ... }

----- Definitions -----
const Hero = {}
Hero.__index = Hero
...

----- Main -----
Players.PlayerAdded:Connect(function(player: Player) ... end)

return { Hero = Hero }
```

- **Services**: um `GetService` por `link @roblox.X`, na ordem dos `link`.
- **Dependencies**: um `require` por `link` de arquivo, na ordem dos `link`.
  O `Clpp` (seção 5) só entra se alguma função dele for usada.
- **Constants**: os `const` do topo.
- **Types**: os `export type` dos `def` e dos enums.
- **Definitions**: funções, tabelas dos `def` e dos enums, na ordem do `.clp`.
- **Main**: o código solto, na ordem do `.clp`.
- **return**: só em ModuleScript, com o que tem `export`, em ordem
  alfabética.

Os títulos `----- X -----` são os do modelo de script da Roblox, para o
arquivo ficar com a cara de um script normal do Studio.

## 2. Forma

- Indentação com **tab**, como o StyLua e o guia de estilo da Roblox.
- Linha de até 120 colunas (um tab conta 4). O que passa disso quebra como no
  StyLua (`src/emit/layout.clp`): um argumento ou parâmetro por linha; `and`,
  `or`, `..` e as contas no começo da linha seguinte; a condição sozinha entre
  o `if` e o `then`; `then` e `else` embaixo de um `if` que é valor. Um texto
  com `{x}` comprido vira vários, juntados com `..`; um texto fixo não é
  cortado.
- Uma linha em branco entre funções; nenhuma em branco duplicada.
- Strings com aspas duplas.
- Tipos sempre escritos nos parâmetros e retornos de função e nas variáveis
  com tipo na CL++. `auto` gera `local x = ...` sem tipo.
- `--!strict` em todo arquivo: o Luau gerado passa no checker do Studio sem
  nenhum aviso. Isso é teste.

## 3. Nomes

- Os nomes são os do `.clp`, sem mudar: `Hero`, `Hit`, `maxSpeed`.
- Palavra reservada do Luau que é nome válido na CL++ (`end`, `local`,
  `then`, `elseif`, `repeat`, `until`, `function`, `nil`) ganha `_` no fim:
  `end_`.
- Variáveis que o gerador precisa criar (raras: `try`, `defer`, `match` sobre
  uma expressão) começam com `_` e dizem o que guardam: `_shape`, `_ok`,
  `_err`. Nunca `_1`, `_tmp`.

## 4. Sem ruído

- **Nada de parênteses sobrando:** `a + b * c`, não `(a + (b * c))`. O gerador
  conhece a precedência do Luau e só põe parênteses onde ela muda o sentido.
- **Contas com constantes já feitas:** `a[0]` vira `a[1]`, `0 .. 5` vira
  `for i = 0, 4`, `comptime` vira o valor.
- **Sem conversões inúteis:** `"x" .. nome` quando `nome` é string;
  `Clpp.text` só quando o valor não sai igual com `..` (float, bool, null,
  coleções, def, enum).
- **Sem `local` de passagem:** `post(Area(s))` vira `print(Area(s))`, não
  `local _r = Area(s); print(_r)`.
- **Sem código morto:** `if (false)`, funções `!test` e macros não saem.
- **Um `require` por módulo,** mesmo que o `link` apareça em vários lugares.

## 5. O módulo `Clpp`

O que a CL++ tem e o Luau não fica num ModuleScript só, `ReplicatedStorage.Clpp`
(`runtime/Clpp.luau`), que o `cluaupp build` coloca no projeto. O arquivo
gerado usa primeiro o Luau moderno e só chama o `Clpp` onde o resultado seria
outro. Quando não precisa dele, não tem o `require`.

| Grupo | O que traz | Onde aparece |
| --- | --- | --- |
| Buffers | `packed`, `layout`, o tipo `Packed<T>` | `array<i16>`, `array<ValueDef>` (seção 5.1) |
| Números | `idiv`, `imod`, `whole`, `u8`..`f16` (dão a volta) | `/` e `%` por um divisor que pode ser 0, `u8 x = ...` |
| Texto | `text`, `float`, `chosen`, `char`, `sub`, `lower`, `upper`, ... | `.:`, `post`, `s[i]`, `@clpp.text` |
| Tipos | `isDef`, `isEnum`, `isArray`, `same` | `:is<T>`, `catch` com tipo, `==` de enums com dados |
| Coleções | `slice`, `range`, `sort`, `sortBy`, `remove`, `keys`, ... | `a[1 .. 3]`, `@clpp.table` |
| Erros | `message`, `fail`, `at`, `get`, `set` | `catch (e)`; os três últimos só com `--checked` |

Do Luau moderno, direto na saída: `if a then b else c`, `` `{x}` ``, `for _, x
in lista do`, `+=`, `..=`, `continue`, genéricos, uniões com `kind`,
`table.freeze`, `table.clone` e tipos com operadores
(`typeof(setmetatable(...))`).

### 5.1 Tipos compactos são buffers

`i8`..`i64`, `u8`..`u64`, `f16`, `f32` e `f64` dentro de um array moram num
`buffer`, um do lado do outro. O mesmo vale para um array de `value def` só
com números e `bool`, quando pelo menos um campo é compacto.

| CL++ | Luau |
| --- | --- |
| `array<i16> h = { 1, 2 }` | `local h: Clpp.Packed<number> = Clpp.packed("i16", { 1, 2 })` |
| `h[i]` | `buffer.readi16(h.data, i * 2)` |
| `h[i] = v` | `buffer.writei16(h.data, i * 2, v)` |
| `for (i16 x in h)` | `for _i = 0, h.count - 1 do` com a leitura direta |
| `push(h, v)`, `len(h)` | `Clpp.push(h, v)`, `h.count` |
| `voxels[i].Height` | `buffer.readi16(voxels.data, i * 3 + 1)`: lê só o campo |

Medido com 200 mil itens (`luau` 0.746, sem codegen):

| | tabela | buffer |
| --- | --- | --- |
| `array<i16>` | 4095 KB | 391 KB |
| registro `u8, i16, i16` | 37500 KB | 976 KB |

O próprio `Clpp` segue o mesmo estilo da saída: `const`, `const function`,
tamanhos reservados com `table.create`, tabelas fixas congeladas e `@native`
nas contas e nos buffers. As operações são funções (`Clpp.push(h, v)`), não
métodos: achar um método passaria pelo `__index`, que também precisa atender
`h[i]`. Tempo por operação num servidor de teste do Studio, 100 mil itens:

| | antes | agora |
| --- | --- | --- |
| `push` | 810 ns | 435 ns |
| `sort` | 2039 ns | 484 ns |
| `Clpp.f32` | 573 ns | 140 ns |

O efeito do `@native` ainda não foi medido: o processador usado no teste não
tem suporte à compilação nativa do Luau.

**Uma variável solta não vira buffer.** `i16 x` continua `number`: um buffer
para cada número gastou 6250 KB nos mesmos 200 mil valores, contra nada numa
variável local. O valor é mantido na faixa do tipo com `Clpp.i16(...)` quando
pode sair dela. Um `def` comum também continua tabela, porque ele muda e é
comparado por identidade.

O Luau não tem `f16` nem inteiros de 64 bits em buffer: `f16` ocupa um `f32`
(já arredondado) e `i64`/`u64` ocupam um `f64`, exatos até 2^53.

Sem `--checked`, ler depois do fim (mas dentro do espaço reservado) devolve
um valor velho ou zero, e `h[i] = v` não confere se o array foi congelado. Com
`--checked` as duas coisas dão o erro da CL++.

### 5.2 Value defs sem tabela

Cada `value def` novo é uma tabela congelada, com metatabela: perto de 0,5 µs.
Quando uma variável de até 4 campos só é lida pelos campos, dentro de uma
função, cada campo vira uma variável:

```clpp
Cell cell = @At(queue[head])
for (Cell step in STEPS) {
    Cell near = cell + step
    if (@Has(near)) { total += near.Distance(goal) }
}
```

```lua
local cellIndex: number = queue[head + 1]
local cellX: number, cellY: number = math.fmod(cellIndex, SIDE) + 0, Clpp.i16(math.modf(cellIndex / SIDE) + 0)
for _i = 0, STEPS.count - 1 do
	const stepX, stepY = buffer.readi16(STEPS.data, _i * 4), buffer.readi16(STEPS.data, _i * 4 + 2)
	local nearX: number, nearY: number = Clpp.i16(cellX + stepX), Clpp.i16(cellY + stepY)
	if nearX >= 0 and nearY >= 0 and nearX < SIDE and nearY < SIDE then
		total += math.abs(nearX - goal.X) + math.abs(nearY - goal.Y)
	end
end
```

Um método entra na conta quando o corpo dele é só um `return` curto, sem mudar
nada, está no mesmo arquivo e nenhum def que herda o troca. A tabela fica
quando o valor é guardado, passado para outra função, devolvido, comparado
inteiro, escrito, reatribuído ou usado por uma lambda, e quando um dos nomes
(`cellX`) já existe. O `table.freeze` também fica: é ele que recusa a mudança
de um campo num valor que chegou a um `any` ou a um módulo Luau.

### 5.3 Listas que podem ter null

Numa tabela do Luau, um `nil` no meio não é um item: o `table.insert(t, nil)` não
faz nada e o `#t` pode parar antes dele. Um inventário com espaços vazios perderia
os espaços. Por isso um `array<optional<T>>` leva a quantidade ao lado:

| CL++ | Luau |
| --- | --- |
| `array<optional<Item>> slots = { sword, null }` | `local slots: Clpp.Sparse<Item?> = Clpp.sparse(sword, nil)` |
| `slots[i]`, `slots[i] = null` | `slots.data[i + 1]`, `slots.data[i + 1] = nil` |
| `len(slots)`, `push(slots, null)` | `slots.count`, `Clpp.push(slots, nil)` |
| `find(slots, null)` (o primeiro vazio) | `Clpp.find(slots, nil)` |
| `Table.fill(12, null)` | `Clpp.toSparse(table.create(12, nil), 12)` |

De `@clpp.table` valem `contains`, `indexOf`, `copy`, `slice`, `isEmpty` e `fill`;
as outras, o JSON e o `Keep` recusam uma lista assim no `check`.

## 6. Casos que viram mais de uma linha

### `match`

```clpp
match (s) {
    Shape::Circle(r) => return 3.0 * r * r
    Shape::Rect(w, h) => return w * h
    _ => return 0.0
}
```

```lua
if s.kind == "Circle" then
	return 3.0 * s.r * s.r
elseif s.kind == "Rect" then
	return s.w * s.h
else
	return 0.0
end
```

Os campos são usados direto (`s.r`), sem criar `local r` quando ele só
aparece uma ou duas vezes. Se o `match` é sobre uma expressão, ela é guardada
uma vez em `const _shape = ...`.

### `try` / `catch`

```clpp
try {
    Load(key)
} catch (NotFound e) {
    post("missing " .: e.Key)
}
```

```lua
const _ok, _err = pcall(Load, key)
if not _ok then
	if Clpp.isDef(_err, NotFound) then
		print("missing " .. _err.Key)
	else
		error(_err, 0)
	end
end
```

Com um comando só no `try`, a chamada vai direto no `pcall` (sem criar uma
função). Com vários, vira `pcall(function() ... end)`. Um `catch` sem tipo no
fim elimina o `else error(...)`.

### `defer`

```lua
const _ok, _err = pcall(function()
	-- corpo da função
end)
-- o que estava no defer
if not _ok then
	error(_err, 0)
end
```

## 7. Criar instâncias

```clpp
Part door = Part {
    Parent = Workspace,
    Name = "Door",
    Anchored = true,
    Size = Vector3(4, 8, 1)
}
```

```lua
local door = Instance.new("Part")
door.Name = "Door"
door.Anchored = true
door.Size = Vector3.new(4, 8, 1)
door.Parent = workspace
```

`Parent` sempre por último, os outros na ordem escrita.

Com `Children` ou eventos, cada instância é uma `const` com nome, uma abaixo da
outra, como num script escrito à mão:

```lua
do
	const shop = Instance.new("ScreenGui")
	shop.Name = "Shop"

	const textButton = Instance.new("TextButton")
	textButton.Text = "Comprar"
	textButton.Activated:Connect(function()
		Buy()
	end)
	textButton.Parent = shop

	shop.Parent = playerGui
end
```

- O nome vem do `Name`, quando ele dá uma variável (`"Buy Button"` vira
  `buyButton`), ou da classe (`uiCorner`). Repetido, ganha um número:
  `textButton2`. Nunca esconde um nome do arquivo.
- O bloco `do` guarda essas variáveis; numa declaração ele tem só os filhos,
  e some quando os filhos já existem. No
  `return` e no último comando de um bloco ele não é preciso.
- Num argumento, a árvore é criada nas linhas de cima e a chamada recebe a
  variável: `table.insert(cards, frame)`. Quando isso mudaria a ordem do
  programa (`ok ? Frame { ... } : null`), ela fica dentro de uma função chamada
  ali mesmo.
- Passando de 100 instâncias, cada filho ganha o próprio `do`: o Luau aceita
  200 variáveis por função.

## 8. Mapa de linhas

O Luau gerado não leva a linha do `.clp` em comentários (seria ruído em toda
linha). O `cluaupp build` escreve `out/sourcemap.json`, ligando cada linha do
`.luau` à linha do `.clp`, e o `cluaupp trace` traduz um erro copiado do
Output do Studio para o arquivo e a linha da CL++. (Etapa 4,
`target/source-map.clp`.)

## 9. Exemplo completo

```clpp
!server
link @roblox.Players as Players
link @clpp.math as Math

const number HEAL = 20

<<{
    !desc = "Cura o personagem quando ele aparece."
}>>
void OnCharacter(Model character) {
    optional<Humanoid> hum = character.FindFirstChildOfClass("Humanoid")
    guard (hum) else {
        return
    }
    hum.Health = Math.min(hum.MaxHealth, hum.Health + HEAL)
}

Players.PlayerAdded.Connect(func(Player player) {
    post("entrou: " .: player.Name)
    player.CharacterAdded.Connect(OnCharacter)
})
```

```lua
--!strict
-- Gerado pelo Cluaupp a partir de src/Server/Heal.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Constants -----
const HEAL = 20

----- Definitions -----
--[=[
	Cura o personagem quando ele aparece.
]=]
const function OnCharacter(character: Model)
	local hum = character:FindFirstChildOfClass("Humanoid") :: Humanoid?
	if not hum then
		return
	end
	hum.Health = math.min(hum.MaxHealth, hum.Health + HEAL)
end

----- Main -----
Players.PlayerAdded:Connect(function(player: Player)
	print("entrou: " .. player.Name)
	player.CharacterAdded:Connect(OnCharacter)
end)
```

O `:: Humanoid?` existe porque, para o Luau, `FindFirstChildOfClass` devolve
`Instance?`. Como o nome da classe garante o tipo, o gerador escreve a
conversão e o arquivo passa no `--!strict` sem aviso.

Esse par (`.clp` e `.luau` esperado) é o primeiro teste de `tests/emit/`
quando a etapa 3 começar.
