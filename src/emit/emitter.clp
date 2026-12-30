<<[ Transforma um arquivo da CL++ (Frontend.Unit) em Luau `--!strict`.

    Contrato: docs/sintaxe.md (o que vira o quê) e docs/saida-luau.md (como
    sai). Recebe a árvore e devolve texto; não toca em arquivos.

    Cada expressão vira um Ex: o código, a precedência dele no Luau (para só
    pôr parênteses onde mudam o sentido) e o tipo da CL++, que decide entre
    `/` e `idiv`, `.` e `:`, `a[i + 1]` e `d[k]`.
]>>
!as Emitter

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api
link "./types.clp" as Types
link "./names.clp" as Names
link "../flare/parse.clp" as Flare
link "../flare/emit.clp" as FlareEmit
link "../target/declared.clp" as Declared
link "./writer.clp" as Writer
link "./statements.clp" as Statements

export def Output {
    string Code
    << Para cada linha do Luau, a do .clp (0: nenhuma).
    array<number> Map
    array<string> Errors
    array<string> Warnings
}

def Emitter:Statements.Statements {

    << ------------------------------------------------------------ declarações

    void Doc(Ast.Node node) {
        for (Ast.DocTag tag in node.Docs) {
            if (tag.Name == "desc") {
                @Line("-- " .: tag.Value)
            }
        }
        if (node.Attributes != "" and Text.contains(node.Attributes, "deprecated")) {
            @Line("@deprecated")
        }
    }

    string Generics(string params) {
        if (params == "") {
            return ""
        }
        array<string> parts = {}
        for (string part in Text.split(params, ",")) {
            push(parts, Text.trim(part))
        }
        return "<" .: Text.join(parts, ", ") .: ">"
    }

    string Exported(Ast.Node node) {
        if (node.IsExported) {
            return "export type "
        }
        return "type "
    }

    void DefType(Ast.Node node) {
        string type = @Unit.Id .: "$" .: node.Name
        if (node.TypeName != "") {
            type = type .: "<" .: node.TypeName .: ">"
        }
        array<string> operators = @OperatorTypes(type)
        bool typed = len(operators) > 0 and node.TypeName == ""
        if (typed) {
            @Line(@Exported(node) .: Names.Local(node.Name) .: " = typeof(setmetatable(")
            @Indent += 1
            @Line("{} :: {")
        } else {
            @Line(@Exported(node) .: Names.Local(node.Name) .: @Generics(node.TypeName) .: " = {")
        }
        @Indent += 1
        for (Writer.Field field in @Fields(type)) {
            string written = @TypeText(field.Type)
            << Um def ou func começa em null até receber um valor.
            if (len(field.Node.Children) == 0 and @ZeroValue(field.Type) == "nil" and not Text.endsWith(written, "?") and written != "any") {
                written = written
            }
            @Line(Names.Member(field.Name) .: ": " .: written .: ",")
        }
        dictionary<string, bool> seen = {}
        string owner = type
        while (owner != "") {
            optional<Ast.Node> definition = @DefOf(owner)
            optional<Frontend.Unit> unit = @UnitOf(owner)
            if (definition == null or unit == null) {
                break
            }
            for (Ast.Node child in definition.Children) {
                if (child.Kind != Ast.NodeKind::FunctionDeclaration or Text.startsWith(child.Name, "__") or find(seen, child.Name)) {
                    continue
                }
                seen[child.Name] = true
                Writer.Found found = @Member(owner, child.Name)
                array<string> params = { "self: any" }
                number p = 0
                for (Ast.Node param in child.Children) {
                    if (param.Kind == Ast.NodeKind::Parameter) {
                        push(params, Names.Local(param.Name) .: ": " .: @TypeText(found.Params[p]))
                        p += 1
                    }
                }
                @Line(Names.Member(child.Name) .: ": (" .: Text.join(params, ", ") .: ") -> " .: @TypeText(found.Type) .: ",")
            }
            owner = @BaseDef(owner)
        }
        @Indent -= 1
        if (not typed) {
            @Line("}")
            return
        }
        @Line("},")
        @Line("{} :: {")
        @Indent += 1
        for (string entry in operators) {
            @Line(entry .: ",")
        }
        @Indent -= 1
        @Line("}")
        @Indent -= 1
        @Line("))")
    }

    << `__add: (a: Vec2, b: Vec2) -> Vec2` de cada operador, os da base também.
    array<string> OperatorTypes(string type) {
        array<string> entries = {}
        dictionary<string, bool> seen = {}
        string self = @TypeText(type)
        string owner = type
        while (owner != "") {
            optional<Ast.Node> definition = @DefOf(owner)
            if (definition == null) {
                break
            }
            for (Ast.Node child in definition.Children) {
                if (child.Kind != Ast.NodeKind::FunctionDeclaration or not Text.startsWith(child.Name, "__") or find(seen, child.Name)) {
                    continue
                }
                seen[child.Name] = true
                Writer.Found found = @Member(owner, child.Name)
                string params = "a: " .: self
                for (string param in found.Params) {
                    string other = @TypeText(param)
                    if (child.Name == "__lt" or child.Name == "__eq") {
                        << O Luau só compara dois valores do mesmo tipo.
                        other = self
                    }
                    params = params .: ", b: " .: other
                }
                push(entries, @MethodName(child.Name) .: ": (" .: params .: ") -> " .: @TypeText(found.Type))
                if (child.Name == "__lt") {
                    push(entries, "__le: (" .: params .: ") -> boolean")
                }
            }
            owner = @BaseDef(owner)
        }
        return entries
    }

    void EnumType(Ast.Node node) {
        array<string> parts = {}
        string type = @Unit.Id .: "$" .: node.Name
        for (Ast.Node member in node.Children) {
            string part = "{ kind: \"" .: member.Name .: "\""
            for (Writer.Field field in @VariantFields(type, member.Name)) {
                part = part .: ", " .: Names.Member(field.Name) .: ": " .: @TypeText(field.Type)
            }
            push(parts, part .: " }")
        }
        if (len(parts) == 1) {
            @Line(@Exported(node) .: Names.Local(node.Name) .: " = " .: parts[0])
            return
        }
        @Line(@Exported(node) .: Names.Local(node.Name) .: " =")
        @Indent += 1
        number i = 0
        for (string part in parts) {
            if (i == 0) {
                @Line(part)
            } else {
                @Line("| " .: part)
            }
            i += 1
        }
        @Indent -= 1
    }

    << O tipo de `def X = ...` (a árvore de tipos escrita em Luau).
    string ShapeText(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::TypeReference => return @TypeText(@Qualify(Types.FromNode(node), @Unit))
            Ast.NodeKind::TypeIntersection => {
                array<string> parts = {}
                for (Ast.Node child in node.Children) {
                    push(parts, @ShapeText(child))
                }
                return Text.join(parts, " & ")
            }
            Ast.NodeKind::ObjectType => {
                array<string> parts = {}
                for (Ast.Node field in node.Children) {
                    if (field.Value == "method") {
                        array<string> params = { "self: any" }
                        number i = 0
                        for (Ast.Node param in field.Children) {
                            if (param.Kind == Ast.NodeKind::Parameter) {
                                push(params, Names.Local(param.Name) .: ": " .: @TypeText(@Qualify(param.TypeName, @Unit)))
                            } else {
                                push(params, @ShapeText(param))
                            }
                            i += 1
                        }
                        if (i == 0) {
                            push(params, "...any")
                        }
                        push(parts, Names.Member(field.Name) .: ": (" .: Text.join(params, ", ") .: ") -> " .: @TypeText(@Qualify(field.TypeName, @Unit)))
                    } else {
                        string written = @TypeText(@Qualify(field.TypeName, @Unit))
                        if (len(field.Children) > 0) {
                            written = @ShapeText(field.Children[0])
                        }
                        push(parts, Names.Member(field.Name) .: ": " .: written)
                    }
                }
                return @Table(parts)
            }
            _ => {}
        }
        return "any"
    }

    << A tabela do enum: uma função por variante com campos, um valor congelado
    << por variante sem campos.
    void Enum(Ast.Node node) {
        string name = Names.Local(node.Name)
        string type = @Unit.Id .: "$" .: node.Name
        @Line("const " .: name .: " = {}")
        @Line(name .: ".__enum = {")
        @Indent += 1
        @Line("name = " .: Names.Quote(node.Name) .: ",")
        for (Ast.Node member in node.Children) {
            array<string> fields = {}
            for (Writer.Field field in @VariantFields(type, member.Name)) {
                string shape = @Shape(field.Type)
                string entry = "{ name = " .: Names.Quote(Names.Member(field.Name))
                if (shape != "" and @IsEnumReady(field.Type)) {
                    entry = entry .: ", shape = " .: shape
                } else if (shape != "") {
                    << O próprio enum, ou um mais abaixo, ainda não tem a tabela pronta.
                    push(@LateShapes, name .: ".__enum." .: Names.Member(member.Name) .: "[" .: (len(fields) + 1) .: "].shape = " .: shape)
                }
                push(fields, entry .: " }")
            }
            if (len(fields) == 0) {
                @Line(Names.Member(member.Name) .: " = {} :: { any },")
            } else {
                @Line(Names.Member(member.Name) .: " = { " .: Text.join(fields, ", ") .: " } :: { any },")
            }
        }
        @Indent -= 1
        @Line("}")
        for (Ast.Node member in node.Children) {
            array<Writer.Field> fields = @VariantFields(type, member.Name)
            if (len(fields) == 0) {
                @Line(name .: "." .: Names.Member(member.Name) .: " = table.freeze({ kind = " .: Names.Quote(member.Name) .: " } :: any) :: " .: name)
                continue
            }
            array<string> params = {}
            array<string> parts = { "kind = " .: Names.Quote(member.Name) }
            for (Writer.Field field in fields) {
                push(params, Names.Local(field.Name) .: ": " .: @TypeText(field.Type))
                push(parts, Names.Member(field.Name) .: " = " .: Names.Local(field.Name))
            }
            @Line("")
            @Line("function " .: name .: "." .: Names.Member(member.Name) .: "(" .: Text.join(params, ", ") .: "): " .: name)
            @Indent += 1
            @Line("return { " .: Text.join(parts, ", ") .: " }")
            @Indent -= 1
            @Line("end")
        }
        push(@ReadyEnums, node.Name)
        @Line("")
    }

    << A tabela do enum que está neste tipo já foi escrita?
    bool IsEnumReady(string type) {
        string plain = Types.Strip(type)
        match (Types.Base(plain)) {
            "array" => return @IsEnumReady(Types.Arg(plain, 0))
            "dictionary" => return @IsEnumReady(Types.Arg(plain, 1))
            _ => {}
        }
        return not Text.startsWith(plain, @Unit.Id .: "$") or @EnumOf(plain) == null or find(@ReadyEnums, @NameOf(plain)) >= 0
    }

    void DefHeader(Ast.Node node) {
        string name = Names.Local(node.Name)
        string base = @BaseDef(@Unit.Id .: "$" .: node.Name)
        @Line("const " .: name .: " = {}")
        @Line(name .: ".__index = " .: name)
        @Line(name .: ".__name = " .: Names.Quote(node.Name))
        if (base != "") {
            string parent = @Reference(base)
            @Line("setmetatable(" .: name .: " :: any, { __index = " .: parent .: " })")
        }
        if (@RecordSize(@Unit.Id .: "$" .: node.Name) > 0) {
            array<string> parts = {}
            for (Writer.Field field in @Fields(@Unit.Id .: "$" .: node.Name)) {
                push(parts, "{ " .: Names.Quote(Names.Member(field.Name)) .: ", " .: Names.Quote(@LayoutName(field.Type)) .: " }")
            }
            << Um array deste def mora num buffer, com os campos nesta ordem.
            @Line(name .: ".__layout = " .: @Runtime("layout") .: "(" .: name .: ", " .: @Table(parts) .: ")")
        }
        @Line("")
    }

    string LayoutName(string type) {
        if (Types.IsCompact(type) or type == "bool") {
            return type
        }
        return "f64"
    }

    << O Luau não herda metamétodos: os operadores da base são copiados, depois
    << que ela está pronta.
    void DefOperators(Ast.Node node) {
        string name = Names.Local(node.Name)
        string base = @BaseDef(@Unit.Id .: "$" .: node.Name)
        if (base != "") {
            string parent = @Reference(base)
            array<string> copied = {}
            string owner = base
            while (owner != "") {
                optional<Ast.Node> definition = @DefOf(owner)
                if (definition == null) {
                    break
                }
                for (Ast.Node child in definition.Children) {
                    if (child.Kind == Ast.NodeKind::FunctionDeclaration and Text.startsWith(child.Name, "__") and @OwnMethod(node, child.Name) == false and find(copied, child.Name) < 0) {
                        push(copied, child.Name)
                        string method = @MethodName(child.Name)
                        @Line(name .: "." .: method .: " = (" .: parent .: " :: any)." .: method)
                        if (child.Name == "__lt") {
                            @Line(name .: ".__le = (" .: parent .: " :: any).__le")
                        }
                    }
                }
                owner = @BaseDef(owner)
            }
            if (len(copied) > 0) {
                @Line("")
            }
        }
    }

    << O menos unário tem outro nome no Luau.
    string MethodName(string name) {
        if (name == "__neg") {
            return "__unm"
        }
        return Names.Member(name)
    }

    bool OwnMethod(Ast.Node node, string name) {
        for (Ast.Node child in node.Children) {
            if (child.Name == name and child.Kind == Ast.NodeKind::FunctionDeclaration) {
                return true
            }
        }
        return false
    }

    void DefBody(Ast.Node node) {
        string name = Names.Local(node.Name)
        string type = @Unit.Id .: "$" .: node.Name
        string generics = @Generics(node.TypeName)
        if (node.TypeName != "") {
            type = type .: "<" .: Text.replace(node.TypeName, " ", "") .: ">"
        }
        @ThisType = type
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::FieldDeclaration) {
                << Um padrão que só este arquivo sabe calcular.
                string written = @Qualify(child.TypeName, @Unit)
                bool simple = len(child.Children) == 0
                if (not simple) {
                    simple = @IsPortable(child.Children[0], written)
                }
                if (node.IsExported and not simple) {
                    @Line("function " .: name .: ".default_" .: child.Name .: "(): any")
                    @Indent += 1
                    @Line("return " .: @Fit(child.Children[0], written).Code)
                    @Indent -= 1
                    @Line("end")
                    @Line("")
                }
                continue
            }
            if (child.Kind != Ast.NodeKind::FunctionDeclaration) {
                continue
            }
            @AtNode(child)
            @Doc(child)
            @Mutated = dictionary<string, bool>()
            @CollectMutated(child, @Mutated)
            @Open()
            string self = "self: " .: @TypeText(type)
            if (@UsesThis(child)) {
                @Line("function " .: name .: "." .: @MethodName(child.Name) .: generics .: @Signature(child, self))
            } else {
                @Line("function " .: name .: "." .: @MethodName(child.Name) .: generics .: @Signature(child, "_self: " .: @TypeText(type)))
            }
            @Body(child.Children[len(child.Children) - 1], @Qualify(child.TypeName, @Unit))
            @Close()
            @Line("end")
            @Line("")
            if (child.Name == "__lt") {
                @Line("function " .: name .: ".__le" .: generics .: "(a: any, b: any): boolean")
                @Indent += 1
                @Line("return not (b < a)")
                @Indent -= 1
                @Line("end")
                @Line("")
            }
        }
        if (node.IsValue and not @OwnMethod(node, "__eq")) {
            array<string> tests = {}
            for (Writer.Field field in @Fields(type)) {
                push(tests, "a." .: Names.Member(field.Name) .: " == b." .: Names.Member(field.Name))
            }
            if (len(tests) == 0) {
                push(tests, "true")
            }
            @Line("function " .: name .: ".__eq(a: any, b: any): boolean")
            @Indent += 1
            @Line("return " .: Text.join(tests, " and "))
            @Indent -= 1
            @Line("end")
            @Line("")
        }
        @ThisType = ""
    }

    bool UsesThis(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::ThisExpression) {
            return true
        }
        for (Ast.Node child in node.Children) {
            if (@UsesThis(child)) {
                return true
            }
        }
        return false
    }

    void Function(Ast.Node node, bool forward) {
        if (node.Extern != "") {
            @Error(node, "funções extern não existem no Roblox")
            return
        }
        @AtNode(node)
        @Doc(node)
        @Mutated = dictionary<string, bool>()
        @CollectMutated(node, @Mutated)
        @Open()
        string word = "const function "
        if (forward) {
            word = "function "
        }
        @Line(word .: @GlobalName(node.Name) .: @Generics(node.Value) .: @Signature(node, ""))
        @Body(node.Children[len(node.Children) - 1], @Qualify(node.TypeName, @Unit))
        @Close()
        @Line("end")
        @Line("")
    }

    void Section(string title, array<string> lines) {
        while (len(lines) > 0 and lines[len(lines) - 1] == "") {
            pop(lines)
        }
        if (len(lines) == 0) {
            return
        }
        push(@Lines, "----- " .: title .: " -----")
        for (string line in lines) {
            push(@Lines, line)
        }
        push(@Lines, "")
    }

    array<string> Take() {
        array<string> taken = @Lines
        @Lines = {}
        return taken
    }

    << ------------------------------------------------------------ arquivo

    string File() {
        array<Ast.Node> main = {}
        dictionary<string, bool> usedByFunctions = {}
        dictionary<string, bool> mutated = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            match (node.Kind) {
                Ast.NodeKind::FunctionDeclaration, Ast.NodeKind::DefDeclaration => @CollectNames(node, usedByFunctions)
                Ast.NodeKind::LinkDeclaration, Ast.NodeKind::TypeDeclaration, Ast.NodeKind::EnumDeclaration => {}
                _ => {
                    push(main, node)
                    @CollectMutated(node, mutated)
                }
            }
            if (node.Kind == Ast.NodeKind::VariableDeclaration and node.IsExported and not node.IsConst) {
                @Live[node.Name] = true
            }
        }

        for (number i in 0 .. len(main)) {
            @FindFilled(main, i)
        }

        << Constantes
        for (Ast.Node node in main) {
            if (node.Kind == Ast.NodeKind::VariableDeclaration and @IsConstant(node)) {
                @AtNode(node)
                @Doc(node)
                string type = @Qualify(node.TypeName, @Unit)
                Writer.Ex value = @Expression(node.Children[0], type)
                if (Types.Base(type) == "array" or Types.Base(type) == "dictionary") {
                    string made = value.Code
                    if (not @IsChangedList(node)) {
                        made = "table.freeze(" .: made .: ")"
                    }
                    @Line("const " .: @GlobalName(node.Name) .: ": " .: @TypeText(type) .: " = " .: made)
                } else {
                    @Line("const " .: @GlobalName(node.Name) .: " = " .: value.Code)
                }
            }
        }
        array<string> constants = @Take()

        << Tipos
        for (Ast.Node node in @Unit.Module.Declarations) {
            @AtNode(node)
            match (node.Kind) {
                Ast.NodeKind::DefDeclaration => {
                    @DefType(node)
                    @Line("")
                }
                Ast.NodeKind::EnumDeclaration => {
                    @EnumType(node)
                    @Line("")
                }
                Ast.NodeKind::TypeDeclaration => {
                    @Line(@Exported(node) .: Names.Local(node.Name) .: @Generics(node.TypeName) .: " = " .: @ShapeText(node.Children[0]))
                    @Line("")
                }
                _ => {}
            }
        }
        array<string> types = @Take()

        << Variáveis que as funções usam: precisam existir antes delas.
        dictionary<string, bool> declared = {}
        dictionary<string, bool> ready = {}
        for (Ast.Node node in main) {
            if (node.Kind == Ast.NodeKind::VariableDeclaration and not @IsConstant(node) and not find(@Live, node.Name) and find(usedByFunctions, node.Name)) {
                @AtNode(node)
                declared[node.Name] = true
                string type = @GlobalType(@Unit, node.Name)
                string line = "local " .: Names.Local(node.Name) .: ": " .: @TypeText(type)
                << Um valor que não depende de nada já entra aqui.
                string value = ""
                if (len(node.Children) == 0) {
                    value = @ZeroValue(type)
                    if (value == "nil" or Text.contains(value, "(")) {
                        value = ""
                    }
                } else if (@IsPure(node.Children[0]) and not @NeedsDef(node.Children[0], type)) {
                    value = @Convert(@Expression(node.Children[0], type), type).Code
                }
                if (value != "") {
                    ready[node.Name] = true
                    line = line .: " = " .: value
                }
                @Line(line)
            }
        }
        array<string> state = @Take()

        << Definições: enums e defs primeiro, funções na ordem do arquivo.
        if (len(@Live) > 0) {
            @Line("const Module = {}")
            @Line("")
        }
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.Kind == Ast.NodeKind::EnumDeclaration) {
                @AtNode(node)
                @Enum(node)
            }
        }
        if (len(@LateShapes) > 0) {
            for (string line in @LateShapes) {
                @Line(line)
            }
            @Line("")
        }
        array<string> placed = {}
        number missing = 1
        number rounds = 0
        while (missing > 0 and rounds < 64) {
            << A base antes de quem herda, não importa a ordem no arquivo.
            missing = 0
            rounds += 1
            for (Ast.Node node in @Unit.Module.Declarations) {
                if (node.Kind != Ast.NodeKind::DefDeclaration or find(placed, node.Name) >= 0) {
                    continue
                }
                string base = @BaseDef(@Unit.Id .: "$" .: node.Name)
                if (Text.startsWith(base, @Unit.Id .: "$") and find(placed, @NameOf(base)) < 0) {
                    missing += 1
                    continue
                }
                @AtNode(node)
                @DefHeader(node)
                push(placed, node.Name)
            }
        }
        array<string> headers = @Take()
        << Uma função usada antes de aparecer é declarada no começo.
        dictionary<string, bool> forward = {}
        dictionary<string, bool> seen = {}
        dictionary<string, bool> needed = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.Kind != Ast.NodeKind::FunctionDeclaration and node.Kind != Ast.NodeKind::DefDeclaration) {
                continue
            }
            if (node.Kind == Ast.NodeKind::FunctionDeclaration) {
                if (find(needed, node.Name)) {
                    forward[node.Name] = true
                    @Line("local " .: Names.Local(node.Name) .: ": " .: @Generics(node.Value) .: @TypeText(@FunctionType(@Unit, node)))
                }
                seen[node.Name] = true
            }
            dictionary<string, bool> used = {}
            @CollectNames(node, used)
            for (string name in used) {
                if (not find(seen, name)) {
                    needed[name] = true
                }
            }
        }
        if (len(forward) > 0) {
            @Line("")
        }
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.Kind == Ast.NodeKind::DefDeclaration) {
                @DefBody(node)
            } else if (node.Kind == Ast.NodeKind::FunctionDeclaration) {
                @Function(node, find(forward, node.Name))
            }
        }
        for (string name in placed) {
            @DefOperators(@Unit.Defs[name])
        }
        array<string> functions = @Take()

        array<string> contract = @Contract()

        << O código solto.
        @Mutated = mutated
        @ReturnType = "any"
        @InModuleBody = true
        optional<string> result = null
        number returned = 0
        for (Ast.Node node in main) {
            @AtNode(node)
            if (node.Kind == Ast.NodeKind::VariableDeclaration) {
                if (@IsConstant(node) or find(ready, node.Name)) {
                    continue
                }
                string type = @GlobalType(@Unit, node.Name)
                if (@IsNewInstance(node) and not find(@Live, node.Name)) {
                    string made = @ScopeType(node.Children[0].Children[0])
                    if (not find(declared, node.Name)) {
                        @NewInstance(node.Children[0], @Word(node), Names.Local(node.Name), made)
                    } else if (@CheckCreatable(node, made)) {
                        @Line(Names.Local(node.Name) .: " = Instance.new(" .: Names.Quote(@RobloxName(made)) .: ")")
                        @Properties(node.Children[0], Names.Local(node.Name), made)
                    }
                    continue
                }
                if (len(node.Children) > 0 and @IsTree(node.Children[0])) {
                    << Uma variável com export: a árvore fica pronta antes.
                    @Line("do")
                    @Indent += 1
                    string root = @BuildTree(node.Children[0], @ScopeType(node.Children[0].Children[0]))
                    @Line("")
                    @Line(@GlobalName(node.Name) .: " = " .: root)
                    @Indent -= 1
                    @Line("end")
                    continue
                }
                if (type != "" and not find(@Live, node.Name) and @TreeFor(node) >= 0) {
                    if (not find(declared, node.Name)) {
                        @Line("local " .: @GlobalName(node.Name) .: ": " .: @TypeText(type))
                    }
                    @AfterTree(node, @GlobalName(node.Name), type)
                    continue
                }
                string code = @ZeroValue(type)
                if (len(node.Children) > 0) {
                    Writer.Ex value = @Expression(node.Children[0], type)
                    @CheckAssigned(node, "'" .: node.Name .: "'", type, value.Type)
                    @CheckAnswer(node.Children[0], type, value.Type)
                    code = @Convert(value, type).Code
                }
                string name = @GlobalName(node.Name)
                if (find(declared, node.Name) or find(@Live, node.Name)) {
                    if (code != "nil" or find(@Live, node.Name)) {
                        if (find(@Live, node.Name)) {
                            @Line(name .: " = (" .: code .: ") :: " .: @TypeText(type))
                        } else {
                            @Line(name .: " = " .: code)
                        }
                    }
                } else if (node.IsAuto) {
                    @Line(@Word(node) .: name .: " = " .: code)
                } else if (code == "nil" and not Types.IsOptional(type) and not node.IsConst) {
                    @Line("local " .: name .: ": " .: @TypeText(type))
                } else {
                    @Line(@Word(node) .: name .: ": " .: @TypeText(type) .: " = " .: code)
                }
                continue
            }
            if (node.Kind == Ast.NodeKind::ReturnStatement and len(node.Children) > 0) {
                result = @Returned(node.Children[0])
                returned = @At
                break
            }
            @IsTail = false
            @Statement(node)
        }
        array<string> body = @ComptimeLines
        for (string line in @Take()) {
            push(body, line)
        }
        for (string line in @ComptimeNames) {
            push(state, line)
        }

        array<string> definitions = headers
        for (array<string> part in array<array<string>>(@SchemaLines, functions)) {
            for (string line in part) {
                push(definitions, line)
            }
        }

        << Dependências
        for (string alias in @Unit.Links) {
            string target = "script.Parent." .: alias
            if (find(@Settings.Requires, alias)) {
                target = @Settings.Requires[alias]
            }
            @At = @Unit.LinkLines[alias]
            @Line("const " .: Names.Local(alias) .: " = require(" .: target .: ")")
        }
        << TypeOf também avalia: só conta o que foi mesmo escrito.
        bool used = false
        for (array<string> part in array<array<string>>(constants, types, state, definitions, contract, body)) {
            for (string line in part) {
                if (Text.contains(line, "Clpp.")) {
                    used = true
                }
            }
        }
        optional<string> last = result
        if (last != null and Text.contains(last, "Clpp.")) {
            used = true
        }
        if (used) {
            @At = 0
            @Line("const Clpp = require(" .: @Settings.RuntimePath .: ")")
        }
        string kind = ".clp"
        if (@Unit.Contract != null) {
            kind = ".flare"
            @At = 0
            number last = Text.lastIndexOf(@Settings.RuntimePath, "Clpp")
            @Line("const Flare = require(" .: @Settings.RuntimePath[0 .. last] .: "Flare" .: @Settings.RuntimePath[last + 4 .. len(@Settings.RuntimePath)] .: ")")
        }
        array<string> dependencies = @Take()
        for (string alias in @Unit.Roblox) {
            optional<Api.Class> known = @Api.Get(@Unit.Roblox[alias])
            if (known == null) {
                push(@Errors, @Unit.Path .: ": @roblox." .: @Unit.Roblox[alias] .: " não existe (rode 'cluaupp api' se ainda não rodou)")
            } else if (known.Kind == "lib") {
                push(@Errors, @Unit.Path .: ": @roblox." .: known.Name .: " não é um serviço: " .: Text.upper(known.Name[0 .. 1]) .: known.Name[1 .. len(known.Name)] .: " já pode ser usado sem link")
            } else if (known.Kind == "class") {
                if (not known.IsService) {
                    push(@Errors, @Unit.Path .: ": @roblox." .: known.Name .: " não é um serviço: " .: known.Name .: " já pode ser usado sem link")
                }
                @At = @Unit.LinkLines[alias]
                @Line("const " .: Names.Local(alias) .: " = game:GetService(" .: Names.Quote(known.Name) .: ")")
            }
        }
        if (@JsonService != "" and @UsesJson(array<array<string>>(definitions, body), result)) {
            @At = 0
            @Line("const " .: @JsonService .: " = game:GetService(\"HttpService\")")
        }
        array<string> services = @Take()

        push(@Lines, "--!strict")
        if (@Unit.IsNative) {
            push(@Lines, "--!native")
        }
        string source = @Settings.Source
        if (source == "") {
            source = @Unit.Path
        }
        push(@Lines, "-- Gerado pelo Cluaupp a partir de " .: source .: ". Não edite: edite o " .: kind .: ".")
        push(@Lines, "")
        @Section("Services", services)
        @Section("Dependencies", dependencies)
        @Section("Constants", constants)
        @Section("Types", types)
        @Section("State", state)
        @Section("Definitions", definitions)
        @Section("Contract", contract)
        @Section("Main", body)
        if (not @Unit.IsScript) {
            if (result != null) {
                @At = returned
                @Line("return " .: result)
            } else {
                @Exports()
            }
        }
        while (len(@Lines) > 0 and @Lines[len(@Lines) - 1] == "") {
            pop(@Lines)
        }
        return @Unmark(Text.join(@Lines, "\n")) .: "\n"
    }

    << TypeOf também avalia: só conta o que foi mesmo escrito.
    bool UsesJson(array<array<string>> parts, optional<string> result) {
        string call = @JsonService .: ":JSON"
        for (array<string> part in parts) {
            for (string line in part) {
                if (Text.contains(line, call)) {
                    return true
                }
            }
        }
        return result != null and Text.contains(result, call)
    }

    << A parte de rede de um .flare; vazia nos outros arquivos.
    array<string> Contract() {
        optional<Flare.Contract> contract = @Unit.Contract
        if (contract == null) {
            return array<string>()
        }
        dictionary<string, string> returns = {}
        for (Flare.Message message in contract.Messages) {
            optional<Flare.Shape> shape = message.Returns
            if (shape != null) {
                returns[message.Name] = @TypeText(@Qualify(Text.replace(Flare.TypeText(shape), ", ", ","), @Unit))
            }
        }
        FlareEmit.Output written = FlareEmit.Write(contract, @Api, returns)
        for (string error in written.Errors) {
            push(@Errors, @Unit.Path .: ":" .: error)
        }
        for (FlareEmit.Row row in written.Rows) {
            @At = row.Line
            @Line(row.Text)
        }
        return @Take()
    }

    << Tira as marcas e guarda o mapa. Uma linha sem marca é da de cima.
    string Unmark(string text) {
        array<string> clean = {}
        number at = 0
        for (string line in Text.split(text, "\n")) {
            number mark = Text.indexOf(line, Writer.MARK)
            if (mark >= 0) {
                << Com duas marcas, a primeira é do trecho mais de dentro.
                at = Text.toNumber(Text.split(line, Writer.MARK)[1])
                push(clean, line[0 .. mark])
            } else {
                if (line == "" or Text.startsWith(line, "--")) {
                    at = 0
                }
                push(clean, line)
            }
            push(@Map, at)
        }
        return Text.join(clean, "\n")
    }

    << `return { ... }` no fim do arquivo, junto com o que tem `export`.
    string Returned(Ast.Node node) {
        @Hoist = @TreeIn(node)
        @Hoisted = ""
        string code = @Expression(node, "").Code
        array<string> names = {}
        for (Ast.Node other in @Unit.Module.Declarations) {
            if (other.IsExported and other.Kind != Ast.NodeKind::TypeDeclaration) {
                push(names, "\t" .: Names.Member(other.Name) .: " = " .: @GlobalName(other.Name) .: ",")
            }
        }
        if (len(names) == 0) {
            return code
        }
        if (node.Kind != Ast.NodeKind::DictionaryLiteral) {
            @Error(node, "um arquivo com export só pode devolver uma tabela { ... }")
            return code
        }
        for (Ast.Node entry in node.Children) {
            push(names, "\t" .: @KeyText(entry.Children[0].Name) .: " = " .: @Expression(entry.Children[1], "").Code .: ",")
        }
        return "{\n" .: Text.join(names, "\n") .: "\n}"
    }

    void Exports() {
        array<string> names = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.IsExported and node.Kind != Ast.NodeKind::TypeDeclaration and not find(@Live, node.Name)) {
                push(names, node.Name)
            }
        }
        sort(names)
        if (len(@Live) > 0) {
            for (string name in names) {
                @Line("Module." .: Names.Member(name) .: " = " .: Names.Local(name))
            }
            @Line("return Module")
            return
        }
        if (len(names) == 0) {
            @Line("return {}")
            return
        }
        @Line("return {")
        for (string name in names) {
            push(@Lines, "\t" .: Names.Member(name) .: " = " .: Names.Local(name) .: ",")
        }
        @Line("}")
    }
}

export Output Emit(Frontend.Program program, number id, Api.Model api, Writer.Options settings) {
    Emitter emitter = Emitter { Program = program, Api = api, Unit = program.Units[id], Settings = settings }
    emitter.Errors = Declared.Check(program, program.Units[id], api)
    string code = emitter.File()
    return Output { Code = code, Map = emitter.Map, Errors = emitter.Errors, Warnings = emitter.Warnings }
}
