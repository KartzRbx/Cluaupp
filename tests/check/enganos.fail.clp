!server
link "./lib/Itens.clp" as Itens
link @clpp.math as Math
link @clpp.text as Text
link @roblox.Players as Players

def Hero {
    string Name = "a"
}
enum class Kind { A, B(number v) }
number Add(number a, number b) { return a + b }
const number LIMIT = 1
Part part = Part { Name = "A" }
array<number> list = { 1 }
dictionary<string, number> map = {}
string word = "abc"
Kind kind = Kind::A

<< Chamar o que não é função.
post(Itens.Item("x"))                              << expect: para criar um Item, use Item {
post(Itens.Rank("x"))                              << expect: use Itens.Rank::Valor
post(Itens.Rank.Novice)                            << expect: use Itens.Rank::Valor
post(Itens("x"))                                   << expect: 'Itens' é um arquivo, não uma função
post(Itens.MAX(3))                                 << expect: 'MAX' é number, não uma função
post(Kind(1))                                      << expect: use Kind::Valor
post(Math("x"))                                    << expect: Math é um módulo, não uma função
post(Players("x"))                                 << expect: Players é um serviço, não uma função
post(Part("x"))                                    << expect: para criar um Part, use Part {
part("x")                                          << expect: 'part' é Part, não uma função
part.Name("x")                                     << expect: 'Name' é string, não uma função
part.Touched("x")                                  << expect: não uma função
print("a")                                         << expect: use post
post(Vector3.new(1, 2, 3))                         << expect: use Vector3(...)

<< Usar como valor o que não é um.
auto round = Math.floor                            << expect: Math.floor só pode ser chamada
auto tools = Math                                  << expect: Math é um módulo, não um valor
auto shape = Part                                  << expect: Part é um tipo, não um valor
auto made = Instance.new("Part")                   << expect: use Part { Propriedade = valor }
part.Parent = workspace                            << expect: link @roblox.Workspace as Workspace

<< Variantes.
post(Kind::C)                                      << expect: Kind não tem 'C': use A, B
post(Itens.Rank::Zed)                              << expect: Rank não tem 'Zed'
post(Itens.Rank::Hero(3, 4))                       << expect: Rank::Hero tem 1 campo(s), veio 2
post(Enum.Nada::Zed)                               << expect: 'Enum.Nada' não existe
Kind other = Itens.Rank::Novice                    << expect: 'other' é Kind, veio Rank
match (part) {
    Kind::A => post(1)                             << expect: o match é sobre Part, não Kind
    _ => post(2)
}
enum class Clash { Bad(number kind) }              << expect: o campo 'kind' já guarda o nome da variante

<< Membros de quem não tem.
post(LIMIT.Foo)                                    << expect: number não tem 'Foo'
word.Foo()                                         << expect: use as funções de @clpp.text
list.push(3)                                       << expect: use len, push, pop...
map.Foo = 3                                        << expect: use ["Foo"]
post(kind.v)                                       << expect: use match para ler os campos
part.Name.Connect(func() -> void { post(1) })      << expect: string não tem 'Connect'
post(part[1])                                      << expect: Part não tem [ ]
part["Name"] = "a"                                 << expect: Part não tem [ ]
word[0] = "x"                                      << expect: um texto não muda por dentro

<< O que não muda.
LIMIT = 2                                          << expect: 'LIMIT' é const e não pode mudar
Add = null                                         << expect: 'Add' é uma função e não pode mudar
Itens = null                                       << expect: 'Itens' é um link e não pode mudar
Itens.MAX = 4                                      << expect: Itens.MAX é const e não pode mudar
Itens.Count = null                                 << expect: Itens.Count é uma função e não pode mudar
Math.pi = 3                                        << expect: Math.pi é da CL++ e não pode mudar

<< Nomes repetidos.
number Add(number a) { return a }                  << expect: 'Add' já foi declarado na linha 11
enum class Shade { Dark }
def Shade { number X }                             << expect: 'Shade' já foi declarado na linha 75
void Twice(number a) {
    number a = 1                                   << expect: 'a' já foi declarado neste bloco
    const number c = 1
    c = a                                          << expect: 'c' é const e não pode mudar
}

<< Tipos.
void Lost(Nada n) { post(1) }                      << expect: o tipo 'Nada' não existe
array<Nada> nothing = {}                           << expect: o tipo 'Nada' não existe
Itens.Nada missing = null                          << expect: Itens não tem o tipo 'Nada'
array<string, number> pairs = {}                   << expect: array recebe 1 tipo(s) entre < >, veio 2
Hero<number> generic = {}                          << expect: Hero recebe 0 tipo(s) entre < >, veio 1
def Wall : Part { }                                << expect: um def não herda de um tipo da Roblox
def Sort : Clash { }                               << expect: um def não herda de um enum
try {
    post(1)
} catch (Part e) {                                 << expect: catch só pega um def
    post(e)
}
number Empty() {
    return                                         << expect: return precisa de um valor
}
post(@Name)                                        << expect: @ só vale dentro de um def

<< Um valor que não serve, e contas com quem não é número.
part.Name = 5                                      << expect: Part.Name é string, veio number
part.Size = 3                                      << expect: Part.Size é Vector3, veio number
part.Material = Kind::A                            << expect: Part.Material é Enum.Material, veio Kind
Part wide = Part { Anchored = 3 }                  << expect: Part.Anchored é bool, veio number
number count = part                                << expect: 'count' é number, veio Part
Humanoid hum = part                                << expect: 'hum' é Humanoid, veio Part
post(part + 1)                                     << expect: '+' não funciona com Part
post(part < part)                                  << expect: '<' não funciona com Part
post(-word)                                        << expect: '-' não funciona com string
part++                                             << expect: '+' não funciona com Part
post(Math.floor(part))                             << expect: 'floor' não funciona com Part
post(len(part))                                    << expect: para os filhos, use GetChildren()
for (Part child in part) { post(child) }           << expect: use GetChildren()
insert(list, 1)                                    << expect: insert
