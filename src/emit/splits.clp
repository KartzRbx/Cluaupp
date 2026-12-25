<<[ Value defs que não precisam de uma tabela: quando uma variável só é lida
    pelos campos, cada campo vira uma variável (`cellX, cellY`), e os métodos
    curtos que ela usa entram direto na conta.

    Na dúvida (guardada, passada, devolvida, comparada, escrita, usada por uma
    lambda), a tabela fica.
]>>
!as Splits

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "./types.clp" as Types
link "./names.clp" as Names
link "./writer.clp" as Writer
link "./buffers.clp" as Buffers

<< Com mais campos que isso, as variáveis soltas seriam piores de ler.
const number MAX_FIELDS = 4
<< Um método curto: até tantos nós na resposta, e métodos dentro de métodos.
const number MAX_NODES = 40
const number MAX_DEPTH = 4
<< O Luau aceita 200 variáveis por função; o resto fica para o que o gerador cria.
const number MAX_LOCALS = 120

const dictionary<string, string> OPERATORS = { ["+"] = "__add", ["-"] = "__sub", ["*"] = "__mul", ["/"] = "__div", ["%"] = "__mod" }

<< Um método, função ou operador cujo corpo é só `return valor`.
export def Short {
    << O tipo do dono, ou "" para uma função.
    string Owner
    string Returns
    Ast.Node Value
    array<Ast.Node> Params
    << O nó do dono e os dos argumentos, onde ele é chamado.
    optional<Ast.Node> Receiver = null
    array<Ast.Node> Given
}

number CountNodes(Ast.Node node) {
    number count = 1
    for (Ast.Node child in node.Children) {
        count += CountNodes(child)
    }
    return count
}

export abstract def Splits:Buffers.Buffers {

    << ------------------------------------------------------------ de cima
    << Escritos numa camada de cima, usados já aqui.

    array<Writer.Ex> FieldValues(Ast.Node node, string type, array<Ast.Node> given) {
        report("FieldValues: escrito em objects.clp")
    }

    string NativeOf(Ast.Node node) {
        report("NativeOf: escrito em expressions.clp")
    }

    string Word(Ast.Node node) {
        report("Word: escrito em statements.clp")
    }

    << ------------------------------------------------------------ nomes

    << Os nomes que uma função declara e os que ela usa, e quantas variáveis
    << ainda cabem nela.
    void ReadNames(Ast.Node block) {
        @Declared = dictionary<string, number>()
        @DeclaredTypes = dictionary<string, string>()
        @Mentioned = dictionary<string, bool>()
        for (dictionary<string, string> scope in @Scopes) {
            for (string name in scope) {
                @Declared[name] = 1
            }
        }
        @Room = MAX_LOCALS - len(@Declared)
        @ReadNode(block)
    }

    void ReadNode(Ast.Node node) {
        if (node.Name != "" and node.Kind != Ast.NodeKind::MemberExpression) {
            @Mentioned[node.Name] = true
        }
        bool binds = node.Kind == Ast.NodeKind::VariableDeclaration or node.Kind == Ast.NodeKind::Parameter or node.Kind == Ast.NodeKind::CatchClause
        if (binds) {
            @CountDeclared(node.Name)
            @DeclaredTypes[node.Name] = @Qualify(node.TypeName, @Unit)
        } else if (node.Kind == Ast.NodeKind::ForInStatement) {
            @CountDeclared(node.Children[0].Name)
        } else if (node.Kind == Ast.NodeKind::MatchArm) {
            for (Ast.Node pattern in node.Children) {
                if (pattern.Kind == Ast.NodeKind::CallExpression) {
                    for (Ast.Node bound in pattern.Children) {
                        @CountDeclared(bound.Name)
                    }
                }
            }
        }
        for (Ast.Node child in node.Children) {
            @ReadNode(child)
        }
    }

    void CountDeclared(string name) {
        @Declared[name] = (find(@Declared, name) ? @Declared[name] : 0) + 1
        @Room -= 1
    }

    << `cell` e `X` -> `cellX`.
    string SplitName(string name, string field) {
        return name .: Text.upper(field[0]) .: field[1 .. len(field)]
    }

    bool IsUsedName(string name) {
        if (Names.Local(name) != name or @IsLocal(name) or find(@Mentioned, name) or find(@Declared, name) or find(@Loose, name)) {
            return true
        }
        return find(@Unit.Globals, name) or find(@Unit.Functions, name) or find(@Unit.Defs, name) or find(@Unit.Enums, name) or find(@Unit.Links, name) or find(@Unit.Roblox, name) or find(@Unit.Natives, name)
    }

    << O nome da variável que guarda um argumento: `cellIndex`, ou `index` quando
    << o primeiro já é de um campo. "": nenhum está livre.
    string HeldName(string name, string param, string type) {
        array<string> fields = {}
        for (Writer.Field field in @Fields(type)) {
            push(fields, @SplitName(name, field.Name))
        }
        for (string choice in array<string>(@SplitName(name, param), param)) {
            if (not @IsUsedName(choice) and find(fields, choice) < 0) {
                return choice
            }
        }
        return ""
    }

    << ------------------------------------------------------------ análise

    << Um value def pequeno, com um nome livre para cada campo.
    bool IsSplittable(string type, string name) {
        optional<Ast.Node> node = @DefOf(type)
        if (node == null or not node.IsValue or node.TypeName != "" or node.Value != "" or find(@Mutated, name)) {
            return false
        }
        array<string> names = {}
        for (Writer.Field field in @Fields(type)) {
            string local = @SplitName(name, field.Name)
            if (@IsUsedName(local) or find(names, local) >= 0) {
                return false
            }
            push(names, local)
        }
        return len(names) > 0 and len(names) <= MAX_FIELDS and len(names) <= @Room
    }

    void MarkSplit(string name, string type) {
        @Declare(name, type)
        @Scopes[len(@Scopes) - 1]["split:" .: name] = name
    }

    << O nome da variável dividida que este nó é, ou "".
    string SplitOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::ThisExpression) {
            return @LocalType("split:@")
        }
        if (node.Kind == Ast.NodeKind::IdentifierExpression and node.Value != "bare") {
            return @LocalType("split:" .: node.Name)
        }
        return ""
    }

    bool UsesSplit(Ast.Node node) {
        if (@SplitOf(node) != "") {
            return true
        }
        for (Ast.Node child in node.Children) {
            if (@UsesSplit(child)) {
                return true
            }
        }
        return false
    }

    << Um campo de uma variável dividida: `cell.X`.
    bool IsSplitField(Ast.Node node) {
        return node.Kind == Ast.NodeKind::MemberExpression and node.Name != "[]" and @SplitOf(node.Children[0]) != ""
    }

    << Pode ser escrito mais de uma vez: ler não custa nem muda nada.
    bool IsPlain(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression) {
            return node.Value != "bare"
        }
        if (node.Kind == Ast.NodeKind::MemberExpression and node.Name != "[]" and @IsPlain(node.Children[0])) {
            << O campo de outro value def também nunca muda.
            optional<Ast.Node> owner = @DefOf(@TypeOf(node.Children[0]))
            return owner != null and owner.IsValue
        }
        return node.Kind == Ast.NodeKind::LiteralExpression or node.Kind == Ast.NodeKind::ThisExpression
    }

    << O método curto que uma chamada ou conta usa, se for um deste arquivo que
    << nenhum outro def troca.
    optional<Short> ShortOf(Ast.Node node) {
        string name = ""
        string owner = ""
        optional<Ast.Node> receiver = null
        array<Ast.Node> given = {}
        optional<Ast.Node> function = null
        if (node.Kind == Ast.NodeKind::BinaryExpression and find(OPERATORS, node.Name)) {
            name = OPERATORS[node.Name]
            receiver = node.Children[0]
            push(given, node.Children[1])
        } else if (node.Kind == Ast.NodeKind::CallExpression) {
            Ast.Node callee = node.Children[0]
            for (Ast.Node argument in node.Children[1 .. len(node.Children)]) {
                push(given, argument)
            }
            if (callee.Kind == Ast.NodeKind::MemberExpression and callee.Name != "[]") {
                name = callee.Name
                receiver = callee.Children[0]
            } else if (callee.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(callee.Name) and find(@Unit.Functions, callee.Name) and not find(@Declared, callee.Name)) {
                function = @Unit.Functions[callee.Name]
            }
        }
        if (receiver != null) {
            if (receiver.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(receiver.Name) and find(@Declared, receiver.Name)) {
                << Declarado mais para baixo: vale o tipo escrito lá.
                if (@Declared[receiver.Name] == 1 and find(@DeclaredTypes, receiver.Name)) {
                    owner = @DeclaredTypes[receiver.Name]
                }
            } else if (receiver.Kind == Ast.NodeKind::ThisExpression or receiver.Kind == Ast.NodeKind::IdentifierExpression) {
                owner = @TypeOf(receiver)
            }
            function = @OnlyMethod(owner, name)
        }
        if (function == null or function.Extern != "" or (receiver == null and function.Value != "") or len(function.Children) == 0) {
            return null
        }
        Ast.Node body = function.Children[len(function.Children) - 1]
        if (body.Kind != Ast.NodeKind::Block or len(body.Children) != 1 or body.Children[0].Kind != Ast.NodeKind::ReturnStatement or len(body.Children[0].Children) != 1) {
            return null
        }
        array<Ast.Node> params = {}
        for (Ast.Node child in function.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                push(params, child)
            }
        }
        Ast.Node value = body.Children[0].Children[0]
        if (len(params) != len(given) or CountNodes(value) > MAX_NODES) {
            return null
        }
        return Short { Owner = owner, Returns = @Qualify(function.TypeName, @Unit), Value = value, Params = params, Receiver = receiver, Given = given }
    }

    << O método `name` escrito neste arquivo, se nenhum def que herda o troca.
    optional<Ast.Node> OnlyMethod(string type, string name) {
        optional<Ast.Node> definition = @DefOf(type)
        optional<Frontend.Unit> home = @UnitOf(type)
        if (definition == null or home == null or home.Id != @Unit.Id or definition.TypeName != "") {
            return null
        }
        optional<Ast.Node> method = null
        for (Ast.Node child in definition.Children) {
            if (child.Kind == Ast.NodeKind::FunctionDeclaration and child.Name == name) {
                method = child
            }
        }
        if (method == null) {
            return null
        }
        for (Frontend.Unit unit in @Program.Units) {
            for (string other in unit.Defs) {
                Ast.Node heir = unit.Defs[other]
                if (heir.Value == "" or not @Inherits(unit.Id .: "$" .: other, type)) {
                    continue
                }
                for (Ast.Node child in heir.Children) {
                    if (child.Name == name) {
                        return null
                    }
                }
            }
        }
        return method
    }

    << O argumento chega no método sem conversão?
    bool FitsPlain(Ast.Node node, string param) {
        string split = @SplitOf(node)
        if (split != "") {
            return @TypeOf(node) == param
        }
        if (Types.IsNumeric(param)) {
            return not Types.IsSized(param)
        }
        return param == "string" or param == "bool" or @DefOf(param) != null or @EnumOf(param) != null
    }

    << O escopo de dentro do método: cada parâmetro é o que foi passado.
    << `quick` só marca os tipos, sem gerar o código.
    void Enter(Short short, dictionary<string, Writer.Ex> ready, bool quick) {
        dictionary<string, string> scope = {}
        optional<Ast.Node> receiver = short.Receiver
        if (receiver != null) {
            scope["split:@"] = @SplitOf(receiver)
            if (scope["split:@"] == "" and not quick) {
                scope["code:@"] = @Expression(receiver, "").Code
            }
        }
        number i = 0
        while (i < len(short.Params)) {
            string name = short.Params[i].Name
            string type = @Qualify(short.Params[i].TypeName, @Unit)
            Ast.Node given = short.Given[i]
            scope[name] = type
            scope["split:" .: name] = @SplitOf(given)
            if (scope["split:" .: name] == "" and not quick) {
                Writer.Ex value = find(ready, name) ? ready[name] : @Fit(given, type)
                scope["code:" .: name] = value.Code
                scope["literal:" .: name] = value.Prec == Writer.P_LITERAL ? "sim" : ""
                scope["positive:" .: name] = value.Positive ? "sim" : ""
            }
            i += 1
        }
        @Scopes = { scope }
        @ThisType = short.Owner
    }

    << Só lê as variáveis divididas pelos campos?
    bool OnlyReads(Ast.Node node, number depth) {
        if (@SplitOf(node) != "") {
            return false
        }
        if (@IsSplitField(node)) {
            string type = @TypeOf(node.Children[0])
            @Touched[@SplitName(@SplitOf(node.Children[0]), node.Name)] = true
            return @Member(type, node.Name).Kind == "field"
        }
        match (node.Kind) {
            Ast.NodeKind::LambdaExpression, Ast.NodeKind::ComptimeExpression => return not @UsesSplit(node)
            Ast.NodeKind::VariableDeclaration, Ast.NodeKind::Parameter, Ast.NodeKind::CatchClause => {
                << Outra variável com o mesmo nome confundiria as duas.
                if (@LocalType("split:" .: node.Name) != "") {
                    return false
                }
            }
            Ast.NodeKind::Assignment => {
                if (@IsSplitField(node.Children[0])) {
                    return false
                }
            }
            Ast.NodeKind::CallExpression, Ast.NodeKind::BinaryExpression => {
                if (@TakesSplit(node)) {
                    return @ReadsInside(node, depth)
                }
            }
            _ => {}
        }
        for (Ast.Node child in node.Children) {
            if (not @OnlyReads(child, depth)) {
                return false
            }
        }
        return true
    }

    << Uma variável dividida é o dono ou um argumento desta chamada ou conta?
    bool TakesSplit(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Kind == Ast.NodeKind::MemberExpression and node.Children[0].Name != "[]" and @SplitOf(node.Children[0].Children[0]) != "") {
            return true
        }
        for (Ast.Node child in node.Children) {
            if (@SplitOf(child) != "") {
                return true
            }
        }
        return false
    }

    bool ReadsInside(Ast.Node node, number depth) {
        optional<Short> short = @ShortOf(node)
        if (short == null or depth >= MAX_DEPTH) {
            return false
        }
        optional<Ast.Node> receiver = short.Receiver
        if (depth == 0 and receiver != null and receiver.Kind == Ast.NodeKind::IdentifierExpression) {
            << Declarado de novo mais para baixo, o dono podia ser outro.
            if (find(@Declared, receiver.Name) and @Declared[receiver.Name] > 1) {
                return false
            }
        }
        number i = 0
        while (i < len(short.Given)) {
            if (not @IsPlain(short.Given[i]) or not @FitsPlain(short.Given[i], @Qualify(short.Params[i].TypeName, @Unit))) {
                return false
            }
            i += 1
        }
        array<dictionary<string, string>> scopes = @Scopes
        string self = @ThisType
        @Enter(short, dictionary<string, Writer.Ex>(), true)
        bool fine = @IsShortValue(short.Value, depth + 1) and @OnlyReads(short.Value, depth + 1)
        @Scopes = scopes
        @ThisType = self
        return fine
    }

    << A resposta de um método curto: só contas, campos e outros métodos curtos,
    << com nomes que querem dizer o mesmo em quem chama.
    bool IsShortValue(Ast.Node node, number depth) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression, Ast.NodeKind::ThisExpression, Ast.NodeKind::FieldInitializer, Ast.NodeKind::ConditionalExpression => {}
            Ast.NodeKind::IdentifierExpression => {
                return @IsLocal(node.Name) or not find(@Declared, node.Name)
            }
            Ast.NodeKind::MemberExpression => {
                return @IsShortValue(node.Children[0], depth) and (node.Name != "[]" or @IsShortValue(node.Children[1], depth))
            }
            Ast.NodeKind::UnaryExpression => {
                if (node.TypeName == "postfix" or @DefOf(@TypeOf(node.Children[0])) != null) {
                    return false
                }
            }
            Ast.NodeKind::BinaryExpression => {
                if (@DefOf(@TypeOf(node.Children[0])) != null or @DefOf(@TypeOf(node.Children[1])) != null) {
                    return @TakesSplit(node) and @ReadsInside(node, depth)
                }
            }
            Ast.NodeKind::ObjectConstruction => {
                optional<Ast.Node> made = @DefOf(@ScopeType(node.Children[0]))
                if (made == null or not made.IsValue or find(@Declared, node.Children[0].Name)) {
                    return false
                }
                for (Ast.Node field in node.Children[1 .. len(node.Children)]) {
                    if (not @IsShortValue(field.Children[0], depth)) {
                        return false
                    }
                }
                return true
            }
            Ast.NodeKind::CallExpression => {
                Ast.Node callee = node.Children[0]
                if (callee.Kind == Ast.NodeKind::MemberExpression and callee.Name != "[]" and @NativeOf(callee.Children[0]) == "math" and not find(@Declared, callee.Children[0].Name)) {
                    for (Ast.Node argument in node.Children[1 .. len(node.Children)]) {
                        if (not @IsShortValue(argument, depth)) {
                            return false
                        }
                    }
                    return true
                }
                return @TakesSplit(node) and @ReadsInside(node, depth)
            }
            _ => return false
        }
        for (Ast.Node child in node.Children) {
            if (not @IsShortValue(child, depth)) {
                return false
            }
        }
        return true
    }

    << Um valor que nasce aqui: `Cell { ... }`, ou um método curto que o cria.
    bool IsMade(Ast.Node node, string type, string name, number depth) {
        if (node.Kind == Ast.NodeKind::ObjectConstruction) {
            return node.Children[0].TypeName == "" and @ScopeType(node.Children[0]) == type
        }
        optional<Short> short = @ShortOf(node)
        if (short == null or short.Returns != type or depth >= MAX_DEPTH) {
            return false
        }
        number i = 0
        while (i < len(short.Given)) {
            string param = short.Params[i].Name
            bool plain = @IsPlain(short.Given[i]) and @FitsPlain(short.Given[i], @Qualify(short.Params[i].TypeName, @Unit))
            if (not plain and (depth > 0 or @SplitOf(short.Given[i]) != "" or @HeldName(name, param, type) == "")) {
                return false
            }
            i += 1
        }
        array<dictionary<string, string>> scopes = @Scopes
        string self = @ThisType
        @Enter(short, dictionary<string, Writer.Ex>(), true)
        bool fine = @IsShortValue(short.Value, depth + 1) and @OnlyReads(short.Value, depth + 1) and @IsMade(short.Value, type, name, depth + 1)
        @Scopes = scopes
        @ThisType = self
        return fine
    }

    << ------------------------------------------------------------ escrita

    << `Cell near = cell + step` -> `local nearX: number, nearY: number = ...`,
    << quando o resto do bloco só lê os campos.
    bool Split(Ast.Node node, array<Ast.Node> rest) {
        if (@InModuleBody or len(@Scopes) == 0 or len(node.Children) == 0) {
            return false
        }
        Ast.Node made = node.Children[0]
        string type = @Qualify(node.TypeName, @Unit)
        if (type == "" and (made.Kind == Ast.NodeKind::ObjectConstruction or made.Kind == Ast.NodeKind::CallExpression or made.Kind == Ast.NodeKind::BinaryExpression)) {
            type = @TypeOf(made)
        }
        if (not @IsSplittable(type, node.Name) or not @IsMade(made, type, node.Name, 0)) {
            return false
        }
        @Open()
        @MarkSplit(node.Name, type)
        @Touched = dictionary<string, bool>()
        bool fine = true
        for (Ast.Node next in rest) {
            fine = fine and @OnlyReads(next, 0)
        }
        @Close()
        if (not fine) {
            return false
        }
        dictionary<string, bool> used = @Touched
        array<Writer.Ex> values = @Parts(node, made, type)
        array<string> names = {}
        array<string> codes = {}
        number i = 0
        for (Writer.Field field in @Fields(type)) {
            string name = @SplitName(node.Name, field.Name)
            string code = values[i].Code
            i += 1
            if (not find(used, name)) {
                << Ninguém lê: sem nada para rodar, o campo nem aparece.
                if (not Text.contains(code, "(")) {
                    continue
                }
                name = "_"
            }
            push(names, name .: ": " .: @TypeText(field.Type))
            push(codes, code)
        }
        if (len(names) > 0) {
            @Line(@Word(node) .: Text.join(names, ", ") .: " = " .: Text.join(codes, ", "))
        }
        @MarkSplit(node.Name, type)
        @DeclareParts(node.Name, type)
        return true
    }

    void DeclareParts(string name, string type) {
        for (Writer.Field field in @Fields(type)) {
            @Declare(@SplitName(name, field.Name), field.Type)
            @Room -= 1
        }
    }

    << O valor de cada campo. Um argumento que não pode ser repetido ganha uma
    << variável antes: `cellIndex`.
    array<Writer.Ex> Parts(Ast.Node node, Ast.Node made, string type) {
        if (made.Kind == Ast.NodeKind::ObjectConstruction) {
            return @FieldValues(made, type, made.Children[1 .. len(made.Children)])
        }
        optional<Short> short = @ShortOf(made)
        if (short == null) {
            return {}
        }
        dictionary<string, Writer.Ex> ready = {}
        number i = 0
        while (i < len(short.Given)) {
            string param = @Qualify(short.Params[i].TypeName, @Unit)
            if (not @IsPlain(short.Given[i]) or not @FitsPlain(short.Given[i], param)) {
                string name = @HeldName(node.Name, short.Params[i].Name, type)
                Writer.Ex value = @Fit(short.Given[i], param)
                @Line(@Word(node) .: name .: ": " .: @TypeText(param) .: " = " .: value.Code)
                @Declare(name, param)
                @Room -= 1
                ready[short.Params[i].Name] = Writer.Ex { Code = name, Prec = Writer.P_PREFIX, Type = param, Positive = value.Positive }
            }
            i += 1
        }
        array<dictionary<string, string>> scopes = @Scopes
        string self = @ThisType
        @Enter(short, ready, false)
        array<Writer.Ex> values = @Parts(node, short.Value, type)
        @Scopes = scopes
        @ThisType = self
        return values
    }

    << `cell.X` de uma variável dividida: `cellX`.
    optional<Writer.Ex> SplitField(Ast.Node node) {
        if (not @IsSplitField(node)) {
            return null
        }
        string type = @Expression(node.Children[0], "").Type
        string field = @Member(type, node.Name).Type
        return Writer.Ex {
            Code = @SplitName(@SplitOf(node.Children[0]), node.Name), Prec = Writer.P_PREFIX, Type = field, Positive = Types.IsUnsigned(field)
        }
    }

    << Uma chamada ou conta com uma variável dividida: a resposta do método, já
    << com o que foi passado.
    optional<Writer.Ex> Inlined(Ast.Node node) {
        if (not @TakesSplit(node)) {
            return null
        }
        optional<Short> short = @ShortOf(node)
        if (short == null) {
            return null
        }
        array<dictionary<string, string>> scopes = @Scopes
        string self = @ThisType
        @Enter(short, dictionary<string, Writer.Ex>(), false)
        Writer.Ex value = @Fit(short.Value, short.Returns)
        @Scopes = scopes
        @ThisType = self
        return Writer.Ex { Code = value.Code, Prec = value.Prec, Type = short.Returns, Positive = value.Positive }
    }

    << Uma lista que segue a mesma até o fim do laço: nada guarda outra no nome.
    bool IsSteady(string name) {
        if (@IsLocal(name)) {
            return not find(@Mutated, name)
        }
        return find(@Unit.Globals, name) and @Unit.Globals[name].IsConst
    }

    << `for (Cell step in STEPS)` de uma lista num buffer: lê os campos usados
    << direto dela, sem montar cada item.
    bool SplitItems(Ast.Node node, string type, string list) {
        Ast.Node item = node.Children[0]
        if (@Settings.IsChecked or @InModuleBody or not @IsSplittable(type, item.Name)) {
            return false
        }
        @Open()
        @MarkSplit(item.Name, type)
        @Touched = dictionary<string, bool>()
        bool fine = @OnlyReads(node.Children[2], 0)
        @Close()
        dictionary<string, bool> used = @Touched
        if (not fine) {
            return false
        }
        @Line("for _i = 0, " .: list .: ".count - 1 do")
        array<string> names = {}
        array<string> codes = {}
        number offset = 0
        for (Writer.Field field in @Fields(type)) {
            if (find(used, @SplitName(item.Name, field.Name))) {
                string at = "_i * " .: @RecordSize(type)
                if (offset > 0) {
                    at = at .: " + " .: offset
                }
                string code = "buffer.read" .: Types.Access(field.Type) .: "(" .: list .: ".data, " .: at .: ")"
                if (field.Type == "bool") {
                    code = code .: " ~= 0"
                }
                push(names, @SplitName(item.Name, field.Name))
                push(codes, code)
            }
            offset += Types.Bytes(field.Type)
        }
        @Indent += 1
        if (len(names) > 0) {
            @Line("const " .: Text.join(names, ", ") .: " = " .: Text.join(codes, ", "))
        }
        @Indent -= 1
        return true
    }
}
