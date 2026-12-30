<< Funções, comandos, laços, try, defer e match.
!as Statements

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "./types.clp" as Types
link "./names.clp" as Names
link "./resizes.clp" as Resizes
link "./writer.clp" as Writer
link "./objects.clp" as Objects

export abstract def Statements:Objects.Objects {

    << ------------------------------------------------------------ funções

    << Os nomes que o corpo reatribui.
    void CollectMutated(Ast.Node node, dictionary<string, bool> names) {
        bool changes = node.Kind == Ast.NodeKind::Assignment or (node.Kind == Ast.NodeKind::UnaryExpression and node.TypeName == "postfix")
        if (changes and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression) {
            names[node.Children[0].Name] = true
        }
        for (Ast.Node child in node.Children) {
            @CollectMutated(child, names)
        }
    }

    void CollectNames(Ast.Node node, dictionary<string, bool> names) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and node.Value != "bare") {
            names[node.Name] = true
        }
        << O valor padrão de um campo roda onde o def é criado.
        if (node.Kind == Ast.NodeKind::ObjectConstruction or node.Kind == Ast.NodeKind::VariableDeclaration) {
            string type = node.TypeName
            if (node.Kind == Ast.NodeKind::ObjectConstruction) {
                type = node.Children[0].Name
            }
            names[Types.Base(Types.Strip(type))] = true
        }
        if (node.Kind == Ast.NodeKind::IsExpression or node.Kind == Ast.NodeKind::CatchClause) {
            for (string part in Text.split(node.TypeName, "|")) {
                names[Text.trim(part)] = true
            }
        }
        for (Ast.Node child in node.Children) {
            @CollectNames(child, names)
        }
    }

    << A lambda (o StartToken) que é a única a usar a variável. -1: ninguém usa;
    << -2: mais alguém usa, ou um laço cria a lambda várias vezes.
    number OwnerOf(array<Ast.Node> nodes, number start, string name) {
        number owner = -1
        for (number i in start .. len(nodes)) {
            Ast.Node node = nodes[i]
            dictionary<string, bool> used = {}
            @CollectNames(node, used)
            if (find(used, name)) {
                bool loop = node.Kind == Ast.NodeKind::ForInStatement or node.Kind == Ast.NodeKind::WhileStatement or node.Kind == Ast.NodeKind::DoWhileStatement
                if (owner != -1 or loop or node.Kind == Ast.NodeKind::IdentifierExpression) {
                    return -2
                }
                owner = node.StartToken
                if (node.Kind != Ast.NodeKind::LambdaExpression) {
                    owner = @OwnerOf(node.Children, 0, name)
                }
            }
        }
        return owner
    }

    << `(a: number, b: string): number`, declarando os parâmetros.
    string Signature(Ast.Node node, string self) {
        array<string> params = {}
        if (self != "") {
            push(params, self)
        }
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                string type = @Qualify(child.TypeName, @Unit)
                @Declare(child.Name, type)
                push(params, Names.Local(child.Name) .: ": " .: @TypeText(type))
            }
        }
        string result = "(" .: Text.join(params, ", ") .: ")"
        string type = @Qualify(node.TypeName, @Unit)
        if (type != "void") {
            result = result .: ": " .: @TypeText(type)
        }
        return result
    }

    << O corpo de uma função, com o estado de fora guardado.
    void Body(Ast.Node block, string returns) {
        string savedReturn = @ReturnType
        array<Writer.Protection> savedProtections = @Protections
        bool savedModule = @InModuleBody
        @InModuleBody = false
        @ReturnType = returns
        @Protections = {}
        number savedAttempts = @Attempts
        @Attempts = 0
        dictionary<string, number> savedDeclared = @Declared
        dictionary<string, string> savedTypes = @DeclaredTypes
        dictionary<string, bool> savedMentioned = @Mentioned
        number savedRoom = @Room
        @ReadNames(block)
        @Indent += 1
        @Statements(block.Children)
        if (returns != "void" and not @Ends(block)) {
            @Line("return nil :: any")
        }
        @Indent -= 1
        @Declared = savedDeclared
        @DeclaredTypes = savedTypes
        @Mentioned = savedMentioned
        @Room = savedRoom
        @ReturnType = savedReturn
        @Protections = savedProtections
        @Attempts = savedAttempts
        @InModuleBody = savedModule
    }

    Writer.Ex Lambda(Ast.Node node) {
        << As variáveis de fora que mudam vão por cópia, como na CL++.
        dictionary<string, bool> used = {}
        @CollectNames(node, used)
        array<string> copies = {}
        for (string name in used) {
            if (@IsLocal(name) and find(@Mutated, name) and not find(@Owned, name .: ":" .: node.StartToken)) {
                push(copies, name)
            }
        }
        array<string> saved = @Lines
        @Lines = {}
        if (len(copies) > 0) {
            @Indent += 1
        }
        @Open()
        string head = "function" .: @Signature(node, "")
        string returns = @Qualify(node.TypeName, @Unit)
        @Body(node.Children[len(node.Children) - 1], returns)
        array<string> parts = {}
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                string type = @Qualify(child.TypeName, @Unit)
                if (type == "") {
                    type = "any"
                }
                push(parts, type)
            }
        }
        if (returns == "") {
            push(parts, "any")
        } else {
            push(parts, returns)
        }
        @Close()
        string body = Text.join(@Lines, "\n")
        @Lines = saved
        string code = head .: " end"
        if (body != "") {
            code = head .: "\n" .: body .: "\n" .: @Tabs() .: "end"
        }
        string type = "func<" .: Text.join(parts, ",") .: ">"
        if (len(copies) == 0) {
            return @Make(code, Writer.P_LITERAL, type)
        }
        string out = "(function()\n"
        for (string name in copies) {
            out = out .: @Tabs() .: "local " .: Names.Local(name) .: " = " .: Names.Local(name) .: "\n"
        }
        out = out .: @Tabs() .: "return " .: code .: "\n"
        @Indent -= 1
        return @Make(out .: @Tabs() .: "end)()", Writer.P_PREFIX, type)
    }

    Writer.Ex Comptime(Ast.Node node, string wanted) {
        array<string> saved = @Lines
        array<dictionary<string, string>> scopes = @Scopes
        number indent = @Indent
        @Lines = {}
        @Scopes = {}
        @Indent = 0
        @SeenReturn = ""
        @Open()
        @Body(node.Children[0], "")
        string body = Text.join(@Lines, "\n")
        string type = @SeenReturn
        @Lines = saved
        @Scopes = scopes
        @Indent = indent
        string name = "_comptime" .: (len(@ComptimeNames) + 1)
        string call = "(function()\n" .: body .: "\nend)()"
        if (Types.Base(type) == "array" or Types.Base(type) == "dictionary") {
            call = @Runtime("deepFreeze") .: "((function()\n" .: body .: "\nend)())"
        }
        push(@ComptimeNames, "local " .: name .: ": " .: @TypeText(type))
        push(@ComptimeLines, name .: " = " .: call)
        return @Make(name, Writer.P_PREFIX, type)
    }

    << ------------------------------------------------------------ comandos

    << Sai sempre por return, break, continue ou error?
    bool Ends(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::ReturnStatement, Ast.NodeKind::BreakStatement, Ast.NodeKind::ContinueStatement => return true
            Ast.NodeKind::Block => {
                for (Ast.Node child in node.Children) {
                    if (child.Kind == Ast.NodeKind::DeferStatement) {
                        return false
                    }
                    if (@Ends(child)) {
                        return true
                    }
                }
                return false
            }
            Ast.NodeKind::IfStatement => {
                return len(node.Children) > 2 and @Ends(node.Children[1]) and @Ends(node.Children[2])
            }
            Ast.NodeKind::ExpressionStatement => {
                Ast.Node call = node.Children[0]
                return call.Kind == Ast.NodeKind::CallExpression and call.Children[0].Kind == Ast.NodeKind::IdentifierExpression and call.Children[0].Name == "report"
            }
            Ast.NodeKind::MatchStatement => {
                if (not @IsTotal(node)) {
                    return false
                }
                number i = 1
                while (i < len(node.Children)) {
                    Ast.Node arm = node.Children[i]
                    if (not @Ends(arm.Children[len(arm.Children) - 1])) {
                        return false
                    }
                    i += 1
                }
                return true
            }
            _ => {}
        }
        return false
    }

    << Os campos de `name` que estes comandos preenchem: `ada.Held = sword`.
    void CollectFilled(Ast.Node node, string name, dictionary<string, bool> fields) {
        if (node.Kind == Ast.NodeKind::Assignment and node.Name == "=") {
            Ast.Node place = node.Children[0]
            if (place.Kind == Ast.NodeKind::MemberExpression and place.Name != "[]" and place.Children[0].Kind == Ast.NodeKind::IdentifierExpression and place.Children[0].Name == name) {
                fields[place.Name] = true
            }
        }
        for (Ast.Node child in node.Children) {
            @CollectFilled(child, name, fields)
        }
    }

    << `Hero ada = { ... }` no comando `at`: guarda o que os seguintes preenchem.
    void FindFilled(array<Ast.Node> nodes, number at) {
        Ast.Node node = nodes[at]
        if (node.Kind != Ast.NodeKind::VariableDeclaration or len(node.Children) == 0) {
            return
        }
        Ast.Node value = node.Children[0]
        if (value.Kind != Ast.NodeKind::ObjectConstruction and value.Kind != Ast.NodeKind::DictionaryLiteral and value.Kind != Ast.NodeKind::ArrayLiteral) {
            return
        }
        dictionary<string, bool> fields = {}
        for (Ast.Node next in nodes[at + 1 .. len(nodes)]) {
            @CollectFilled(next, node.Name, fields)
        }
        @Filled[@Unit.Id .: ":" .: value.StartToken] = fields
    }

    << Um bloco; depois de um `defer`, o resto vai para um pcall.
    void Statements(array<Ast.Node> nodes) {
        @Open()
        number i = 0
        while (i < len(nodes)) {
            Ast.Node node = nodes[i]
            if (node.Kind == Ast.NodeKind::DeferStatement) {
                array<Ast.Node> rest = {}
                number j = i + 1
                while (j < len(nodes)) {
                    push(rest, nodes[j])
                    j += 1
                }
                @Defer(node, rest)
                break
            }
            if (node.Kind == Ast.NodeKind::VariableDeclaration and find(@Mutated, node.Name)) {
                number owner = @OwnerOf(nodes, i + 1, node.Name)
                @Owned[node.Name .: ":" .: owner] = true
            }
            if (node.Kind == Ast.NodeKind::VariableDeclaration and not @InModuleBody) {
                number before = @At
                @AtNode(node)
                bool split = @Split(node, nodes[i + 1 .. len(nodes)])
                @At = before
                if (split) {
                    i += 1
                    continue
                }
            }
            @FindFilled(nodes, i)
            @IsTail = i == len(nodes) - 1
            @Statement(node)
            << O que vem depois de um return nunca roda.
            if (@Ends(node)) {
                break
            }
            << `guard (x != null) else { return }`: daqui para baixo x não é null.
            if (node.Kind == Ast.NodeKind::GuardStatement) {
                @Narrow(node.Children[0], true)
            } else if (node.Kind == Ast.NodeKind::IfStatement and len(node.Children) == 2 and @Ends(node.Children[1])) {
                @Narrow(node.Children[0], false)
            }
            i += 1
        }
        @Close()
    }

    void Block(Ast.Node node) {
        @Indent += 1
        if (node.Kind == Ast.NodeKind::Block) {
            @Statements(node.Children)
        } else {
            @Statements({ node })
        }
        @Indent -= 1
    }

    << Dá a uma variável o tipo que a condição provou, no escopo aberto agora.
    void Narrow(Ast.Node node, bool holds) {
        if (node.Kind == Ast.NodeKind::UnaryExpression and (node.Name == "not" or node.Name == "!")) {
            @Narrow(node.Children[0], not holds)
            return
        }
        if (node.Kind == Ast.NodeKind::BinaryExpression and ((node.Name == "and" and holds) or (node.Name == "or" and not holds))) {
            @Narrow(node.Children[0], holds)
            @Narrow(node.Children[1], holds)
            return
        }
        Ast.Node subject = node
        string type = ""
        if (node.Kind == Ast.NodeKind::IsExpression) {
            subject = node.Children[0]
            if ((node.Name == "is") == holds and not Text.contains(node.TypeName, "|")) {
                type = @Qualify(node.TypeName, @Unit)
            }
        } else if (node.Kind == Ast.NodeKind::BinaryExpression and ((node.Name == "!=" and holds) or (node.Name == "==" and not holds))) {
            if (node.Children[1].Kind == Ast.NodeKind::LiteralExpression and node.Children[1].Value == "null") {
                subject = node.Children[0]
            }
        } else if (not holds) {
            return
        }
        if (subject.Kind == Ast.NodeKind::MemberExpression and @PathOf(subject) != "") {
            @Declare(@PathOf(subject), "proved")
        }
        if (subject.Kind != Ast.NodeKind::IdentifierExpression) {
            return
        }
        bool global = find(@Unit.Globals, subject.Name) and not find(@Live, subject.Name) and not find(@Mutated, subject.Name)
        if (not @IsLocal(subject.Name) and not global) {
            return
        }
        string before = @NameType(subject.Name)
        if (type == "") {
            type = Types.Strip(before)
        }
        if (type != before) {
            @Declare(subject.Name, type)
            if (node.Kind == Ast.NodeKind::IsExpression and (@DefOf(type) != null or @IsInstance(type))) {
                << O Luau não entende o Clpp.isDef: o uso leva o tipo junto.
                dictionary<string, string> scope = @Scopes[len(@Scopes) - 1]
                << O Luau já entende x:IsA("Part"); os outros testes, não.
                if (not (@IsInstance(type) and @IsInstance(before) and not Types.IsOptional(before))) {
                    scope["cast:" .: subject.Name] = type
                }
            }
        }
    }

    void Statement(Ast.Node node) {
        number before = @At
        @AtNode(node)
        @StatementLines(node)
        @At = before
    }

    void StatementLines(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::Block => {
                @Line("do")
                @Block(node)
                @Line("end")
            }
            Ast.NodeKind::ExpressionStatement => @Effect(node.Children[0])
            Ast.NodeKind::VariableDeclaration => @Variable(node)
            Ast.NodeKind::ReturnStatement => @Return(node)
            Ast.NodeKind::BreakStatement, Ast.NodeKind::ContinueStatement => @Jump(node)
            Ast.NodeKind::IfStatement => {
                @If(node, "if")
                @Line("end")
            }
            Ast.NodeKind::GuardStatement => {
                @Line("if " .: @Negated(node.Children[0]) .: " then")
                @Block(node.Children[1])
                @Line("end")
            }
            Ast.NodeKind::WhileStatement => {
                @Line("while " .: @Condition(node.Children[0]).Code .: " do")
                @Open()
                @Narrow(node.Children[0], true)
                @Loop(node.Children[1])
                @Close()
                @Line("end")
            }
            Ast.NodeKind::DoWhileStatement => {
                @Line("repeat")
                @Loop(node.Children[0])
                @Line("until " .: @Negated(node.Children[1]))
            }
            Ast.NodeKind::ForInStatement => @ForIn(node)
            Ast.NodeKind::MatchStatement => @Match(node)
            Ast.NodeKind::TryStatement => @Try(node)
            _ => {
                @Error(node, "ainda sem tradução para Luau: " .: node.Kind)
            }
        }
    }

    void Loop(Ast.Node body) {
        if (len(@Protections) > 0) {
            @Protections[len(@Protections) - 1].Loops += 1
        }
        @Block(body)
        if (len(@Protections) > 0) {
            @Protections[len(@Protections) - 1].Loops -= 1
        }
    }

    void If(Ast.Node node, string word) {
        @AtNode(node)
        @Line(word .: " " .: @Condition(node.Children[0]).Code .: " then")
        @Open()
        @Narrow(node.Children[0], true)
        @Block(node.Children[1])
        @Close()
        if (len(node.Children) > 2) {
            Ast.Node other = node.Children[2]
            @Open()
            @Narrow(node.Children[0], false)
            if (other.Kind == Ast.NodeKind::IfStatement) {
                @If(other, "elseif")
            } else {
                @Line("else")
                @Block(other)
            }
            @Close()
        }
    }

    << `for` sobre um intervalo, um array, as chaves de um dicionário, as letras
    << de um texto ou o Items() de um def.
    void ForIn(Ast.Node node) {
        Ast.Node item = node.Children[0]
        Ast.Node source = node.Children[1]
        string name = Names.Local(item.Name)
        string type = @Qualify(item.TypeName, @Unit)
        bool positive = false
        bool signed = false
        if (source.Kind == Ast.NodeKind::BinaryExpression and source.Name == "..") {
            Writer.Ex from = @Expression(source.Children[0], "number")
            signed = from.HasZeroSign and not find(@Mutated, item.Name)
            @Line("for " .: name .: " = " .: from.Code .: ", " .: @Shifted(source.Children[1], -1) .: " do")
            type = "number"
            Ast.Node start = source.Children[0]
            positive = (start.Value == "0" or @IsPositiveLiteral(start)) and not find(@Mutated, item.Name)
        } else {
            Writer.Ex list = @Expression(source, "")
            string plain = Types.Strip(list.Type)
            if (@Member(plain, "Items").Kind == "method") {
                plain = @Member(plain, "Items").Type
                list = @Make(@Wrap(list, Writer.P_PREFIX) .: ":Items()", Writer.P_PREFIX, plain)
            }
            if (type == "") {
                type = @ElementType(plain)
                if (Types.Base(plain) == "dictionary") {
                    type = Types.Arg(plain, 0)
                }
            }
            if (@IsInstance(plain)) {
                @Error(node, "não dá para percorrer um " .: @RobloxName(plain) .: ": use GetChildren()")
            } else if (@RobloxName(plain) != "" or @DefOf(plain) != null or @EnumOf(plain) != null) {
                @Error(node, "não dá para percorrer um " .: @Shown(plain))
            }
            bool shared = source.Kind != Ast.NodeKind::IdentifierExpression or not @IsLocal(source.Name)
            if (Types.Base(plain) == "dictionary") {
                if (Resizes.Of(@Program).Rekeys(source, item.Name, node.Children[2], shared)) {
                    << As chaves do começo: no Luau, uma chave nova no meio do laço
                    << pode aparecer, sumir ou fazer outra se repetir.
                    list = @Make("table.clone(" .: list.Code .: ")", Writer.P_PREFIX, list.Type)
                }
                if (@ForPair(node, type, list)) {
                    return
                }
                @Line("for " .: name .: " in " .: list.Code .: " do")
            } else if (plain == "string") {
                @Line("for _, " .: name .: " in " .: @Runtime("chars") .: "(" .: list.Code .: ") do")
            } else {
                string code = list.Code
                string kind = @PackKind(plain)
                << A CL++ percorre a lista como ela era no começo.
                bool changes = @Resizes(node.Children[2], source) or Resizes.Of(@Program).Changes(source, item.Name, node.Children[2], shared)
                bool simple = source.Kind == Ast.NodeKind::IdentifierExpression and not changes
                if (kind == "optional" and simple) {
                    @Line("for _i = 1, " .: code .: ".count do")
                    @Indent += 1
                    @Line((find(@Mutated, item.Name) ? "local " : "const ") .: name .: " = " .: code .: ".data[_i]")
                    @Indent -= 1
                    @Open()
                    @Declare(item.Name, type)
                    @Loop(node.Children[2])
                    @Close()
                    @Line("end")
                    return
                }
                if (kind != "" and kind != "record" and simple) {
                    << Direto no buffer, sem chamar um iterador.
                    @Line("for _i = 0, " .: code .: ".count - 1 do")
                    string offset = "_i"
                    if (Types.Bytes(kind) > 1) {
                        offset = "_i * " .: Types.Bytes(kind)
                    }
                    @Indent += 1
                    string word = find(@Mutated, item.Name) ? "local " : "const "
                    @Line(word .: name .: " = buffer.read" .: Types.Access(kind) .: "(" .: code .: ".data, " .: offset .: ")")
                    @Indent -= 1
                    @Open()
                    @Declare(item.Name, type)
                    @Loop(node.Children[2])
                    @Close()
                    @Line("end")
                    return
                }
                if (kind == "record" and simple and @IsSteady(source.Name) and @SplitItems(node, type, code)) {
                    @Open()
                    @MarkSplit(item.Name, type)
                    @DeclareParts(item.Name, type)
                    @Loop(node.Children[2])
                    @Close()
                    @Line("end")
                    return
                }
                if (changes) {
                    code = (kind == "" and not @IsOpen(plain) ? "table.clone" : @Runtime("clone")) .: "(" .: code .: ")"
                }
                if (kind != "") {
                    code = @Wrap(@Make(code, list.Prec, plain), Writer.P_PREFIX) .: ":iter()"
                }
                @Line("for _, " .: name .: " in " .: code .: " do")
            }
        }
        @Open()
        @Declare(item.Name, type)
        if (positive) {
            @Scopes[len(@Scopes) - 1]["positive:" .: item.Name] = "sim"
        }
        @MarkZeroSign(item.Name, signed)
        @Loop(node.Children[2])
        @Close()
        @Line("end")
    }

    << `for (K k in d) { V v = d[k] ... }` é o `for k, v in d do` do Luau.
    bool ForPair(Ast.Node node, string type, Writer.Ex map) {
        Ast.Node key = node.Children[0]
        Ast.Node body = node.Children[2]
        if (body.Kind != Ast.NodeKind::Block or len(body.Children) == 0) {
            return false
        }
        Ast.Node first = body.Children[0]
        if (first.Kind != Ast.NodeKind::VariableDeclaration or len(first.Children) == 0 or first.Name == key.Name) {
            return false
        }
        Ast.Node read = first.Children[0]
        if (read.Kind != Ast.NodeKind::MemberExpression or read.Name != "[]" or read.Children[1].Kind != Ast.NodeKind::IdentifierExpression or read.Children[1].Name != key.Name or not Writer.SamePlace(read.Children[0], node.Children[1])) {
            return false
        }
        string held = Types.Arg(Types.Strip(map.Type), 1)
        string written = @Qualify(first.TypeName, @Unit)
        if (held == "" or (written != "" and written != held)) {
            return false
        }
        Ast.Node rest = Ast.Node {
            Kind = body.Kind, StartToken = body.StartToken, EndToken = body.EndToken, Children = body.Children[1 .. len(body.Children)]
        }
        string name = "_"
        if (Writer.CountName(rest, key.Name) > 0) {
            name = Names.Local(key.Name)
        }
        @Line("for " .: name .: ", " .: Names.Local(first.Name) .: " in " .: map.Code .: " do")
        @Open()
        @Declare(key.Name, type)
        @Declare(first.Name, held)
        @Loop(rest)
        @Close()
        @Line("end")
        return true
    }

    << O laço muda o tamanho da lista que percorre? O push só conta na própria
    << lista: juntar noutra é o uso comum.
    bool Resizes(Ast.Node node, Ast.Node list) {
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression and len(node.Children) > 1) {
            string name = node.Children[0].Name
            if (name == "push") {
                return Writer.SamePlace(node.Children[1], list)
            }
            if (name == "pop" or name == "insert" or name == "remove") {
                return Types.Base(Types.Strip(@TypeOf(node.Children[1]))) != "dictionary"
            }
        }
        for (Ast.Node child in node.Children) {
            if (@Resizes(child, list)) {
                return true
            }
        }
        return false
    }

    << Como declarar uma variável: o `const` do Luau também não deixa reatribuir.
    string Word(Ast.Node node) {
        if (node.IsConst) {
            return "const "
        }
        return "local "
    }

    void MarkPositive(string name, bool positive) {
        if (positive and len(@Scopes) > 0) {
            @Scopes[len(@Scopes) - 1]["positive:" .: name] = "sim"
        }
    }

    << `number x = -a`: quem escrever o `x` tira o sinal do zero.
    void MarkZeroSign(string name, bool signed) {
        if (signed and len(@Scopes) > 0) {
            @Scopes[len(@Scopes) - 1]["zero:" .: name] = "sim"
        }
    }

    void Variable(Ast.Node node) {
        string type = @Qualify(node.TypeName, @Unit)
        string code = ""
        bool positive = false
        bool signed = false
        if (@IsNewInstance(node)) {
            string made = @ScopeType(node.Children[0].Children[0])
            @NewInstance(node.Children[0], @Word(node), Names.Local(node.Name), made)
            @Declare(node.Name, made)
            return
        }
        if (type != "" and @TreeFor(node) >= 0) {
            @Declare(node.Name, type)
            @Line("local " .: Names.Local(node.Name) .: ": " .: @TypeText(type))
            @AfterTree(node, Names.Local(node.Name), type)
            return
        }
        if (len(node.Children) > 0) {
            Writer.Ex raw = @Expression(node.Children[0], type)
            @CheckAssigned(node, "'" .: node.Name .: "'", type, raw.Type)
            @CheckAnswer(node.Children[0], type, raw.Type)
            Writer.Ex value = @Convert(raw, type)
            code = value.Code
            << Quem nasce sem sinal e nunca muda segue assim.
            positive = value.Positive and Types.IsInt(value.Type) and not find(@Mutated, node.Name)
            signed = value.HasZeroSign and Types.IsInt(value.Type) and not find(@Mutated, node.Name)
            if (type == "") {
                type = value.Type
                << `auto` guarda o tipo, mas não o escreve.
                @Declare(node.Name, type)
                @MarkPositive(node.Name, positive)
                @MarkZeroSign(node.Name, signed)
                @Line(@Word(node) .: Names.Local(node.Name) .: " = " .: code)
                return
            }
        } else {
            code = @ZeroValue(type)
        }
        @Declare(node.Name, type)
        @MarkPositive(node.Name, positive)
        @MarkZeroSign(node.Name, signed)
        string annotated = @Word(node) .: Names.Local(node.Name) .: ": " .: @TypeText(type)
        if (code == "nil" and not node.IsConst) {
            if (not Types.IsOptional(type) and type != "") {
                << Sem valor ainda: a CL++ garante que ela recebe um antes do uso.
                @Line(annotated)
                return
            }
        }
        @Line(annotated .: " = " .: code)
    }

    << `View view = View { Screen = ScreenGui { ... } }`: a árvore que dá para
    << criar antes do valor (o token dela), ou -1.
    number TreeFor(Ast.Node node) {
        if (len(node.Children) == 0 or node.IsConst) {
            return -1
        }
        dictionary<string, bool> used = {}
        @CollectNames(node.Children[0], used)
        if (find(used, node.Name)) {
            << `x = F(x)`: o `x` de dentro é outro, de fora do bloco.
            return -1
        }
        return @TreeIn(node.Children[0])
    }

    << O valor de uma variável já declarada, com a árvore dele num bloco só dela.
    void AfterTree(Ast.Node node, string name, string type) {
        number hoist = @Hoist
        string hoisted = @Hoisted
        @Hoist = @TreeFor(node)
        @Hoisted = ""
        @Line("do")
        @Indent += 1
        Writer.Ex value = @Expression(node.Children[0], type)
        @CheckAssigned(node, "'" .: node.Name .: "'", type, value.Type)
        @Line(name .: " = " .: @Convert(value, type).Code)
        @Indent -= 1
        @Line("end")
        @Hoist = hoist
        @Hoisted = hoisted
    }

    bool IsNewInstance(Ast.Node node) {
        return len(node.Children) > 0 and node.Children[0].Kind == Ast.NodeKind::ObjectConstruction and @RobloxName(@ScopeType(node.Children[0].Children[0])) != ""
    }

    << Uma expressão usada como comando. Uma árvore nela é criada antes, num
    << bloco, para as variáveis dela não sobrarem no resto da função.
    void Effect(Ast.Node node) {
        number tree = @TreeIn(node)
        if (tree < 0) {
            @EffectLine(node)
            return
        }
        bool scoped = not @IsTail
        if (scoped) {
            @Line("do")
            @Indent += 1
        }
        if (@IsTree(node)) {
            @BuildTree(node, @ScopeType(node.Children[0]))
        } else {
            number hoist = @Hoist
            string hoisted = @Hoisted
            @Hoist = tree
            @Hoisted = ""
            @EffectLine(node)
            @Hoist = hoist
            @Hoisted = hoisted
        }
        if (scoped) {
            @Indent -= 1
            @Line("end")
        }
    }

    void EffectLine(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::Assignment) {
            @Assign(node)
            return
        }
        if (node.Kind == Ast.NodeKind::UnaryExpression and node.TypeName == "postfix") {
            @Line(@StepCode(node))
            return
        }
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression and node.Children[0].Name == "unfreeze") {
            << O Luau não descongela: o nome passa a guardar uma cópia.
            Ast.Node place = node.Children[1]
            @Line(@Store(place, @Runtime("clone") .: "(" .: @Expression(place, "").Code .: ")"))
            return
        }
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Name == "push" and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression and len(node.Children) > 3) {
            << push(lista, a, b): um comando para cada valor.
            for (Ast.Node item in node.Children[2 .. len(node.Children)]) {
                @Effect(Ast.Node {
                    Kind = node.Kind, StartToken = node.StartToken, EndToken = node.EndToken,
                    Children = array<Ast.Node>({ node.Children[0], node.Children[1], item })
                })
            }
            return
        }
        if (node.Kind == Ast.NodeKind::ObjectConstruction and @LooseInstance(node)) {
            return
        }
        Writer.Ex value = @Expression(node, "")
        if (@Discarded(node, value)) {
            return
        }
        if (node.Kind == Ast.NodeKind::CallExpression and value.Prec == Writer.P_PREFIX and Text.endsWith(value.Code, ")") and not Text.startsWith(value.Code, "(table.find")) {
            @Line(value.Code)
        } else {
            @Line("const _ = " .: value.Code)
        }
    }

    << Um nome que ninguém usa aqui: `part`, `part2`, `part3`...
    string FreeName(string base, dictionary<string, bool> used) {
        string name = base
        number turn = 1
        while (Names.Local(name) != name or @IsLocal(name) or find(used, name) or find(@Loose, name) or find(@Unit.Globals, name) or find(@Unit.Functions, name) or find(@Unit.Links, name) or find(@Unit.Roblox, name) or find(@Unit.Natives, name)) {
            turn += 1
            name = base .: turn
        }
        return name
    }

    << `UICorner { ... }` sozinho: um nome tirado da classe, uma linha por
    << propriedade.
    bool LooseInstance(Ast.Node node) {
        string type = @ScopeType(node.Children[0])
        if (@RobloxName(type) == "") {
            return false
        }
        dictionary<string, bool> used = {}
        @CollectNames(node, used)
        string name = @FreeName(Names.Variable(@RobloxName(type)), used)
        @NewInstance(node, "const ", name, type)
        if (len(@Scopes) == 0) {
            @Loose[name] = true
        }
        @Declare(name, type)
        return true
    }

    << `remove` e `pop` sem usar a resposta: o jeito direto do Luau.
    bool Discarded(Ast.Node node, Writer.Ex value) {
        if (@Settings.IsChecked or node.Kind != Ast.NodeKind::CallExpression or node.Children[0].Kind != Ast.NodeKind::IdentifierExpression) {
            return false
        }
        if (Text.startsWith(value.Code, "Clpp.removeKey(")) {
            Writer.Ex map = @Expression(node.Children[1], "")
            @Line(@Wrap(map, Writer.P_PREFIX) .: "[" .: @Expression(node.Children[2], "").Code .: "] = nil")
            return true
        }
        bool pops = Text.startsWith(value.Code, "Clpp.pop(")
        if (not pops and not Text.startsWith(value.Code, "Clpp.remove(")) {
            return false
        }
        string type = @TypeOf(node.Children[1])
        if (Types.Base(Types.Strip(type)) != "array" or @IsOpen(type) or @PackKind(type) != "") {
            return false
        }
        string list = @Expression(node.Children[1], "").Code
        if (pops) {
            @Line("table.remove(" .: list .: ")")
        } else {
            string at = @Shifted(node.Children[2], 1)
            if (Text.startsWith(at, "(table.find(") and Text.endsWith(at, " or 0)")) {
                at = at[1 .. len(at) - 1]
            }
            @Line("table.remove(" .: list .: ", " .: at .: ")")
        }
        return true
    }

    string StepCode(Ast.Node node) {
        @CheckChanged(node.Children[0])
        string sign = "+="
        if (node.Name == "--") {
            sign = "-="
        }
        string place = @Expression(node.Children[0], "").Code
        string type = @TypeOf(node.Children[0])
        @CheckOperand(node, sign[0 .. 1], type)
        Ast.Node target = node.Children[0]
        if (target.Name == "[]" and find(array<string>("", "optional"), @PackKind(@TypeOf(target.Children[0]))) < 0) {
            return @Store(target, place .: " " .: sign[0 .. 1] .: " 1")
        }
        place = @PlaceCode(target)
        if (Types.IsSized(type)) {
            return place .: " = " .: @Runtime(type) .: "(" .: place .: " " .: sign[0 .. 1] .: " 1)"
        }
        return place .: " " .: sign .: " 1"
    }

    string PlaceCode(Ast.Node place) {
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name == "[]") {
            return @Place(place)
        }
        return @Expression(place, "").Code
    }

    << `part.Mass = 1` e `part.Mass++`: a Roblox deixa?
    void CheckChanged(Ast.Node place) {
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name != "[]") {
            string owner = @TypeOf(place.Children[0])
            if (@RobloxName(owner) != "") {
                @CheckWritable(place, owner)
            }
        }
    }

    void Assign(Ast.Node node) {
        Ast.Node place = node.Children[0]
        string type = @TypeOf(place)
        @CheckChanged(place)
        if (place.Kind == Ast.NodeKind::IdentifierExpression and find(@Unit.Globals, place.Name) and not @IsLocal(place.Name)) {
            type = @GlobalType(@Unit, place.Name)
        }
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name == "[]") {
            string owner = @TypeOf(place.Children[0])
            @CheckIndexed(place, owner)
            if (Types.Strip(owner) == "string") {
                @Error(place, "um texto não muda por dentro: monte outro com .:")
            }
        }
        bool packed = place.Name == "[]" and place.Kind == Ast.NodeKind::MemberExpression and find(array<string>("", "optional"), @PackKind(@TypeOf(place.Children[0]))) < 0
        if (packed) {
            if (node.Name == "=" and @CopyRecord(place, node.Children[1])) {
                return
            }
            << Guardar no buffer já dá a volta: não precisa converter antes.
            Writer.Ex value = @Expression(node.Children[1], type)
            if (node.Name != "=") {
                value = @Operate(node.Name[0 .. len(node.Name) - 1], @Expression(place, ""), value, @IsPositiveLiteral(node.Children[1]))
            }
            @Line(@Store(place, value.Code))
            return
        }
        if (node.Name == "=") {
            Writer.Ex raw = @Expression(node.Children[1], type)
            if (place.Kind == Ast.NodeKind::MemberExpression and place.Name != "[]" and @RobloxName(@TypeOf(place.Children[0])) != "") {
                @CheckValue(place, @RobloxName(@TypeOf(place.Children[0])) .: "." .: place.Name, type, raw.Type)
            } else {
                @CheckAssigned(place, "'" .: place.Name .: "'", type, raw.Type)
            }
            if (place.Name == "[]" and Types.Base(Types.Strip(@TypeOf(place.Children[0]))) == "dictionary") {
                @CheckHeld(place, @TypeOf(place.Children[0]), raw.Type)
            }
            @CheckAnswer(node.Children[1], type, raw.Type)
            string code = @Convert(raw, type).Code
            @Line(@Store(place, code))
            return
        }
        string op = node.Name[0 .. len(node.Name) - 1]
        string target = @PlaceCode(place)
        Writer.Ex value = @Expression(node.Children[1], type)
        if (op != ".:") {
            @CheckOperand(place, op, type)
            @CheckOperand(place, op, value.Type)
        }
        if (op == ".:") {
            Writer.Ex text = @TextOf(value, true)
            if (type == "string") {
                @Line(target .: " ..= " .: text.Code)
                return
            }
        }
        if (Types.IsSized(type)) {
            Writer.Ex before = Writer.Ex { Code = target, Prec = Writer.P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
            @Line(target .: " = " .: @Convert(@Operate(op, before, value, @IsPositiveLiteral(node.Children[1])), type).Code)
            return
        }
        if (op == "+" or op == "-" or op == "*" or (op == "/" and not (Types.IsInt(type) and Types.IsInt(value.Type)))) {
            @Line(target .: " " .: op .: "= " .: value.Code)
            return
        }
        Writer.Ex current = Writer.Ex { Code = target, Prec = Writer.P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
        @Line(target .: " = " .: @Operate(op, current, value, @IsPositiveLiteral(node.Children[1])).Code)
    }

    << `nodes[a] = nodes[b]`, de registro para registro: copia os bytes, sem
    << montar o value def no caminho.
    bool CopyRecord(Ast.Node place, Ast.Node value) {
        string type = Types.Strip(@TypeOf(place.Children[0]))
        if (@Settings.IsChecked or @PackKind(type) != "record" or value.Kind != Ast.NodeKind::MemberExpression or value.Name != "[]") {
            return false
        }
        if (Types.Strip(@TypeOf(value.Children[0])) != type or @TypeOf(value) != Types.Arg(type, 0)) {
            return false
        }
        number size = @RecordSize(Types.Arg(type, 0))
        array<string> sides = {}
        for (Ast.Node side in array<Ast.Node>(place, value)) {
            push(sides, @Wrap(@Expression(side.Children[0], ""), Writer.P_PREFIX) .: ".data, " .: @Offset(side.Children[1], size, 0))
        }
        @Line("buffer.copy(" .: Text.join(sides, ", ") .: ", " .: size .: ")")
        return true
    }

    << `a = b = 1` ou `f(x = 2)`: a atribuição como valor.
    Writer.Ex AssignedValue(Ast.Node node) {
        array<string> saved = @Lines
        @Lines = {}
        @Indent += 1
        @Assign(node)
        Writer.Ex place = @Expression(node.Children[0], "")
        string body = Text.join(@Lines, "\n") .: "\n" .: @Tabs() .: "return " .: place.Code .: "\n"
        @Indent -= 1
        @Lines = saved
        return @Make("(function()\n" .: body .: @Tabs() .: "end)()", Writer.P_PREFIX, place.Type)
    }

    << ------------------------------------------------------------ saltos

    void Return(Ast.Node node) {
        string code = ""
        if (len(node.Children) > 0) {
            number hoist = @Hoist
            string hoisted = @Hoisted
            @Hoist = @TreeIn(node.Children[0])
            @Hoisted = ""
            Writer.Ex value = @Fit(node.Children[0], @ReturnType)
            @Hoist = hoist
            @Hoisted = hoisted
            @CheckAssigned(node, "a resposta", @ReturnType, value.Type)
            @CheckAnswer(node.Children[0], @ReturnType, value.Type)
            code = value.Code
            @SeenReturn = value.Type
        } else if (@ReturnType != "" and not Types.IsOptional(@ReturnType) and find(array<string>("void", "any", "auto", "null"), @ReturnType) < 0) {
            @Error(node, "return precisa de um valor: a função devolve " .: @Shown(@ReturnType))
        }
        if (len(@Protections) > 0) {
            @Protections[len(@Protections) - 1].UsesReturn = true
            if (code == "") {
                @Line("return \"return\"")
            } else {
                @Line("return \"return\", " .: code)
            }
            return
        }
        if (code == "") {
            @Line("return")
        } else {
            @Line("return " .: code)
        }
    }

    void Jump(Ast.Node node) {
        string word = "break"
        if (node.Kind == Ast.NodeKind::ContinueStatement) {
            word = "continue"
        }
        if (len(@Protections) > 0 and @Protections[len(@Protections) - 1].Loops == 0) {
            Writer.Protection last = @Protections[len(@Protections) - 1]
            if (word == "break") {
                last.UsesBreak = true
            } else {
                last.UsesContinue = true
            }
            @Line("return \"" .: word .: "\"")
            return
        }
        @Line(word)
    }

    << `local _ok, _result = pcall(function() ... end)`; devolve os saltos que
    << o trecho usou.
    Writer.Protection Protect(array<Ast.Node> nodes) {
        Writer.Protection protection = Writer.Protection {}
        @Attempts += 1
        if (@Attempts > 1) {
            protection.Suffix = "" .: @Attempts
        }
        string mark = protection.Suffix
        push(@Protections, protection)
        array<string> saved = @Lines
        @Lines = {}
        @Indent += 1
        @Statements(nodes)
        bool jumps = protection.UsesReturn or protection.UsesBreak or protection.UsesContinue
        Ast.Node block = Ast.Node { Kind = Ast.NodeKind::Block, Children = nodes }
        if (jumps and not @Ends(block)) {
            @Line("return nil")
        }
        @Indent -= 1
        array<string> body = @Lines
        @Lines = saved
        pop(@Protections)
        string names = "_ok" .: mark .: ", _result" .: mark
        string head = "function()"
        if (protection.UsesReturn and @ReturnType != "void") {
            names = names .: ", _value" .: mark
        }
        if (jumps) {
            head = "function(): ...any"
        }
        @Line("const " .: names .: " = pcall(" .: head)
        for (string line in body) {
            push(@Lines, line)
        }
        @Line("end)")
        return protection
    }

    << Depois do pcall: repete o return, break ou continue do trecho.
    void Replay(Writer.Protection protection, bool open) {
        bool started = open
        for (string word in { "return", "break", "continue" }) {
            bool used = protection.UsesReturn
            if (word == "break") {
                used = protection.UsesBreak
            } else if (word == "continue") {
                used = protection.UsesContinue
            }
            if (not used) {
                continue
            }
            if (started) {
                @Line("elseif _result" .: protection.Suffix .: " == \"" .: word .: "\" then")
            } else {
                @Line("if _result" .: protection.Suffix .: " == \"" .: word .: "\" then")
            }
            started = true
            @Indent += 1
            @ReplayWord(word, "_value" .: protection.Suffix)
            @Indent -= 1
        }
        if (started) {
            @Line("end")
        }
    }

    void ReplayWord(string word, string value) {
        if (len(@Protections) > 0) {
            Writer.Protection outer = @Protections[len(@Protections) - 1]
            if (word == "return") {
                outer.UsesReturn = true
                if (@ReturnType == "void") {
                    @Line("return \"return\"")
                } else {
                    @Line("return \"return\", " .: value)
                }
                return
            }
            if (outer.Loops == 0) {
                if (word == "break") {
                    outer.UsesBreak = true
                } else {
                    outer.UsesContinue = true
                }
                @Line("return \"" .: word .: "\"")
                return
            }
        }
        if (word == "return" and @ReturnType != "void") {
            @Line("return " .: value)
        } else {
            @Line(word)
        }
    }

    void Defer(Ast.Node node, array<Ast.Node> rest) {
        Writer.Protection protection = @Protect(rest)
        Ast.Node body = node.Children[0]
        if (body.Kind == Ast.NodeKind::Block) {
            @Line("do")
            @Block(body)
            @Line("end")
        } else {
            @Statement(body)
        }
        if (@Ends(body)) {
            return
        }
        @Line("if not _ok" .: protection.Suffix .: " then")
        @Indent += 1
        @Line("error(_result" .: protection.Suffix .: ", 0)")
        @Indent -= 1
        @Replay(protection, true)
    }

    void Try(Ast.Node node) {
        << Em um bloco próprio: dois try seguidos não repetem `local _ok`.
        @Line("do")
        @Indent += 1
        Writer.Protection protection = @Protect(node.Children[0].Children)
        string caughtValue = "_result" .: protection.Suffix
        @Line("if not _ok" .: protection.Suffix .: " then")
        @Indent += 1
        bool typed = false
        bool caught = false
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node clause = node.Children[i]
            @Open()
            if (clause.TypeName != "" and clause.TypeName != "any") {
                string type = @Qualify(clause.TypeName, @Unit)
                string word = "if "
                if (typed) {
                    word = "elseif "
                }
                @Line(word .: @Runtime("isDef") .: "(" .: caughtValue .: ", " .: @Reference(type) .: ") then")
                @Indent += 1
                if (clause.Name != "") {
                    @Declare(clause.Name, type)
                    @Line("local " .: Names.Local(clause.Name) .: ": " .: @TypeText(type) .: " = " .: caughtValue)
                }
                @Statements(clause.Children[0].Children)
                @Indent -= 1
                typed = true
            } else {
                caught = true
                if (typed) {
                    @Line("else")
                    @Indent += 1
                }
                if (clause.Name != "" and clause.TypeName == "any") {
                    << O erro como ele é: um def continua um def.
                    @Declare(clause.Name, "any")
                    @Line("local " .: Names.Local(clause.Name) .: ": any = " .: caughtValue)
                } else if (clause.Name != "") {
                    @Declare(clause.Name, "string")
                    @Line("local " .: Names.Local(clause.Name) .: " = " .: @Runtime("message") .: "(" .: caughtValue .: ")")
                }
                @Statements(clause.Children[0].Children)
                if (typed) {
                    @Indent -= 1
                }
            }
            @Close()
            i += 1
        }
        if (typed) {
            if (not caught) {
                @Line("else")
                @Indent += 1
                @Line("error(" .: caughtValue .: ", 0)")
                @Indent -= 1
            }
            @Line("end")
        }
        @Indent -= 1
        @Replay(protection, true)
        @Indent -= 1
        @Line("end")
    }

    << ------------------------------------------------------------ match

    array<Writer.Field> VariantFields(string type, string name) {
        array<Writer.Field> fields = {}
        optional<Ast.Node> node = @EnumOf(type)
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (node != null and unit != null) {
            for (Ast.Node member in node.Children) {
                if (member.Name == name) {
                    for (Ast.Node field in member.Children) {
                        push(fields, Writer.Field { Name = field.Name, Type = @Qualify(field.TypeName, unit), Unit = unit.Id, Node = field })
                    }
                }
            }
        }
        return fields
    }

    << Cobre todos os casos: tem `_`, ou todas as variantes do enum (e o null,
    << quando ele pode vir). Quem pergunta depois do match recebe a resposta que
    << ele teve: o que já foi provado sobre o valor só vale lá dentro.
    bool IsTotal(Ast.Node node) {
        if (find(@Totals, node.StartToken)) {
            return @Totals[node.StartToken]
        }
        Ast.Node subject = node.Children[0]
        bool open = Types.IsOptional(@TypeOf(subject)) and not (subject.Kind == Ast.NodeKind::MemberExpression and @IsProved(subject))
        dictionary<string, bool> seen = {}
        string type = ""
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node arm = node.Children[i]
            number p = 0
            while (p < len(arm.Children) - 1) {
                Ast.Node pattern = arm.Children[p]
                if (pattern.Kind == Ast.NodeKind::CallExpression) {
                    pattern = pattern.Children[0]
                }
                if (pattern.Value == "wildcard") {
                    return true
                }
                if (pattern.Kind == Ast.NodeKind::LiteralExpression and pattern.Value == "null") {
                    open = false
                }
                if (pattern.Kind == Ast.NodeKind::ScopeExpression) {
                    type = @ScopeType(pattern.Children[0])
                    seen[pattern.Name] = true
                }
                p += 1
            }
            i += 1
        }
        optional<Ast.Node> known = @EnumOf(type)
        if (known == null or open) {
            return false
        }
        for (Ast.Node member in known.Children) {
            if (not find(seen, member.Name)) {
                return false
            }
        }
        return true
    }

    void Match(Ast.Node node) {
        Writer.Ex subject = @Expression(node.Children[0], "")
        bool simple = node.Children[0].Kind == Ast.NodeKind::IdentifierExpression or node.Children[0].Kind == Ast.NodeKind::ThisExpression
        << No fim de um bloco, o `_subject` não atrapalha ninguém: sem `do`.
        bool wrapped = not simple and not @IsTail
        if (not simple) {
            if (wrapped) {
                @Line("do")
                @Indent += 1
            }
            string name = @FreeName("_subject", dictionary<string, bool>())
            @Line("const " .: name .: " = " .: subject.Code)
            subject = @Make(name, Writer.P_PREFIX, subject.Type)
        }
        bool total = @IsTotal(node)
        @Totals[node.StartToken] = total
        << Depois do caso do null, o valor existe.
        bool present = false
        bool started = false
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node arm = node.Children[i]
            @AtNode(arm)
            array<string> tests = {}
            bool wildcard = false
            array<string> binds = {}
            @Open()
            if (not simple) {
                << Para um match de dentro escolher outro nome.
                @Declare(subject.Code, subject.Type)
            }
            number p = 0
            while (p < len(arm.Children) - 1) {
                Ast.Node pattern = arm.Children[p]
                Ast.Node scope = pattern
                if (pattern.Kind == Ast.NodeKind::CallExpression) {
                    scope = pattern.Children[0]
                }
                if (pattern.Value == "wildcard") {
                    wildcard = true
                } else if (scope.Kind == Ast.NodeKind::ScopeExpression) {
                    string type = @ScopeType(scope.Children[0])
                    string given = Types.Strip(subject.Type)
                    if (given != "" and given != type and (Text.contains(given, "$") or (Types.IsBuiltIn(given) and given != "any"))) {
                        @Error(scope, "o match é sobre " .: @Shown(given) .: ", não " .: @Shown(type))
                    } else if (@EnumOf(type) != null) {
                        @CheckVariant(scope, type)
                    }
                    if (Text.startsWith(type, "rbx$")) {
                        push(tests, subject.Code .: " == " .: @Variant(scope).Code)
                    } else if (Types.IsOptional(subject.Type) and not present) {
                        push(tests, subject.Code .: " and " .: subject.Code .: ".kind == \"" .: scope.Name .: "\"")
                    } else {
                        push(tests, subject.Code .: ".kind == \"" .: scope.Name .: "\"")
                    }
                    if (pattern.Kind == Ast.NodeKind::CallExpression) {
                        array<Writer.Field> fields = @VariantFields(type, scope.Name)
                        number f = 0
                        while (f < len(fields) and f + 1 < len(pattern.Children)) {
                            Ast.Node bound = pattern.Children[f + 1]
                            if (bound.Kind == Ast.NodeKind::IdentifierExpression and bound.Name != "_") {
                                @Declare(bound.Name, fields[f].Type)
                                push(binds, "local " .: Names.Local(bound.Name) .: " = " .: subject.Code .: "." .: Names.Member(fields[f].Name))
                            }
                            f += 1
                        }
                    }
                } else {
                    push(tests, subject.Code .: " == " .: @Wrap(@Expression(pattern, subject.Type), Writer.P_COMPARE + 1))
                    present = present or (pattern.Kind == Ast.NodeKind::LiteralExpression and pattern.Value == "null")
                }
                p += 1
            }
            bool last = wildcard or (total and i == len(node.Children) - 1)
            Ast.Node result = arm.Children[len(arm.Children) - 1]
            if (last and started and result.Kind == Ast.NodeKind::Block and len(result.Children) == 0) {
                << `_ => {}` só diz que o resto não faz nada.
                @Close()
                break
            }
            if (last and started) {
                @Line("else")
            } else if (last) {
                @Line("do")
            } else if (started) {
                @Line("elseif " .: Text.join(tests, " or ") .: " then")
            } else {
                @Line("if " .: Text.join(tests, " or ") .: " then")
            }
            started = true
            @Indent += 1
            for (string bind in binds) {
                @Line(bind)
            }
            @Indent -= 1
            @Block(arm.Children[len(arm.Children) - 1])
            @Close()
            if (last) {
                break
            }
            i += 1
        }
        if (started) {
            @Line("end")
        }
        if (wrapped) {
            @Indent -= 1
            @Line("end")
        }
    }
}
