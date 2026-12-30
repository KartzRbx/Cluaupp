<< Criar objetos, e a descrição de um def para salvar.
!as Objects

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api
link "./types.clp" as Types
link "./names.clp" as Names
link "./writer.clp" as Writer
link "./calls.clp" as Calls

export abstract def Objects:Calls.Calls {

    << ------------------------------------------------------------ de cima
    << Escritos numa camada de cima, usados já aqui.

    void CollectNames(Ast.Node node, dictionary<string, bool> names) {
        report("CollectNames: escrito em statements.clp")
    }

    << ------------------------------------------------------------ objetos

    Writer.Ex Construct(Ast.Node node, string wanted) {
        Ast.Node path = node.Children[0]
        string type = @ScopeType(path)
        if (path.TypeName != "") {
            type = @Qualify(path.TypeName, @Unit)
        }
        if (Types.Base(Types.Strip(wanted)) == type) {
            type = Types.Strip(wanted)
        }
        if (@IsTree(node)) {
            return @TreeValue(node, type)
        }
        if (@RobloxName(type) != "") {
            return @CreateInstance(node, type)
        }
        if (@DefOf(type) == null) {
            @Error(node, "'" .: path.Name .: "' não é um def")
            return @Make("nil", Writer.P_LITERAL, "")
        }
        array<Ast.Node> fields = {}
        number i = 1
        while (i < len(node.Children)) {
            push(fields, node.Children[i])
            i += 1
        }
        return @Build(node, type, fields)
    }

    << O valor inicial de um tipo, ou "nil".
    string ZeroValue(string type) {
        if (Types.IsNumeric(type)) {
            return "0"
        }
        if (@PackKind(type) != "") {
            return @Packed(type, "")
        }
        match (Types.Base(type)) {
            "string" => return "\"\""
            "bool" => return "false"
            "array", "dictionary" => return "{}"
            _ => {}
        }
        return "nil"
    }

    << O valor não depende da hora em que é calculado: literais, constantes e os
    << tipos de dados da Roblox (Color3.fromRGB, Vector3.zero, Enum.X::Y).
    bool IsPure(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression => return true
            Ast.NodeKind::ArrayLiteral, Ast.NodeKind::DictionaryLiteral, Ast.NodeKind::TypedCollectionExpression, Ast.NodeKind::ExpressionStatement, Ast.NodeKind::UnaryExpression, Ast.NodeKind::TypedExpression => {
                if (node.TypeName == "postfix") {
                    return false
                }
                for (Ast.Node child in node.Children) {
                    if (not @IsPure(child)) {
                        return false
                    }
                }
                return true
            }
            Ast.NodeKind::BinaryExpression => {
                return node.Name != ".." and @IsPure(node.Children[0]) and @IsPure(node.Children[1])
            }
            Ast.NodeKind::IdentifierExpression => {
                return node.Value == "bare" or (not @IsLocal(node.Name) and find(@Unit.Globals, node.Name) and @IsConstant(@Unit.Globals[node.Name]))
            }
            Ast.NodeKind::MemberExpression => {
                if (node.Name == "[]") {
                    return false
                }
                optional<Frontend.Unit> linked = @LinkOf(node.Children[0])
                if (linked != null) {
                    return find(linked.Globals, node.Name) and linked.Globals[node.Name].IsConst
                }
                return @NativeOf(node.Children[0]) == "math" or @IsDataType(node.Children[0])
            }
            Ast.NodeKind::ScopeExpression => return Text.startsWith(@ScopeType(node.Children[0]), "rbx$Enum.")
            Ast.NodeKind::CallExpression => {
                Ast.Node maker = node.Children[0]
                if (maker.Kind == Ast.NodeKind::MemberExpression and maker.Name != "[]") {
                    maker = maker.Children[0]
                }
                if (not @IsDataType(maker)) {
                    return false
                }
                for (Ast.Node argument in node.Children[1 .. len(node.Children)]) {
                    if (not @IsPure(argument)) {
                        return false
                    }
                }
                return true
            }
            _ => {}
        }
        return false
    }

    << Vector3, Color3, TweenInfo...: não as bibliotecas (task) nem as classes.
    bool IsDataType(Ast.Node node) {
        optional<Api.Class> known = @StaticOf(node)
        return known != null and known.Kind == "type"
    }

    << Um padrão que qualquer arquivo pode escrever: não usa nomes deste.
    bool IsPortable(Ast.Node value, string type) {
        if (value.Kind == Ast.NodeKind::ArrayLiteral) {
            return len(value.Children) == 0 and @DefOf(Types.Strip(type)) == null
        }
        dictionary<string, bool> names = {}
        @CollectNames(value, names)
        for (string name in names) {
            if (find(@Unit.Globals, name) or find(@Unit.Links, name) or find(@Unit.Natives, name)) {
                return false
            }
        }
        return value.Kind == Ast.NodeKind::LiteralExpression or (@RobloxName(type) != "" and @IsPure(value))
    }

    << Algum arquivo do programa muda esta lista `const`?
    bool IsChangedList(Ast.Node node) {
        for (Frontend.Unit unit in @Program.Units) {
            if (unit.Path != @Unit.Path and not node.IsExported) {
                continue
            }
            for (Ast.Node child in unit.Module.Declarations) {
                if (Writer.ChangesList(child, node.Name)) {
                    return true
                }
            }
        }
        return false
    }

    << Um `{ ... }` que cria um def do projeto precisa da definição dele, que
    << vem depois das constantes.
    bool IsConstant(Ast.Node node) {
        return node.IsConst and len(node.Children) > 0 and @IsPure(node.Children[0]) and not Text.contains(Text.replace(@Qualify(node.TypeName, @Unit), "rbx$", ""), "$")
    }

    << Um `{ ... }` que cria um def (ou uma lista com alguns) só funciona depois
    << das definições. Uma lista vazia não cria nenhum.
    bool NeedsDef(Ast.Node node, string type) {
        if (not Text.contains(type, "$") or node.Kind == Ast.NodeKind::LiteralExpression) {
            return false
        }
        return len(node.Children) > 0 or (Types.Base(type) != "array" and Types.Base(type) != "dictionary")
    }

    << ------------------------------------------------------------ salvar

    << O Schema<T> das libs: o gerador preenche, porque só ele sabe os campos
    << de T.
    bool IsSchema(string type) {
        optional<Frontend.Unit> unit = @UnitOf(type)
        return unit != null and @NameOf(type) == "Schema"
            and (Text.endsWith(unit.Path, "cluaupp/Schema.clp") or Text.endsWith(unit.Path, "libs/Schema.clp"))
    }

    << A constante que descreve um def: os campos, e como criar um novo.
    string SchemaOf(Ast.Node node, string type) {
        if (find(@Schemas, type)) {
            return @Schemas[type]
        }
        if (find(@Describing, type) >= 0) {
            @Error(node, "não dá para salvar um " .: @NameOf(type) .: " dentro dele mesmo")
            return "nil"
        }
        string owner = @Reference(type)
        if (owner == "") {
            optional<Frontend.Unit> unit = @UnitOf(type)
            if (unit != null) {
                @Error(node, "para salvar um " .: @NameOf(type) .: ", este arquivo precisa do link de " .: unit.Path)
            }
            return "nil"
        }
        push(@Describing, type)
        number indent = @Indent
        @Indent = 1
        array<string> fields = {}
        number errors = len(@Errors)
        for (Writer.Field field in @Fields(type)) {
            string shape = @SavedAs(node, @NameOf(type) .: "." .: field.Name, field.Type)
            push(fields, "\t\t{ " .: Names.Quote(Names.Member(field.Name)) .: ", " .: shape .: " },")
        }
        @Indent = 2
        string made = "nil"
        if (len(@Errors) == errors) {
            << Sem repetir a queixa de um campo que nem pode ser salvo.
            made = @Build(node, type, array<Ast.Node>()).Code
        }
        @Indent = indent
        pop(@Describing)
        string name = @NameOf(type) .: "Schema"
        number copy = 2
        while (@IsTaken(name)) {
            name = @NameOf(type) .: "Schema" .: copy
            copy += 1
        }
        @Schemas[type] = name
        for (string line in array<string>("const " .: name .: " = " .: @Runtime("schema") .: "({", "\tdef = " .: owner .: ",", "\tnew = function(): " .: owner, "\t\treturn " .: made, "\tend,", "\tfields = {")) {
            push(@SchemaLines, line)
        }
        for (string line in fields) {
            push(@SchemaLines, line)
        }
        push(@SchemaLines, "\t},")
        push(@SchemaLines, "})")
        push(@SchemaLines, "")
        return name
    }

    bool IsTaken(string name) {
        for (string type in @Schemas) {
            if (@Schemas[type] == name) {
                return true
            }
        }
        return find(@Unit.Globals, name) or find(@Unit.Functions, name) or find(@Unit.Defs, name)
            or find(@Unit.Enums, name) or find(@Unit.Links, name) or find(@Unit.Aliases, name)
    }

    << Um enum em que nenhuma opção leva dados: é salvo só com o nome.
    bool IsPlainEnum(string type) {
        optional<Ast.Node> choice = @EnumOf(type)
        guard (choice) else {
            return false
        }
        for (Ast.Node member in choice.Children) {
            if (len(@VariantFields(type, member.Name)) > 0) {
                return false
            }
        }
        return true
    }

    << Como um campo é salvo; `place` é o nome dele nas mensagens.
    string SavedAs(Ast.Node node, string place, string type) {
        if (Types.IsNumeric(type) or type == "string" or type == "bool" or type == "any") {
            return Names.Quote(type)
        }
        string roblox = @RobloxName(type)
        if (find(array<string>("Vector3", "Vector2", "CFrame", "Color3", "UDim2"), roblox) >= 0 and not Types.IsOptional(type)) {
            return Names.Quote(roblox)
        }
        match (Types.Base(type)) {
            "optional" => return "{ kind = \"optional\", of = " .: @SavedAs(node, place, Types.Arg(type, 0)) .: " }"
            "array" => {
                string element = Types.Arg(type, 0)
                if (Types.IsOptional(element)) {
                    @Error(node, place .: ": uma lista com null no meio não pode ser salva")
                    return "nil"
                }
                string made = "{ kind = \"array\", of = " .: @SavedAs(node, place, element)
                string kind = @PackKind(type)
                if (kind == "record") {
                    made = made .: ", layout = " .: @Reference(element) .: ".__layout"
                } else if (kind != "") {
                    made = made .: ", layout = " .: Names.Quote(kind)
                }
                return made .: " }"
            }
            "dictionary" => {
                string key = Types.Arg(type, 0)
                string keyShape = Names.Quote(key)
                if (@IsPlainEnum(key)) {
                    keyShape = @SavedAs(node, place, key)
                } else if (key != "string" and not Types.IsInt(key)) {
                    @Error(node, place .: ": só dá para salvar um dicionário com chave string, número inteiro ou enum sem dados")
                    return "nil"
                }
                return "{ kind = \"dictionary\", key = " .: keyShape .: ", of = " .: @SavedAs(node, place, Types.Arg(type, 1)) .: " }"
            }
            _ => {}
        }
        if (@DefOf(type) != null) {
            return @SchemaOf(node, type)
        }
        optional<Ast.Node> choice = @EnumOf(type)
        if (choice != null) {
            array<string> variants = {}
            for (Ast.Node member in choice.Children) {
                array<string> fields = {}
                for (Writer.Field field in @VariantFields(type, member.Name)) {
                    push(fields, "{ " .: Names.Quote(Names.Member(field.Name)) .: ", " .: @SavedAs(node, place .: "::" .: member.Name, field.Type) .: " }")
                }
                if (len(fields) > 0) {
                    push(variants, Names.Member(member.Name) .: " = { " .: Text.join(fields, ", ") .: " }")
                }
            }
            string enumName = @Reference(type)
            if (enumName == "") {
                optional<Frontend.Unit> unit = @UnitOf(type)
                @Error(node, place .: ": para salvar um " .: @NameOf(type) .: ", este arquivo precisa do link de " .: (unit != null ? unit.Path : "onde ele está"))
                return "nil"
            }
            if (len(variants) == 0) {
                return "{ kind = \"enum\", enum = " .: enumName .: " }"
            }
            return "{ kind = \"enum\", enum = " .: enumName .: ", fields = { " .: Text.join(variants, ", ") .: " } }"
        }
        @Error(node, place .: " (" .: @Shown(type) .: ") não pode ser salvo")
        return "nil"
    }

    << O valor padrão de um campo. Quando depende do arquivo do def, ele é uma
    << função lá: `Hero.default_Items()`.
    string DefaultOf(Ast.Node node, Writer.Field field) {
        if (@IsSchema(field.Type)) {
            return @NewSchema(node, field.Type).Code
        }
        if (len(field.Node.Children) == 0) {
            return @ZeroValue(field.Type)
        }
        if (field.Unit == @Unit.Id) {
            array<dictionary<string, string>> saved = @Scopes
            @Scopes = {}
            string code = @Fit(field.Node.Children[0], field.Type).Code
            @Scopes = saved
            return code
        }
        Frontend.Unit here = @Unit
        array<dictionary<string, string>> saved = @Scopes
        @Unit = @Program.Units[field.Unit]
        @Scopes = {}
        string code = ""
        Ast.Node value = field.Node.Children[0]
        if (@IsPortable(value, field.Type)) {
            code = @Fit(field.Node.Children[0], field.Type).Code
        }
        @Unit = here
        @Scopes = saved
        if (code == "") {
            code = @Reference(field.Owner) .: ".default_" .: field.Name .: "()"
        }
        return code
    }

    Writer.Ex NewSchema(Ast.Node node, string type) {
        string saved = Types.Arg(type, 0)
        if (@DefOf(saved) == null) {
            string shown = @Shown(saved)
            if (saved == "") {
                shown = "o tipo não foi dito"
            }
            @Error(node, "só um def pode ser salvo, não " .: shown .: ": escreva o def entre < >")
            return @Make("nil :: any", Writer.P_CAST, type)
        }
        return @Make(@SchemaOf(node, saved) .: " :: any", Writer.P_CAST, type)
    }

    << O checker da CL++ não vê os campos de um contrato, nem os de um
    << `{ X = 1 }` que é argumento ou item de uma lista. Dois defs ficam com ele,
    << que conhece a herança. Na dúvida, sim.
    bool FitsField(string wanted, string actual) {
        if (@EnumOf(wanted) != null) {
            return actual == "" or not Types.IsBuiltIn(actual) or actual == "any" or actual == "null" or actual == "auto"
        }
        return (@DefOf(wanted) != null and @DefOf(actual) != null) or @Matches(wanted, actual)
    }

    << Um campo sem padrão que não pode ser null, de um tipo sem valor inicial (um
    << def, um enum, uma instância, uma func). `any` e o que não se sabe ficam
    << como estão.
    bool StaysNull(Writer.Field field) {
        string base = Types.Base(field.Type)
        return len(field.Node.Children) == 0 and @ZeroValue(field.Type) == "nil" and not @IsSchema(field.Type)
            and (base == "func" or Text.contains(base, "$"))
    }

    << O valor de cada campo, na ordem do def: o escrito, ou o padrão.
    array<Writer.Ex> FieldValues(Ast.Node node, string type, array<Ast.Node> given) {
        dictionary<string, Writer.Ex> written = {}
        array<Writer.Field> fields = @Fields(type)
        for (Ast.Node field in given) {
            string wanted = ""
            for (Writer.Field known in fields) {
                if (known.Name == field.Name) {
                    wanted = known.Type
                }
            }
            if (wanted == "" and @DefOf(type) != null) {
                @Error(node, @NameOf(type) .: " não tem o campo '" .: field.Name .: "'")
                continue
            }
            Writer.Ex value = @Expression(field.Children[0], wanted)
            if (not @FitsField(Types.Strip(wanted), Types.Strip(value.Type))) {
                @Error(field.Children[0], "o campo " .: field.Name .: " de " .: @NameOf(type) .: " é " .: @Shown(wanted) .: ", veio " .: @Shown(value.Type))
            }
            written[field.Name] = @Convert(value, wanted)
        }
        string place = @Unit.Id .: ":" .: node.StartToken
        dictionary<string, bool> later = {}
        if (find(@Filled, place)) {
            later = @Filled[place]
        }
        array<Writer.Ex> values = {}
        for (Writer.Field field in fields) {
            if (not find(written, field.Name) and not find(later, field.Name) and @StaysNull(field)) {
                @Error(node, "falta o campo " .: field.Name .: " de " .: @NameOf(type) .: ": sem valor, ele seria null. Escreva " .: field.Name .: " = ..., dê um padrão no def ou use optional<" .: @Shown(field.Type) .: ">")
            }
            push(values, find(written, field.Name) ? written[field.Name] : @Make(@DefaultOf(node, field), Writer.P_IF, field.Type))
        }
        return values
    }

    << A ordem dos campos na tabela: a do def, para todos terem o mesmo formato.
    << Quando dois valores chamam funções, a ordem escrita, que é a da CL++.
    array<number> WriteOrder(array<Writer.Field> fields, array<Ast.Node> given) {
        array<number> written = {}
        number last = -1
        bool moved = false
        for (Ast.Node field in given) {
            for (number i in 0 .. len(fields)) {
                if (fields[i].Name == field.Name and find(written, i) < 0) {
                    push(written, i)
                    if (@Acts(field.Children[0])) {
                        moved = moved or i < last
                        last = i
                    }
                }
            }
        }
        if (not moved) {
            written = {}
        }
        for (number i in 0 .. len(fields)) {
            if (find(written, i) < 0) {
                push(written, i)
            }
        }
        return written
    }

    << Calcular este valor pode chamar uma função do jogo ou mudar uma variável?
    bool Acts(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::LambdaExpression => return false
            Ast.NodeKind::Assignment => return true
            Ast.NodeKind::UnaryExpression => {
                if (node.TypeName == "postfix") {
                    return true
                }
            }
            Ast.NodeKind::CallExpression => {
                Ast.Node maker = node.Children[0]
                if (maker.Kind == Ast.NodeKind::MemberExpression and maker.Name != "[]") {
                    maker = maker.Children[0]
                }
                if (not @IsDataType(maker) and @NativeOf(maker) != "math") {
                    return true
                }
            }
            _ => {}
        }
        for (Ast.Node child in node.Children) {
            if (@Acts(child)) {
                return true
            }
        }
        return false
    }

    Writer.Ex Build(Ast.Node node, string type, array<Ast.Node> given) {
        if (@IsSchema(type)) {
            return @NewSchema(node, type)
        }
        array<Writer.Ex> values = @FieldValues(node, type, given)
        array<Writer.Field> fields = @Fields(type)
        array<string> parts = {}
        for (number i in @WriteOrder(fields, given)) {
            if (values[i].Code != "nil") {
                push(parts, Names.Member(fields[i].Name) .: " = " .: values[i].Code)
            }
        }
        string table = "{}"
        if (len(parts) > 0) {
            table = @Table(parts)
        }
        string made = "setmetatable(" .: table .: ", " .: @Reference(type) .: ")"
        optional<Ast.Node> definition = @DefOf(type)
        if (definition != null and definition.IsValue) {
            made = "table.freeze(" .: made .: ")"
        }
        return @Make(made .: " :: any", Writer.P_CAST, type)
    }
}
