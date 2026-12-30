<<[ Uma lambda leva uma cópia das variáveis da função onde nasce. Mudar a cópia
    não muda a original, e nada falha: o valor só nunca chega em quem lê fora
    dela. Aqui isso vira um aviso. As variáveis do arquivo não são copiadas.
]>>
!as Captures

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend

<< Um lugar onde a variável aparece. Lambdas e laços são o token onde começam,
<< de fora para dentro.
def Use {
    Ast.Node Node
    bool Reads
    bool Writes
    array<number> Lambdas
    array<number> Loops
}

def Local {
    string Name
    bool IsShared
    array<number> Lambdas
    array<number> Loops
    array<Use> Uses
}

def Walker {
    array<dictionary<string, Local>> Scopes
    array<Local> Found
    array<number> Lambdas
    array<number> Loops

    void Declare(string name) {
        if (name == "" or name == "_") {
            return
        }
        Local made = Local { Name = name, IsShared = len(@Scopes) == 1, Lambdas = @Lambdas[0 .. len(@Lambdas)], Loops = @Loops[0 .. len(@Loops)] }
        dictionary<string, Local> scope = @Scopes[len(@Scopes) - 1]
        scope[name] = made
        push(@Found, made)
    }

    void Note(Ast.Node node, bool reads, bool writes) {
        number i = len(@Scopes) - 1
        while (i >= 0) {
            dictionary<string, Local> scope = @Scopes[i]
            if (find(scope, node.Name)) {
                Local owner = scope[node.Name]
                push(owner.Uses, Use { Node = node, Reads = reads, Writes = writes, Lambdas = @Lambdas[0 .. len(@Lambdas)], Loops = @Loops[0 .. len(@Loops)] })
                return
            }
            i -= 1
        }
    }

    void Open() {
        push(@Scopes, dictionary<string, Local>())
    }

    void All(array<Ast.Node> nodes, number from) {
        for (number i in from .. len(nodes)) {
            @Walk(nodes[i])
        }
    }

    << Quem muda: `x = 1` só escreve; `x += 1` e `x++` também leem.
    void Change(Ast.Node node, bool reads) {
        Ast.Node place = node.Children[0]
        if (place.Kind == Ast.NodeKind::IdentifierExpression) {
            @Note(place, reads, true)
            return
        }
        @Walk(place)
    }

    void Function(Ast.Node node) {
        @Open()
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                @Declare(child.Name)
            } else if (child.Kind == Ast.NodeKind::Block) {
                @All(child.Children, 0)
            } else {
                @Walk(child)
            }
        }
        pop(@Scopes)
    }

    void Walk(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::LinkDeclaration, Ast.NodeKind::EnumDeclaration, Ast.NodeKind::TypeDeclaration => {}
            Ast.NodeKind::FunctionDeclaration => @Function(node)
            Ast.NodeKind::LambdaExpression => {
                push(@Lambdas, node.StartToken)
                @Function(node)
                pop(@Lambdas)
            }
            Ast.NodeKind::VariableDeclaration => {
                @All(node.Children, 0)
                @Declare(node.Name)
            }
            Ast.NodeKind::Block => {
                @Open()
                @All(node.Children, 0)
                pop(@Scopes)
            }
            Ast.NodeKind::WhileStatement, Ast.NodeKind::DoWhileStatement => {
                push(@Loops, node.StartToken)
                @All(node.Children, 0)
                pop(@Loops)
            }
            Ast.NodeKind::ForInStatement => {
                << A variável, a lista e o corpo.
                @Walk(node.Children[1])
                push(@Loops, node.StartToken)
                @Open()
                @Declare(node.Children[0].Name)
                @All(node.Children, 2)
                pop(@Scopes)
                pop(@Loops)
            }
            Ast.NodeKind::CatchClause => {
                @Open()
                @Declare(node.Name)
                @All(node.Children, 0)
                pop(@Scopes)
            }
            Ast.NodeKind::MatchArm => {
                @Open()
                number last = len(node.Children) - 1
                for (Ast.Node pattern in node.Children[0 .. last]) {
                    if (pattern.Kind == Ast.NodeKind::CallExpression) {
                        for (Ast.Node bound in pattern.Children[1 .. len(pattern.Children)]) {
                            @Declare(bound.Name)
                        }
                    }
                }
                @Walk(node.Children[last])
                pop(@Scopes)
            }
            Ast.NodeKind::Assignment => {
                @All(node.Children, 1)
                @Change(node, node.Name != "=")
            }
            Ast.NodeKind::UnaryExpression => {
                if (node.TypeName == "postfix") {
                    @Change(node, true)
                } else {
                    @All(node.Children, 0)
                }
            }
            Ast.NodeKind::IdentifierExpression => {
                if (node.Value != "bare") {
                    @Note(node, true, false)
                }
            }
            << O primeiro filho é o nome do tipo.
            Ast.NodeKind::ObjectConstruction => @All(node.Children, 1)
            _ => @All(node.Children, 0)
        }
    }
}

<< Quem lê a variável depois que a lambda `at` foi criada, fora dela: o valor
<< que ela escreveu não chega ali. Num laço, "depois" também é o começo dele.
optional<Ast.Node> Misses(Local owner, Use change, number at) {
    for (Use other in owner.Uses) {
        if (not other.Reads or find(other.Lambdas, at) >= 0) {
            continue
        }
        if (other.Node.StartToken > at) {
            return other.Node
        }
        for (number loop in other.Loops) {
            if (loop < at and find(change.Loops, loop) >= 0 and find(owner.Loops, loop) < 0) {
                return other.Node
            }
        }
    }
    return null
}

<< Um aviso por variável, na primeira lambda que a muda.
optional<string> Lost(Frontend.Unit unit, Local owner) {
    for (Use change in owner.Uses) {
        if (not change.Writes) {
            continue
        }
        for (number at in change.Lambdas) {
            if (find(owner.Lambdas, at) >= 0) {
                continue
            }
            optional<Ast.Node> reader = Misses(owner, change, at)
            if (reader != null) {
                return unit.Path .: ":" .: Frontend.LineOf(unit, change.Node) .: ": '" .: owner.Name .: "' muda só dentro desta lambda, que tem uma cópia dela: a linha " .: Frontend.LineOf(unit, reader) .: " não vê a mudança. Para dividir o valor, use um campo de um def ou uma variável do arquivo"
            }
        }
    }
    return null
}

export array<string> Check(Frontend.Unit unit) {
    array<string> warnings = {}
    if (unit.Contract != null or unit.IsLuau) {
        return warnings
    }
    Walker walker = Walker {}
    walker.Open()
    for (Ast.Node node in unit.Module.Declarations) {
        walker.Walk(node)
    }
    for (Local owner in walker.Found) {
        if (owner.IsShared) {
            continue
        }
        optional<string> warning = Lost(unit, owner)
        if (warning != null) {
            push(warnings, warning)
        }
    }
    return warnings
}
