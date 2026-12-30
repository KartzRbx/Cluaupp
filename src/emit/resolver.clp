<< De nomes a tipos: os da CL++, os de outros arquivos e os do Roblox.
!as Resolver

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api
link "../target/uses.clp" as Uses
link "./types.clp" as Types
link "./names.clp" as Names
link "./writer.clp" as Writer

export abstract def Resolver:Writer.Writer {

    << ------------------------------------------------------------ de cima
    << Escritos numa camada de cima, usados já aqui.

    void CheckHandler(Ast.Node node, string event, array<string> sent, string handler) {
        report("CheckHandler: escrito em expressions.clp")
    }

    void CollectMutated(Ast.Node node, dictionary<string, bool> names) {
        report("CollectMutated: escrito em statements.clp")
    }

    Writer.Ex Condition(Ast.Node node) {
        report("Condition: escrito em expressions.clp")
    }

    Writer.Ex Expression(Ast.Node node, string wanted) {
        report("Expression: escrito em expressions.clp")
    }

    Writer.Ex Fit(Ast.Node node, string wanted) {
        report("Fit: escrito em buffers.clp")
    }

    bool IsPure(Ast.Node node) {
        report("IsPure: escrito em objects.clp")
    }

    bool IsTaken(string name) {
        report("IsTaken: escrito em objects.clp")
    }

    void Narrow(Ast.Node node, bool holds) {
        report("Narrow: escrito em statements.clp")
    }

    string Negated(Ast.Node node) {
        report("Negated: escrito em expressions.clp")
    }

    string PackKind(string type) {
        report("PackKind: escrito em buffers.clp")
    }

    string ScopeType(Ast.Node owner) {
        report("ScopeType: escrito em expressions.clp")
    }

    string Shown(string type) {
        report("Shown: escrito em calls.clp")
    }

    string Table(array<string> codes) {
        report("Table: escrito em expressions.clp")
    }

    << ------------------------------------------------------------ tipos

    << Um nome escrito em `unit` -> o mesmo tipo visto de qualquer arquivo.
    string Qualify(string written, Frontend.Unit unit) {
        if (written == "" or written == "auto") {
            return ""
        }
        if (Text.startsWith(written, "typeof:")) {
            array<string> path = Text.split(written[7 .. len(written)], ".")
            string current = @NameType(path[0])
            number i = 1
            while (i < len(path)) {
                current = @Member(current, path[i]).Type
                i += 1
            }
            return current
        }
        dictionary<string, string> names = { ["auto"] = "any" }
        string word = ""
        for (string c in Text.chars(written .: " ")) {
            if (c == "<" or c == ">" or c == "," or c == " " or c == "|") {
                if (word != "" and not Types.IsBuiltIn(word)) {
                    names[word] = @QualifyName(word, unit)
                }
                word = ""
            } else {
                word = word .: c
            }
        }
        return @Resolve(Types.Substitute(written, names))
    }

    string QualifyName(string name, Frontend.Unit unit) {
        if (Text.contains(name, "$")) {
            return name
        }
        number dot = Text.indexOf(name, ".")
        if (dot > 0) {
            string alias = name[0 .. dot]
            if (alias == "Enum" and find(@Api.Enums, name[dot + 1 .. len(name)])) {
                return "rbx$" .: name
            }
            if (find(unit.LuauLinks, alias)) {
                return "any"
            }
            if (find(unit.Links, alias)) {
                return unit.Links[alias] .: "$" .: name[dot + 1 .. len(name)]
            }
            return name
        }
        if (find(unit.Defs, name) or find(unit.Enums, name) or find(unit.Aliases, name)) {
            return unit.Id .: "$" .: name
        }
        if (@Api.Has(name)) {
            return "rbx$" .: name
        }
        return name
    }

    << ------------------------------------------------------------ Roblox

    << `Part`, de `rbx$Part`; "" quando o tipo não é da Roblox.
    string RobloxName(string type) {
        string plain = Types.Strip(type)
        if (Text.startsWith(plain, "rbx$")) {
            return plain[4 .. len(plain)]
        }
        return ""
    }

    << Uma classe (Part), e não um tipo de dado (Vector3) nem um enum.
    bool IsInstance(string type) {
        optional<Api.Class> known = @Api.Get(@RobloxName(type))
        return known != null and known.Kind == "class"
    }

    << Um tipo do índice da API visto pelo emissor: Part -> rbx$Part.
    string ApiType(string written) {
        dictionary<string, string> names = {}
        string word = ""
        for (string c in Text.chars(written .: " ")) {
            if (c == "<" or c == ">" or c == "," or c == " ") {
                if (word != "" and not Types.IsBuiltIn(word)) {
                    names[word] = "any"
                    if (word == "RBXScriptSignal") {
                        << GetPropertyChangedSignal: um evento que não entrega nada.
                        names[word] = "signal<>"
                    } else if (@Api.Has(word) or (Text.startsWith(word, "Enum.") and find(@Api.Enums, word[5 .. len(word)]))) {
                        names[word] = "rbx$" .: word
                    } else if (word == "RBXScriptSignal") {
                        << GetPropertyChangedSignal e GetAttributeChangedSignal.
                        names[word] = "signal"
                    }
                }
                word = ""
            } else {
                word = word .: c
            }
        }
        return Types.Substitute(written, names)
    }

    array<string> ApiTypes(array<string> written) {
        array<string> types = {}
        for (string type in written) {
            push(types, @ApiType(type))
        }
        return types
    }

    Writer.Found ApiMember(string type, string name) {
        if (Types.Base(type) == "signal" or @RobloxName(type) == "RBXScriptSignal") {
            return @SignalMember(type, name)
        }
        optional<Api.Member> member = @Api.Find(@RobloxName(type), name)
        if (member == null) {
            return Writer.Found { Kind = "" }
        }
        if (member.Kind == "event") {
            return Writer.Found { Kind = "field", Type = "signal<" .: Text.join(@ApiTypes(member.Params), ",") .: ">" }
        }
        if (member.Type == "RBXScriptSignal") {
            << part.GetPropertyChangedSignal("Position"): um evento como os outros.
            return Writer.Found { Kind = "method", Type = "signal<" .: @SignalSends(name) .: ">", Params = @ApiTypes(member.Params) }
        }
        string kind = "field"
        if (member.Kind == "method") {
            kind = "method"
        }
        Writer.Found found = Writer.Found { Kind = kind, Type = @ApiType(member.Type), Params = @ApiTypes(member.Params) }
        if (kind == "method") {
            found.Forms = @FormsOf(member)
        }
        return found
    }

    << O que entrega o evento que um método devolve. O dump não conta: `any`, no
    << que não se sabe, aceita qualquer função.
    string SignalSends(string method) {
        match (method) {
            "GetPropertyChangedSignal", "GetAttributeChangedSignal" => return ""
            "GetInstanceAddedSignal", "GetInstanceRemovedSignal" => return "rbx$Instance"
            "GetMarkerReachedSignal" => return "string"
            _ => return "any"
        }
    }

    array<string> FormsOf(Api.Member member) {
        if (len(member.Forms) > 0) {
            return member.Forms
        }
        << O dump escreve `...` e "qualquer valor" do mesmo jeito: `any`. No fim
        << da lista, os dois podem faltar.
        string form = ""
        bool ending = true
        number i = len(member.Params) - 1
        while (i >= 0) {
            string type = member.Params[i]
            if (type != "any" and not Types.IsOptional(type)) {
                ending = false
            }
            if (type == "any" and i == len(member.Params) - 1) {
                type = "any..."
            } else if (type == "any" and ending) {
                type = "optional<any>"
            }
            form = Text.trim(type .: " " .: form)
            i -= 1
        }
        return array<string>(form)
    }

    << Um evento: signal<BasePart> tem Connect, Once, Wait...
    Writer.Found SignalMember(string type, string name) {
        array<string> given = Types.Args(type)
        match (name) {
            "Connect", "Once", "ConnectParallel" => {
                array<string> parts = {}
                for (string part in given) {
                    push(parts, part)
                }
                push(parts, "void")
                return Writer.Found { Kind = "method", Type = "rbx$RBXScriptConnection", Params = array<string>("func<" .: Text.join(parts, ",") .: ">") }
            }
            "Wait" => {
                string result = "void"
                if (len(given) > 0) {
                    result = given[0]
                }
                return Writer.Found { Kind = "method", Type = result }
            }
            _ => {}
        }
        return Writer.Found { Kind = "" }
    }

    << O membro existe, mas pode estar obsoleto ou só valer do outro lado.
    void CheckUse(Ast.Node node, string owner) {
        optional<Api.Member> member = @Api.Find(owner, node.Name)
        if (member == null) {
            return
        }
        if (member.IsOld) {
            @Warn(node, Uses.Old(owner .: "." .: node.Name, @Api.NewerOf(owner, member)))
        }
        if (Uses.IsElsewhere(member.Side, @Unit.Side)) {
            @Error(node, Uses.Elsewhere(owner .: "." .: node.Name, member.Side))
        }
    }

    << Confere se o membro existe antes de escrever o acesso.
    void CheckMember(Ast.Node node, string owner, Writer.Found found) {
        string name = @RobloxName(owner)
        if (found.Kind != "") {
            @CheckUse(node, name)
            return
        }
        string help = ""
        if (name == "") {
            string plain = Types.Strip(owner)
            string base = Types.Base(plain)
            match (base) {
                "signal" => name = "um evento"
                "string" => help = ": use as funções de @clpp.text"
                "array" => help = ": use len, push, pop... e as funções de @clpp.table"
                "dictionary" => help = ": use [\"" .: node.Name .: "\"]"
                "bool", "func", "void" => {}
                _ => {
                    if (@EnumOf(plain) != null) {
                        help = ": use match para ler os campos"
                    } else if (not Types.IsNumeric(base) and @DefOf(plain) == null) {
                        << Um T ou um tipo que não se sabe.
                        return
                    }
                }
            }
            if (name == "") {
                name = @Shown(plain)
            }
        }
        if (@IsInstance(owner)) {
            help = " (para um filho, use FindFirstChild ou WaitForChild)"
        }
        @Error(node, name .: " não tem '" .: node.Name .: "'" .: help)
    }

    << game, workspace, script, task e coroutine, quando o arquivo não tem nada com esse nome.
    optional<Writer.Ex> RobloxGlobal(string name) {
        if (not @Api.IsLoaded()) {
            return null
        }
        match (name) {
            "Game" => return @Make("game", Writer.P_PREFIX, "rbx$DataModel")
            "Workspace" => return @Make("workspace", Writer.P_PREFIX, "rbx$Workspace")
            "Script" => return @Make("script", Writer.P_PREFIX, "rbx$Instance")
            "Task" => return @Make("task", Writer.P_PREFIX, "rbx$task")
            "Coroutine" => return @Make("coroutine", Writer.P_PREFIX, "rbx$coroutine")
            _ => {}
        }
        return null
    }

    << O nome de um tipo de dado usado como valor: Vector3.zero, CFrame.Angles().
    optional<Api.Class> StaticOf(Ast.Node node) {
        if (node.Kind != Ast.NodeKind::IdentifierExpression or @IsLocal(node.Name) or find(@Unit.Globals, node.Name) or find(@Unit.Functions, node.Name)) {
            return null
        }
        string name = node.Name
        if (find(@Unit.Roblox, name)) {
            name = @Unit.Roblox[name]
        } else if (find(@Unit.Links, name) or find(@Unit.Natives, name)) {
            return null
        } else if (name == "Task" or name == "Coroutine") {
            << As bibliotecas do Luau: na CL++, com maiúscula, como o Game.
            if (find(@Unit.Defs, name) or find(@Unit.Enums, name)) {
                return null
            }
            name = Text.lower(name)
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null and known.Kind != "class") {
            return known
        }
        return null
    }

    << Só as classes que os scripts podem criar.
    bool CheckCreatable(Ast.Node node, string type) {
        optional<Api.Class> known = @Api.Get(@RobloxName(type))
        if (known == null or known.Kind != "class" or not known.IsCreatable) {
            @Error(node, @RobloxName(type) .: " não pode ser criado com { }")
            return false
        }
        return true
    }

    << O valor de uma propriedade; `Parent` separado, para ficar por último.
    Writer.Ex Property(Ast.Node field, string type) {
        Writer.Found found = @ApiMember(type, field.Name)
        if (found.Kind == "" and @IsInstance(type)) {
            Ast.Node value = field.Children[0]
            string help = ""
            if (value.Kind == Ast.NodeKind::ArrayLiteral or value.Kind == Ast.NodeKind::ObjectConstruction) {
                help = " (os filhos vão em Children = { ... })"
            }
            @Error(field, @RobloxName(type) .: " não tem '" .: field.Name .: "'" .: help)
        } else {
            @CheckMember(field, type, found)
        }
        @CheckWritable(field, type)
        Writer.Ex value = @Fit(field.Children[0], found.Type)
        @CheckValue(field, @RobloxName(type) .: "." .: field.Name, found.Type, value.Type)
        return value
    }

    << Um valor da Roblox que nunca serve ali: o checker da CL++ não conhece os
    << tipos dela. Na dúvida, fica calado.
    void CheckValue(Ast.Node node, string place, string wanted, string given) {
        string to = Types.Strip(wanted)
        string from = Types.Strip(given)
        if (to == from or @KindOf(to) == "" or @KindOf(from) == "") {
            return
        }
        bool fits = @KindOf(to) == @KindOf(from)
        if (fits and @KindOf(to) == "Roblox") {
            string target = @RobloxName(to)
            string actual = @RobloxName(from)
            fits = target == actual or @Api.IsA(actual, target) or @Api.IsA(target, actual)
        }
        if (not fits) {
            @Error(node, place .: " é " .: @Shown(to) .: ", veio " .: @Shown(from))
        }
    }

    << O grupo de um tipo, ou "" quando não dá para comparar.
    string KindOf(string type) {
        string base = Types.Base(type)
        if (Types.IsNumeric(base)) {
            return "number"
        }
        if (@RobloxName(type) != "") {
            return "Roblox"
        }
        if (@DefOf(type) != null) {
            return "def"
        }
        if (@EnumOf(type) != null) {
            return "enum " .: base
        }
        if (find(array<string>("string", "bool", "array", "dictionary", "func", "signal", "void"), base) >= 0) {
            return base
        }
        return ""
    }

    << Só quando a Roblox está no meio: o resto a CL++ já conferiu.
    void CheckAssigned(Ast.Node node, string place, string wanted, string given) {
        if (@RobloxName(wanted) != "" or @RobloxName(given) != "" or (@EnumOf(wanted) != null and @EnumOf(given) != null)) {
            @CheckValue(node, place, wanted, given)
        }
    }

    << `Player p = Players.GetPlayerFromCharacter(model)`: a resposta pode ser null.
    void CheckAnswer(Ast.Node value, string wanted, string given) {
        if (value.Kind != Ast.NodeKind::CallExpression or not Types.IsOptional(given) or @RobloxName(given) == "") {
            return
        }
        string name = value.Children[0].Name
        << O FindFirstChild já deu o erro dele.
        if (wanted == "" or wanted == "any" or Types.IsOptional(wanted) or name == "FindFirstChild" or name == "FindFirstAncestor") {
            return
        }
        @Error(value, name .: " pode ser null: use optional<" .: @RobloxName(given) .: ">")
    }

    << `model.FindFirstChildOfClass("Humanoid").Health`: idem, sem uma variável.
    void CheckMaybe(Ast.Node member, string owner) {
        Ast.Node value = member.Children[0]
        if (value.Kind == Ast.NodeKind::CallExpression and Types.IsOptional(owner) and @RobloxName(owner) != "") {
            string name = @RobloxName(owner)
            @Error(member, value.Children[0].Name .: " pode ser null: guarde numa optional<" .: name .: "> e compare com null antes de usar '" .: member.Name .: "'")
        }
    }

    void CheckWritable(Ast.Node node, string owner) {
        optional<Api.Member> member = @Api.Find(@RobloxName(owner), node.Name)
        if (member != null and (member.IsReadOnly or member.Kind == "event" or member.Kind == "method")) {
            @Error(node, @RobloxName(owner) .: "." .: node.Name .: " não pode ser mudado")
        }
    }

    << `Part p = Part { ... }`: uma linha por propriedade.
    void NewInstance(Ast.Node node, string word, string name, string type) {
        if (not @CheckCreatable(node, type)) {
            return
        }
        @Line(word .: name .: " = Instance.new(" .: Names.Quote(@RobloxName(type)) .: ")")
        @Properties(node, name, type)
    }

    void Properties(Ast.Node node, string name, string type) {
        dictionary<string, bool> names = @TreeNames
        bool huge = @IsHugeTree
        @TreeNames = { [name] = true }
        @IsHugeTree = @TreeSize(node) > Writer.MAX_FLAT
        @Fill(node, name, type, "", true)
        @TreeNames = names
        @IsHugeTree = huge
    }

    << Propriedades, filhos, eventos e, por último, o Parent: nada replica pela
    << metade. Com `scoped`, os filhos ficam num bloco só deles.
    void Fill(Ast.Node node, string name, string type, string given, bool scoped) {
        string parent = given
        number line = @At
        number parentLine = @At
        optional<Ast.Node> children = null
        array<Ast.Node> events = {}
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node field = node.Children[i]
            i += 1
            @AtNode(field)
            if (field.Name == "Children") {
                children = field.Children[0]
            } else if (@IsEvent(type, field.Name)) {
                push(events, field)
            } else if (field.Name == "Parent") {
                parent = @Property(field, type).Code
                parentLine = @At
            } else {
                @Line(name .: "." .: field.Name .: " = " .: @Property(field, type).Code)
            }
        }
        bool gap = false
        if (children != null) {
            @At = line
            number start = len(@Lines)
            if (scoped) {
                @Line("do")
                @Indent += 1
            }
            @IsFresh = scoped
            @IsShort = false
            @Child(children, name)
            @IsFresh = false
            @IsShort = false
            if (scoped) {
                @Indent -= 1
                @At = line
                @Line("end")
                @Unscope(start)
            } else {
                gap = true
            }
        }
        for (Ast.Node field in events) {
            @AtNode(field)
            if (gap) {
                @Line("")
                gap = false
            }
            @Line(name .: "." .: field.Name .: ":Connect(" .: @Handler(field, type) .: ")")
        }
        if (parent != "") {
            if (gap) {
                @Line("")
            }
            @At = parentLine
            @Line(name .: ".Parent = " .: parent)
        }
        @At = line
    }

    << O bloco `do` a partir da linha `start` só serve para guardar variáveis:
    << sem nenhuma, ficam as linhas de dentro.
    void Unscope(number start) {
        string inner = @Tabs() .: "\t"
        for (number i in start + 1 .. len(@Lines) - 1) {
            if (Text.startsWith(@Lines[i], inner .: "const ")) {
                return
            }
        }
        array<string> kept = @Lines[start + 1 .. len(@Lines) - 1]
        while (len(@Lines) > start) {
            pop(@Lines)
        }
        for (string line in kept) {
            array<string> parts = {}
            for (string part in Text.split(line, "\n")) {
                push(parts, Text.startsWith(part, "\t") ? part[1 .. len(part)] : part)
            }
            push(@Lines, Text.join(parts, "\n"))
        }
    }

    bool IsEvent(string type, string name) {
        optional<Api.Member> member = @Api.Find(@RobloxName(type), name)
        return member != null and member.Kind == "event"
    }

    << `Activated = func() { ... }`: a função, com os tipos que o Connect espera.
    string Handler(Ast.Node field, string type) {
        @CheckUse(field, @RobloxName(type))
        string event = @ApiMember(type, field.Name).Type
        Writer.Found connect = @SignalMember(event, "Connect")
        Writer.Ex handler = @Fit(field.Children[0], connect.Params[0])
        if (handler.Type != "" and Types.Base(handler.Type) != "func") {
            @Error(field, @RobloxName(type) .: "." .: field.Name .: " é um evento: dê uma função, como func() { ... }")
        }
        @CheckHandler(field, field.Name, Types.Args(event), handler.Type)
        return handler.Code
    }

    << Tem filhos ou eventos: é criada linha por linha, em qualquer lugar.
    bool IsTree(Ast.Node node) {
        if (node.Kind != Ast.NodeKind::ObjectConstruction) {
            return false
        }
        string type = @ScopeType(node.Children[0])
        if (not @IsInstance(type)) {
            return false
        }
        number i = 1
        while (i < len(node.Children)) {
            if (node.Children[i].Name == "Children" or @IsEvent(type, node.Children[i].Name)) {
                return true
            }
            i += 1
        }
        return false
    }

    << Quantas variáveis a árvore pode criar.
    number TreeSize(Ast.Node node) {
        number size = 1
        match (node.Kind) {
            Ast.NodeKind::ObjectConstruction => {
                for (Ast.Node field in node.Children) {
                    if (field.Kind == Ast.NodeKind::FieldInitializer and field.Name == "Children") {
                        size += @TreeSize(field.Children[0])
                    }
                }
            }
            Ast.NodeKind::ArrayLiteral, Ast.NodeKind::ConditionalExpression => {
                for (Ast.Node child in node.Children) {
                    size += @TreeSize(child)
                }
            }
            _ => {}
        }
        return size
    }

    << Cria a árvore a partir da linha atual e devolve a variável da raiz.
    string BuildTree(Ast.Node node, string type) {
        if (not @CheckCreatable(node, type)) {
            return "nil"
        }
        dictionary<string, bool> names = @TreeNames
        bool huge = @IsHugeTree
        @TreeNames = dictionary<string, bool>()
        @IsHugeTree = @TreeSize(node) > Writer.MAX_FLAT
        string name = @TreeName(@NameOfInstance(node, type))
        @Line("const " .: name .: " = Instance.new(" .: Names.Quote(@RobloxName(type)) .: ")")
        @Fill(node, name, type, "", false)
        @TreeNames = names
        @IsHugeTree = huge
        return name
    }

    << O `Name` escrito, quando dá uma variável; senão, a classe.
    string NameOfInstance(Ast.Node node, string type) {
        for (Ast.Node field in node.Children) {
            if (field.Kind == Ast.NodeKind::FieldInitializer and field.Name == "Name" and field.Children[0].Kind == Ast.NodeKind::LiteralExpression) {
                string value = field.Children[0].Value
                if (Text.startsWith(value, "\"") or Text.startsWith(value, "'")) {
                    string text = Names.Decode(value)
                    string name = Names.Camel(text)
                    if (Names.IsPlain(text) and Names.IsIdentifier(name)) {
                        return name
                    }
                }
            }
        }
        return Names.Camel(@RobloxName(type))
    }

    << Uma variável nova: frame, frame2... Nunca esconde uma do arquivo.
    string TreeName(string base) {
        string name = base
        number copy = 2
        while (find(@TreeNames, name) or @IsLocal(name) or @IsTaken(name) or find(@Unit.Roblox, name) or find(@Unit.Natives, name)) {
            name = base .: copy
            copy += 1
        }
        @TreeNames[name] = true
        return Names.Local(name)
    }

    << Uma linha em branco entre um filho e o próximo, menos entre os de uma linha.
    void Gap(bool short) {
        if (not @IsFresh and not (short and @IsShort)) {
            @Line("")
        }
        @IsFresh = false
        @IsShort = short
    }

    << Põe um filho, ou uma lista deles, dentro de `parent`.
    void Child(Ast.Node node, string parent) {
        @AtNode(node)
        match (node.Kind) {
            Ast.NodeKind::ArrayLiteral => {
                for (Ast.Node item in node.Children) {
                    @Child(item, parent)
                }
                return
            }
            Ast.NodeKind::ConditionalExpression => {
                @ChildIf(node, parent)
                return
            }
            Ast.NodeKind::ObjectConstruction => {
                string type = @ScopeType(node.Children[0])
                if (@IsInstance(type)) {
                    @NewChild(node, type, parent)
                    return
                }
                if (@DefOf(type) == null) {
                    @Error(node, "'" .: node.Children[0].Name .: "' não é uma classe da Roblox")
                    return
                }
            }
            _ => {}
        }
        if (@IsNothing(node)) {
            return
        }
        Writer.Ex value = @Expression(node, "")
        bool isMaybe = Types.IsOptional(value.Type)
        string type = Types.Strip(value.Type)
        bool isList = Types.Base(type) == "array"
        if (isList) {
            type = Types.Arg(type, 0)
        }
        if (not @IsInstance(type)) {
            if (type == "" or type == "any") {
                @Error(node, "não dá para saber se este filho é uma instância: guarde numa variável com tipo, como Frame x = ...")
            } else {
                @Error(node, "um filho tem de ser uma instância, e este valor é " .: @Shown(value.Type))
            }
            return
        }
        string code = value.Code
        << `Achar()?.Parent` não existe no Luau: o valor precisa de um nome.
        bool named = node.Kind != Ast.NodeKind::IdentifierExpression and (isMaybe or (not isList and (value.Prec != Writer.P_PREFIX or Text.startsWith(code, "("))))
        @Gap(not named and not isMaybe and not isList and not Text.contains(code, "\n"))
        if (named) {
            string base = "children"
            if (not isList) {
                base = Names.Camel(@RobloxName(type))
            }
            string name = @TreeName(base)
            @Line("const " .: name .: " = " .: code)
            code = name
        }
        if (isMaybe) {
            @Line("if " .: code .: " then")
            @Indent += 1
        }
        if (isList) {
            string item = @TreeName("child")
            @Line("for _, " .: item .: " in " .: code .: " do")
            @Indent += 1
            if (Types.IsOptional(type)) {
                @Line("if " .: item .: " then")
                @Line("\t" .: item .: ".Parent = " .: parent)
                @Line("end")
            } else {
                @Line(item .: ".Parent = " .: parent)
            }
            @Indent -= 1
            @Line("end")
        } else {
            @Line(code .: ".Parent = " .: parent)
        }
        if (isMaybe) {
            @Indent -= 1
            @Line("end")
        }
    }

    << `null` ou `{ }`: nenhum filho.
    bool IsNothing(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::LiteralExpression) {
            return node.Value == "null"
        }
        return node.Kind == Ast.NodeKind::DictionaryLiteral and len(node.Children) == 0
    }

    void NewChild(Ast.Node node, string type, string parent) {
        for (Ast.Node field in node.Children) {
            if (field.Kind == Ast.NodeKind::FieldInitializer and field.Name == "Parent") {
                @Error(field, "tire o Parent: um filho escrito em Children já fica dentro de quem o contém")
                return
            }
        }
        if (not @CheckCreatable(node, type)) {
            return
        }
        @Gap(false)
        if (@IsHugeTree) {
            @Line("do")
            @Indent += 1
        }
        string name = @TreeName(@NameOfInstance(node, type))
        @Line("const " .: name .: " = Instance.new(" .: Names.Quote(@RobloxName(type)) .: ")")
        @Fill(node, name, type, parent, false)
        if (@IsHugeTree) {
            @Indent -= 1
            @Line("end")
        }
    }

    << `ok ? Frame { } : null`: o filho só é criado quando a condição vale.
    void ChildIf(Ast.Node node, string parent) {
        Ast.Node test = node.Children[0]
        bool hasYes = not @IsNothing(node.Children[1])
        bool hasNo = not @IsNothing(node.Children[2])
        if (not hasYes and not hasNo) {
            return
        }
        @Gap(false)
        if (hasYes) {
            @Line("if " .: @Condition(test).Code .: " then")
            @ChildBranch(node, true, parent)
            if (hasNo) {
                @Line("else")
            }
        } else {
            @Line("if " .: @Negated(test) .: " then")
        }
        if (hasNo) {
            @ChildBranch(node, false, parent)
        }
        @Line("end")
    }

    void ChildBranch(Ast.Node node, bool holds, string parent) {
        Ast.Node child = node.Children[2]
        if (holds) {
            child = node.Children[1]
        }
        number line = @At
        @Open()
        @Narrow(node.Children[0], holds)
        @Indent += 1
        @IsFresh = true
        @Child(child, parent)
        @IsFresh = false
        @IsShort = false
        @Indent -= 1
        @Close()
        @At = line
    }

    << Uma árvore como valor: já criada nas linhas de cima, quando a ordem das
    << contas não muda; senão, dentro de uma função chamada ali mesmo.
    Writer.Ex TreeValue(Ast.Node node, string type) {
        if (node.StartToken == @Hoist) {
            if (@Hoisted == "") {
                @Hoisted = @BuildTree(node, type)
                @Line("")
            }
            return @Make(@Hoisted, Writer.P_PREFIX, type)
        }
        array<string> saved = @Lines
        bool fresh = @IsFresh
        @Lines = {}
        @Indent += 1
        string name = @BuildTree(node, type)
        @Line("")
        @Line("return " .: name)
        string body = Text.join(@Lines, "\n")
        @Indent -= 1
        @Lines = saved
        @IsFresh = fresh
        return @Make("(function(): " .: @RobloxName(type) .: "\n" .: body .: "\n" .: @Tabs() .: "end)()", Writer.P_PREFIX, type)
    }

    << A árvore que o comando pode criar antes de tudo (o token dela), ou -1:
    << `Mount(Frame { ... })`, `push(lista, Frame { ... })`, `@Root = Frame { ... }`.
    number TreeIn(Ast.Node node) {
        if (@IsTree(node)) {
            return node.StartToken
        }
        array<Ast.Node> before = {}
        if (node.Kind == Ast.NodeKind::Assignment and node.Name == "=") {
            before = { node.Children[0] }
        } else if (node.Kind == Ast.NodeKind::CallExpression) {
            before = { node.Children[0] }
            if (node.Children[0].Kind == Ast.NodeKind::MemberExpression) {
                before = { node.Children[0].Children[0] }
            }
        } else if (node.Kind == Ast.NodeKind::ObjectConstruction and @DefOf(@ScopeType(node.Children[0])) != null) {
            << `View { Screen = ScreenGui { ... } }`
        } else {
            return -1
        }
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node value = node.Children[i]
            if (value.Kind == Ast.NodeKind::FieldInitializer) {
                value = value.Children[0]
            }
            number found = @TreeIn(value)
            if (found >= 0) {
                bool quiet = @IsQuiet(value)
                for (Ast.Node other in before) {
                    if (not @IsSettled(other, quiet)) {
                        return -1
                    }
                }
                return found
            }
            push(before, value)
            i += 1
        }
        return -1
    }

    << Lido antes ou depois da árvore, dá o mesmo valor? Com `quiet`, a árvore não
    << chama nada que possa mudar uma variável.
    bool IsSettled(Ast.Node node, bool quiet) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression, Ast.NodeKind::ThisExpression => return true
            Ast.NodeKind::LambdaExpression => return quiet
            Ast.NodeKind::IdentifierExpression => return quiet or not find(@ChangedNames(), node.Name)
            Ast.NodeKind::MemberExpression => {
                for (Ast.Node child in node.Children) {
                    if (not @IsSettled(child, quiet)) {
                        return false
                    }
                }
                return quiet
            }
            _ => {}
        }
        return @IsPure(node)
    }

    << Só cria valores: nenhuma função do jogo roda enquanto a árvore é montada.
    bool IsQuiet(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::LambdaExpression) {
            return true
        }
        if (node.Kind == Ast.NodeKind::CallExpression) {
            Ast.Node callee = node.Children[0]
            bool known = @StaticOf(callee) != null
            if (callee.Kind == Ast.NodeKind::MemberExpression) {
                known = @StaticOf(callee.Children[0]) != null
            }
            if (not known) {
                return false
            }
        }
        for (Ast.Node child in node.Children) {
            if (not @IsQuiet(child)) {
                return false
            }
        }
        return true
    }

    dictionary<string, bool> ChangedNames() {
        optional<dictionary<string, bool>> known = @Changed
        if (known != null) {
            return known
        }
        dictionary<string, bool> names = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            @CollectMutated(node, names)
        }
        @Changed = names
        return names
    }

    << No meio de uma expressão: o módulo Clpp cria e preenche.
    Writer.Ex CreateInstance(Ast.Node node, string type) {
        if (not @CheckCreatable(node, type)) {
            return @Make("nil", Writer.P_LITERAL, type)
        }
        array<string> parts = {}
        string parent = ""
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node field = node.Children[i]
            string code = @Property(field, type).Code
            if (field.Name == "Parent") {
                parent = ", " .: code
            } else {
                push(parts, field.Name .: " = " .: code)
            }
            i += 1
        }
        string name = Names.Quote(@RobloxName(type))
        if (len(parts) == 0 and parent == "") {
            return @Make("Instance.new(" .: name .: ")", Writer.P_PREFIX, type)
        }
        string table = "{}"
        if (len(parts) > 0) {
            table = @Table(parts)
        }
        return @Make(@Runtime("create") .: "(" .: name .: ", " .: table .: parent .: ") :: " .: @RobloxName(type), Writer.P_CAST, type)
    }

    << FindFirstChild e companhia: o tipo vem da variável à esquerda, ou do
    << nome da classe no FindFirstChildOfClass.
    optional<Writer.Ex> FindChild(Ast.Node node, string method, string code, string wanted) {
        string target = @RobloxName(wanted)
        match (method) {
            "FindFirstChildOfClass", "FindFirstChildWhichIsA", "FindFirstAncestorOfClass", "FindFirstAncestorWhichIsA" => {
                if (len(node.Children) < 2) {
                    << A falta do nome já virou um erro.
                    return null
                }
                Ast.Node name = node.Children[1]
                if (name.Kind != Ast.NodeKind::LiteralExpression) {
                    return @Make(code, Writer.P_PREFIX, "optional<rbx$Instance>")
                }
                string found = Names.Decode(name.Value)
                if (not @Api.IsA(found, "Instance")) {
                    @Error(node, "a classe '" .: found .: "' não existe")
                    return null
                }
                return @Make(code .: " :: " .: found .: "?", Writer.P_CAST, "optional<rbx$" .: found .: ">")
            }
            "FindFirstChild", "FindFirstAncestor" => {
                if (target != "" and not Types.IsOptional(wanted)) {
                    @Error(node, method .: " pode ser null: use optional<" .: target .: ">")
                }
                if (target == "" or target == "Instance") {
                    return @Make(code, Writer.P_PREFIX, "optional<rbx$Instance>")
                }
                return @Make(@Runtime("cast") .: "(" .: code .: ", " .: Names.Quote(target) .: ") :: " .: target .: "?", Writer.P_CAST, "optional<rbx$" .: target .: ">")
            }
            "WaitForChild" => {
                if (target == "") {
                    target = "Instance"
                }
                if (len(node.Children) > 2) {
                    return @Make(@Runtime("cast") .: "(" .: code .: ", " .: Names.Quote(target) .: ") :: " .: target .: "?", Writer.P_CAST, "optional<rbx$" .: target .: ">")
                }
                if (target == "Instance") {
                    return @Make(code, Writer.P_PREFIX, "rbx$Instance")
                }
                return @Make(code .: " :: " .: target, Writer.P_CAST, "rbx$" .: target)
            }
            "GetAttribute" => return @Attribute(node, code, wanted)
            "Clone" => {
                if (target != "" and @IsInstance(wanted)) {
                    return @Make(code .: " :: " .: target, Writer.P_CAST, "rbx$" .: target)
                }
            }
            _ => {}
        }
        return null
    }

    << GetAttribute: o valor, se ele for do tipo da variável à esquerda.
    optional<Writer.Ex> Attribute(Ast.Node node, string code, string wanted) {
        string plain = Types.Strip(wanted)
        if (plain == "" or plain == "any") {
            return null
        }
        string kind = @AttributeKind(node, plain)
        if (kind == "") {
            return null
        }
        if (not Types.IsOptional(wanted)) {
            @Error(node, "GetAttribute pode ser null: use optional<" .: @Shown(plain) .: "> (com um padrão: v != null ? v : padrão)")
        }
        return @Make(@Runtime("attribute") .: "(" .: code .: ", " .: kind .: ") :: " .: @TypeText(plain) .: "?", Writer.P_CAST, "optional<" .: plain .: ">")
    }

    << Como o Clpp.attribute confere o tipo; "" com erro quando não cabe num
    << atributo.
    string AttributeKind(Ast.Node node, string type) {
        string roblox = @RobloxName(type)
        if (Types.IsSized(type) and Types.IsInt(type)) {
            return "\"number\", " .: Types.Lowest(type) .: ", " .: Types.Highest(type)
        }
        if (Types.IsInt(type)) {
            return "\"number\""
        }
        if (Types.IsFloat(type)) {
            return "\"float\""
        }
        if (type == "string" or type == "bool") {
            return Names.Quote(type)
        }
        if (Text.startsWith(roblox, "Enum.")) {
            return roblox
        }
        if (find(Writer.ATTRIBUTES, roblox) >= 0) {
            return Names.Quote(roblox)
        }
        @Error(node, "um atributo não guarda " .: @Shown(type) .: ": só texto, número, bool, enum e tipos como Vector3 e Color3")
        return ""
    }

    << O arquivo e o nome de `3$Hero` (null quando não é um tipo de arquivo).
    optional<Frontend.Unit> UnitOf(string type) {
        number mark = Text.indexOf(Types.Base(type), "$")
        if (mark <= 0 or Text.startsWith(type, "rbx$")) {
            return null
        }
        return @Program.Units[Text.toNumber(type[0 .. mark])]
    }

    string NameOf(string type) {
        string base = Types.Base(type)
        return base[Text.indexOf(base, "$") + 1 .. len(base)]
    }

    << `def Id = number` some; um tipo objeto (`{ Name: string }`) fica.
    string Resolve(string type) {
        if (Text.contains(type, "<")) {
            if (not Text.contains(type, "$")) {
                return type
            }
            array<string> parts = {}
            for (string arg in Types.Args(type)) {
                push(parts, @Resolve(arg))
            }
            return Types.Base(type) .: "<" .: Text.join(parts, ",") .: ">"
        }
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (unit != null) {
            string name = @NameOf(type)
            if (find(unit.Aliases, name)) {
                string target = Types.FromNode(unit.Aliases[name].Children[0])
                if (not Text.contains(target, "{}")) {
                    return @Qualify(target, unit)
                }
            }
        }
        return type
    }

    optional<Ast.Node> DefOf(string type) {
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (unit != null) {
            string name = @NameOf(type)
            if (find(unit.Defs, name)) {
                return unit.Defs[name]
            }
        }
        return null
    }

    optional<Ast.Node> EnumOf(string type) {
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (unit != null) {
            string name = @NameOf(type)
            if (find(unit.Enums, name)) {
                return unit.Enums[name]
            }
        }
        return null
    }

    string BaseDef(string type) {
        optional<Ast.Node> node = @DefOf(type)
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (node != null and unit != null and node.Value != "") {
            return @Qualify(node.Value, unit)
        }
        return ""
    }

    bool Inherits(string type, string base) {
        string current = type
        while (current != "") {
            if (Types.Base(current) == Types.Base(base)) {
                return true
            }
            current = @BaseDef(current)
        }
        return false
    }

    << T -> number, quando o tipo é Box<number>.
    dictionary<string, string> TypeArguments(string type) {
        dictionary<string, string> values = {}
        optional<Ast.Node> node = @DefOf(type)
        if (node != null and node.TypeName != "") {
            array<string> args = Types.Args(type)
            number i = 0
            for (string param in Text.split(node.TypeName, ",")) {
                if (i < len(args)) {
                    values[Text.trim(param)] = args[i]
                }
                i += 1
            }
        }
        return values
    }

    << Os campos do def, os da base primeiro.
    array<Writer.Field> Fields(string type) {
        array<Writer.Field> fields = {}
        string base = @BaseDef(type)
        if (base != "") {
            fields = @Fields(base)
        }
        optional<Ast.Node> node = @DefOf(type)
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (node != null and unit != null) {
            dictionary<string, string> values = @TypeArguments(type)
            for (Ast.Node child in node.Children) {
                if (child.Kind == Ast.NodeKind::FieldDeclaration) {
                    string written = Types.Substitute(@Qualify(child.TypeName, unit), values)
                    Writer.Field field = Writer.Field {
                        Name = child.Name, Type = written, Unit = unit.Id, Owner = Types.Base(type), Node = child
                    }
                    << Redeclarar um campo da base troca o tipo e o padrão dele.
                    number at = len(fields) - 1
                    while (at >= 0 and fields[at].Name != child.Name) {
                        at -= 1
                    }
                    if (at >= 0) {
                        fields[at] = field
                    } else {
                        push(fields, field)
                    }
                }
            }
        }
        return fields
    }

    << O membro de um valor desse tipo: campo ou método, e o tipo dele.
    Writer.Found Member(string owner, string name) {
        string type = Types.Strip(owner)
        if (Text.startsWith(type, "rbx$") or Types.Base(type) == "signal") {
            return @ApiMember(type, name)
        }
        number steps = 0
        while (type != "" and steps < 32) {
            optional<Ast.Node> node = @DefOf(type)
            optional<Frontend.Unit> unit = @UnitOf(type)
            if (unit == null) {
                break
            }
            if (node == null) {
                return @ObjectMember(unit, @NameOf(type), name)
            }
            dictionary<string, string> values = @TypeArguments(type)
            for (Ast.Node child in node.Children) {
                if (child.Name != name) {
                    continue
                }
                string written = Types.Substitute(@Qualify(child.TypeName, unit), values)
                if (child.Kind == Ast.NodeKind::FieldDeclaration) {
                    return Writer.Found { Kind = "field", Type = written }
                }
                array<string> params = {}
                for (Ast.Node param in child.Children) {
                    if (param.Kind == Ast.NodeKind::Parameter) {
                        push(params, Types.Substitute(@Qualify(param.TypeName, unit), values))
                    }
                }
                return Writer.Found { Kind = "method", Type = written, Written = @Qualify(child.TypeName, unit), Params = params }
            }
            type = @BaseDef(type)
            steps += 1
        }
        return Writer.Found { Kind = "" }
    }

    << Um membro de `def Named = { ... }` ou de `A & { ... }`.
    Writer.Found ObjectMember(Frontend.Unit unit, string alias, string name) {
        if (find(unit.Aliases, alias)) {
            return @ShapeMember(unit, unit.Aliases[alias].Children[0], name)
        }
        return Writer.Found { Kind = "" }
    }

    Writer.Found ShapeMember(Frontend.Unit unit, Ast.Node shape, string name) {
        match (shape.Kind) {
            Ast.NodeKind::TypeIntersection => {
                for (Ast.Node part in shape.Children) {
                    Writer.Found found = @ShapeMember(unit, part, name)
                    if (found.Kind != "") {
                        return found
                    }
                }
            }
            Ast.NodeKind::TypeReference => {
                return @Member(@Qualify(Types.FromNode(shape), unit), name)
            }
            Ast.NodeKind::ObjectType => {
                for (Ast.Node field in shape.Children) {
                    if (field.Name == name) {
                        if (field.Value == "method") {
                            return Writer.Found { Kind = "method", Type = @Qualify(field.TypeName, unit) }
                        }
                        if (len(field.Children) == 0) {
                            return Writer.Found { Kind = "field", Type = @Qualify(field.TypeName, unit) }
                        }
                        return Writer.Found { Kind = "field", Type = @Qualify(Types.FromNode(field.Children[0]), unit) }
                    }
                }
            }
            _ => {}
        }
        return Writer.Found { Kind = "" }
    }

    << O nome de um tipo ou tabela de outro arquivo: `Units.Hero`.
    string Reference(string type) {
        if (Text.startsWith(type, "rbx$")) {
            return @NameOf(type)
        }
        optional<Frontend.Unit> unit = @UnitOf(type)
        string name = Names.Local(@NameOf(type))
        if (unit == null or unit.Id == @Unit.Id) {
            return name
        }
        for (string alias in @Unit.Links) {
            if (@Unit.Links[alias] == unit.Id) {
                return Names.Local(alias) .: "." .: name
            }
        }
        return ""
    }

    << O tipo da CL++ escrito em Luau.
    string TypeText(string type) {
        string base = Types.Base(type)
        array<string> args = Types.Args(type)
        if (Types.IsNumeric(base)) {
            return "number"
        }
        match (base) {
            "string" => return "string"
            "bool" => return "boolean"
            "void" => return "()"
            "null" => return "nil"
            "signal" => return "RBXScriptSignal"
            "", "any", "auto" => return "any"
            "optional" => {
                string inner = @TypeText(Types.Arg(type, 0))
                if (Text.startsWith(inner, "(")) {
                    return "(" .: inner .: ")?"
                }
                if (inner == "any" or Text.endsWith(inner, "?")) {
                    return inner
                }
                return inner .: "?"
            }
            "array" => {
                string kind = @PackKind(type)
                if (kind != "") {
                    return @Runtime(kind == "optional" ? "Sparse" : "Packed") .: "<" .: @TypeText(Types.Arg(type, 0)) .: ">"
                }
                return "{ " .: @TypeText(Types.Arg(type, 0)) .: " }"
            }
            "dictionary" => {
                return "{ [" .: @TypeText(Types.Arg(type, 0)) .: "]: " .: @TypeText(Types.Arg(type, 1)) .: " }"
            }
            "func" => {
                if (len(args) == 0) {
                    return "(...any) -> ...any"
                }
                array<string> params = {}
                number i = 0
                while (i < len(args) - 1) {
                    if (args[i] != "void") {
                        push(params, @TypeText(args[i]))
                    }
                    i += 1
                }
                return "(" .: Text.join(params, ", ") .: ") -> " .: @TypeText(args[len(args) - 1])
            }
            _ => {}
        }
        string name = base
        if (Text.contains(base, "$")) {
            name = @Reference(base)
            if (name == "") {
                << Um tipo que chega por outro arquivo, sem link direto.
                return "any"
            }
        } else if (Text.contains(base, ".")) {
            return "any"
        }
        if (len(args) == 0) {
            << `Box` sem os tipos: o Luau exige todos.
            optional<Ast.Node> node = @DefOf(base)
            if (node != null and node.TypeName != "") {
                for (string param in Text.split(node.TypeName, ",")) {
                    push(args, "any")
                }
            }
        }
        if (len(args) > 0) {
            array<string> parts = {}
            for (string arg in args) {
                push(parts, @TypeText(arg))
            }
            return name .: "<" .: Text.join(parts, ", ") .: ">"
        }
        return name
    }

    << O tipo de um nome: local, variável do arquivo ou função.
    string NameType(string name) {
        if (@IsLocal(name)) {
            return @LocalType(name)
        }
        if (find(@Unit.Globals, name)) {
            return @GlobalType(@Unit, name)
        }
        if (find(@Unit.Functions, name)) {
            return @FunctionType(@Unit, @Unit.Functions[name])
        }
        return ""
    }

    string GlobalType(Frontend.Unit unit, string name) {
        Ast.Node node = unit.Globals[name]
        if (not node.IsAuto) {
            return @Qualify(node.TypeName, unit)
        }
        if (len(node.Children) == 0) {
            return ""
        }
        return @TypeIn(unit, node.Children[0])
    }

    << O tipo de uma expressão de outro arquivo, visto de lá.
    string TypeIn(Frontend.Unit unit, Ast.Node value) {
        Frontend.Unit saved = @Unit
        array<dictionary<string, string>> scopes = @Scopes
        @Unit = unit
        @Scopes = {}
        string type = @TypeOf(value)
        @Unit = saved
        @Scopes = scopes
        return type
    }

    string FunctionType(Frontend.Unit unit, Ast.Node node) {
        array<string> parts = {}
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                string type = @Qualify(child.TypeName, unit)
                if (type == "") {
                    type = "any"
                }
                push(parts, type)
            }
        }
        string result = @Qualify(node.TypeName, unit)
        if (result == "") {
            result = "any"
        }
        push(parts, result)
        return "func<" .: Text.join(parts, ",") .: ">"
    }

    << O tipo de uma expressão, sem deixar rastro na saída.
    string TypeOf(Ast.Node node) {
        array<string> errors = @Errors
        bool uses = @UsesClpp
        number hoist = @Hoist
        @Errors = {}
        @Hoist = -1
        string type = @Expression(node, "").Type
        @Errors = errors
        @Hoist = hoist
        @UsesClpp = uses
        return type
    }
}
