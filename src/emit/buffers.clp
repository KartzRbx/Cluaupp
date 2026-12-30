<< Textos, e listas de tipos compactos guardadas em buffers.
!as Buffers

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "./types.clp" as Types
link "./names.clp" as Names
link "./writer.clp" as Writer
link "./resolver.clp" as Resolver

export abstract def Buffers:Resolver.Resolver {

    << ------------------------------------------------------------ de cima
    << Escritos numa camada de cima, usados já aqui.

    Writer.Ex Convert(Writer.Ex value, string type) {
        report("Convert: escrito em expressions.clp")
    }

    bool IsPositiveLiteral(Ast.Node node) {
        report("IsPositiveLiteral: escrito em expressions.clp")
    }

    string PlaceCode(Ast.Node place) {
        report("PlaceCode: escrito em statements.clp")
    }

    << ------------------------------------------------------------ buffers

    << Um array que mora num buffer: "i16", "f32"..., "record" para um value def
    << só de campos compactos, "optional" para uma lista que pode ter null (o Luau
    << perderia a conta dela), ou "" quando é uma tabela comum.
    string PackKind(string type) {
        string plain = Types.Strip(type)
        if (Types.Base(plain) != "array") {
            return ""
        }
        string element = Types.Arg(plain, 0)
        if (Types.IsCompact(element)) {
            return element
        }
        if (Types.IsOptional(element)) {
            return "optional"
        }
        if (@RecordSize(element) > 0) {
            return "record"
        }
        return ""
    }

    << Quantos bytes um value def ocupa num buffer (0: não cabe em um).
    number RecordSize(string type) {
        optional<Ast.Node> node = @DefOf(type)
        if (node == null or not node.IsValue or node.TypeName != "") {
            return 0
        }
        number size = 0
        bool compact = false
        for (Writer.Field field in @Fields(type)) {
            if (not Types.IsNumeric(field.Type) and field.Type != "bool") {
                return 0
            }
            if (Types.IsCompact(field.Type)) {
                compact = true
            }
            size += Types.Bytes(field.Type)
        }
        if (not compact) {
            return 0
        }
        return size
    }

    << O tipo de dentro ainda não é conhecido (T, auto): pode ser um buffer.
    bool IsOpen(string type) {
        string plain = Types.Strip(type)
        if (Types.Base(plain) != "array") {
            return plain == ""
        }
        string element = Types.Arg(plain, 0)
        return element == "" or element == "any" or (not Types.IsBuiltIn(Types.Base(element)) and not Text.contains(element, "$"))
    }

    << `Clpp.packed("i16", { 1, 2 })`
    string Packed(string type, string items) {
        string kind = @PackKind(type)
        if (kind == "optional") {
            if (items == "" or items == "{}") {
                return @Runtime("sparse") .: "()"
            }
            return @Runtime("toSparse") .: "(" .: items .: ")"
        }
        string layout = Names.Quote(kind)
        if (kind == "record") {
            layout = @Reference(Types.Arg(Types.Strip(type), 0)) .: ".__layout"
        }
        if (items == "" or items == "{}") {
            return @Runtime("packed") .: "(" .: layout .: ")"
        }
        return @Runtime("packed") .: "(" .: layout .: ", " .: items .: ")"
    }

    << Onde o item começa no buffer: `i * 2`, já calculado quando é um literal.
    string Offset(Ast.Node index, number size, number extra) {
        if (index.Kind == Ast.NodeKind::LiteralExpression and (index.Value == "0" or @IsPositiveLiteral(index))) {
            return "" .: (Text.toNumber(index.Value) * size + extra)
        }
        Writer.Ex value = @Expression(index, "number")
        string code = value.Code
        if (size > 1) {
            code = @Wrap(value, Writer.P_MUL) .: " * " .: size
        } else if (extra > 0) {
            code = @Wrap(value, Writer.P_ADD)
        }
        if (extra > 0) {
            return code .: " + " .: extra
        }
        return code
    }

    << `lista[i].Campo` de um array de registros: lê só o campo.
    optional<Writer.Ex> RecordField(Ast.Node node) {
        Ast.Node owner = node.Children[0]
        if (@Settings.IsChecked or owner.Kind != Ast.NodeKind::MemberExpression or owner.Name != "[]") {
            return null
        }
        string type = @TypeOf(owner.Children[0])
        if (@PackKind(type) != "record" or @TypeOf(owner.Children[1]) == "") {
            return null
        }
        string element = Types.Arg(Types.Strip(type), 0)
        number offset = 0
        for (Writer.Field field in @Fields(element)) {
            if (field.Name == node.Name) {
                string code = "buffer.read" .: Types.Access(field.Type) .: "(" .: @Wrap(@Expression(owner.Children[0], ""), Writer.P_PREFIX) .: ".data, " .: @Offset(owner.Children[1], @RecordSize(element), offset) .: ")"
                if (field.Type == "bool") {
                    return @Make(code .: " ~= 0", Writer.P_COMPARE, "bool")
                }
                return Writer.Ex { Code = code, Prec = Writer.P_PREFIX, Type = field.Type, Positive = Types.IsUnsigned(field.Type) }
            }
            offset += Types.Bytes(field.Type)
        }
        return null
    }

    << O comando que guarda `value` em um lugar, no buffer ou na tabela.
    string Store(Ast.Node place, string value) {
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name == "[]") {
            Writer.Ex owner = @Expression(place.Children[0], "")
            string kind = @PackKind(owner.Type)
            if (kind != "" and (kind != "optional" or @Settings.IsChecked)) {
                string list = @Wrap(owner, Writer.P_PREFIX)
                if (kind == "record" or @Settings.IsChecked) {
                    return @Runtime("set") .: "(" .: owner.Code .: ", " .: @Expression(place.Children[1], "number").Code .: ", " .: value .: ")"
                }
                string stored = value
                if (kind == "f16") {
                    stored = @Runtime("f16") .: "(" .: value .: ")"
                }
                return "buffer.write" .: Types.Access(kind) .: "(" .: list .: ".data, " .: @Offset(place.Children[1], Types.Bytes(kind), 0) .: ", " .: stored .: ")"
            }
            if (@Settings.IsChecked and Types.Base(Types.Strip(owner.Type)) == "array") {
                return @Runtime("set") .: "(" .: owner.Code .: ", " .: @Expression(place.Children[1], "").Code .: ", " .: value .: ")"
            }
        }
        return @PlaceCode(place) .: " = " .: value
    }

    << `hit.Parent.Name`: o Luau quer saber que o Parent existe. Se não existir,
    << é um erro rodando, como na CL++.
    Writer.Ex Present(Writer.Ex value) {
        if (not value.MayBeNull) {
            return value
        }
        string type = Types.Strip(value.Type)
        return @Make(value.Code .: " :: " .: @RobloxName(type), Writer.P_CAST, type)
    }

    << `Model m = part.Parent`: o Luau só aceita uma classe mais específica com
    << uma conversão. Numa optional, o que não é da classe vira nil.
    Writer.Ex AsClass(Writer.Ex value, string type) {
        string given = @RobloxName(value.Type)
        string wanted = @RobloxName(type)
        bool narrower = given != wanted and @Api.IsA(wanted, given)
        if (Types.IsOptional(type)) {
            if (narrower) {
                return @Make(@Runtime("cast") .: "(" .: value.Code .: ", " .: Names.Quote(wanted) .: ") :: " .: wanted .: "?", Writer.P_CAST, type)
            }
        } else if (narrower or value.MayBeNull) {
            return @Make(@Wrap(value, Writer.P_LITERAL) .: " :: " .: wanted, Writer.P_CAST, type)
        }
        return value
    }

    bool IsArrayOfInstances(string type) {
        string plain = Types.Strip(type)
        return Types.Base(plain) == "array" and @IsInstance(Types.Arg(plain, 0))
    }

    << `c.PrimaryPart`, para lembrar o que um teste já provou.
    string PathOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression) {
            return node.Name
        }
        if (node.Kind == Ast.NodeKind::ThisExpression) {
            return "@"
        }
        if (node.Kind == Ast.NodeKind::MemberExpression and node.Name != "[]") {
            string owner = @PathOf(node.Children[0])
            if (owner != "") {
                return owner .: "." .: node.Name
            }
        }
        return ""
    }

    bool IsProved(Ast.Node node) {
        string path = @PathOf(node)
        return path != "" and @IsLocal(path)
    }

    << Um valor já no formato do lugar onde ele vai ficar.
    Writer.Ex Fit(Ast.Node node, string wanted) {
        return @Convert(@Expression(node, wanted), wanted)
    }

    << O segundo argumento do Clpp.text: como escrever floats e enums.
    string Shape(string type) {
        string plain = Types.Strip(type)
        if (plain == "f32" or plain == "f16") {
            return Names.Quote(plain)
        }
        if (Types.IsFloat(plain)) {
            return "\"float\""
        }
        if (find(array<string>("", "optional"), @PackKind(plain)) < 0) {
            return ""
        }
        if (@EnumOf(plain) != null) {
            return @Reference(plain)
        }
        string inner = ""
        array<string> parts = {}
        match (Types.Base(plain)) {
            "array" => inner = @Shape(Types.Arg(plain, 0))
            "dictionary" => {
                inner = @Shape(Types.Arg(plain, 1))
                if (Types.IsNumeric(Types.Arg(plain, 0))) {
                    << Com chaves 1, 2, 3 ele seria escrito como uma lista.
                    push(parts, "map = true")
                }
            }
            _ => {}
        }
        if (inner != "") {
            push(parts, "of = " .: inner)
        }
        if (len(parts) == 0) {
            return ""
        }
        return "{ " .: Text.join(parts, ", ") .: " }"
    }

    << Um valor em texto do jeito da CL++. `joined`: vai para um `{...}` ou
    << `..`, onde um inteiro já sai certo.
    Writer.Ex TextOf(Writer.Ex value, bool joined) {
        if (value.Type == "string") {
            return value
        }
        if (value.Text != "") {
            number prec = Text.startsWith(value.Text, "if ") ? Writer.P_IF : Writer.P_PREFIX
            if (joined or Text.startsWith(value.Text, "Clpp.")) {
                return @Make(value.Text, prec, "string")
            }
            return @Make("tostring(" .: value.Text .: ")", Writer.P_PREFIX, "string")
        }
        if (Types.IsInt(value.Type)) {
            if (value.HasZeroSign) {
                value = @Make(@Wrap(value, Writer.P_ADD) .: " + 0", Writer.P_ADD, value.Type)
            }
            if (joined) {
                return value
            }
            return @Make("tostring(" .: value.Code .: ")", Writer.P_PREFIX, "string")
        }
        if (value.Type == "f32" or value.Type == "f16") {
            return @Make(@Runtime("float") .: "(" .: value.Code .: ", " .: Names.Quote(value.Type) .: ")", Writer.P_PREFIX, "string")
        }
        if (Types.IsFloat(value.Type)) {
            return @Make(@Runtime("float") .: "(" .: value.Code .: ")", Writer.P_PREFIX, "string")
        }
        if (value.Type == "bool") {
            if (joined) {
                return @Make("tostring(" .: value.Code .: ")", Writer.P_PREFIX, "string")
            }
            return @Make("tostring(" .: value.Code .: ")", Writer.P_PREFIX, "string")
        }
        string shape = @Shape(value.Type)
        if (shape != "") {
            shape = ", " .: shape
        }
        return @Make(@Runtime("text") .: "(" .: value.Code .: shape .: ")", Writer.P_PREFIX, "string")
    }

    void ConcatParts(Ast.Node node, array<Writer.Ex> parts) {
        if (node.Kind == Ast.NodeKind::BinaryExpression and node.Name == ".:") {
            @ConcatParts(node.Children[0], parts)
            @ConcatParts(node.Children[1], parts)
            return
        }
        push(parts, @Expression(node, ""))
    }

    << `"a" .: x .: "b"` -> `a{x}b`; só valores, sem texto fixo -> x .. y.
    Writer.Ex Concat(Ast.Node node) {
        array<Writer.Ex> raw = {}
        @ConcatParts(node, raw)
        array<Writer.Ex> parts = {}
        bool fixed = false
        bool dynamic = false
        for (Writer.Ex part in raw) {
            if (part.IsText) {
                if (part.Value == "") {
                    continue
                }
                fixed = true
                if (len(parts) > 0 and parts[len(parts) - 1].IsText) {
                    Writer.Ex last = parts[len(parts) - 1]
                    string value = last.Value .: part.Value
                    parts[len(parts) - 1] = Writer.Ex {
                        Code = Names.Quote(value), Prec = Writer.P_LITERAL, Type = "string", IsText = true, Value = value
                    }
                    continue
                }
                push(parts, part)
            } else {
                dynamic = true
                push(parts, part)
            }
        }
        if (len(parts) == 0) {
            return Writer.Ex { Code = "\"\"", Prec = Writer.P_LITERAL, Type = "string", IsText = true, Value = "" }
        }
        if (len(parts) == 1) {
            return @TextOf(parts[0], false)
        }
        if (fixed and dynamic) {
            string code = "`"
            array<string> pieces = {}
            for (Writer.Ex part in parts) {
                number before = len(code)
                if (part.IsText) {
                    string quoted = Names.Quote(part.Value)
                    string inner = Text.replace(quoted[1 .. len(quoted) - 1], "\\\"", "\"")
                    code = code .: Text.replace(Text.replace(inner, "`", "\\`"), "{", "\\{")
                } else {
                    string value = @TextOf(part, true).Code
                    if (Text.startsWith(value, "{")) {
                        value = "(" .: value .: ")"
                    }
                    code = code .: "{" .: value .: "}"
                }
                push(pieces, code[before .. len(code)])
            }
            if (len(code) + @Indent * 4 > 110) {
                return @LongText(parts, pieces)
            }
            return @Make(code .: "`", Writer.P_LITERAL, "string")
        }
        array<string> codes = {}
        for (Writer.Ex part in parts) {
            push(codes, @Wrap(@TextOf(part, true), Writer.P_CONCAT + 1))
        }
        return @Make(Text.join(codes, " .. "), Writer.P_CONCAT, "string")
    }

    << Um texto comprido demais para uma linha: vários, juntados com `..`.
    Writer.Ex LongText(array<Writer.Ex> parts, array<string> pieces) {
        array<string> texts = {}
        string text = ""
        bool dynamic = false
        for (number i in 0 .. len(pieces)) {
            text = text .: pieces[i]
            dynamic = dynamic or not parts[i].IsText
            bool last = i == len(pieces) - 1
            if (last or len(text) + len(pieces[i + 1]) > 80) {
                if (dynamic) {
                    push(texts, "`" .: text .: "`")
                } else {
                    push(texts, parts[i].Code)
                }
                text = ""
                dynamic = false
            }
        }
        if (len(texts) == 1) {
            return @Make(texts[0], Writer.P_LITERAL, "string")
        }
        return @Make(Text.join(texts, " .. "), Writer.P_CONCAT, "string")
    }
}
