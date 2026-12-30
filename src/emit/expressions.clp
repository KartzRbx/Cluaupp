<< Cada expressão da CL++ vira um Ex.
!as Expressions

link @clpp.math as Math
link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../clpp/hints.clp" as Hints
link "../api/model.clp" as Api
link "./types.clp" as Types
link "./names.clp" as Names
link "./writer.clp" as Writer
link "./splits.clp" as Splits

export abstract def Expressions:Splits.Splits {

    << ------------------------------------------------------------ de cima
    << Escritos numa camada de cima, usados já aqui.

    Writer.Ex AssignedValue(Ast.Node node) {
        report("AssignedValue: escrito em statements.clp")
    }

    Writer.Ex Build(Ast.Node node, string type, array<Ast.Node> given) {
        report("Build: escrito em objects.clp")
    }

    Writer.Ex Call(Ast.Node node, string wanted) {
        report("Call: escrito em calls.clp")
    }

    Writer.Ex Comptime(Ast.Node node, string wanted) {
        report("Comptime: escrito em statements.clp")
    }

    Writer.Ex Construct(Ast.Node node, string wanted) {
        report("Construct: escrito em objects.clp")
    }

    Writer.Ex Lambda(Ast.Node node) {
        report("Lambda: escrito em statements.clp")
    }

    Writer.Ex Native(Ast.Node node, string module, string name, array<Writer.Ex> values) {
        report("Native: escrito em calls.clp")
    }

    string StepCode(Ast.Node node) {
        report("StepCode: escrito em statements.clp")
    }

    array<Writer.Field> VariantFields(string type, string name) {
        report("VariantFields: escrito em statements.clp")
    }

    << ------------------------------------------------------------ expressões

    << Uma condição: só importa se é verdadeira, não o valor.
    Writer.Ex Condition(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "and" or node.Name == "or")) {
            Writer.Ex left = @Condition(node.Children[0])
            @Open()
            @Narrow(node.Children[0], node.Name == "and")
            Writer.Ex right = @Condition(node.Children[1])
            @Close()
            return @Logical(node.Name, left, right)
        }
        Writer.Ex value = @Expression(node, "bool")
        if (node.Kind == Ast.NodeKind::CallExpression and Text.startsWith(value.Code, "(") and Text.endsWith(value.Code, "] :: any) ~= nil")) {
            << `find` de um dictionary de instâncias: o valor nunca é false.
            return @Make(value.Code[1 .. len(value.Code) - 15], Writer.P_PREFIX, "bool")
        }
        return value
    }

    Writer.Ex Logical(string op, Writer.Ex left, Writer.Ex right) {
        number prec = Writer.P_OR
        if (op == "and") {
            prec = Writer.P_AND
        }
        return @Make(@Wrap(left, prec) .: " " .: op .: " " .: @Wrap(right, prec + 1), prec, "bool")
    }

    << Um valor usado como bool: `and` e `or` da CL++ sempre dão true ou false.
    Writer.Ex Truth(Ast.Node node) {
        Writer.Ex value = @Expression(node, "bool")
        if (value.Type == "bool") {
            return value
        }
        if (Types.IsOptional(value.Type) and Types.Strip(value.Type) != "bool") {
            return @Make(@Wrap(value, Writer.P_COMPARE + 1) .: " ~= nil", Writer.P_COMPARE, "bool")
        }
        return @Make("not not " .: @Wrap(value, Writer.P_UNARY), Writer.P_UNARY, "bool")
    }

    << O contrário de uma condição, sem `not (a == b)`.
    string Negated(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::UnaryExpression and (node.Name == "not" or node.Name == "!")) {
            return @Condition(node.Children[0]).Code
        }
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "==" or node.Name == "!=")) {
            Ast.Node other = Ast.Node {
                Kind = node.Kind, Name = "==", StartToken = node.StartToken, EndToken = node.EndToken,
                Children = node.Children
            }
            if (node.Name == "==") {
                other.Name = "!="
            }
            return @Expression(other, "").Code
        }
        string opposite = @OppositeOf(node)
        if (opposite != "") {
            return @Operate(opposite, @Expression(node.Children[0], ""), @Expression(node.Children[1], ""), false).Code
        }
        Writer.Ex value = @Condition(node)
        if (@IsPresence(value)) {
            return value.Code[0 .. len(value.Code) - len(" ~= nil")] .: " == nil"
        }
        return "not " .: @Wrap(value, Writer.P_UNARY)
    }

    << `mapa[chave] ~= nil`: o contrário é `== nil`.
    bool IsPresence(Writer.Ex value) {
        return value.Prec == Writer.P_COMPARE and Text.endsWith(value.Code, " ~= nil")
    }

    << `not (a >= b)` entre inteiros é `a < b`; com float não, por causa do NaN.
    string OppositeOf(Ast.Node node) {
        dictionary<string, string> pairs = { ["<"] = ">=", [">="] = "<", [">"] = "<=", ["<="] = ">" }
        if (node.Kind == Ast.NodeKind::BinaryExpression and find(pairs, node.Name) and Types.IsInt(@TypeOf(node.Children[0])) and Types.IsInt(@TypeOf(node.Children[1]))) {
            return pairs[node.Name]
        }
        return ""
    }

    Writer.Ex Expression(Ast.Node node, string wanted) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression => return @Literal(node)
            Ast.NodeKind::IdentifierExpression => return @Identifier(node)
            Ast.NodeKind::ThisExpression => {
                string self = @LocalType("code:@")
                return @Make(self == "" ? "self" : self, Writer.P_PREFIX, @ThisType)
            }
            Ast.NodeKind::MemberExpression => return @MemberAccess(node)
            Ast.NodeKind::ScopeExpression => return @Variant(node)
            Ast.NodeKind::CallExpression => return @Call(node, wanted)
            Ast.NodeKind::UnaryExpression => return @Unary(node)
            Ast.NodeKind::BinaryExpression => return @Binary(node)
            Ast.NodeKind::Assignment => return @AssignedValue(node)
            Ast.NodeKind::ConditionalExpression => return @Conditional(node, wanted)
            Ast.NodeKind::ArrayLiteral => return @Collection(node, wanted)
            Ast.NodeKind::DictionaryLiteral => return @Collection(node, wanted)
            Ast.NodeKind::TypedCollectionExpression => {
                return @Collection(node.Children[0], @Qualify(node.TypeName, @Unit))
            }
            Ast.NodeKind::TypedExpression => return @Typed(node)
            Ast.NodeKind::IsExpression => return @Is(node)
            Ast.NodeKind::ObjectConstruction => return @Construct(node, wanted)
            Ast.NodeKind::LambdaExpression => return @Lambda(node)
            Ast.NodeKind::ComptimeExpression => return @Comptime(node, wanted)
            _ => {
                @Error(node, "ainda sem tradução para Luau: " .: node.Kind)
            }
        }
        return @Make("nil", Writer.P_LITERAL, "")
    }

    Writer.Ex Literal(Ast.Node node) {
        string text = node.Value
        if (text == "true" or text == "false") {
            return @Make(text, Writer.P_LITERAL, "bool")
        }
        if (text == "null") {
            return @Make("nil", Writer.P_LITERAL, "null")
        }
        if (text[0] == "\"" or text[0] == "'") {
            string value = Names.Decode(text)
            return Writer.Ex { Code = Names.Quote(value), Prec = Writer.P_LITERAL, Type = "string", IsText = true, Value = value }
        }
        string type = "number"
        bool based = Text.startsWith(text, "0x") or Text.startsWith(text, "0X") or Text.startsWith(text, "0b") or Text.startsWith(text, "0B")
        if (not based and (Text.contains(text, ".") or Text.contains(text, "e") or Text.contains(text, "E"))) {
            type = "float"
        }
        return Writer.Ex { Code = text, Prec = Writer.P_LITERAL, Type = type, Positive = true }
    }

    Writer.Ex Identifier(Ast.Node node) {
        string name = node.Name
        if (@IsLocal(name)) {
            string type = @LocalType(name)
            string cast = @LocalType("cast:" .: name)
            if (cast != "") {
                return @Make("(" .: Names.Local(name) .: " :: " .: @TypeText(cast) .: ")", Writer.P_PREFIX, type)
            }
            string code = @LocalType("code:" .: name)
            if (code != "") {
                << Um parâmetro de um método curto: o que foi passado.
                number prec = @LocalType("literal:" .: name) != "" ? Writer.P_LITERAL : Writer.P_PREFIX
                return Writer.Ex { Code = code, Prec = prec, Type = type, Positive = @LocalType("positive:" .: name) != "" }
            }
            return Writer.Ex {
                Code = Names.Local(name), Prec = Writer.P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) or @LocalType("positive:" .: name) != "",
                HasZeroSign = @LocalType("zero:" .: name) != ""
            }
        }
        if (find(@Unit.Globals, name) or find(@Unit.Functions, name)) {
            return Writer.Ex { Code = @GlobalName(name), Prec = Writer.P_PREFIX, Type = @NameType(name), Positive = @IsPositiveLiteral(node) }
        }
        if (find(@Unit.Roblox, name)) {
            return @Make(Names.Local(name), Writer.P_PREFIX, "rbx$" .: @Unit.Roblox[name])
        }
        optional<Writer.Ex> known = @RobloxGlobal(name)
        if (known != null) {
            return known
        }
        optional<Frontend.Unit> linked = @LinkOf(node)
        if (linked != null) {
            string type = ""
            if (linked.IsLuau) {
                type = "any"
            }
            optional<Ast.Node> result = linked.Result
            if (result != null) {
                type = @TypeIn(linked, result)
            }
            return @Make(Names.Local(name), Writer.P_PREFIX, type)
        }
        @Error(node, @NotValue(name))
        return @Make(Names.Local(name), Writer.P_PREFIX, "")
    }

    string GlobalName(string name) {
        if (find(@Live, name)) {
            return "Module." .: Names.Member(name)
        }
        return Names.Local(name)
    }

    << O módulo da biblioteca padrão que um nome representa, ou "".
    string NativeOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(node.Name) and find(@Unit.Natives, node.Name)) {
            return @Unit.Natives[node.Name]
        }
        return ""
    }

    << O arquivo ligado que um nome representa.
    optional<Frontend.Unit> LinkOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(node.Name) and find(@Unit.Links, node.Name)) {
            return @Program.Units[@Unit.Links[node.Name]]
        }
        return null
    }

    << `base + 1`, já somado quando dá: 0 -> 1, i - 1 -> i.
    string Shifted(Ast.Node node, number by) {
        if (node.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(node.Value) and not Text.contains(node.Value, "x") and not Text.contains(node.Value, "b") and not Text.contains(node.Value, "_")) {
            return "" .: (Text.toNumber(node.Value) + by)
        }
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "+" or node.Name == "-")) {
            Ast.Node right = node.Children[1]
            if (right.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(right.Value) and not Text.contains(right.Value, "x") and not Text.contains(right.Value, ".")) {
                number total = Text.toNumber(right.Value)
                if (node.Name == "-") {
                    total = 0 - total
                }
                total += by
                Writer.Ex left = @Expression(node.Children[0], "number")
                if (total == 0) {
                    return left.Code
                }
                if (total > 0) {
                    return @Wrap(left, Writer.P_ADD) .: " + " .: total
                }
                return @Wrap(left, Writer.P_ADD) .: " - " .: (0 - total)
            }
        }
        if (by == 1 and node.Kind == Ast.NodeKind::CallExpression) {
            string found = @Expression(node, "number").Code
            if (Text.endsWith(found, " or 0) - 1")) {
                return found[0 .. len(found) - 4]
            }
        }
        string sign = " + "
        number amount = by
        if (by < 0) {
            sign = " - "
            amount = 0 - by
        }
        return @Wrap(@Expression(node, "number"), Writer.P_ADD) .: sign .: amount
    }

    << O tipo de `valor[chave]`.
    string ElementType(string type) {
        string plain = Types.Strip(type)
        match (Types.Base(plain)) {
            "string" => return "string"
            "array" => return Types.Arg(plain, 0)
            "dictionary" => return Types.Arg(plain, 1)
            "any" => return "any"
            _ => {}
        }
        return ""
    }

    << O Luau acha a chave pela identidade da tabela; a CL++, pelo conteúdo.
    void CheckKey(Ast.Node node, string type) {
        string key = Types.Arg(Types.Strip(type), 0)
        if (Types.Base(Types.Strip(type)) != "dictionary") {
            return
        }
        optional<Ast.Node> made = @DefOf(key)
        bool byContent = made != null and made.IsValue
        optional<Ast.Node> choices = @EnumOf(key)
        if (choices != null) {
            for (Ast.Node choice in choices.Children) {
                byContent = byContent or len(@VariantFields(key, choice.Name)) > 0
            }
        }
        if (byContent) {
            @Error(node, @NameOf(key) .: " não pode ser chave de um dictionary no Roblox: dois iguais seriam chaves diferentes. Use um number ou uma string tirada dele")
        }
    }

    << Guardar nil numa tabela do Luau tira a chave; na CL++ ela fica, com null.
    void CheckHeld(Ast.Node node, string type, string given) {
        string plain = Types.Strip(type)
        string held = Types.Base(plain) == "dictionary" ? Types.Arg(plain, 1) : ""
        if (Types.IsOptional(held) and (given == "" or given == "null" or Types.IsOptional(given))) {
            @Error(node, "um dictionary não guarda null no Roblox: a chave sumiria. Use dictionary<" .: @Shown(Types.Arg(plain, 0)) .: ", " .: @Shown(Types.Strip(held)) .: "> e deixe sem a chave o que não tem valor: remove(d, k) tira, find(d, k) diz se existe")
        } else if (given == "null" and (held != "" or plain == "")) {
            @Error(node, "um dictionary não guarda null no Roblox: a chave sumiria. Para tirar a chave, use remove(d, k)")
        }
    }

    << `lista[i]` como lugar (para ler ou guardar).
    string Place(Ast.Node node) {
        Writer.Ex owner = @Expression(node.Children[0], "")
        @CheckKey(node, owner.Type)
        if (Types.Base(Types.Strip(owner.Type)) == "array" or (Types.Base(Types.Strip(owner.Type)) != "dictionary" and Types.IsInt(@TypeOf(node.Children[1])))) {
            string items = @PackKind(owner.Type) == "optional" ? ".data" : ""
            return @Wrap(owner, Writer.P_PREFIX) .: items .: "[" .: @Shifted(node.Children[1], 1) .: "]"
        }
        return @Wrap(owner, Writer.P_PREFIX) .: "[" .: @Expression(node.Children[1], "").Code .: "]"
    }

    Writer.Ex MemberAccess(Ast.Node node) {
        Ast.Node owner = node.Children[0]
        optional<Writer.Ex> part = @SplitField(node)
        if (part != null) {
            return part
        }
        optional<Writer.Ex> field = @RecordField(node)
        if (field != null) {
            return field
        }
        if (node.Name == "[]") {
            Writer.Ex target = @Expression(owner, "")
            @CheckIndexed(node, target.Type)
            string packed = @PackKind(target.Type)
            string type = @ElementType(target.Type)
            string base = Types.Base(Types.Strip(target.Type))
            Ast.Node key = node.Children[1]
            if (key.Kind == Ast.NodeKind::BinaryExpression and key.Name == "..") {
                string helper = "slice"
                string result = Types.Strip(target.Type)
                if (base == "string") {
                    helper = "sub"
                }
                return @Make(@Runtime(helper) .: "(" .: target.Code .: ", " .: @Expression(key.Children[0], "").Code .: ", " .: @Expression(key.Children[1], "").Code .: ")", Writer.P_PREFIX, result)
            }
            if (base == "string") {
                return @Make(@Runtime("char") .: "(" .: target.Code .: ", " .: @Expression(key, "").Code .: ")", Writer.P_PREFIX, "string")
            }
            if (packed != "" and (packed != "optional" or @Settings.IsChecked)) {
                string list = @Wrap(target, Writer.P_PREFIX)
                string code = @Runtime("at") .: "(" .: list .: ", " .: @Expression(key, "number").Code .: ")"
                if (packed != "record" and not @Settings.IsChecked) {
                    code = "buffer.read" .: Types.Access(packed) .: "(" .: list .: ".data, " .: @Offset(key, Types.Bytes(packed), 0) .: ")"
                }
                return Writer.Ex { Code = code, Prec = Writer.P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
            }
            if (@Settings.IsChecked and (base == "array" or base == "dictionary")) {
                string helper = "at"
                if (base == "dictionary") {
                    helper = "get"
                }
                return @Make(@Runtime(helper) .: "(" .: target.Code .: ", " .: @Expression(key, "").Code .: ")", Writer.P_PREFIX, type)
            }
            return @Make(@Place(node), Writer.P_PREFIX, type)
        }
        string native = @NativeOf(owner)
        if (native != "") {
            return @Native(node, native, node.Name, {})
        }
        optional<Api.Class> known = @StaticOf(owner)
        if (known != null) {
            if (not find(known.Members, node.Name)) {
                @Error(node, known.Name .: " não tem '" .: node.Name .: "'")
                return @Make("nil", Writer.P_LITERAL, "")
            }
            return @Make(known.Name .: "." .: node.Name, Writer.P_PREFIX, @ApiType(known.Members[node.Name].Type))
        }
        optional<Frontend.Unit> unit = @LinkOf(owner)
        if (unit != null and not unit.IsLuau) {
            @CheckLinked(node, unit)
            string type = ""
            if (find(unit.Globals, node.Name)) {
                type = @GlobalType(unit, node.Name)
            } else if (find(unit.Functions, node.Name)) {
                type = @FunctionType(unit, unit.Functions[node.Name])
            } else if (not find(unit.Enums, node.Name)) {
                type = @ResultMember(unit, node.Name)
            } else if (unit.Result == null) {
                @Error(node, owner.Name .: "." .: node.Name .: " é um enum: use " .: owner.Name .: "." .: node.Name .: "::Valor")
            }
            return @Make(Names.Local(owner.Name) .: "." .: Names.Member(node.Name), Writer.P_PREFIX, type)
        }
        Writer.Ex target = @Expression(owner, "")
        Writer.Found found = @Member(target.Type, node.Name)
        @CheckMember(node, target.Type, found)
        @CheckMaybe(node, target.Type)
        if (found.Kind == "method") {
            @Error(node, "o método '" .: node.Name .: "' só pode ser chamado, não guardado")
        }
        if (Writer.IsAny(target.Type)) {
            found.Type = "any"
        }
        return Writer.Ex {
            Code = @Wrap(@Present(target), Writer.P_PREFIX) .: "." .: Names.Member(node.Name), Prec = Writer.P_PREFIX, Type = found.Type,
            Positive = Types.IsUnsigned(found.Type), MayBeNull = Types.IsOptional(found.Type) and @IsInstance(target.Type) and not @IsProved(node)
        }
    }

    << `Link.Nome` precisa existir lá e ter export.
    void CheckLinked(Ast.Node node, Frontend.Unit unit) {
        if (find(unit.Defs, node.Name)) {
            @Error(node, "para criar um " .: node.Name .: ", use " .: node.Name .: " { Campo = valor }")
            return
        }
        optional<Ast.Node> found = null
        if (find(unit.Globals, node.Name)) {
            found = unit.Globals[node.Name]
        } else if (find(unit.Functions, node.Name)) {
            found = unit.Functions[node.Name]
        } else if (find(unit.Enums, node.Name)) {
            found = unit.Enums[node.Name]
        }
        optional<Ast.Node> result = unit.Result
        if (result != null) {
            if (result.Kind != Ast.NodeKind::DictionaryLiteral) {
                return
            }
            for (Ast.Node entry in result.Children) {
                if (entry.Children[0].Name == node.Name or entry.Children[0].Value == node.Name) {
                    return
                }
            }
        }
        if (found == null) {
            @Error(node, unit.Name .: " não tem '" .: node.Name .: "'")
        } else if (not found.IsExported) {
            @Error(node, "'" .: node.Name .: "' de " .: unit.Name .: " não tem export")
        }
    }

    << O tipo de um item da tabela que o arquivo devolve com `return { ... }`.
    string ResultMember(Frontend.Unit unit, string name) {
        optional<Ast.Node> result = unit.Result
        if (result != null and result.Kind == Ast.NodeKind::DictionaryLiteral) {
            for (Ast.Node entry in result.Children) {
                if (entry.Children[0].Name == name) {
                    return @TypeIn(unit, entry.Children[1])
                }
            }
        }
        return ""
    }

    << Guarda um valor num tipo com tamanho: dá a volta ou arredonda.
    Writer.Ex Convert(Writer.Ex value, string type) {
        if (@DefOf(Types.Strip(type)) != null and @DefOf(Types.Strip(value.Type)) != null and value.Prec != Writer.P_CAST and not @Inherits(Types.Strip(value.Type), Types.Strip(type))) {
            << A CL++ já conferiu; para o Luau são dois tipos sem relação.
            return @Make(@Wrap(value, Writer.P_LITERAL) .: " :: any", Writer.P_CAST, type)
        }
        if (value.Prec != Writer.P_CAST and @IsInstance(type) and @IsInstance(value.Type)) {
            return @AsClass(value, type)
        }
        string item = Types.Arg(Types.Strip(type), 0)
        string other = Types.Arg(Types.Strip(value.Type), 0)
        if (item != other and @IsArrayOfInstances(type) and @IsArrayOfInstances(value.Type) and value.Prec != Writer.P_CAST) {
            << params.FilterDescendantsInstances = parts: { BasePart } não é { Instance }.
            return @Make(@Wrap(value, Writer.P_LITERAL) .: " :: any", Writer.P_CAST, type)
        }
        string wanted = @PackKind(type)
        string given = @PackKind(value.Type)
        if (value.Type != "null" and (wanted != "" or given != "")) {
            if (wanted == given) {
                return value
            }
            if (wanted != "") {
                return @Make(@Packed(type, value.Code), Writer.P_PREFIX, type)
            }
            if (Types.Base(Types.Strip(type)) == "array") {
                if (@IsOpen(type)) {
                    return @Make(@Wrap(value, Writer.P_LITERAL) .: " :: any", Writer.P_CAST, value.Type)
                }
                return @Make(@Wrap(value, Writer.P_PREFIX) .: ":toTable()", Writer.P_PREFIX, type)
            }
            return value
        }
        if (not Types.IsSized(type) or value.Type == type) {
            return value
        }
        if (Types.IsInt(type) and value.Type == "number" and (value.Prec == Writer.P_LITERAL or value.Prec == Writer.P_UNARY) and Text.isNumber(value.Code)) {
            number written = Text.toNumber(value.Code)
            if (written >= Types.Lowest(type) and written <= Types.Highest(type)) {
                return value
            }
        }
        if (Types.IsInt(type) and value.Limit > 0 and value.Limit <= Types.Highest(type) and (value.Positive or not Types.IsUnsigned(type))) {
            << Cabe sempre: não há volta para dar.
            return Writer.Ex { Code = value.Code, Prec = value.Prec, Type = type, Positive = value.Positive }
        }
        return Writer.Ex { Code = @Runtime(type) .: "(" .: value.Code .: ")", Prec = Writer.P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
    }

    << Dois enums com campos são iguais quando os campos são.
    bool NeedsSame(string type) {
        optional<Ast.Node> node = @EnumOf(Types.Strip(type))
        if (node != null) {
            for (Ast.Node member in node.Children) {
                if (len(member.Children) > 0) {
                    return true
                }
            }
        }
        return false
    }

    << O tipo de um enum escrito como `Shape` ou `Units.Shape`.
    string ScopeType(Ast.Node owner) {
        if (owner.Kind == Ast.NodeKind::MemberExpression) {
            return @Qualify(owner.Children[0].Name .: "." .: owner.Name, @Unit)
        }
        return @Qualify(owner.Name, @Unit)
    }

    Writer.Ex Variant(Ast.Node node) {
        string type = @ScopeType(node.Children[0])
        if (Text.startsWith(type, "rbx$Enum.")) {
            if (find(@Api.Enums[type[9 .. len(type)]], node.Name) < 0) {
                @Error(node, @NameOf(type) .: " não tem '" .: node.Name .: "'")
            }
            return @Make(@NameOf(type) .: "." .: node.Name, Writer.P_PREFIX, type)
        }
        if (@EnumOf(type) == null) {
            string help = ""
            if (node.Children[0].Kind == Ast.NodeKind::MemberExpression) {
                help = ": '" .: node.Children[0].Children[0].Name .: "." .: node.Children[0].Name .: "' não existe"
            }
            @Error(node, "'::' precisa de um enum" .: help)
        } else {
            @CheckVariant(node, type)
        }
        return @Make(@Reference(type) .: "." .: Names.Member(node.Name), Writer.P_PREFIX, type)
    }

    void CheckVariant(Ast.Node node, string type) {
        optional<Ast.Node> known = @EnumOf(type)
        if (known != null) {
            array<string> names = {}
            for (Ast.Node member in known.Children) {
                push(names, member.Name)
            }
            if (find(names, node.Name) < 0) {
                @Error(node, @NameOf(type) .: " não tem '" .: node.Name .: "': use " .: Text.join(names, ", "))
            }
        }
    }

    << Os argumentos de uma chamada da Roblox, contra cada jeito de chamar. Sem
    << nenhum jeito conhecido, ou com um tipo que não se sabe, fica calado.
    void CheckCall(Ast.Node node, string name, array<string> forms, array<Writer.Ex> values) {
        array<array<string>> left = {}
        array<number> counts = {}
        for (string form in forms) {
            array<string> params = {}
            if (form != "") {
                params = Text.split(form, " ")
            }
            number least = len(params)
            while (least > 0 and (Types.IsOptional(params[least - 1]) or Text.endsWith(params[least - 1], "..."))) {
                least -= 1
            }
            bool open = len(params) > 0 and Text.endsWith(params[len(params) - 1], "...")
            if (len(values) >= least and (open or len(values) <= len(params))) {
                push(left, params)
            }
            number count = least
            while (count <= len(params)) {
                if (find(counts, count) < 0) {
                    push(counts, count)
                }
                count += 1
            }
        }
        if (len(forms) == 0) {
            return
        }
        if (len(left) == 0) {
            string help = ""
            if (len(forms) == 1 and forms[0] != "") {
                help = ": use " .: name .: "(" .: Text.replace(forms[0], " ", ", ") .: ")"
            }
            @Error(node, name .: " recebe " .: @CountText(forms, counts) .: " valor(es), veio " .: len(values) .: help)
            return
        }
        number i = 0
        while (i < len(values)) {
            array<array<string>> fitting = {}
            array<string> expected = {}
            for (array<string> params in left) {
                string param = params[len(params) - 1]
                if (i < len(params)) {
                    param = params[i]
                }
                param = Text.replace(param, "...", "")
                if (@Accepts(param, node.Children[i + 1], values[i].Type)) {
                    push(fitting, params)
                }
                for (string type in Text.split(param, "|")) {
                    string shown = @Shown(Types.Strip(type))
                    if (find(expected, shown) < 0) {
                        push(expected, shown)
                    }
                }
            }
            if (len(fitting) == 0) {
                @Error(node.Children[i + 1], name .: " espera " .: Text.join(expected, " ou ") .: " no valor " .: (i + 1) .: ", veio " .: @Given(values[i].Type))
                return
            }
            left = fitting
            i += 1
        }
    }

    << "2", "1 ou mais", "de 0 a 3" ou "0, 1, 3 ou 7".
    string CountText(array<string> forms, array<number> counts) {
        sort(counts)
        number last = counts[len(counts) - 1]
        for (string form in forms) {
            if (Text.endsWith(form, "...")) {
                << O `...` pode vir vazio.
                return "" .: counts[0] .: " ou mais"
            }
        }
        if (len(counts) == 1) {
            return "" .: last
        }
        if (last - counts[0] == len(counts) - 1) {
            return "de " .: counts[0] .: " a " .: last
        }
        array<string> texts = {}
        for (number count in counts[0 .. len(counts) - 1]) {
            push(texts, "" .: count)
        }
        return Text.join(texts, ", ") .: " ou " .: last
    }

    << O tipo que veio, curto: uma função é só "func".
    string Given(string type) {
        if (Types.Base(type) == "func") {
            return "func"
        }
        return @Shown(type)
    }

    bool Accepts(string written, Ast.Node node, string actual) {
        for (string part in Text.split(written, "|")) {
            string type = @ApiType(part)
            string plain = Types.Strip(type)
            if (actual == "null") {
                << Só o `null` escrito: uma variável pode ter mudado depois.
                if (node.Kind != Ast.NodeKind::LiteralExpression or Types.IsOptional(type) or not (Types.IsNumeric(plain) or plain == "bool")) {
                    return true
                }
            } else if (@Matches(plain, Types.Strip(actual))) {
                return true
            }
        }
        return false
    }

    << Um valor `actual` pode ir onde a Roblox espera `wanted`? Na dúvida, sim.
    bool Matches(string wanted, string actual) {
        if (wanted == actual or not @IsKnown(wanted) or not @IsKnown(actual)) {
            return true
        }
        if (Types.IsNumeric(wanted) and Types.IsNumeric(actual)) {
            << O Luau tem um número só.
            return true
        }
        string base = Types.Base(wanted)
        string other = Types.Base(actual)
        if (base == "array" or base == "dictionary") {
            if (base == other) {
                array<string> inner = Types.Args(wanted)
                array<string> given = Types.Args(actual)
                number i = 0
                while (i < len(inner) and i < len(given)) {
                    if (not @Matches(Types.Strip(inner[i]), Types.Strip(given[i]))) {
                        return false
                    }
                    i += 1
                }
                return true
            }
            << No Luau tudo isso é uma tabela.
            return other == "array" or other == "dictionary" or @DefOf(actual) != null
        }
        if (base == other) {
            return true
        }
        string target = @RobloxName(wanted)
        string given = @RobloxName(actual)
        if (target == "EnumItem" or given == "EnumItem") {
            return Text.startsWith(target, "Enum") and Text.startsWith(given, "Enum")
        }
        << Uma lista da Roblox vem como Instance: quem chama sabe a classe.
        return target != "" and given != "" and (@Api.IsA(given, target) or @Api.IsA(target, given))
    }

    << T, um enum do jogo, um tipo objeto e `any` não dizem o que o valor é.
    bool IsKnown(string type) {
        string base = Types.Base(type)
        if (Text.contains(base, "$")) {
            return @RobloxName(base) != "" or @DefOf(base) != null
        }
        return Types.IsBuiltIn(base) and find(array<string>("any", "auto", "void", "null"), base) < 0
    }

    << A função de um Connect: pode receber menos do que o evento entrega, nunca
    << mais, e cada parâmetro precisa aceitar o que chega.
    void CheckHandler(Ast.Node node, string event, array<string> given, string handler) {
        if (Types.Base(handler) != "func" or handler == "func") {
            return
        }
        << Args lê `signal<>` como um valor sem tipo.
        array<string> sent = len(given) == 1 and given[0] == "" ? {} : given
        array<string> names = {}
        for (string type in sent) {
            push(names, type == "any" ? "any..." : @Shown(type))
        }
        string right = ": o evento chama func(" .: Text.join(names, ", ") .: ")"
        array<string> takes = {}
        array<string> parts = Types.Args(handler)
        for (string part in parts[0 .. len(parts) - 1]) {
            if (part != "void") {
                push(takes, part)
            }
        }
        << `any` no fim: os valores que o outro lado mandou, quantos forem.
        bool open = len(sent) > 0 and sent[len(sent) - 1] == "any"
        if (len(takes) > len(sent) and not open) {
            @Error(node, event .: " entrega " .: len(sent) .: " valor(es), mas a função recebe " .: len(takes) .: right)
            return
        }
        number i = 0
        while (i < len(takes) and i < len(sent)) {
            if (not @Matches(Types.Strip(takes[i]), Types.Strip(sent[i]))) {
                @Error(node, event .: ": o valor " .: (i + 1) .: " é " .: @Shown(sent[i]) .: ", mas a função recebe " .: @Given(takes[i]) .: right)
            }
            i += 1
        }
    }

    << `part.Touched.Connect(f)`: owner é o tipo do evento.
    void CheckSignal(Ast.Node node, string owner, array<Writer.Ex> values) {
        Ast.Node callee = node.Children[0]
        if (callee.Name == "Wait") {
            @CheckCall(node, "Wait", array<string>(""), values)
            return
        }
        @CheckCall(node, callee.Name, array<string>("func"), values)
        if (len(values) == 1) {
            string event = "o evento"
            if (callee.Children[0].Kind == Ast.NodeKind::MemberExpression and callee.Children[0].Name != "[]") {
                event = callee.Children[0].Name
            }
            @CheckHandler(node.Children[1], event, Types.Args(owner), values[0].Type)
        }
    }

    << `React.Children`, de `React.Children.map(...)`: um grupo de funções do
    << módulo, e não um objeto.
    bool IsLuauPath(Ast.Node node) {
        Ast.Node root = node
        while (root.Kind == Ast.NodeKind::MemberExpression and root.Name != "[]") {
            root = root.Children[0]
        }
        optional<Frontend.Unit> linked = @LinkOf(root)
        return linked != null and linked.IsLuau
    }

    << Só o que se sabe que não é uma função; na dúvida, fica calado.
    void CheckCallable(Ast.Node node, string name, string type) {
        string plain = Types.Strip(type)
        string base = Types.Base(plain)
        bool known = @RobloxName(plain) != "" or @DefOf(plain) != null or @EnumOf(plain) != null
        if (known or (Types.IsBuiltIn(base) and find(array<string>("func", "any", "auto", "null"), base) < 0)) {
            @Error(node, name .: " é " .: @Shown(plain) .: ", não uma função")
        }
    }

    << `Hero("Ana")`: o que o nome é, e como se usa.
    string NotFunction(string name) {
        if (find(@Unit.Defs, name)) {
            return "para criar um " .: name .: ", use " .: name .: " { Campo = valor }"
        }
        if (find(@Unit.Enums, name)) {
            return name .: " é um enum: use " .: name .: "::Valor"
        }
        if (find(@Unit.Natives, name)) {
            return name .: " é um módulo, não uma função: use " .: name .: ".nome(...)"
        }
        if (find(@Unit.Roblox, name)) {
            return name .: " é um serviço, não uma função"
        }
        match (name) {
            "print" => return "'print' não é uma função da CL++: use post"
            "error" => return "'error' não é uma função da CL++: use report"
            _ => {}
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null and known.IsCreatable) {
            return "para criar um " .: name .: ", use " .: name .: " { Propriedade = valor }"
        }
        return "'" .: name .: "' não é uma função do arquivo"
    }

    << Um nome que não é uma variável: o que ele é.
    string NotValue(string name) {
        if (find(@Unit.Defs, name) or find(@Unit.Enums, name)) {
            return @NotFunction(name)
        }
        if (find(@Unit.Natives, name)) {
            return name .: " é um módulo, não um valor: use " .: name .: ".nome(...)"
        }
        if (find(Writer.BUILT_INS, name) >= 0 or find(Writer.TASKS, name) >= 0) {
            return name .: " só pode ser chamada, não guardada: use " .: name .: "(...)"
        }
        if (name == "Instance") {
            return "para criar uma instância, use Part { Propriedade = valor }, com a classe dela"
        }
        if (name == "workspace") {
            return "'workspace' não existe: use Workspace, que não precisa de link"
        }
        if (name == "Enum") {
            return "um enum da Roblox se usa com o valor: Enum.Material::Neon"
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null) {
            if (known.IsService) {
                return "'" .: name .: "' precisa de um link: link @roblox." .: name .: " as " .: name
            }
            return name .: " é um tipo, não um valor"
        }
        string help = find(Hints.VALUES, name) ? ": " .: Hints.VALUES[name] : ""
        return "'" .: name .: "' não foi declarado" .: help
    }

    << O nome do HttpService no arquivo: o do link, quando ele já existe.
    string HttpService() {
        for (string alias in @Unit.Roblox) {
            if (@Unit.Roblox[alias] == "HttpService") {
                return Names.Local(alias)
            }
        }
        if (@JsonService == "") {
            @JsonService = "HttpService"
            if (@Mentions("HttpService", @Unit.Module.Declarations)) {
                @JsonService = "HttpService_"
            }
        }
        return @JsonService
    }

    << Alguma coisa do arquivo já se chama assim?
    bool Mentions(string name, array<Ast.Node> nodes) {
        for (Ast.Node node in nodes) {
            if (node.Name == name or @Mentions(name, node.Children)) {
                return true
            }
        }
        return false
    }

    << Um JSON só tem textos, números, bool, null, listas e dicionários.
    void CheckJson(Ast.Node node, string name, array<Writer.Ex> values, string wanted) {
        if (name == "parse") {
            string problem = @JsonProblem(wanted, true)
            if (problem != "") {
                @Error(node, "Json.parse não devolve " .: problem)
            }
        } else if (len(values) > 0) {
            string problem = @JsonProblem(values[0].Type, false)
            if (problem != "") {
                @Error(node, "Json." .: name .: " não escreve " .: problem)
            }
        }
    }

    << O que há em `type` que não cabe num JSON, ou "".
    string JsonProblem(string type, bool parsing) {
        string plain = Types.Strip(type)
        string base = Types.Base(plain)
        match (base) {
            "func" => return "uma função"
            "signal" => return "um evento"
            "array" => {
                if (Types.IsOptional(Types.Arg(plain, 0))) {
                    return "uma lista com null no meio"
                }
                return @JsonInside(Types.Arg(plain, 0), parsing)
            }
            "dictionary" => {
                string key = Types.Arg(plain, 0)
                if (key != "string" and key != "any" and key != "") {
                    return "um dicionário com chave " .: @Shown(key) .: ": use dictionary<string, ...>"
                }
                return @JsonInside(Types.Arg(plain, 1), parsing)
            }
            _ => {}
        }
        if (@DefOf(plain) != null or @EnumOf(plain) != null or @RobloxName(plain) != "") {
            if (parsing) {
                return "um " .: @Shown(base) .: ": leia num dicionário e crie o " .: @Shown(base) .: " com os valores"
            }
            return "um " .: @Shown(base) .: ": passe um dicionário com os valores dele"
        }
        return ""
    }

    << A lista compacta de fora o gerador converte; a de dentro de outra, não.
    string JsonInside(string type, bool parsing) {
        if (@PackKind(type) != "") {
            string element = Types.Arg(Types.Strip(type), 0)
            if (Types.IsCompact(element)) {
                return "array<" .: element .: "> dentro de outra coleção: use array<number> ou array<float>"
            }
        }
        return @JsonProblem(type, parsing)
    }

    Writer.Ex Unary(Ast.Node node) {
        if (node.TypeName == "postfix") {
            << `x++` usado como valor: o valor de antes.
            Writer.Ex place = @Expression(node.Children[0], "")
            string step = @StepCode(node)
            return @Make("(function()\n" .: @Tabs() .: "\tlocal before = " .: place.Code .: "\n" .: @Tabs() .: "\t" .: step .: "\n" .: @Tabs() .: "\treturn before\n" .: @Tabs() .: "end)()", Writer.P_PREFIX, place.Type)
        }
        match (node.Name) {
            "-" => {
                Writer.Ex value = @Expression(node.Children[0], "")
                string code = @Wrap(value, Writer.P_UNARY)
                << `--x` seria um comentário.
                if (Text.startsWith(code, "-")) {
                    code = "(" .: code .: ")"
                }
                string type = value.Type
                if (@DefOf(type) != null) {
                    type = @Member(type, "__neg").Type
                } else {
                    @CheckOperand(node, "-", type)
                }
                << A CL++ não tem -0 entre os inteiros.
                bool signed = Types.IsInt(type) and node.Children[0].Value != "0" and not @IsPositiveLiteral(node.Children[0])
                if (Types.IsInt(type) and node.Children[0].Value == "0") {
                    return value
                }
                return Writer.Ex { Code = "-" .: code, Prec = Writer.P_UNARY, Type = type, HasZeroSign = signed }
            }
            "not", "!" => {
                return @Make(@Negated(node.Children[0]), @NegatedPrecedence(node.Children[0]), "bool")
            }
            "~" => return @Make("bit32.bnot(" .: @Expression(node.Children[0], "").Code .: ")", Writer.P_PREFIX, "number")
            _ => {}
        }
        return @Expression(node.Children[0], "")
    }

    number NegatedPrecedence(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "==" or node.Name == "!=" or @OppositeOf(node) != "")) {
            return Writer.P_COMPARE
        }
        if (node.Kind == Ast.NodeKind::UnaryExpression and (node.Name == "not" or node.Name == "!")) {
            return @Condition(node.Children[0]).Prec
        }
        if (@IsPresence(@Condition(node))) {
            return Writer.P_COMPARE
        }
        return Writer.P_UNARY
    }

    bool IsPositiveLiteral(Ast.Node node) {
        return @PositiveLiteral(node) > 0
    }

    << 3, ou um `const number N = 3` deste arquivo ou de um ligado; 0 se não for.
    float PositiveLiteral(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::LiteralExpression) {
            return Text.isNumber(node.Value) ? Text.toNumber(node.Value) : 0.0
        }
        optional<Ast.Node> known = null
        if (node.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(node.Name) and find(@Unit.Globals, node.Name)) {
            known = @Unit.Globals[node.Name]
        } else if (node.Kind == Ast.NodeKind::MemberExpression and node.Name != "[]") {
            optional<Frontend.Unit> unit = @LinkOf(node.Children[0])
            if (unit != null and find(unit.Globals, node.Name)) {
                known = unit.Globals[node.Name]
            }
        }
        if (known != null and known.IsConst and len(known.Children) > 0 and known.Children[0].Kind == Ast.NodeKind::LiteralExpression) {
            return @PositiveLiteral(known.Children[0])
        }
        return 0.0
    }

    Writer.Ex Binary(Ast.Node node) {
        string op = node.Name
        match (op) {
            ".:" => return @Concat(node)
            "and", "or" => {
                Writer.Ex first = @Truth(node.Children[0])
                @Open()
                @Narrow(node.Children[0], op == "and")
                Writer.Ex second = @Truth(node.Children[1])
                @Close()
                return @Logical(op, first, second)
            }
            ".." => {
                for (Ast.Node side in node.Children) {
                    string kind = @TypeOf(side)
                    if (kind != "" and kind != "any" and not Types.IsNumeric(kind)) {
                        @Error(node, "'..' é um intervalo de números, e veio " .: @Shown(kind) .: ": para juntar textos, use .:")
                        return @Make("nil", Writer.P_LITERAL, "")
                    }
                }
                return @Make(@Runtime("range") .: "(" .: @Expression(node.Children[0], "").Code .: ", " .: @Expression(node.Children[1], "").Code .: ")", Writer.P_PREFIX, "array<number>")
            }
            _ => {}
        }
        optional<Writer.Ex> short = @Inlined(node)
        if (short != null) {
            return short
        }
        Writer.Ex left = @Expression(node.Children[0], "")
        string wanted = left.Type
        if ((op == "==" or op == "!=") and node.Children[1].Kind == Ast.NodeKind::CallExpression) {
            << Comparar com um FindFirstChild ou GetAttribute que não achou nada vale.
            wanted = ""
        }
        Writer.Ex right = @Expression(node.Children[1], wanted)
        if (right.Type == "null" and @DefOf(left.Type) != null) {
            << Um tipo com operadores não aceita ser comparado com nil.
            left = @Make(@Wrap(left, Writer.P_LITERAL) .: " :: any", Writer.P_CAST, left.Type)
        }
        if ((op == "==" or op == "!=") and (@NeedsSame(left.Type) or @NeedsSame(right.Type)) and left.Type != "null" and right.Type != "null") {
            string same = @Runtime("equal") .: "(" .: left.Code .: ", " .: right.Code .: ")"
            if (op == "!=") {
                return @Make("not " .: same, Writer.P_UNARY, "bool")
            }
            return @Make(same, Writer.P_PREFIX, "bool")
        }
        if (@DefOf(left.Type) == null and @DefOf(right.Type) == null) {
            << Com um def no meio, quem decide é o operador dele.
            if (find(array<string>("+", "-", "*", "/", "%"), op) >= 0) {
                @CheckOperand(node, op, left.Type)
                @CheckOperand(node, op, right.Type)
            } else if (find(array<string>("<", ">", "<=", ">="), op) >= 0) {
                for (string type in array<string>(left.Type, right.Type)) {
                    if (@RobloxName(type) != "" or @EnumOf(type) != null) {
                        @Error(node, "'" .: op .: "' não funciona com " .: @Shown(Types.Strip(type)))
                        break
                    }
                }
            }
        }
        Writer.Ex value = @Operate(op, left, right, @IsPositiveLiteral(node.Children[1]))
        if (op == "*" and value.Type == "number") {
            << 0 * -5 é -0 no Luau. Vezes um número positivo, só se já era.
            bool positive = @IsPositiveLiteral(node.Children[0]) or @IsPositiveLiteral(node.Children[1]) or (left.Positive and right.Positive)
            value.HasZeroSign = left.HasZeroSign or right.HasZeroSign or not positive
        }
        if (op == "%" and value.Type == "number") {
            value.Limit = Math.floor(Math.max(@PositiveLiteral(node.Children[1]) - 1.0, 0.0))
        }
        return value
    }

    << `part["Name"]`: só texto, array e dicionário têm [ ].
    void CheckIndexed(Ast.Node node, string type) {
        if (@IsInstance(type)) {
            @Error(node, @RobloxName(type) .: " não tem [ ]: use .Nome para uma propriedade e FindFirstChild(nome) para um filho")
        } else if (@RobloxName(type) != "") {
            @Error(node, @Shown(Types.Strip(type)) .: " não tem [ ]")
        }
    }

    << Uma conta com algo que nunca é número: o Luau só falharia rodando.
    void CheckOperand(Ast.Node node, string op, string type) {
        string plain = Types.Strip(type)
        string base = Types.Base(plain)
        if (find(array<string>("string", "bool", "array", "dictionary", "func", "signal", "void"), base) >= 0 or @IsInstance(plain) or @EnumOf(plain) != null or Text.startsWith(@RobloxName(plain), "Enum.")) {
            @Error(node, "'" .: op .: "' não funciona com " .: @Shown(plain))
        }
    }

    Writer.Ex Operate(string op, Writer.Ex left, Writer.Ex right, bool safeDivisor) {
        match (op) {
            "&" => return @Make("bit32.band(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "number")
            "|" => return @Make("bit32.bor(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "number")
            "^" => return @Make("bit32.bxor(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "number")
            "shl" => return @Make("bit32.lshift(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "number")
            "shr" => return @Make("bit32.rshift(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "number")
            "==", "!=", "<", "<=", ">", ">=" => {
                string written = op
                if (op == "!=") {
                    written = "~="
                }
                string side = Types.Strip(left.Type)
                if (op != "==" and op != "!=" and side != "" and not Types.IsBuiltIn(side) and not Text.contains(side, "$")) {
                    << T: o Luau não sabe que ele tem ordem.
                    left = @Make(@Wrap(left, Writer.P_LITERAL) .: " :: any", Writer.P_CAST, left.Type)
                }
                return @Make(@Wrap(left, Writer.P_COMPARE + 1) .: " " .: written .: " " .: @Wrap(right, Writer.P_COMPARE + 1), Writer.P_COMPARE, "bool")
            }
            _ => {}
        }
        string leftType = Types.Strip(left.Type)
        if (Text.contains(leftType, "<") and @DefOf(leftType) != null) {
            << O tipo de um def genérico não leva os operadores.
            left = @Make(@Wrap(left, Writer.P_LITERAL) .: " :: any", Writer.P_CAST, left.Type)
        }
        string rightType = Types.Strip(right.Type)
        string type = @ArithmeticType(op, leftType, rightType)
        bool positive = left.Positive and right.Positive and op != "-"
        if (op == "+" or op == "-") {
            return Writer.Ex {
                Code = @Wrap(left, Writer.P_ADD) .: " " .: op .: " " .: @Wrap(right, Writer.P_ADD + 1), Prec = Writer.P_ADD, Type = type,
                Positive = positive, HasZeroSign = left.HasZeroSign and (op == "-" or right.HasZeroSign)
            }
        }
        string written = op
        if (Types.IsInt(leftType) and Types.IsInt(rightType) and op != "*") {
            if (left.Positive and safeDivisor) {
                if (op == "/") {
                    written = "//"
                }
            } else if (safeDivisor) {
                << O divisor nunca é 0: a mesma conta, sem chamar o Clpp. O `+ 0`
                << tira o sinal do zero (-2 / 3 é 0, não -0).
                string sum = "math.modf(" .: @Wrap(left, Writer.P_MUL) .: " / " .: right.Code .: ") + 0"
                if (op == "%") {
                    sum = "math.fmod(" .: left.Code .: ", " .: right.Code .: ") + 0"
                }
                return @Make(sum, Writer.P_ADD, "number")
            } else {
                string helper = "idiv"
                if (op == "%") {
                    helper = "imod"
                }
                return @Make(@Runtime(helper) .: "(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "number")
            }
        } else if (op == "%" and Types.IsNumeric(leftType)) {
            << O resto da CL++ tem o sinal do primeiro número, como o fmod.
            return @Make("math.fmod(" .: left.Code .: ", " .: right.Code .: ")", Writer.P_PREFIX, "float")
        }
        return Writer.Ex {
            Code = @Wrap(left, Writer.P_MUL) .: " " .: written .: " " .: @Wrap(right, Writer.P_MUL + 1), Prec = Writer.P_MUL, Type = type,
            Positive = positive
        }
    }

    string ArithmeticType(string op, string left, string right) {
        if (Types.IsInt(left) and Types.IsInt(right)) {
            return "number"
        }
        if (Types.IsNumeric(left) and Types.IsNumeric(right)) {
            return "float"
        }
        string method = "__add"
        match (op) {
            "-" => method = "__sub"
            "*" => method = "__mul"
            "/" => method = "__div"
            "%" => method = "__mod"
            _ => {}
        }
        if (@DefOf(left) != null) {
            return @Member(left, method).Type
        }
        if (@RobloxName(left) != "") {
            string other = right
            if (@RobloxName(right) != "") {
                other = @RobloxName(right)
            }
            return @ApiType(@Api.Operate(@RobloxName(left), op, other))
        }
        if (Types.IsNumeric(left) and @RobloxName(right) != "") {
            << 2 * v
            return @ApiType(@Api.Operate(@RobloxName(right), op, "float"))
        }
        return ""
    }

    Writer.Ex Conditional(Ast.Node node, string wanted) {
        Writer.Ex test = @Condition(node.Children[0])
        @Open()
        @Narrow(node.Children[0], true)
        Writer.Ex yes = @Fit(node.Children[1], wanted)
        @Close()
        @Open()
        @Narrow(node.Children[0], false)
        Writer.Ex no = @Fit(node.Children[2], wanted)
        @Close()
        string type = yes.Type
        if (type == "null") {
            type = "optional<" .: no.Type .: ">"
        } else if (no.Type == "null") {
            type = "optional<" .: yes.Type .: ">"
        } else if (Types.IsInt(yes.Type) and Types.IsFloat(no.Type)) {
            type = "float"
        }
        Writer.Ex value = @Make("if " .: test.Code .: " then " .: yes.Code .: " else " .: no.Code, Writer.P_IF, type)
        bool mixed = (Types.IsInt(yes.Type) and Types.IsFloat(no.Type)) or (Types.IsFloat(yes.Type) and Types.IsInt(no.Type))
        if (mixed or yes.Text != "" or no.Text != "") {
            << `ok ? 1 : 2.5`: cada lado escrito do jeito dele.
            value.Text = "if " .: test.Code .: " then " .: @TextOf(yes, true).Code .: " else " .: @TextOf(no, true).Code
        }
        value.HasZeroSign = yes.HasZeroSign or no.HasZeroSign
        return value
    }

    << `{ ... }`: um array, um dicionário, ou um def quando é o tipo esperado.
    Writer.Ex Collection(Ast.Node node, string wanted) {
        string target = Types.Strip(wanted)
        if (@DefOf(target) != null) {
            array<Ast.Node> fields = {}
            for (Ast.Node entry in node.Children) {
                if (entry.Kind == Ast.NodeKind::ExpressionStatement and len(entry.Children) == 2) {
                    push(fields, Ast.Node {
                        Kind = Ast.NodeKind::FieldInitializer, Name = entry.Children[0].Name,
                        StartToken = entry.StartToken, EndToken = entry.EndToken, Children = array<Ast.Node>({ entry.Children[1] })
                    })
                }
            }
            return @Build(node, target, fields)
        }
        if (node.Kind == Ast.NodeKind::ArrayLiteral) {
            string element = ""
            if (Types.Base(target) == "array") {
                element = Types.Arg(target, 0)
            }
            array<string> codes = {}
            string found = ""
            for (Ast.Node item in node.Children) {
                Writer.Ex value = @Expression(item, element)
                if (not Types.IsNumeric(element)) {
                    value = @Convert(value, element)
                }
                if (found == "" or Types.IsFloat(value.Type)) {
                    found = value.Type
                }
                push(codes, value.Code)
            }
            string type = target
            if (Types.Base(target) != "array" and Types.Base(target) != "dictionary") {
                type = "array<" .: found .: ">"
            }
            string items = "{}"
            if (len(codes) > 0) {
                items = @Table(codes)
            }
            string kind = @PackKind(type)
            if (kind == "optional" and len(codes) > 0 and len(codes) < 100) {
                << Como argumentos os null contam; uma função aceita perto de 250.
                return @Make(@Runtime("sparse") .: "(" .: Text.join(codes, ", ") .: ")", Writer.P_PREFIX, type)
            }
            if (kind == "optional" and len(codes) > 0) {
                items = items .: " :: any, " .: len(codes)
            }
            if (kind != "") {
                return @Make(@Packed(type, items), Writer.P_PREFIX, type)
            }
            return @Make(items, Writer.P_LITERAL, type)
        }
        string valueType = ""
        if (Types.Base(target) == "dictionary") {
            valueType = Types.Arg(target, 1)
            @CheckHeld(node, target, "")
        }
        array<string> codes = {}
        string key = ""
        string value = ""
        for (Ast.Node entry in node.Children) {
            Ast.Node name = entry.Children[0]
            Writer.Ex item = @Fit(entry.Children[1], valueType)
            if (not Types.IsOptional(valueType)) {
                @CheckHeld(entry, target, item.Type)
            }
            string written = ""
            key = "string"
            if (name.Kind == Ast.NodeKind::IdentifierExpression and name.Value == "bare") {
                written = @KeyText(name.Name)
            } else {
                Writer.Ex index = @Expression(name, "")
                key = index.Type
                written = "[" .: index.Code .: "]"
                if (index.IsText) {
                    written = @KeyText(index.Value)
                }
            }
            if (value == "" or Types.IsFloat(item.Type)) {
                value = item.Type
            }
            push(codes, written .: " = " .: item.Code)
        }
        string type = target
        if (Types.Base(target) != "dictionary") {
            type = "dictionary<" .: key .: "," .: value .: ">"
        }
        if (len(codes) == 0) {
            return @Make("{}", Writer.P_LITERAL, type)
        }
        return @Make(@Table(codes), Writer.P_LITERAL, type)
    }

    string KeyText(string key) {
        if (Names.IsIdentifier(key)) {
            return key
        }
        return "[" .: Names.Quote(key) .: "]"
    }

    << `{ a, b }`, ou um item por linha quando passa de 100 colunas.
    string Table(array<string> codes) {
        string flat = "{ " .: Text.join(codes, ", ") .: " }"
        if (len(flat) + @Indent * 4 <= 100 or Text.contains(flat, "\n")) {
            return flat
        }
        string out = "{\n"
        for (string code in codes) {
            out = out .: @Tabs() .: "\t" .: code .: ",\n"
        }
        return out .: @Tabs() .: "}"
    }

    << Uma conversão que nunca dá certo: a CL++ para com esse erro.
    Writer.Ex Failed(string message, string type) {
        return @Make(@Runtime("fail") .: "(" .: Names.Quote(message) .: ")", Writer.P_PREFIX, type)
    }

    Writer.Ex Typed(Ast.Node node) {
        string type = @Qualify(node.TypeName, @Unit)
        Writer.Ex value = @Expression(node.Children[0], type)
        Ast.Node inner = node.Children[0]
        bool negative = inner.Kind == Ast.NodeKind::UnaryExpression and inner.Name == "-"
        if (negative) {
            inner = inner.Children[0]
        }
        if (Types.IsSized(type) and inner.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(inner.Value)) {
            float written = Text.toNumber(inner.Value)
            if (negative) {
                written = -written
            }
            if (type == "f16" and (written > 65504 or written < -65504)) {
                return @Failed(value.Code .: " does not fit in f16 (largest is 65504)", type)
            }
            if (Types.IsInt(type) and (written < Types.Lowest(type) or written > Types.Highest(type))) {
                return @Failed(value.Code .: " does not fit in " .: type .: " (range " .: Types.Lowest(type) .: " .. " .: Types.Highest(type) .: ")", type)
            }
        }
        if (type == "string" and Types.IsNumeric(value.Type)) {
            return @Failed("expected string, got number", type)
        }
        if (Types.IsInt(type)) {
            if (Types.IsFloat(value.Type) or not Types.IsNumeric(value.Type)) {
                return @Make(@Runtime("whole") .: "(" .: value.Code .: ")", Writer.P_PREFIX, type)
            }
            Writer.Ex kept = @Convert(value, type)
            return Writer.Ex { Code = kept.Code, Prec = kept.Prec, Type = type, Positive = value.Positive or Types.IsUnsigned(type) }
        }
        if (Types.IsSized(type)) {
            return @Convert(value, type)
        }
        if (Types.IsFloat(type) or type == value.Type or type == "") {
            return Writer.Ex { Code = value.Code, Prec = value.Prec, Type = type, Positive = value.Positive }
        }
        if (type == "string") {
            return @TextOf(value, false)
        }
        return @Make(@Wrap(value, Writer.P_LITERAL) .: " :: " .: @TypeText(type), Writer.P_CAST, type)
    }

    << Um teste de `:is<T>` sobre um valor já escrito.
    Writer.Ex TypeTest(Writer.Ex value, string type) {
        string code = value.Code
        if (Types.IsOptional(type)) {
            Writer.Ex none = @Make(@Wrap(value, Writer.P_COMPARE + 1) .: " == nil", Writer.P_COMPARE, "bool")
            return @Logical("or", none, @TypeTest(Writer.Ex { Code = code, Prec = value.Prec }, Types.Strip(type)))
        }
        if (Types.IsInt(type) and type != "number" and value.Type != type and not Types.IsFloat(value.Type)) {
            return @Make(@Runtime("isInt") .: "(" .: code .: ", " .: Types.Lowest(type) .: ", " .: Types.Highest(type) .: ")", Writer.P_PREFIX, "bool")
        }
        if (Types.IsNumeric(value.Type) and Types.IsNumeric(type)) {
            return @Make("" .: (Types.IsInt(value.Type) == Types.IsInt(type)), Writer.P_LITERAL, "bool")
        }
        if (Types.IsInt(type)) {
            return @Make(@Runtime("isWhole") .: "(" .: code .: ")", Writer.P_PREFIX, "bool")
        }
        string plain = ""
        match (Types.Base(type)) {
            "float" => plain = "number"
            "string" => plain = "string"
            "bool" => plain = "boolean"
            "func" => plain = "function"
            "null" => return @Make(@Wrap(value, Writer.P_COMPARE + 1) .: " == nil", Writer.P_COMPARE, "bool")
            "array" => {
                string element = Types.Arg(type, 0)
                if (element == "" or element == "any") {
                    return @Make(@Runtime("isArray") .: "(" .: code .: ")", Writer.P_PREFIX, "bool")
                }
                Writer.Ex test = @TypeTest(@Make("item", Writer.P_PREFIX, ""), element)
                return @Make(@Runtime("isArray") .: "(" .: code .: ", function(item: any): boolean return " .: test.Code .: " end)", Writer.P_PREFIX, "bool")
            }
            "dictionary" => return @Make(@Runtime("isDictionary") .: "(" .: code .: ")", Writer.P_PREFIX, "bool")
            _ => {}
        }
        if (Types.IsFloat(type)) {
            plain = "number"
        }
        if (plain != "") {
            return @Make("type(" .: code .: ") == \"" .: plain .: "\"", Writer.P_COMPARE, "bool")
        }
        if (@IsInstance(type)) {
            if (@IsInstance(value.Type) and not Types.IsOptional(value.Type)) {
                return @Make(@Wrap(value, Writer.P_PREFIX) .: ":IsA(" .: Names.Quote(@RobloxName(type)) .: ")", Writer.P_PREFIX, "bool")
            }
            return @Make(@Runtime("cast") .: "(" .: code .: ", " .: Names.Quote(@RobloxName(type)) .: ") ~= nil", Writer.P_COMPARE, "bool")
        }
        if (@RobloxName(type) != "") {
            return @Make("typeof(" .: code .: ") == " .: Names.Quote(@RobloxName(type)), Writer.P_COMPARE, "bool")
        }
        string helper = "isDef"
        if (@EnumOf(type) != null) {
            helper = "isEnum"
        }
        return @Make(@Runtime(helper) .: "(" .: code .: ", " .: @Reference(type) .: ")", Writer.P_PREFIX, "bool")
    }

    Writer.Ex Is(Ast.Node node) {
        Writer.Ex value = @Expression(node.Children[0], "")
        optional<Writer.Ex> all = null
        for (string written in Text.split(node.TypeName, "|")) {
            Writer.Ex test = @TypeTest(value, @Qualify(Text.trim(written), @Unit))
            if (all == null) {
                all = test
            } else {
                all = @Logical("or", all, test)
            }
        }
        Writer.Ex result = @Make("false", Writer.P_LITERAL, "bool")
        if (all != null) {
            result = all
        }
        if (node.Name == "isnt") {
            return @Make("not " .: @Wrap(result, Writer.P_UNARY), Writer.P_UNARY, "bool")
        }
        return result
    }
}
