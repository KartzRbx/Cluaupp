<<[ Um `for` da CL++ percorre a lista como ela era no começo; o do Luau pula
    itens quando alguém tira um, e não acaba quando alguém vai pondo. Aqui se
    descobre se o corpo do laço pode mudar o tamanho da lista, mesmo por dentro
    de outra função: `for (Enemy e in enemies) { Kill(e) }`.

    Só pelos nomes, sem os tipos: na dúvida, o laço percorre uma cópia.
]>>
!as Resizes

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend

const array<string> RESIZERS = { "push", "pop", "insert", "remove" }

def Summary {
    << As listas de fora da função que ela muda de tamanho.
    dictionary<string, bool> Lists
    dictionary<string, bool> Calls
    << Muda uma lista que recebeu.
    bool TakesList
    << `array<Enemy> All() { return enemies }`: percorrer All() é percorrer enemies.
    string Returned
}

export def Index {
    dictionary<string, Summary> Functions
    << Campos que guardam uma função: ninguém sabe o que ela faz.
    dictionary<string, bool> Callbacks

    void Read(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::FieldDeclaration and (Text.startsWith(node.TypeName, "func") or Text.startsWith(node.TypeName, "optional<func"))) {
            @Callbacks[node.Name] = true
        }
        if (node.Kind != Ast.NodeKind::FunctionDeclaration) {
            for (Ast.Node child in node.Children) {
                @Read(child)
            }
            return
        }
        << Métodos de defs diferentes com o mesmo nome contam juntos.
        if (not find(@Functions, node.Name)) {
            @Functions[node.Name] = Summary {}
        }
        dictionary<string, string> own = {}
        Declared(node, own)
        @Scan(node, own, @Functions[node.Name])
    }

    void Scan(Ast.Node node, dictionary<string, string> own, Summary summary) {
        if (node.Kind == Ast.NodeKind::CallExpression) {
            string list = Resized(node)
            if (list == "") {
                summary.Calls[NameOf(node.Children[0])] = true
            } else if (node.Children[1].Kind != Ast.NodeKind::IdentifierExpression or not find(own, list)) {
                summary.Lists[list] = true
            } else if (own[list] == "parameter") {
                summary.TakesList = true
            }
        } else if (node.Kind == Ast.NodeKind::ReturnStatement and len(node.Children) > 0) {
            string name = NameOf(node.Children[0])
            if (name != "" and (node.Children[0].Kind == Ast.NodeKind::MemberExpression or not find(own, name))) {
                summary.Returned = name
            }
        }
        for (Ast.Node child in node.Children) {
            @Scan(child, own, summary)
        }
    }

    bool Reaches(string function, string list, dictionary<string, bool> seen) {
        if (find(seen, function) or not find(@Functions, function)) {
            return false
        }
        seen[function] = true
        if (find(@Functions[function].Lists, list)) {
            return true
        }
        for (string call in @Functions[function].Calls) {
            if (@Reaches(call, list, seen)) {
                return true
            }
        }
        return false
    }

    << O laço `for (item in source) body`; `shared`: a lista não é uma variável
    << da função, então outras funções também chegam nela.
    bool Changes(Ast.Node source, string item, Ast.Node body, bool shared) {
        string list = NameOf(source)
        if (source.Kind == Ast.NodeKind::CallExpression) {
            string function = NameOf(source.Children[0])
            if (find(@Functions, function)) {
                list = @Functions[function].Returned
            }
        }
        return list != "" and @Touches(body, list, item, shared)
    }

    bool Touches(Ast.Node node, string list, string item, bool shared) {
        if (node.Kind == Ast.NodeKind::CallExpression) {
            string name = NameOf(node.Children[0])
            if (Resized(node) == list) {
                return true
            }
            if (find(@Functions, name)) {
                if (shared and @Reaches(name, list, dictionary<string, bool>())) {
                    return true
                }
                if (@Functions[name].TakesList) {
                    for (Ast.Node child in node.Children) {
                        if (NameOf(child) == list) {
                            return true
                        }
                    }
                }
            } else if (shared and (name == "wait" or name == item or find(@Callbacks, name))) {
                << Enquanto espera, ou dentro de uma função desconhecida, tudo pode mudar.
                return true
            }
        }
        for (Ast.Node child in node.Children) {
            if (@Touches(child, list, item, shared)) {
                return true
            }
        }
        return false
    }
}

<< `enemies`, `@Enemies`, `world.Enemies` e `groups[key]`: o último nome.
string NameOf(Ast.Node node) {
    if (node.Kind == Ast.NodeKind::MemberExpression and node.Name == "[]") {
        return NameOf(node.Children[0])
    }
    if (node.Kind == Ast.NodeKind::IdentifierExpression or node.Kind == Ast.NodeKind::MemberExpression) {
        return node.Name
    }
    return ""
}

<< A lista que um push, pop, insert ou remove muda; "" nas outras chamadas.
string Resized(Ast.Node node) {
    Ast.Node callee = node.Children[0]
    if (callee.Kind == Ast.NodeKind::IdentifierExpression and find(RESIZERS, callee.Name) >= 0 and len(node.Children) > 1) {
        return NameOf(node.Children[1])
    }
    return ""
}

void Declared(Ast.Node node, dictionary<string, string> names) {
    if (node.Kind == Ast.NodeKind::Parameter) {
        names[node.Name] = "parameter"
    } else if (node.Kind == Ast.NodeKind::VariableDeclaration) {
        names[node.Name] = "variable"
    }
    for (Ast.Node child in node.Children) {
        Declared(child, names)
    }
}

<< Um índice por programa: todos os arquivos dele usam o mesmo.
array<Frontend.Program> known = {}
array<Index> built = {}

export Index Of(Frontend.Program program) {
    if (len(known) == 0 or known[0] != program) {
        Index index = {}
        for (Frontend.Unit unit in program.Units) {
            for (Ast.Node node in unit.Module.Declarations) {
                index.Read(node)
            }
        }
        known = { program }
        built = { index }
    }
    return built[0]
}
