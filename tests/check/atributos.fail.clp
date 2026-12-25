!server
def Hero {
    string Name
}

number Double(number value) {
    return value * 2
}

Part part = Part { Name = "A" }
number level = part.GetAttribute("Level")                   << expect: GetAttribute pode ser null: use optional<number>
post(Double(part.GetAttribute("Level")))                    << expect: use optional<number>
optional<Hero> hero = part.GetAttribute("Hero")             << expect: um atributo não guarda Hero
optional<array<number>> list = part.GetAttribute("List")    << expect: um atributo não guarda array<number>
part.SetAttribute("Hero", Hero { Name = "Ana" })            << expect: um atributo não guarda Hero
part.SetAttribute("Part", part)                             << expect: um atributo não guarda Part
