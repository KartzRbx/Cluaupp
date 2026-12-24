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

export array<string> Check(Frontend.Unit unit) {
    array<string> errors = {}
    for (string line in Jumps.Check(unit.Module, unit.Tokens)) {
        push(errors, Place(unit, line))
    }
    for (string line in Structure.Check(unit.Module, unit.Tokens)) {
        push(errors, Place(unit, line))
    }
    for (string line in Typing.Check(unit.Module, unit.Tokens, Linked.Load(unit.Module, unit.Path), Linked.LoadNatives(unit.Module))) {
        push(errors, Place(unit, line))
    }
    if (unit.Mode == "client" and unit.IsNative) {
        push(errors, Place(unit, "1: !native não ajuda num !client: o código nativo é do servidor"))
    }
    for (Ast.Node node in unit.Module.Declarations) {
        if (unit.Mode != "module" and node.IsExported) {
            push(errors, Place(unit, Frontend.LineOf(unit, node) .: ": um !" .: unit.Mode .: " não exporta nada: ponha '" .: node.Name .: "' num módulo"))
        }
        if (unit.Mode != "module" and node.Kind == Ast.NodeKind::ReturnStatement) {
            push(errors, Place(unit, Frontend.LineOf(unit, node) .: ": só um módulo devolve um valor"))
        }
    }
    return errors
}
