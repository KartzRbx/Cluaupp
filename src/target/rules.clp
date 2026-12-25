<<[ Regras do alvo Roblox que não dependem de gerar o Luau.
    As outras (módulos que não existem, membros errados) saem do emissor, que
    já conhece os tipos.
]>>
!as Rules

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "pkg:clpp/checker/jumps.clp" as Jumps
link "pkg:clpp/checker/structure.clp" as Structure
link "pkg:clpp/checker/typing.clp" as Typing
link "pkg:clpp/checker/linked.clp" as Linked
link "pkg:clpp/checker/names.clp" as Names
link @clpp.text as Text
link "../clpp/frontend.clp" as Frontend

<< "12: mensagem" -> "arquivo:12: mensagem".
string Place(Frontend.Unit unit, string line) {
    return unit.Path .: ":" .: line
}

<< O arquivo só com os links que são CL++: o checker tentaria ler um .luau
<< como se fosse um deles.
Ast.Module WrittenLinks(Frontend.Unit unit) {
    Ast.Module module = Ast.Module { Name = unit.Module.Name }
    for (Ast.Node node in unit.Module.Declarations) {
        if (node.Kind == Ast.NodeKind::LinkDeclaration and not find(unit.LuauLinks, node.Name)) {
            push(module.Declarations, node)
        }
    }
    return module
}

export array<string> Check(Frontend.Unit unit) {
    array<string> errors = {}
    if (unit.Contract != null or unit.IsLuau) {
        << O src/flare já conferiu, e um módulo Luau não é CL++.
        return errors
    }
    for (string line in Jumps.Check(unit.Module, unit.Tokens)) {
        push(errors, Place(unit, line))
    }
    for (string line in Structure.Check(unit.Module, unit.Tokens)) {
        push(errors, Place(unit, line))
    }
    for (string line in Typing.Check(unit.Module, unit.Tokens, Linked.Load(WrittenLinks(unit), unit.Path), Linked.LoadNatives(unit.Module))) {
        push(errors, Place(unit, line))
    }
    for (string line in Names.Check(unit.Module, unit.Tokens)) {
        << Os nomes que não existem o gerador confere: ele conhece a Roblox.
        if (Text.contains(line, "is used before it is declared") or Text.contains(line, "comptime cannot")) {
            push(errors, Place(unit, line))
        }
    }
    if (unit.Mode == "client" and unit.IsNative) {
        push(errors, Place(unit, "1: !native não ajuda num !client: o código nativo é do servidor"))
    }
    if (unit.IsScript) {
        for (Ast.Node node in unit.Module.Declarations) {
            if (node.Kind == Ast.NodeKind::ReturnStatement) {
                push(errors, Place(unit, Frontend.LineOf(unit, node) .: ": return fora de função: só um módulo devolve um valor"))
            }
        }
    }
    return errors
}

<< `more`, sem repetir as linhas que já têm um erro em `errors`: o mesmo
<< engano costuma aparecer nos dois.
export array<string> Fresh(array<string> errors, array<string> more) {
    dictionary<string, bool> seen = {}
    for (string error in errors) {
        seen[LineIn(error)] = true
    }
    array<string> fresh = {}
    for (string error in more) {
        string line = LineIn(error)
        if (line == "" or not find(seen, line)) {
            push(fresh, error)
        }
    }
    return fresh
}

<< "a.clp:12: mensagem" -> "a.clp:12"; "" sem o número.
string LineIn(string error) {
    number end = Text.indexOf(error, ": ")
    if (end < 0) {
        return ""
    }
    string place = error[0 .. end]
    if (Text.isNumber(place[Text.lastIndexOf(place, ":") + 1 .. len(place)])) {
        return place
    }
    return ""
}

<< O que cada arquivo pode ligar: um Script não tem `require`, e o cliente não
<< recebe o que está no servidor (nem o contrário).
export array<string> CheckLinks(Frontend.Program program, Frontend.Unit unit) {
    array<string> errors = {}
    for (string alias in unit.Links) {
        Frontend.Unit target = program.Units[unit.Links[alias]]
        string place = unit.LinkLines[alias] .: ": "
        if (target.IsLuau and target.IsScript) {
            push(errors, Place(unit, place .: target.Path .: " é um script, não um módulo: só um .luau sem ." .: target.Mode .: " no nome pode ser ligado"))
        } else if (target.IsScript) {
            push(errors, Place(unit, place .: target.Path .: " é um script !" .: target.Mode .: ": para ligar, ele precisa ter um export"))
        } else if (target.Side != "shared" and target.Side != unit.Side) {
            string who = "um módulo compartilhado"
            if (unit.Side == "server") {
                who = "o servidor"
            } else if (unit.Side == "client") {
                who = "o cliente"
            }
            string where = "do servidor"
            if (target.Side == "client") {
                where = "do cliente"
            }
            push(errors, Place(unit, place .: target.Path .: " é " .: where .: ": " .: who .: " não enxerga"))
        }
    }
    for (Ast.Node node in unit.Module.Declarations) {
        CheckTypes(program, unit, node, errors)
    }
    return errors
}

<< `Enemies.Enemy boss`: o tipo do outro arquivo precisa de export, como uma
<< função. Sem ele o Luau não acha o tipo.
void CheckTypes(Frontend.Program program, Frontend.Unit unit, Ast.Node node, array<string> errors) {
    string written = node.TypeName
    if (node.Kind == Ast.NodeKind::DefDeclaration) {
        written = node.Value
    } else if (node.Kind == Ast.NodeKind::ObjectConstruction and node.Children[0].Kind == Ast.NodeKind::MemberExpression) {
        written = node.Children[0].Children[0].Name .: "." .: node.Children[0].Name
    }
    if (Text.contains(written, ".")) {
        for (string mark in { "<", ">", ",", "|" }) {
            written = Text.replace(written, mark, " ")
        }
        for (string word in Text.split(written, " ")) {
            array<string> path = Text.split(word, ".")
            if (len(path) != 2 or not find(unit.Links, path[0])) {
                continue
            }
            Frontend.Unit target = program.Units[unit.Links[path[0]]]
            for (dictionary<string, Ast.Node> types in { target.Defs, target.Enums, target.Aliases }) {
                string line = Place(unit, Frontend.LineOf(unit, node) .: ": '" .: path[1] .: "' de " .: target.Name .: " não tem export")
                if (find(types, path[1]) and not types[path[1]].IsExported and find(errors, line) < 0) {
                    push(errors, line)
                }
            }
        }
    }
    for (Ast.Node child in node.Children) {
        CheckTypes(program, unit, child, errors)
    }
}
