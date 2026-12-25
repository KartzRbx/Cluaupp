<<[ Regras do alvo Roblox que não dependem de gerar o Luau.
    As outras (módulos que não existem, membros errados) saem do emissor, que
    já conhece os tipos.
]>>
!as Rules

link "pkg:clpp/ast/ast.clp" as Ast
link "pkg:clpp/checker/jumps.clp" as Jumps
link "pkg:clpp/checker/structure.clp" as Structure
link "pkg:clpp/checker/typing.clp" as Typing
link "pkg:clpp/checker/linked.clp" as Linked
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
    return errors
}
