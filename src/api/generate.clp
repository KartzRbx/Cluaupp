<<[ O API dump oficial (JSON) -> um índice de texto, que o tradutor lê rápido.

    class Part FormFactorPart nocreate service deprecated
    p Size Vector3            propriedade (r no lugar de p: só leitura)
    m GetMass float           método: resposta e parâmetros
    e Touched BasePart        evento: o que ele entrega
    c OnInvoke any            callback: uma função que o jogo define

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

string MemberLine(dictionary<string, any> member) {
    string name = member["Name"]
    string kind = member["MemberType"]
    if (not IsOpen(member["Security"]) or HasTag(member, "NotScriptable") or Text.contains(name, " ")) {
        return ""
    }
    if (kind == "Property") {
        string mark = "p "
        if (HasTag(member, "ReadOnly") or member["Security"]["Write"] != "None") {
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
    for (auto entry in dump["Classes"]) {
        string head = "class " .: entry["Name"] .: " " .: entry["Superclass"]
        for (string tag in array<string>("NotCreatable", "Service", "Deprecated")) {
            if (HasTag(entry, tag)) {
                head = head .: " " .: tag
            }
        }
        push(lines, head)
        for (auto member in entry["Members"]) {
            string line = MemberLine(member)
            if (line != "") {
                push(lines, line)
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
