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
local Players = game:GetService("Players")

----- Dependencies -----
local Weapons = require(script.Parent.Weapons)
local Clpp = require(game:GetService("ReplicatedStorage").Clpp)

----- Constants -----
local MAX_HEALTH = 100

----- Types -----
export type Hero = { ... }

----- Definitions -----
local Hero = {}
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
- Linha de até 120 colunas; chamadas longas quebram um argumento por linha.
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

Algumas coisas da CL++ não existem iguais no Luau. Em vez de espalhar código
por todo arquivo, elas ficam num ModuleScript só, `ReplicatedStorage.Clpp`,
que o `cluaupp build` coloca no projeto. Lista completa, e só isto:

| Função | Para quê | Onde aparece |
| --- | --- | --- |
| `Clpp.idiv(a, b)` | divisão de inteiros que trunca para zero, como a CL++ | `/` entre `number` que podem ser negativos |
| `Clpp.imod(a, b)` | resto com o sinal do dividendo, como a CL++ | `%` idem |
| `Clpp.whole(f)` | `(number f)`: erro se `f` tiver fração | conversão de float |
| `Clpp.text(v)` | um valor em texto do jeito da CL++ (`2.0`, `null`, `{1, 2}`, `E::A(3)`) | `.:`, `post`, templates |
| `Clpp.char(s, i)` | a letra `i` (a partir de 0, contando letras e não bytes) | `s[i]` |
| `Clpp.isDef(v, Def)` | `v:is<Def>`, subindo a herança | `:is`, `catch` com tipo |
| `Clpp.get(t, k)` | leitura conferida, com o erro da CL++ | só no `build --debug` |

Quando nada disso é usado, o arquivo não tem `require` do `Clpp`. Um jogo que
só usa `string`, inteiros positivos e a API do Roblox não depende dele.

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
uma vez em `local _shape = ...`.

### `try` / `catch`

```clpp
try {
    Load(key)
} catch (NotFound e) {
    post("missing " .: e.Key)
}
```

```lua
local _ok, _err = pcall(Load, key)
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
local _ok, _err = pcall(function()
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

<<{ Cura o personagem quando ele aparece. }>>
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
local Players = game:GetService("Players")

----- Constants -----
local HEAL = 20

----- Definitions -----
--[=[
	Cura o personagem quando ele aparece.
]=]
local function OnCharacter(character: Model)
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
