<<[ O que está escrito existe e pode mudar? Tipos desconhecidos, nomes
    declarados duas vezes, `const`, funções e links reatribuídos, e `@` fora
    de um def. O Luau aceitaria quase tudo isso e só falharia rodando.
]>>
!as Declared

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "pkg:clpp/lexer/token.clp" as TokenModule
link "../clpp/frontend.clp" as Frontend
link "../clpp/hints.clp" as Hints
link "../api/model.clp" as Api
link "../emit/types.clp" as Types

def Walker {
    Frontend.Program Program
    Frontend.Unit Unit
    Api.Model Api
    array<string> Errors
    << As variáveis locais de cada bloco, o mais interno por último: true se é
    << const.
    array<dictionary<string, bool>> Scopes
    << Os T de `def Box<T>` e `template<typename T>`.
    array<string> Generics
    bool InDef

    void Error(Ast.Node node, string message) {
        push(@Errors, @Unit.Path .: ":" .: Frontend.LineOf(@Unit, node) .: ": " .: message)
    }

    << ------------------------------------------------------------ nomes

    void Declare(Ast.Node node, string name, bool isConst) {
        if (len(@Scopes) == 0 or name == "" or name == "_") {
            return
        }
        dictionary<string, bool> scope = @Scopes[len(@Scopes) - 1]
        if (find(scope, name)) {
            @Error(node, "'" .: name .: "' já foi declarado neste bloco")
        }
        scope[name] = isConst
    }

    << Duas declarações do arquivo com o mesmo nome.
    void Globals() {
        dictionary<string, number> lines = {}
        for (string alias in @Unit.LinkLines) {
            lines[alias] = @Unit.LinkLines[alias]
        }
        for (Ast.Node node in @Unit.Module.Declarations) {
            match (node.Kind) {
                Ast.NodeKind::DefDeclaration, Ast.NodeKind::EnumDeclaration, Ast.NodeKind::TypeDeclaration, Ast.NodeKind::FunctionDeclaration, Ast.NodeKind::VariableDeclaration => {
                    if (find(lines, node.Name)) {
                        @Error(node, "'" .: node.Name .: "' já foi declarado na linha " .: lines[node.Name])
                    } else {
                        lines[node.Name] = Frontend.LineOf(@Unit, node)
                    }
                }
                _ => {}
            }
        }
    }

    << O lugar que uma atribuição muda.
    void Target(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::MemberExpression and node.Name != "[]") {
            Ast.Node owner = node.Children[0]
            if (owner.Kind != Ast.NodeKind::IdentifierExpression or @LocalConst(owner.Name) != null) {
                return
            }
            if (find(@Unit.Natives, owner.Name)) {
                @Error(node, owner.Name .: "." .: node.Name .: " é da CL++ e não pode mudar")
            } else if (find(@Unit.Links, owner.Name)) {
                Frontend.Unit target = @Program.Units[@Unit.Links[owner.Name]]
                if (find(target.Functions, node.Name)) {
                    @Error(node, owner.Name .: "." .: node.Name .: " é uma função e não pode mudar")
                } else if (find(target.Globals, node.Name) and target.Globals[node.Name].IsConst) {
                    @Error(node, owner.Name .: "." .: node.Name .: " é const e não pode mudar")
                }
            }
            return
        }
        if (node.Kind != Ast.NodeKind::IdentifierExpression) {
            return
        }
        string name = node.Name
        optional<bool> local = @LocalConst(name)
        if (local != null) {
            if (local) {
                @Error(node, "'" .: name .: "' é const e não pode mudar")
            }
        } else if (find(@Unit.Globals, name)) {
            if (@Unit.Globals[name].IsConst) {
                @Error(node, "'" .: name .: "' é const e não pode mudar")
            }
        } else if (find(@Unit.Functions, name)) {
            @Error(node, "'" .: name .: "' é uma função e não pode mudar")
        } else if (find(@Unit.Links, name) or find(@Unit.Natives, name) or find(@Unit.Roblox, name)) {
            @Error(node, "'" .: name .: "' é um link e não pode mudar")
        }
    }

    << null: não é uma variável local.
    optional<bool> LocalConst(string name) {
        number i = len(@Scopes) - 1
        while (i >= 0) {
            if (find(@Scopes[i], name)) {
                return @Scopes[i][name]
            }
            i -= 1
        }
        return null
    }

    << ------------------------------------------------------------ tipos

    void Type(Ast.Node node, string written) {
        if (Text.startsWith(written, "typeof:")) {
            return
        }
        @Arguments(node, written)
        string word = ""
        for (string c in Text.chars(written .: " ")) {
            if (Text.contains("<>, |?[]()", c)) {
                if (word != "" and not Text.startsWith(word, "typeof:")) {
                    @TypeName(node, word)
                }
                word = ""
            } else {
                word = word .: c
            }
        }
    }

    << `optional<number, string>`: quantos tipos vão entre < >.
    void Arguments(Ast.Node node, string written) {
        if (Text.contains(written, "|") or Text.contains(written, "typeof:")) {
            return
        }
        array<string> args = Types.Args(written)
        string base = Types.Base(written)
        number wanted = -1
        match (base) {
            "array", "optional" => wanted = 1
            "dictionary" => wanted = 2
            "func" => {}
            _ => {
                if (Types.IsBuiltIn(base)) {
                    wanted = 0
                } else if (find(@Unit.Defs, base)) {
                    wanted = 0
                    for (string param in Text.split(@Unit.Defs[base].TypeName, ",")) {
                        if (Text.trim(param) != "") {
                            wanted += 1
                        }
                    }
                }
            }
        }
        if (wanted >= 0 and len(args) > 0 and len(args) != wanted) {
            @Error(node, base .: " recebe " .: wanted .: " tipo(s) entre < >, veio " .: len(args))
        }
        for (string arg in args) {
            @Arguments(node, arg)
        }
    }

    void TypeName(Ast.Node node, string name) {
        if (Types.IsBuiltIn(name) or find(@Generics, name) >= 0) {
            return
        }
        number dot = Text.indexOf(name, ".")
        if (dot > 0) {
            string alias = name[0 .. dot]
            string member = name[dot + 1 .. len(name)]
            if (find(@Unit.Links, alias)) {
                Frontend.Unit target = @Program.Units[@Unit.Links[alias]]
                << Um arquivo sem declarações não é CL++: não dá para saber.
                if (len(target.Module.Declarations) > 0 and not HasType(target, member)) {
                    @Error(node, alias .: " não tem o tipo '" .: member .: "'")
                }
            } else if (alias == "Enum" and @Api.IsLoaded() and not find(@Api.Enums, member)) {
                @Error(node, "o tipo '" .: name .: "' não existe")
            }
            return
        }
        if (not HasType(@Unit, name) and not @Api.Has(name)) {
            string help = find(Hints.TYPES, name) ? ": " .: Hints.TYPES[name] : ""
            @Error(node, "o tipo '" .: name .: "' não existe" .: help)
        }
    }

    bool IsDef(string written) {
        string name = Types.Base(written)
        number dot = Text.indexOf(name, ".")
        Frontend.Unit unit = @Unit
        if (dot > 0) {
            if (not find(@Unit.Links, name[0 .. dot])) {
                return true
            }
            unit = @Program.Units[@Unit.Links[name[0 .. dot]]]
            name = name[dot + 1 .. len(name)]
        }
        << Um `def X = Y` só o gerador resolve.
        return find(unit.Defs, name) or find(unit.Aliases, name)
    }

    << ------------------------------------------------------------ árvore

    void All(array<Ast.Node> nodes, number from) {
        number i = from
        while (i < len(nodes)) {
            @Walk(nodes[i])
            i += 1
        }
    }

    void Block(array<Ast.Node> nodes) {
        push(@Scopes, dictionary<string, bool>())
        @All(nodes, 0)
        pop(@Scopes)
    }

    << Os parâmetros moram no mesmo bloco do corpo.
    void Function(Ast.Node node) {
        array<string> saved = @Generics
        if (node.Kind == Ast.NodeKind::FunctionDeclaration) {
            @Generics = @With(node.Value)
        }
        @Type(node, node.TypeName)
        push(@Scopes, dictionary<string, bool>())
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                @Type(child, child.TypeName)
                @Declare(child, child.Name, false)
            } else if (child.Kind == Ast.NodeKind::Block) {
                @All(child.Children, 0)
            } else {
                @Walk(child)
            }
        }
        pop(@Scopes)
        @Generics = saved
    }

    << Se antes deste token há um `template<...>`. Um `def Names = array<T>`
    << logo acima também acaba em `>`, mas lá o tipo vem depois de um `=`.
    bool AfterTemplate(number start) {
        array<TokenModule.Token> tokens = @Unit.Tokens
        if (start < 3 or tokens[start - 1].Kind != TokenModule.TokenKind::ComparisonOperator) {
            return false
        }
        number at = start - 2
        while (at > 0 and tokens[at].Kind != TokenModule.TokenKind::ComparisonOperator) {
            at -= 1
        }
        at -= 1
        << O tamanho separa `template` de `array`; o `=`, de `dictionary` e `optional`.
        if (at < 0 or tokens[at].Kind != TokenModule.TokenKind::Keyword or tokens[at].End - tokens[at].Start != 8) {
            return false
        }
        if (at == 0) {
            return true
        }
        TokenModule.TokenKind before = tokens[at - 1].Kind
        return before != TokenModule.TokenKind::AssignmentOperator and before != TokenModule.TokenKind::Comma and before != TokenModule.TokenKind::ComparisonOperator and before != TokenModule.TokenKind::BitwiseOperator
    }

    array<string> With(string params) {
        array<string> all = {}
        for (string name in @Generics) {
            push(all, name)
        }
        for (string name in Text.split(params, ",")) {
            push(all, Text.trim(name))
        }
        return all
    }

    void Walk(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::LinkDeclaration => {}
            Ast.NodeKind::DefDeclaration => {
                array<string> saved = @Generics
                @Generics = @With(node.TypeName)
                if (node.TypeName == "" and @AfterTemplate(node.StartToken)) {
                    << `template<T> def Box` a CL++ lê, mas o T vai para a função seguinte.
                    @Error(node, "num def o tipo vai depois do nome: def " .: node.Name .: "<T>")
                    @Generics = saved
                    return
                }
                if (node.Value != "") {
                    @Type(node, node.Value)
                    if (find(@Unit.Enums, node.Value)) {
                        @Error(node, "um def não herda de um enum (" .: node.Value .: ")")
                    }
                    if (@Api.Has(node.Value) and not HasType(@Unit, node.Value)) {
                        @Error(node, "um def não herda de um tipo da Roblox (" .: node.Value .: "): guarde a instância num campo")
                    }
                }
                @InDef = true
                @All(node.Children, 0)
                @InDef = false
                @Generics = saved
            }
            Ast.NodeKind::EnumDeclaration => {
                array<string> saved = @Generics
                @Generics = @With(node.TypeName)
                for (Ast.Node variant in node.Children) {
                    for (Ast.Node field in variant.Children) {
                        if (field.Name == "kind") {
                            @Error(field, "o campo 'kind' já guarda o nome da variante no Luau: use outro nome")
                        }
                        @Type(field, field.TypeName)
                    }
                }
                @Generics = saved
            }
            Ast.NodeKind::TypeDeclaration => {
                array<string> saved = @Generics
                @Generics = @With(node.TypeName)
                @All(node.Children, 0)
                @Generics = saved
            }
            Ast.NodeKind::FunctionDeclaration, Ast.NodeKind::LambdaExpression => @Function(node)
            Ast.NodeKind::VariableDeclaration => {
                if (not node.IsAuto) {
                    @Type(node, node.TypeName)
                }
                @All(node.Children, 0)
                @Declare(node, node.Name, node.IsConst)
            }
            Ast.NodeKind::Block => @Block(node.Children)
            Ast.NodeKind::ForInStatement => {
                << A variável, a lista e o corpo.
                @Type(node, node.Children[0].TypeName)
                @Walk(node.Children[1])
                push(@Scopes, dictionary<string, bool>())
                @Declare(node, node.Children[0].Name, false)
                @All(node.Children, 2)
                pop(@Scopes)
            }
            Ast.NodeKind::CatchClause => {
                if (node.TypeName != "" and node.TypeName != "any") {
                    @Type(node, node.TypeName)
                    if (@Api.Has(node.TypeName) or find(@Unit.Enums, node.TypeName) or Types.IsBuiltIn(node.TypeName)) {
                        if (not @IsDef(node.TypeName)) {
                            @Error(node, "catch só pega um def: para o resto, use catch (e)")
                        }
                    }
                }
                push(@Scopes, dictionary<string, bool>())
                @Declare(node, node.Name, false)
                @All(node.Children, 0)
                pop(@Scopes)
            }
            Ast.NodeKind::MatchArm => {
                push(@Scopes, dictionary<string, bool>())
                number last = len(node.Children) - 1
                for (Ast.Node pattern in node.Children[0 .. last]) {
                    if (pattern.Kind == Ast.NodeKind::CallExpression) {
                        for (Ast.Node bound in pattern.Children[1 .. len(pattern.Children)]) {
                            @Declare(bound, bound.Name, false)
                        }
                    }
                }
                @Walk(node.Children[last])
                pop(@Scopes)
            }
            Ast.NodeKind::Assignment => {
                @Target(node.Children[0])
                @All(node.Children, 0)
            }
            Ast.NodeKind::UnaryExpression => {
                if (node.TypeName == "postfix") {
                    @Target(node.Children[0])
                }
                @All(node.Children, 0)
            }
            Ast.NodeKind::ThisExpression => {
                if (not @InDef) {
                    @Error(node, "@ só vale dentro de um def")
                }
            }
            << O gerador já confere o nome do que está sendo criado.
            Ast.NodeKind::ObjectConstruction => {
                @Type(node, Text.join(Types.Args(node.Children[0].TypeName), " "))
                @All(node.Children, 1)
            }
            Ast.NodeKind::FieldDeclaration, Ast.NodeKind::IsExpression, Ast.NodeKind::TypedExpression, Ast.NodeKind::TypedCollectionExpression, Ast.NodeKind::TypeReference, Ast.NodeKind::TypeField, Ast.NodeKind::Parameter => {
                @Type(node, node.TypeName)
                @All(node.Children, 0)
            }
            _ => @All(node.Children, 0)
        }
    }
}

bool HasType(Frontend.Unit unit, string name) {
    return find(unit.Defs, name) or find(unit.Enums, name) or find(unit.Aliases, name)
}

export array<string> Check(Frontend.Program program, Frontend.Unit unit, Api.Model api) {
    if (unit.Contract != null) {
        << O src/flare já conferiu.
        return array<string>()
    }
    Walker walker = Walker { Program = program, Unit = unit, Api = api }
    walker.Globals()
    for (Ast.Node node in unit.Module.Declarations) {
        walker.Walk(node)
    }
    return walker.Errors
}
