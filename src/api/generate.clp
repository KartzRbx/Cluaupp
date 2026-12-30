<<[ O API dump oficial (JSON) -> um índice de texto, que o tradutor lê rápido.

    class Part FormFactorPart nocreate service deprecated
    p Size Vector3            propriedade (r no lugar de p: só leitura)
    m GetMass float           método: resposta e parâmetros
    e Touched BasePart        evento: o que ele entrega
    c OnInvoke any            callback: uma função que o jogo define
    d Velocity AssemblyLinearVelocity    obsoleto, e o que usar no lugar, quando
                              o dump diz; `d *` é a própria classe

    enum Material Plastic Neon
]>>
!as Generate

link @clpp.json as Json
link @clpp.text as Text
link @clpp.table as Table

<< O tipo do dump escrito como na CL++, sem espaços.
string TypeName(dictionary<string, any> type) {
    string name = type["Name"]
    if (Text.endsWith(name, "?")) {
        return "optional<" .: Plain(name[0 .. len(name) - 1], type["Category"]) .: ">"
    }
    return Plain(name, type["Category"])
}

string Plain(string name, string category) {
    if (category == "Enum") {
        return "Enum." .: name
    }
    match (name) {
        << "User" é o UserId de um jogador.
        "int", "int64", "User" => return "number"
        "float", "double" => return "float"
        "null" => return "void"
        "Array" => return "array<any>"
        "Dictionary", "Map" => return "dictionary<string,any>"
        "Tuple", "Variant" => return "any"
        "Instances" => return "array<Instance>"
        "Function" => return "func"
        "CoordinateFrame" => return "CFrame"
        "OptionalCoordinateFrame" => return "optional<CFrame>"
        "ContentId", "BinaryString", "ProtectedString" => return "string"
        _ => {}
    }
    return name
}

<< Um script comum pode usar? O dump traz também o que é só do Studio.
bool IsOpen(any security) {
    if (security:is<string>) {
        return security == "None"
    }
    return security["Read"] == "None"
}

bool HasTag(dictionary<string, any> entry, string tag) {
    if (not find(entry, "Tags")) {
        return false
    }
    for (auto other in entry["Tags"]) {
        if (other:is<string>) {
            if (other == tag) {
                return true
            }
        }
    }
    return false
}

<< Capacidades que um script do jogo não tem: o dump diz Security None, mas usar
<< o membro dá "lacking capability PluginOrOpenCloud".
const array<string> CLOSED = { "InternalTest", "PluginOrOpenCloud" }

<< `side` é "Read" ou "Write". O dump escreve uma lista, ou uma para cada lado.
bool IsGated(dictionary<string, any> member, string side) {
    if (not find(member, "Capabilities")) {
        return false
    }
    any needed = member["Capabilities"]
    if (not needed:is<array>) {
        if (not find(needed, side)) {
            return false
        }
        needed = needed[side]
    }
    for (string name in needed) {
        if (find(CLOSED, name) >= 0) {
            return true
        }
    }
    return false
}

<< Um script do jogo enxerga o membro?
bool IsUsable(dictionary<string, any> member) {
    string name = member["Name"]
    return IsOpen(member["Security"]) and not IsGated(member, "Read") and not HasTag(member, "NotScriptable") and not Text.contains(name, " ")
}

<< O substituto que o dump põe junto da marca Deprecated, ou "".
string Preferred(dictionary<string, any> entry) {
    for (auto other in entry["Tags"]) {
        if (not other:is<string>) {
            if (find(other, "PreferredDescriptorName")) {
                return other["PreferredDescriptorName"]
            }
        }
    }
    return ""
}

<< O substituto como quem está em `owner` escreve: `PivotTo` quando é dela ou de
<< uma classe de cima, `BasePart.CollisionGroup` quando só uma outra o tem. O
<< dump dá só o nome: com várias, não dá para saber qual, e fica "".
string Newer(string owner, string name, dictionary<string, string> bases, dictionary<string, array<string>> owners) {
    if (name == "" or not find(owners, name)) {
        return ""
    }
    array<string> places = owners[name]
    string current = owner
    while (find(bases, current)) {
        if (find(places, current) >= 0) {
            return name
        }
        current = bases[current]
    }
    return len(places) == 1 ? places[0] .: "." .: name : ""
}

string MemberLine(dictionary<string, any> member) {
    string name = member["Name"]
    string kind = member["MemberType"]
    if (not IsUsable(member)) {
        return ""
    }
    if (kind == "Property") {
        string mark = "p "
        if (HasTag(member, "ReadOnly") or member["Security"]["Write"] != "None" or IsGated(member, "Write")) {
            mark = "r "
        }
        return mark .: name .: " " .: TypeName(member["ValueType"])
    }
    string line = ""
    if (kind == "Function") {
        auto result = member["ReturnType"]
        string written = "any"
        << Mais de uma resposta: o Luau devolve uma tupla.
        if (not result:is<array>) {
            written = TypeName(result)
        }
        line = "m " .: name .: " " .: written
    } else if (kind == "Event") {
        line = "e " .: name
    } else {
        return "c " .: name .: " func"
    }
    for (auto param in member["Parameters"]) {
        string type = TypeName(param["Type"])
        if (find(param, "Default") and not Text.startsWith(type, "optional<")) {
            type = "optional<" .: type .: ">"
        }
        line = line .: " " .: type
    }
    return line
}

export string FromDump(string text) {
    dictionary<string, any> dump = Json.parse(text)
    array<string> lines = {}
    << Classe -> a de cima, e membro -> as classes que o têm.
    dictionary<string, string> bases = {}
    dictionary<string, array<string>> owners = {}
    for (auto entry in dump["Classes"]) {
        string name = entry["Name"]
        bases[name] = entry["Superclass"]
        for (auto member in entry["Members"]) {
            string has = member["Name"]
            if (IsUsable(member)) {
                if (not find(owners, has)) {
                    owners[has] = {}
                }
                push(owners[has], name)
            }
        }
    }
    for (auto entry in dump["Classes"]) {
        string head = "class " .: entry["Name"] .: " " .: entry["Superclass"]
        for (string tag in array<string>("NotCreatable", "Service", "Deprecated")) {
            if (HasTag(entry, tag)) {
                head = head .: " " .: tag
            }
        }
        push(lines, head)
        if (HasTag(entry, "Deprecated")) {
            string newer = Preferred(entry)
            if (find(bases, newer)) {
                push(lines, "d * " .: newer)
            }
        }
        for (auto member in entry["Members"]) {
            string line = MemberLine(member)
            if (line != "") {
                push(lines, line)
                if (HasTag(member, "Deprecated")) {
                    push(lines, Text.trimEnd("d " .: member["Name"] .: " " .: Newer(entry["Name"], Preferred(member), bases, owners)))
                }
            }
        }
    }
    for (auto entry in dump["Enums"]) {
        array<string> items = {}
        for (auto item in entry["Items"]) {
            string name = item["Name"]
            push(items, name)
        }
        push(lines, "enum " .: entry["Name"] .: " " .: Text.join(items, " "))
    }
    return Text.join(lines, "\n") .: "\n"
}
