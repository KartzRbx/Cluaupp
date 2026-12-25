!server
link @clpp.json as Json

def Hero {
    string Name = "Ana"
}

enum class Rank {
    Novice,
    Master
}

Hero hero = Hero {}
Rank rank = Rank::Novice
Part part = Part { Name = "A" }
post(Json.stringify(hero))                                          << expect: Json.stringify não escreve um Hero: passe um dicionário
post(Json.pretty({ First = hero }))                                 << expect: Json.pretty não escreve um Hero
post(Json.stringify(rank))                                          << expect: Json.stringify não escreve um Rank
post(Json.stringify({ part }))                                      << expect: Json.stringify não escreve um Part
Hero loaded = Json.parse("{}")                                      << expect: Json.parse não devolve um Hero: leia num dicionário
dictionary<number, string> names = Json.parse("{}")                 << expect: com chave number: use dictionary<string, ...>
dictionary<string, array<u8>> bytes = Json.parse("{}")              << expect: use array<number>
func<void> shout = func() -> void { post(loaded.Name .: names .: bytes) }
post(Json.stringify(shout))                                         << expect: não escreve uma função
