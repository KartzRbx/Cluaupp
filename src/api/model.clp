<<[ O que existe na Roblox: classes, membros, enums, tipos de dados e as
    bibliotecas globais. Lê o índice de generate.clp e api/overrides/types.api.
    Cada classe só é aberta quando um arquivo a usa.
]>>
!as Api

link @clpp.text as Text

<< Propriedades que podem estar vazias: o dump não conta, mas o Luau sabe.
const array<string> NULLABLE = {
    "ActiveController", "Adornee", "Attachment0", "Attachment1", "Character", "ClimbSensor", "GroundSensor", "Occupant",
    "Parent", "Part0", "Part1", "PrimaryPart", "ReplicationFocus", "RootPart", "SelectedObject", "SensedPart",
    "SoundGroup", "Team", "WalkToPart"
}

<< Métodos que podem não achar nada: o dump também não conta.
const array<string> MAYBE = {
    "GetActor", "GetNetworkOwner", "GetPlayerByUserId", "GetPlayerFromCharacter"
}

<< O dump só diz "uma lista de Instance", ou nem isso.
const dictionary<string, string> LISTS = {
    ["GetPlayers"] = "Player",
    ["GetTeams"] = "Team",
    ["GetPartBoundsInBox"] = "BasePart",
    ["GetPartBoundsInRadius"] = "BasePart",
    ["GetPartsInPart"] = "BasePart",
    ["GetTouchingParts"] = "BasePart",
    ["GetConnectedParts"] = "BasePart",
    ["GetCurrentPlayers"] = "Player",
    ["GetPlayingAnimationTracks"] = "AnimationTrack",
    ["GetWaypoints"] = "PathWaypoint",
    ["GetTags"] = "string",
    ["GetAllTags"] = "string"
}

<< As linhas que falam de um membro que outra linha já descreveu.
const array<string> EXTRAS = { "d", "w", "x" }

export def Member {
    << "property", "method", "event", "callback", "static", "function".
    string Kind
    string Name
    string Type
    array<string> Params
    << "string any...": cada jeito de chamar, quando os Params não contam tudo.
    array<string> Forms
    bool IsReadOnly
    << Obsoleto: ainda funciona, mas a Roblox pede outro no lugar. O outro é
    << "PivotTo", "Animator.LoadAnimation" ou "" (não se sabe).
    bool IsOld
    string Newer
    << "server" ou "client": o único lado onde funciona. "" nos dois.
    string Side
}

export def Class {
    string Name
    string Base
    << "class", "type" (Vector3) ou "lib" (task).
    string Kind
    bool IsCreatable
    bool IsService
    dictionary<string, Member> Members
    bool HasNew
    << Cada jeito de chamar o construtor.
    array<string> Forms
    << "+ Vector3 Vector3": operador, o outro lado e a resposta.
    array<string> Operators
    << Como em Member, para a classe inteira.
    bool IsOld
    string Newer
    string Side
}

export def Model {
    dictionary<string, string> Blocks
    dictionary<string, Class> Opened
    dictionary<string, array<string>> Enums

    bool IsLoaded() {
        return len(@Blocks) > 0
    }

    void Read(string text) {
        string whole = "\n" .: Text.replace(text, "\r", "")
        for (string kind in array<string>("class", "type", "lib", "enum", "forms")) {
            whole = Text.replace(whole, "\n" .: kind .: " ", "\n@@" .: kind .: " ")
        }
        for (string block in Text.split(whole, "\n@@")) {
            array<string> words = Text.split(Text.split(block, "\n")[0], " ")
            if (len(words) < 2) {
                continue
            }
            if (words[0] == "enum") {
                @Enums[words[1]] = words[2 .. len(words)]
            } else if (words[0] == "class" or words[0] == "type" or words[0] == "lib") {
                @Blocks[words[1]] = block
            } else if (words[0] == "forms") {
                << Os jeitos de chamar que faltam no dump: a classe continua a de lá.
                @Blocks["forms " .: words[1]] = block
            }
        }
    }

    bool Has(string name) {
        return find(@Blocks, name)
    }

    optional<Class> Get(string name) {
        if (find(@Opened, name)) {
            return @Opened[name]
        }
        if (not find(@Blocks, name)) {
            return null
        }
        array<string> lines = Text.split(@Blocks[name], "\n")
        array<string> head = Text.split(lines[0], " ")
        Class found = Class { Name = name, Kind = head[0] }
        if (found.Kind == "class") {
            found.Base = head[2]
            found.IsCreatable = find(head, "NotCreatable") < 0
            found.IsService = find(head, "Service") >= 0
            found.IsOld = find(head, "Deprecated") >= 0
        }
        number i = 1
        while (i < len(lines)) {
            array<string> words = Text.split(lines[i], " ")
            i += 1
            if (words[0] == "n") {
                found.HasNew = true
                continue
            }
            if (words[0] == "o") {
                push(found.Operators, Text.join(words[1 .. len(words)], " "))
                continue
            }
            if (len(words) < 2) {
                continue
            }
            if (find(EXTRAS, words[0]) >= 0) {
                @AddExtra(found, words)
                continue
            }
            Member member = Member { Name = words[1] }
            number from = 3
            match (words[0]) {
                "p" => member.Kind = "property"
                "r" => {
                    member.Kind = "property"
                    member.IsReadOnly = true
                }
                "m" => member.Kind = "method"
                "c" => member.Kind = "callback"
                "s" => member.Kind = "static"
                "f" => member.Kind = "function"
                "e" => {
                    member.Kind = "event"
                    from = 2
                }
                _ => continue
            }
            if (from == 3) {
                member.Type = words[2]
                if ((member.Type == "array<Instance>" or member.Type == "array<any>") and find(LISTS, member.Name)) {
                    member.Type = "array<" .: LISTS[member.Name] .: ">"
                }
                if (member.Kind == "property" and found.Kind == "class" and (find(NULLABLE, member.Name) >= 0 or (name == "ObjectValue" and member.Name == "Value"))) {
                    member.Type = "optional<" .: words[2] .: ">"
                }
            }
            if (member.Kind == "method" and find(MAYBE, member.Name) >= 0) {
                member.Type = "optional<" .: words[2] .: ">"
            }
            member.Params = words[from .. len(words)]
            found.Members[member.Name] = member
        }
        if (find(@Blocks, "forms " .: name)) {
            for (string line in Text.split(@Blocks["forms " .: name], "\n")) {
                array<string> words = Text.split(line, " ")
                if (len(words) > 1 and find(EXTRAS, words[0]) >= 0) {
                    @AddExtra(found, words)
                }
            }
        }
        @Opened[name] = found
        return found
    }

    << O que uma linha diz a mais sobre um membro que já está em `owner`:
    <<
    <<     x SetAttribute string any    mais um jeito de chamar
    <<     d Velocity AssemblyLinearVelocity    obsoleto, e o que usar no lugar
    <<     w client LocalPlayer    o lado onde vale, e quem só vale nele
    <<
    << Em `d` e `w`, `*` é a própria classe.
    void AddExtra(Class owner, array<string> words) {
        if (words[0] == "x") {
            @AddForm(owner, words)
            return
        }
        if (words[0] == "d") {
            string newer = len(words) > 2 ? words[2] : ""
            if (words[1] == "*") {
                owner.IsOld = true
                owner.Newer = newer
            } else if (find(owner.Members, words[1])) {
                Member member = owner.Members[words[1]]
                member.IsOld = true
                member.Newer = newer
            }
            return
        }
        for (string name in words[2 .. len(words)]) {
            if (name == "*") {
                owner.Side = words[1]
            } else if (find(owner.Members, name)) {
                Member member = owner.Members[name]
                member.Side = words[1]
            }
        }
    }

    << O que usar no lugar de um membro obsoleto de `type`, ou "". O próprio
    << substituto pode estar obsoleto: GetModelCFrame -> GetPrimaryPartCFrame ->
    << GetPivot.
    string NewerOf(string type, Member old) {
        string place = type
        Member member = old
        string newer = ""
        for (number step in 0 .. 5) {
            newer = member.Newer
            if (newer == "") {
                return ""
            }
            array<string> path = Text.split(newer, ".")
            if (len(path) == 2) {
                place = path[0]
            }
            optional<Member> next = @Find(place, path[len(path) - 1])
            if (next == null or not next.IsOld) {
                return newer
            }
            member = next
        }
        return ""
    }

    << "x SetAttribute string any": mais um jeito de chamar o membro.
    void AddForm(Class owner, array<string> words) {
        string form = Text.join(words[2 .. len(words)], " ")
        if (words[1] == "new") {
            push(owner.Forms, form)
        } else if (find(owner.Members, words[1])) {
            Member member = owner.Members[words[1]]
            push(member.Forms, form)
        }
    }

    << O membro, procurando também nas classes de cima.
    optional<Member> Find(string type, string name) {
        string current = type
        if (Text.startsWith(type, "Enum.")) {
            << Enum.KeyCode::E.Value: toda opção tem os membros de EnumItem.
            current = "EnumItem"
        }
        while (current != "") {
            optional<Class> found = @Get(current)
            if (found == null) {
                return null
            }
            if (find(found.Members, name)) {
                return found.Members[name]
            }
            current = found.Base
        }
        return null
    }

    bool IsA(string type, string base) {
        string current = type
        while (current != "") {
            if (current == base) {
                return true
            }
            optional<Class> found = @Get(current)
            if (found == null) {
                return false
            }
            current = found.Base
        }
        return false
    }

    << O tipo de `esquerda op direita`, ou "".
    string Operate(string left, string op, string right) {
        optional<Class> found = @Get(left)
        if (found != null) {
            for (string entry in found.Operators) {
                array<string> words = Text.split(entry, " ")
                if (words[0] == op and (words[1] == right or (words[1] == "float" and (right == "number" or right == "float")))) {
                    return words[2]
                }
            }
        }
        return ""
    }
}
