<< Chamadas: funções nativas, métodos, remotes e as da linguagem.
!as Calls

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api
link "./types.clp" as Types
link "./names.clp" as Names
link "./natives.clp" as Natives
link "../flare/parse.clp" as Flare
link "../flare/emit.clp" as FlareEmit
link "./writer.clp" as Writer
link "./expressions.clp" as Expressions

<< As de @clpp.table que contam os null de uma lista (Clpp.Sparse).
const dictionary<string, string> SPARSE = {
    ["contains"] = "Clpp.find($1, $2) >= 0|bool",
    ["indexOf"] = "Clpp.find($1, $2)|number",
    ["copy"] = "Clpp.clone($1)|T1",
    ["slice"] = "Clpp.slice($1, $2, $3)|T1",
    ["isEmpty"] = "$1.count == 0|bool"
}

export abstract def Calls:Expressions.Expressions {

    << ------------------------------------------------------------ de cima
    << Escritos numa camada de cima, usados já aqui.

    array<string> OperatorTypes(string type) {
        report("OperatorTypes: escrito em emitter.clp")
    }

    << ------------------------------------------------------------ chamadas

    << Os argumentos de uma chamada, com os tipos que ela espera.
    array<Writer.Ex> Arguments(Ast.Node node, array<string> params) {
        array<Writer.Ex> values = {}
        number i = 1
        while (i < len(node.Children)) {
            string wanted = ""
            if (i - 1 < len(params)) {
                wanted = params[i - 1]
            }
            push(values, @Fit(node.Children[i], wanted))
            i += 1
        }
        return values
    }

    string Join(array<Writer.Ex> values) {
        array<string> codes = {}
        for (Writer.Ex value in values) {
            push(codes, value.Code)
        }
        return Text.join(codes, ", ")
    }

    << T do parâmetro casado com o tipo do argumento.
    void Unify(string param, string actual, dictionary<string, string> values) {
        if (actual == "" or param == "") {
            return
        }
        array<string> inner = Types.Args(param)
        if (len(inner) == 0) {
            if (not Types.IsBuiltIn(param) and not Text.contains(param, "$") and not find(values, param)) {
                values[param] = actual
            }
            return
        }
        array<string> other = Types.Args(actual)
        if (Types.Base(param) == Types.Base(actual) and len(inner) == len(other)) {
            number i = 0
            while (i < len(inner)) {
                @Unify(inner[i], other[i], values)
                i += 1
            }
        }
    }

    << Uma função genérica monta `array<T>` numa tabela comum: para quem chama
    << com u8 ou optional, ele precisa ser compacto. O que já é não muda.
    Writer.Ex Repacked(Writer.Ex call, string written) {
        if (@PackKind(call.Type) == "" or @PackKind(written) != "" or Types.IsOptional(call.Type) or not @IsOpen(written)) {
            return call
        }
        return @Make(@Packed(call.Type, call.Code), Writer.P_PREFIX, call.Type)
    }

    << O tipo que uma função devolve com esses argumentos.
    string ResultType(string function, array<Writer.Ex> values) {
        array<string> parts = Types.Args(function)
        if (len(parts) == 0) {
            return ""
        }
        dictionary<string, string> known = {}
        number i = 0
        while (i < len(parts) - 1 and i < len(values)) {
            @Unify(parts[i], values[i].Type, known)
            i += 1
        }
        string result = Types.Substitute(parts[len(parts) - 1], known)
        if (result == "any") {
            return ""
        }
        return result
    }

    << `Remotes.BuyItem`, um event ou query de um contrato ligado.
    optional<Flare.Message> RemoteOf(Ast.Node node) {
        if (node.Kind != Ast.NodeKind::MemberExpression or node.Name == "[]") {
            return null
        }
        optional<Frontend.Unit> unit = @LinkOf(node.Children[0])
        if (unit == null) {
            return null
        }
        optional<Flare.Contract> contract = unit.Contract
        if (contract != null) {
            for (Flare.Message message in contract.Messages) {
                if (message.Name == node.Name and message.Kind != "struct") {
                    return message
                }
            }
        }
        return null
    }

    << `Remotes.BuyItem.Fire(...)`: o lado, a quantidade e os tipos.
    Writer.Ex RemoteCall(Ast.Node node, Flare.Message message) {
        Ast.Node callee = node.Children[0]
        optional<Frontend.Unit> unit = @LinkOf(callee.Children[0].Children[0])
        string self = ""
        string returns = "void"
        optional<Flare.Shape> shape = message.Returns
        if (unit != null) {
            self = unit.Id .: "$" .: message.Name
            if (shape != null) {
                returns = @Qualify(Text.replace(Flare.TypeText(shape), ", ", ","), unit)
            }
        }
        dictionary<string, FlareEmit.Method> methods = FlareEmit.Methods(message, self, returns)
        string name = message.Name .: "." .: callee.Name
        if (not find(methods, callee.Name)) {
            array<string> known = {}
            for (string other in methods) {
                push(known, other)
            }
            @Error(callee, message.Name .: " não tem '" .: callee.Name .: "': use " .: Text.join(known, ", "))
            return @Make("nil", Writer.P_LITERAL, "")
        }
        FlareEmit.Method method = methods[callee.Name]
        if (@Unit.Side != "shared" and @Unit.Side != method.Side) {
            string where = "servidor"
            if (method.Side == "client") {
                where = "cliente"
            }
            @Error(callee, name .: " só vale no " .: where)
        }
        number given = len(node.Children) - 1
        if (given != len(method.Params)) {
            @Error(node, name .: " recebe " .: len(method.Params) .: " valor(es), veio " .: given)
        }
        array<Writer.Ex> values = @Arguments(node, method.Params)
        number i = 0
        while (i < len(values) and i < len(method.Params)) {
            @CheckRemoteValue(node, name, method.Params[i], values[i].Type)
            i += 1
        }
        return @Make(@Reference(self) .: "." .: callee.Name .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, method.Result)
    }

    << O tipo como o jogo escreve: `7$BuyItem` -> `BuyItem`.
    string Shown(string type) {
        if (Text.contains(type, "<")) {
            array<string> parts = {}
            for (string arg in Types.Args(type)) {
                push(parts, @Shown(arg))
            }
            return Types.Base(type) .: "<" .: Text.join(parts, ", ") .: ">"
        }
        return type[Text.indexOf(type, "$") + 1 .. len(type)]
    }

    void CheckRemoteValue(Ast.Node node, string name, string wanted, string actual) {
        if (Types.Base(wanted) != "func") {
            << Um tipo que não se sabe fica para o luau-lsp e para o runtime.
            if (actual != "" and actual != "any" and Text.contains(wanted, "$") and Types.Strip(actual) != wanted and not @Inherits(Types.Strip(actual), wanted)) {
                @Error(node, name .: " espera " .: @Shown(wanted) .: ", veio " .: @Shown(actual))
            }
            return
        }
        if (Types.Base(actual) != "func" or actual == "func") {
            return
        }
        array<string> expected = Types.Args(wanted)
        array<string> parts = Types.Args(actual)
        if (len(parts) > len(expected)) {
            @Error(node, name .: " entrega " .: (len(expected) - 1) .: " valor(es), mas a função recebe " .: (len(parts) - 1))
            return
        }
        number i = 0
        while (i < len(parts) - 1) {
            if (parts[i] != expected[i] and parts[i] != "any" and parts[i] != "") {
                @Error(node, name .: ": o valor " .: (i + 1) .: " é " .: @Shown(expected[i]) .: ", mas a função recebe " .: @Shown(parts[i]))
            }
            i += 1
        }
    }

    Writer.Ex LibraryCall(Ast.Node node, Api.Class owner, string name) {
        Api.Member member = owner.Members[name]
        array<Writer.Ex> values = @Arguments(node, @ApiTypes(member.Params))
        if (member.Kind == "function") {
            string shown = name
            Ast.Node callee = node.Children[0]
            if (callee.Kind == Ast.NodeKind::MemberExpression) {
                shown = callee.Children[0].Name .: "." .: name
            }
            @CheckCall(node, shown, @FormsOf(member), values)
        }
        return @Make(owner.Name .: "." .: name .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, @ApiType(member.Type))
    }

    Writer.Ex Call(Ast.Node node, string wanted) {
        optional<Writer.Ex> short = @Inlined(node)
        if (short != null) {
            return short
        }
        Ast.Node callee = node.Children[0]
        optional<Api.Class> built = @StaticOf(callee)
        if (built != null) {
            if (not built.HasNew) {
                @Error(node, built.Name .: " não tem construtor")
            }
            array<Writer.Ex> values = @Arguments(node, {})
            @CheckCall(node, built.Name, built.Forms, values)
            return @Make(built.Name .: ".new(" .: @Join(values) .: ")", Writer.P_PREFIX, "rbx$" .: built.Name)
        }
        if (callee.Kind == Ast.NodeKind::MemberExpression and callee.Name != "[]") {
            optional<Flare.Message> remote = @RemoteOf(callee.Children[0])
            if (remote != null) {
                return @RemoteCall(node, remote)
            }
            optional<Api.Class> known = @StaticOf(callee.Children[0])
            if (known != null) {
                if (not find(known.Members, callee.Name)) {
                    string help = ""
                    if (callee.Name == "new" and known.HasNew) {
                        help = ": use " .: known.Name .: "(...)"
                    }
                    @Error(callee, known.Name .: " não tem '" .: callee.Name .: "'" .: help)
                    return @Make("nil", Writer.P_LITERAL, "")
                }
                return @LibraryCall(node, known, callee.Name)
            }
        }
        if (callee.Kind == Ast.NodeKind::ScopeExpression) {
            string type = @ScopeType(callee.Children[0])
            array<string> params = {}
            for (Writer.Field field in @VariantFields(type, callee.Name)) {
                push(params, field.Type)
            }
            @Variant(callee)
            if (len(node.Children) - 1 != len(params)) {
                @Error(node, @NameOf(type) .: "::" .: callee.Name .: " tem " .: len(params) .: " campo(s), veio " .: (len(node.Children) - 1))
            }
            return @Make(@Reference(type) .: "." .: Names.Member(callee.Name) .: "(" .: @Join(@Arguments(node, params)) .: ")", Writer.P_PREFIX, type)
        }
        if (callee.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(callee.Name) and not find(@Unit.Functions, callee.Name) and not find(@Unit.Globals, callee.Name) and not find(@Unit.Links, callee.Name)) {
            optional<Api.Class> library = @Api.Get("task")
            if (library != null and find(Writer.TASKS, callee.Name) >= 0) {
                return @LibraryCall(node, library, callee.Name)
            }
            return @BuiltIn(node, callee.Name)
        }
        if (callee.Kind == Ast.NodeKind::MemberExpression and callee.Name != "[]") {
            string native = @NativeOf(callee.Children[0])
            if (native != "") {
                array<Writer.Ex> values = @Arguments(node, {})
                if (native == "json") {
                    @CheckJson(node, callee.Name, values, wanted)
                }
                return @Native(node, native, callee.Name, values)
            }
            optional<Frontend.Unit> linked = @LinkOf(callee.Children[0])
            if (linked != null and linked.IsLuau) {
                string mark = "."
                if (find(linked.Methods, callee.Name)) {
                    mark = ":"
                }
                return @Make(@Expression(callee.Children[0], "").Code .: mark .: Names.Member(callee.Name) .: "(" .: @Join(@Arguments(node, {})) .: ")", Writer.P_PREFIX, "any")
            }
            if (linked == null) {
                Writer.Ex owner = @Present(@Expression(callee.Children[0], ""))
                Writer.Found found = @Member(owner.Type, callee.Name)
                @CheckMember(callee, owner.Type, found)
                @CheckMaybe(callee, owner.Type)
                if (found.Kind == "") {
                    found.Kind = @GuessKind(callee.Name)
                    if (@IsLuauPath(callee.Children[0])) {
                        found.Kind = "field"
                    } else if (Writer.IsAny(owner.Type)) {
                        found.Kind = "method"
                    }
                }
                string mark = "."
                string result = ""
                array<Writer.Ex> values = {}
                if (found.Kind == "method") {
                    mark = ":"
                    values = @Arguments(node, found.Params)
                    result = found.Type
                    if (Types.Base(Types.Strip(owner.Type)) == "signal") {
                        @CheckSignal(node, Types.Strip(owner.Type), values)
                    } else if (@RobloxName(owner.Type) != "") {
                        @CheckCall(node, @RobloxName(owner.Type) .: "." .: callee.Name, found.Forms, values)
                    }
                } else {
                    @CheckCallable(callee, "'" .: callee.Name .: "'", found.Type)
                    values = @Arguments(node, Types.Args(found.Type))
                    result = @ResultType(found.Type, values)
                }
                if (Writer.IsAny(owner.Type)) {
                    result = "any"
                }
                if (@IsInstance(owner.Type) and found.Kind == "method") {
                    if (result == "any") {
                        result = ""
                    }
                    string code = @Wrap(owner, Writer.P_PREFIX) .: ":" .: callee.Name .: "(" .: @Join(values) .: ")"
                    if (callee.Name == "SetAttribute" and len(values) > 1) {
                        string kept = Types.Strip(values[1].Type)
                        if (kept != "" and kept != "any" and kept != "null") {
                            @AttributeKind(node.Children[2], kept)
                        }
                    }
                    optional<Writer.Ex> child = @FindChild(node, callee.Name, code, wanted)
                    if (child != null) {
                        return child
                    }
                }
                Writer.Ex made = @Make(@Wrap(owner, Writer.P_PREFIX) .: mark .: Names.Member(callee.Name) .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, result)
                return found.Written != "" ? @Repacked(made, found.Written) : made
            }
        }
        Writer.Ex function = @Expression(callee, "")
        optional<Frontend.Unit> called = @LinkOf(callee)
        if (called != null and called.Result == null and function.Type == "") {
            @Error(node, "'" .: callee.Name .: "' é um arquivo, não uma função: use " .: callee.Name .: ".Nome(...)")
        }
        string shown = "isto"
        if (callee.Name != "" and callee.Name != "[]") {
            shown = "'" .: callee.Name .: "'"
        }
        @CheckCallable(callee, shown, function.Type)
        array<Writer.Ex> values = @Arguments(node, Types.Args(function.Type))
        if (Writer.IsAny(function.Type)) {
            return @Make(@Wrap(function, Writer.P_PREFIX) .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, "any")
        }
        array<string> parts = Types.Args(function.Type)
        string written = len(parts) > 0 ? parts[len(parts) - 1] : ""
        Writer.Ex made = @Make(@Wrap(function, Writer.P_PREFIX) .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, @ResultType(function.Type, values))
        return written != "" ? @Repacked(made, written) : made
    }

    << Sem o tipo do dono: é método se algum def do programa tem um com esse nome.
    string GuessKind(string name) {
        for (Frontend.Unit unit in @Program.Units) {
            for (string key in unit.Defs) {
                for (Ast.Node child in unit.Defs[key].Children) {
                    if (child.Name == name and child.Kind == Ast.NodeKind::FunctionDeclaration) {
                        return "method"
                    }
                }
            }
        }
        return "field"
    }

    << Preenche um molde da biblioteca padrão (natives.clp).
    Writer.Ex Native(Ast.Node node, string module, string name, array<Writer.Ex> values) {
        string refused = Natives.Refusal(module)
        if (refused != "") {
            @Error(node, "@clpp." .: module .: " não existe no Roblox: " .: refused)
            return @Make("nil", Writer.P_LITERAL, "")
        }
        if (module == "text" and name == "format" and len(values) > 0) {
            array<string> codes = {}
            for (Writer.Ex value in values) {
                if (len(codes) > 0 and (Types.IsFloat(value.Type) or value.HasZeroSign)) {
                    push(codes, @TextOf(value, false).Code)
                } else {
                    push(codes, value.Code)
                }
            }
            return @Make(@Runtime("format") .: "(" .: Text.join(codes, ", ") .: ")", Writer.P_PREFIX, "string")
        }
        if (module == "time" and name == "sleep") {
            @Error(node, "Time.sleep trava o jogo: use wait()")
            return @Make("nil", Writer.P_LITERAL, "")
        }
        for (Writer.Ex value in values) {
            if ((module == "math" or module == "text") and @RobloxName(value.Type) != "") {
                @Error(node, "'" .: name .: "' não funciona com " .: @Shown(Types.Strip(value.Type)))
            } else if (module == "math") {
                @CheckOperand(node, name, value.Type)
            }
        }
        << As funções prontas trabalham com tabelas.
        for (Writer.Ex value in values) {
            string kind = @PackKind(value.Type)
            if (kind == "optional") {
                << Uma tabela perderia os null: só as que sabem contar.
                if (module == "table" and find(SPARSE, name)) {
                    continue
                }
                if (module != "json") {
                    @Error(node, "@clpp." .: module .: "." .: name .: " não funciona com uma lista que pode ter null: use um for")
                }
            }
            if (kind != "") {
                string element = Types.Arg(Types.Strip(value.Type), 0)
                if (Types.IsFloat(element)) {
                    element = "float"
                } else if (Types.IsInt(element)) {
                    element = "number"
                }
                value.Code = @Wrap(value, Writer.P_PREFIX) .: ":toTable()"
                value.Prec = Writer.P_PREFIX
                value.Type = "array<" .: element .: ">"
            }
        }
        if (@Settings.IsChecked and module == "math" and name == "sqrt") {
            return @Make(@Runtime("sqrt") .: "(" .: values[0].Code .: ")", Writer.P_PREFIX, "float")
        }
        string entry = Natives.Lookup(module, name)
        if (module == "table" and len(values) > 0) {
            if (@PackKind(values[0].Type) == "optional" and find(SPARSE, name)) {
                entry = SPARSE[name]
            } else if (name == "fill" and len(values) > 1 and (values[1].Type == "null" or Types.IsOptional(values[1].Type))) {
                string held = values[1].Type == "null" ? "optional<any>" : values[1].Type
                return @Make(@Runtime("toSparse") .: "(table.create(" .: @Join(values) .: "), " .: values[0].Code .: ")", Writer.P_PREFIX, "array<" .: held .: ">")
            }
        }
        if (module == "table" and (name == "contains" or name == "indexOf") and @NeedsSame(Types.Arg(Types.Strip(values[0].Type), 0))) {
            << O table.find não compara enums com dados.
            entry = name == "contains" ? "Clpp.find($1, $2) >= 0|bool" : "Clpp.find($1, $2)|number"
        }
        if (entry == "") {
            @Error(node, "@clpp." .: module .: "." .: name .: " não existe no Roblox")
            return @Make("nil", Writer.P_LITERAL, "")
        }
        if (node.Kind == Ast.NodeKind::MemberExpression and (Text.contains(entry, "$") or Text.contains(entry, "()"))) {
            string call = node.Children[0].Name .: "." .: name
            @Error(node, call .: " só pode ser chamada, não guardada: use uma func que chama " .: call .: "(...)")
            return @Make("nil", Writer.P_LITERAL, "")
        }
        number bar = Text.lastIndexOf(entry, "|")
        string code = entry[0 .. bar]
        string type = entry[bar + 1 .. len(entry)]
        number i = len(values)
        while (i > 0) {
            Writer.Ex value = values[i - 1]
            string mark = "$" .: i
            string written = value.Code
            if (Text.contains(code, mark .: "[")) {
                written = @Wrap(value, Writer.P_PREFIX)
            } else if (Text.contains(code, "< " .: mark)) {
                written = @Wrap(value, Writer.P_COMPARE + 1)
            }
            code = Text.replace(code, mark, written)
            string plain = Types.Strip(value.Type)
            if (type == "T" .: i) {
                type = plain
            } else if (type == "E" .: i) {
                type = Types.Arg(plain, 0)
            }
            type = Text.replace(type, "K" .: i, Types.Arg(plain, 0))
            type = Text.replace(type, "V" .: i, Types.Arg(plain, 1))
            type = Text.replace(type, "T" .: i, plain)
            i -= 1
        }
        string kinds = module == "math" and (name == "min" or name == "max" or name == "clamp") ? @MixedKinds(values) : ""
        if (kinds != "") {
            type = "float"
        }
        if (name == "pow" and Types.IsInt(Types.Strip(values[0].Type)) and Types.IsInt(Types.Strip(values[1].Type))) {
            type = "number"
        }
        if (Text.contains(code, "Clpp.")) {
            @UsesClpp = true
        }
        if (module == "json") {
            code = Text.replace(code, "HttpService:", @HttpService() .: ":")
        }
        number prec = Writer.P_PREFIX
        if (Text.contains(entry, " :: ")) {
            prec = Writer.P_CAST
        } else if (Text.contains(entry, " ~= ") or Text.contains(entry, " == ") or Text.contains(entry, " < ") or Text.contains(entry, " >= ")) {
            prec = Writer.P_COMPARE
        } else if (Text.contains(entry, " - 1|") or Text.contains(entry, " + 0|")) {
            prec = Writer.P_ADD
        } else if (name == "tau" or name == "nan") {
            prec = Writer.P_MUL
        } else if (name == "epsilon") {
            prec = Writer.P_UNARY
        }
        if (@PackKind(type) != "" and @PackKind(type) != "optional") {
            << Uma função pronta devolve sempre uma tabela, mesmo de i16.
            return @Make(@Packed(type, code), Writer.P_PREFIX, type)
        }
        Writer.Ex made = @Make(code, prec, type)
        if (kinds != "" and @IsBroken(values)) {
            << Math.min(1, 2.5): sem fração, só pode ser o número inteiro.
            made.Text = code
        } else if (kinds != "") {
            made.Text = @Runtime("chosen") .: "(" .: Names.Quote(name) .: ", " .: Names.Quote(kinds) .: ", " .: @Join(values) .: ")"
        }
        << O floor do Luau devolve -0 para um -x que é 0.
        made.HasZeroSign = module == "math" and name == "floor" and values[0].Prec == Writer.P_UNARY
        if (module == "math" and Types.IsInt(type) and (name == "min" or name == "max" or name == "clamp")) {
            for (Writer.Ex value in values) {
                made.HasZeroSign = made.HasZeroSign or value.HasZeroSign
            }
        }
        return made
    }

    << number e float misturados: "nf" para (1, 2.5). "" quando são todos iguais,
    << ou quando não se sabe.
    string MixedKinds(array<Writer.Ex> values) {
        string kinds = ""
        for (Writer.Ex value in values) {
            string type = Types.Strip(value.Type)
            if (not Types.IsNumeric(type) or type == "f32" or type == "f16") {
                return ""
            }
            kinds = kinds .: (Types.IsInt(type) ? "n" : "f")
        }
        return Text.contains(kinds, "n") and Text.contains(kinds, "f") ? kinds : ""
    }

    << Todos os floats são números com fração, escritos ali?
    bool IsBroken(array<Writer.Ex> values) {
        for (Writer.Ex value in values) {
            if (Types.IsFloat(Types.Strip(value.Type))) {
                if (not Text.isNumber(value.Code)) {
                    return false
                }
                float written = Text.toNumber(value.Code)
                if (written % 1.0 == 0.0) {
                    return false
                }
            }
        }
        return true
    }

    << As funções da linguagem: post, len, push...
    Writer.Ex BuiltIn(Ast.Node node, string name) {
        array<Writer.Ex> values = @Arguments(node, {})
        number least = 1
        match (name) {
            "push", "remove", "find", "assertEqual" => least = 2
            "insert" => least = 3
            _ => {}
        }
        if (name == "args") {
            @Error(node, "args() não existe no Roblox")
            return @Make("nil", Writer.P_LITERAL, "")
        }
        if (find(Writer.BUILT_INS, name) < 0) {
            @Error(node, @NotFunction(name))
            return @Make("nil", Writer.P_LITERAL, "")
        }
        if (len(values) < least) {
            @Error(node, name .: " recebe " .: least .: " valor(es), veio " .: len(values))
            return @Make("nil", Writer.P_LITERAL, "")
        }
        if (@RobloxName(values[0].Type) != "" and find(array<string>("len", "push", "pop", "insert", "remove", "find", "sort", "freeze", "unfreeze", "isfreeze"), name) >= 0) {
            string help = ""
            if (@IsInstance(values[0].Type)) {
                help = ": para os filhos, use GetChildren()"
            }
            @Error(node, name .: " não funciona com " .: @Shown(Types.Strip(values[0].Type)) .: help)
            return @Make("nil", Writer.P_LITERAL, "")
        }
        Writer.Ex first = values[0]
        string type = Types.Strip(first.Type)
        string base = Types.Base(type)
        if (name == "sort" and len(values) > 1) {
            return @SortBy(node, type, values)
        }
        if (name == "sort" and base == "array") {
            string held = Types.Arg(type, 0)
            bool ordered = Types.IsNumeric(held) or find(array<string>("", "any", "string"), held) >= 0 or not (Types.IsBuiltIn(Types.Base(held)) or Text.contains(held, "$"))
            if (not ordered and @Member(held, "__lt").Kind == "") {
                string help = @DefOf(held) != null ? ": falta o operator < em " .: @Shown(held) .: ", ou diga quem vem primeiro: sort(lista, func(" .: @Shown(held) .: " a, " .: @Shown(held) .: " b) -> bool { ... })" : ""
                @Error(node, "sort põe em ordem números e textos, não " .: @Shown(held) .: help)
            }
        }
        if (@PackKind(type) != "") {
            optional<Writer.Ex> done = @PackedCall(node, name, first, type, values)
            if (done != null) {
                return done
            }
        }
        bool open = @IsOpen(type)
        match (name) {
            "post", "warn" => {
                string target = "print"
                if (name == "warn") {
                    target = "warn"
                }
                Writer.Ex shown = first
                if (type != "bool") {
                    shown = @TextOf(first, true)
                }
                return @Make(target .: "(" .: shown.Code .: ")", Writer.P_PREFIX, "void")
            }
            "report" => {
                Writer.Ex value = first
                if (Types.IsNumeric(type)) {
                    value = @TextOf(first, false)
                }
                return @Make("error(" .: value.Code .: ", 0)", Writer.P_PREFIX, "void")
            }
            "len" => {
                string code = @Runtime("len") .: "(" .: first.Code .: ")"
                number prec = Writer.P_PREFIX
                if (base == "array") {
                    code = "#" .: @Wrap(first, Writer.P_UNARY)
                    prec = Writer.P_UNARY
                } else if (base == "dictionary") {
                    code = @Runtime("size") .: "(" .: first.Code .: ")"
                }
                return Writer.Ex { Code = code, Prec = prec, Type = "number", Positive = true }
            }
            "push" => {
                Writer.Ex item = @Fit(node.Children[2], Types.Arg(type, 0))
                if (open) {
                    return @Make(@Runtime("push") .: "(" .: first.Code .: ", " .: item.Code .: ")", Writer.P_PREFIX, "void")
                }
                return @Make("table.insert(" .: first.Code .: ", " .: item.Code .: ")", Writer.P_PREFIX, "void")
            }
            "pop" => {
                return @Make(@Runtime("pop") .: "(" .: first.Code .: ")", Writer.P_PREFIX, Types.Arg(type, 0))
            }
            "insert" => {
                Writer.Ex item = @Fit(node.Children[3], Types.Arg(type, 0))
                if (open) {
                    return @Make(@Runtime("insert") .: "(" .: first.Code .: ", " .: values[1].Code .: ", " .: item.Code .: ")", Writer.P_PREFIX, "void")
                }
                return @Make("table.insert(" .: first.Code .: ", " .: @Shifted(node.Children[2], 1) .: ", " .: item.Code .: ")", Writer.P_PREFIX, "void")
            }
            "remove" => {
                string helper = "remove"
                string result = Types.Arg(type, 0)
                if (base == "dictionary") {
                    helper = "removeKey"
                    result = Types.Arg(type, 1)
                }
                return @Make(@Runtime(helper) .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, result)
            }
            "find" => {
                if (base == "dictionary") {
                    @CheckKey(node, type)
                    string held = Types.Arg(type, 1)
                    if (@RobloxName(held) != "" or (@DefOf(held) != null and len(@OperatorTypes(held)) > 0)) {
                        << O Luau não compara com nil um tipo que tem operadores.
                        return @Make("(" .: @Wrap(first, Writer.P_PREFIX) .: "[" .: values[1].Code .: "] :: any) ~= nil", Writer.P_COMPARE, "bool")
                    }
                    return @Make(@Wrap(first, Writer.P_PREFIX) .: "[" .: values[1].Code .: "] ~= nil", Writer.P_COMPARE, "bool")
                }
                if (base == "string") {
                    return @Make(@Runtime("indexOf") .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, "number")
                }
                << Dois enums com dados iguais são tabelas diferentes.
                if (open or @NeedsSame(Types.Arg(type, 0))) {
                    return @Make(@Runtime("find") .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, "number")
                }
                return @Make("(table.find(" .: @Join(values) .: ") or 0) - 1", Writer.P_ADD, "number")
            }
            "sort" => {
                if (open or Types.IsFloat(Types.Arg(type, 0))) {
                    << NaN no fim, como na CL++.
                    return @Make(@Runtime("sort") .: "(" .: first.Code .: ")", Writer.P_PREFIX, "void")
                }
                return @Make("table.sort(" .: first.Code .: ")", Writer.P_PREFIX, "void")
            }
            "freeze" => return @Make("table.freeze(" .: first.Code .: ")", Writer.P_PREFIX, type)
            "unfreeze" => return @Make(@Runtime("clone") .: "(" .: first.Code .: ")", Writer.P_PREFIX, type)
            "isfreeze" => return @Make("table.isfrozen(" .: first.Code .: ")", Writer.P_PREFIX, "bool")
            "assert" => {
                return @Make(@Runtime("assert") .: "(" .: @Condition(node.Children[1]).Code .: ", " .: @AssertMessage(values) .: ")", Writer.P_PREFIX, "void")
            }
            "assertEqual" => {
                return @Make(@Runtime("assertEqual") .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, "void")
            }
            _ => {}
        }
        return @Make("nil", Writer.P_LITERAL, "")
    }

    << `sort(lista, func(T a, T b) -> bool { ... })`. O table.sort do Luau troca de
    << lugar quem empata e dá erro com `>=`; o Clpp.sortBy faz como a CL++.
    Writer.Ex SortBy(Ast.Node node, string type, array<Writer.Ex> values) {
        string held = Types.Arg(type, 0)
        if (len(values) > 2) {
            @Error(node, "sort recebe a lista e uma função, veio " .: len(values) .: " valores")
        } else if (type != "" and type != "any" and Types.Base(type) != "array") {
            @Error(node, "sort precisa de uma lista, não " .: @Shown(type))
        } else if (@PackKind(type) == "optional") {
            @Error(node, "sort não funciona com uma lista que pode ter null")
        } else if (values[1].Type != "" and values[1].Type != "any" and Types.Base(Types.Strip(values[1].Type)) != "func") {
            @Error(node, "sort precisa de uma função que diz quem vem primeiro: func(" .: @Shown(held) .: " a, " .: @Shown(held) .: " b) -> bool { ... }")
        }
        return @Make(@Runtime("sortBy") .: "(" .: @Join(values) .: ")", Writer.P_PREFIX, "void")
    }

    << push, pop, len... sobre um array que mora num buffer.
    optional<Writer.Ex> PackedCall(Ast.Node node, string name, Writer.Ex list, string type, array<Writer.Ex> values) {
        string owner = @Wrap(list, Writer.P_PREFIX)
        string element = Types.Arg(type, 0)
        if (@PackKind(type) == "optional" and (name == "push" or name == "insert")) {
            Writer.Ex item = @Fit(node.Children[len(values)], element)
            string at = name == "insert" ? values[1].Code .: ", " : ""
            return @Make(@Runtime(name) .: "(" .: list.Code .: ", " .: at .: item.Code .: ")", Writer.P_PREFIX, "void")
        }
        match (name) {
            "len" => return Writer.Ex { Code = owner .: ".count", Prec = Writer.P_PREFIX, Type = "number", Positive = true }
            "push" => return @Make(@Runtime("push") .: "(" .: list.Code .: ", " .: @Expression(node.Children[2], element).Code .: ")", Writer.P_PREFIX, "void")
            "pop" => return @Make(@Runtime("pop") .: "(" .: list.Code .: ")", Writer.P_PREFIX, element)
            "insert" => return @Make(@Runtime("insert") .: "(" .: list.Code .: ", " .: values[1].Code .: ", " .: @Expression(node.Children[3], element).Code .: ")", Writer.P_PREFIX, "void")
            "remove" => return @Make(@Runtime("remove") .: "(" .: list.Code .: ", " .: values[1].Code .: ")", Writer.P_PREFIX, element)
            "find" => return @Make(@Runtime("find") .: "(" .: list.Code .: ", " .: values[1].Code .: ")", Writer.P_PREFIX, "number")
            "sort" => return @Make(@Runtime("sort") .: "(" .: list.Code .: ")", Writer.P_PREFIX, "void")
            _ => {}
        }
        return null
    }

    string AssertMessage(array<Writer.Ex> values) {
        if (len(values) > 1) {
            return values[1].Code
        }
        return "\"\""
    }
}
