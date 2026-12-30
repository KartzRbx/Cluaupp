<<[ O que existe na Roblox mas está obsoleto: um aviso. Quem sabe disso é o
    índice: as linhas `d` de api/model.clp.

    Os membros dependem do tipo de cada valor, então quem os acha é o emissor;
    aqui ficam a mensagem e as classes escritas no arquivo.
]>>
!as Uses

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api

export string Old(string name, string newer) {
    return name .: " está obsoleto na Roblox" .: (newer == "" ? "" : ": use " .: newer)
}

def Finder {
    Frontend.Unit Unit
    Api.Model Api
    array<string> Warnings

    void Note(number line, string name) {
        if (find(@Unit.Defs, name) or find(@Unit.Enums, name) or find(@Unit.Aliases, name) or not @Api.Has(name)) {
            return
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known == null or not known.IsOld) {
            return
        }
        string entry = @Unit.Path .: ":" .: line .: ": " .: Old(name, known.Newer)
        if (find(@Warnings, entry) < 0) {
            push(@Warnings, entry)
        }
    }

    << Os tipos escritos e os `Classe { ... }`.
    void Walk(Ast.Node node) {
        string written = node.TypeName
        if (node.Kind == Ast.NodeKind::ObjectConstruction and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression) {
            written = written .: " " .: node.Children[0].Name
        }
        if (written != "") {
            for (string mark in { "<", ">", ",", "|" }) {
                written = Text.replace(written, mark, " ")
            }
            for (string word in Text.split(written, " ")) {
                if (word != "") {
                    @Note(Frontend.LineOf(@Unit, node), word)
                }
            }
        }
        for (Ast.Node child in node.Children) {
            @Walk(child)
        }
    }
}

<< As classes obsoletas que o arquivo liga, declara ou cria.
export array<string> Check(Frontend.Unit unit, Api.Model api) {
    Finder finder = Finder { Unit = unit, Api = api }
    if (unit.Contract != null or unit.IsLuau) {
        return finder.Warnings
    }
    for (string alias in unit.Roblox) {
        finder.Note(unit.LinkLines[alias], unit.Roblox[alias])
    }
    for (Ast.Node node in unit.Module.Declarations) {
        finder.Walk(node)
    }
    return finder.Warnings
}
