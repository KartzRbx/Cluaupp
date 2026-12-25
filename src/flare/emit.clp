<<[ O Luau de um contrato: a parte de rede, depois dos defs que o emissor já
    escreveu. O trabalho pesado fica em runtime/Flare.luau; aqui sai só a
    descrição de cada mensagem e as funções com os tipos certos.
]>>
!as FlareEmit

link @clpp.text as Text
link "../api/model.clp" as Api
link "../emit/names.clp" as Names
link "./parse.clp" as Flare

<< Tipos de dados da Roblox que o runtime sabe enviar.
const array<string> DATA = array<string>("Vector3", "Vector2", "CFrame", "Color3")
const array<string> COMPACT = array<string>("u8", "u16", "u32", "i8", "i16", "i32", "f32", "f64")
const array<string> PLAIN = array<string>("u8", "u16", "u32", "i8", "i16", "i32", "f32", "f64", "number", "string", "bool")

export def Row {
    string Text
    << A linha do .flare.
    number Line
}

export def Output {
    array<Row> Rows
    << "linha: mensagem"
    array<string> Errors
}

string LowerFirst(string name) {
    return Text.lower(name[0 .. 1]) .: name[1 .. len(name)]
}

def Writer {
    Flare.Contract Contract
    Api.Model Api
    << Os tipos do contrato em Luau, escritos pelo emissor: "u16" -> "number".
    dictionary<string, string> Returns
    array<Row> Rows
    array<string> Errors
    << Structs: 1 enquanto está sendo escrita, 2 pronta.
    dictionary<string, number> States
    << Structs que aparecem dentro delas mesmas: declaradas antes.
    array<string> Early
    number At

    void Line(string text) {
        push(@Rows, Row { Text = text, Line = @At })
    }

    void Error(number line, string message) {
        push(@Errors, line .: ": " .: message)
    }

    optional<Flare.Message> Struct(string name) {
        for (Flare.Message message in @Contract.Messages) {
            if (message.Kind == "struct" and message.Name == name) {
                return message
            }
        }
        return null
    }

    optional<Flare.Choice> Choice(string name) {
        for (Flare.Choice choice in @Contract.Enums) {
            if (choice.Name == name) {
                return choice
            }
        }
        return null
    }

    << "1, 40", ou "" sem limite.
    string Range(Flare.Shape shape) {
        if (shape.Low == "") {
            return ""
        }
        return shape.Low .: ", " .: shape.High
    }

    string Call(string name, array<string> given) {
        array<string> parts = {}
        for (string part in given) {
            if (part != "") {
                push(parts, part)
            }
        }
        return "Flare." .: name .: "(" .: Text.join(parts, ", ") .: ")"
    }

    << O codec de um tipo: `Flare.string(1, 40)`.
    string Codec(Flare.Shape shape) {
        string name = shape.Name
        if (name == "float") {
            name = "f64"
        }
        if (find(PLAIN, name) >= 0) {
            return @Call(name, array<string>(@Range(shape)))
        }
        if (name == "array") {
            Flare.Shape item = shape.Args[0]
            if (find(COMPACT, item.Name) < 0) {
                return @Call("array", array<string>(@Codec(item), @Range(shape)))
            }
            string size = @Range(shape)
            string limits = @Range(item)
            if (size == "" and limits != "") {
                size = "nil, nil"
            }
            return @Call("packed", array<string>(Names.Quote(item.Name), size, limits))
        }
        if (name == "optional") {
            return @Call("optional", array<string>(@Codec(shape.Args[0])))
        }
        if (name == "dictionary") {
            return @Call("dictionary", array<string>(@Codec(shape.Args[0]), @Codec(shape.Args[1]), @Range(shape)))
        }
        optional<Flare.Choice> choice = @Choice(name)
        if (choice != null) {
            array<string> values = {}
            for (string value in choice.Values) {
                push(values, name .: "." .: Names.Member(value))
            }
            return @Call("choice", array<string>("{ " .: Text.join(values, ", ") .: " }"))
        }
        if (@Struct(name) != null) {
            string codec = LowerFirst(name) .: "Codec"
            if (find(@States, name) and @States[name] == 2) {
                return codec
            }
            return @Call("lazy", array<string>("function() return " .: codec .: " end"))
        }
        if (Text.startsWith(name, "Enum.") and find(@Api.Enums, name[5 .. len(name)])) {
            return @Call("enum", array<string>(name))
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null and known.Kind == "class") {
            return @Call("instance", array<string>(Names.Quote(name)))
        }
        if (find(DATA, name) >= 0) {
            return @Call(name, array<string>())
        }
        if (known != null) {
            @Error(shape.Line, "um contrato não sabe enviar " .: name .: ": envie as partes dele")
        } else {
            array<string> names = {}
            for (string other in PLAIN) {
                push(names, other)
            }
            for (string other in DATA) {
                push(names, other)
            }
            for (string other in array<string>("array", "optional", "dictionary")) {
                push(names, other)
            }
            for (Flare.Message message in @Contract.Messages) {
                push(names, message.Name)
            }
            for (Flare.Choice other in @Contract.Enums) {
                push(names, other.Name)
            }
            for (string other in @Api.Blocks) {
                push(names, other)
            }
            @Error(shape.Line, "tipo desconhecido '" .: name .: "'" .: Flare.Closest(name, names))
        }
        return "nil"
    }

    << `head` + a struct + `tail`, um campo por linha.
    void Fields(string head, Flare.Message message, string tail) {
        @Line(head .: "Flare.struct(" .: Names.Quote(message.Name) .: ", " .: message.Name .: ", {")
        for (Flare.Member member in message.Fields) {
            @At = member.Line
            string codec = @Codec(member.Type)
            @Line("\t{ " .: Names.Quote(Names.Member(member.Name)) .: ", " .: codec .: " },")
        }
        @At = message.Line
        @Line("})" .: tail)
    }

    << As structs que um tipo usa.
    void Uses(Flare.Shape shape, array<string> names) {
        if (@Struct(shape.Name) != null) {
            push(names, shape.Name)
        }
        for (Flare.Shape arg in shape.Args) {
            @Uses(arg, names)
        }
    }

    << Cada struct depois das que ela usa.
    void Order(Flare.Message message, array<Flare.Message> order) {
        @States[message.Name] = 1
        array<string> names = {}
        for (Flare.Member member in message.Fields) {
            @Uses(member.Type, names)
        }
        for (string name in names) {
            optional<Flare.Message> other = @Struct(name)
            if (other == null) {
                continue
            }
            if (not find(@States, name)) {
                @Order(other, order)
            } else if (@States[name] == 1 and find(@Early, name) < 0) {
                push(@Early, name)
            }
        }
        @States[message.Name] = 2
        push(order, message)
    }

    void Structs() {
        array<Flare.Message> order = {}
        for (Flare.Message message in @Contract.Messages) {
            if (message.Kind == "struct" and not find(@States, message.Name)) {
                @Order(message, order)
            }
        }
        @States = dictionary<string, number>()
        for (Flare.Message message in order) {
            @At = message.Line
            if (find(@Early, message.Name) >= 0) {
                @Line("local " .: LowerFirst(message.Name) .: "Codec: Flare.Codec")
            }
        }
        for (Flare.Message message in order) {
            @At = message.Line
            string word = "const "
            if (find(@Early, message.Name) >= 0) {
                word = ""
            }
            @Fields(word .: LowerFirst(message.Name) .: "Codec = ", message, "")
            @Line("")
            @States[message.Name] = 2
        }
    }

    << `function BuyItem.Fire(...)`, que só repassa para o runtime.
    void Method(Flare.Message message, string name, array<string> params, string result, string call) {
        string head = "function " .: message.Name .: "." .: name .: "(" .: Text.join(params, ", ") .: ")"
        string word = ""
        if (result != "") {
            head = head .: ": " .: result
            word = "return "
        }
        @Line(head)
        @Line("\t" .: word .: LowerFirst(message.Name) .: "Event:" .: call)
        @Line("end")
        @Line("")
    }

    void Exchange(Flare.Message message) {
        @At = message.Line
        array<string> options = { "from = " .: Names.Quote(message.From) }
        if (not message.IsReliable) {
            push(options, "reliable = false")
        }
        if (message.From == "client") {
            push(options, "rate = " .: message.Rate)
        }
        string head = "const " .: LowerFirst(message.Name) .: "Event = contract:event(" .: Names.Quote(message.Name) .: ", { " .: Text.join(options, ", ") .: " }"
        string tail = ")"
        optional<Flare.Shape> returns = message.Returns
        if (returns != null) {
            tail = ", " .: @Codec(returns) .: ")"
        }
        bool hasData = len(message.Fields) > 0
        if (hasData) {
            @Fields(head .: ", ", message, tail)
        } else if (returns != null) {
            @Line(head .: ", nil" .: tail)
        } else {
            @Line(head .: tail)
        }
        @Line("")

        array<string> data = {}
        string value = ""
        string also = ""
        if (hasData) {
            data = array<string>("message: " .: message.Name)
            value = "message"
            also = ", message"
        }
        array<string> received = {}
        if (message.From == "client") {
            push(received, "player: Player")
        }
        if (hasData) {
            push(received, "message: " .: message.Name)
        }
        string handler = "handler: (" .: Text.join(received, ", ") .: ") -> "
        if (returns != null) {
            string type = @Returns[message.Name]
            @Method(message, "Invoke", data, type, "invoke(" .: value .: ")")
            @Method(message, "On", array<string>(handler .: type), "", "on(handler)")
            return
        }
        if (message.From == "client") {
            @Method(message, "Fire", data, "", "fire(" .: value .: ")")
        } else {
            array<string> one = array<string>("player: Player")
            array<string> many = array<string>("players: { Player }")
            array<string> except = array<string>("except: Player")
            for (string part in data) {
                push(one, part)
                push(many, part)
                push(except, part)
            }
            @Method(message, "Fire", one, "", "fireTo({ player }" .: also .: ")")
            @Method(message, "FireAll", data, "", "fireAll(" .: value .: ")")
            @Method(message, "FireList", many, "", "fireTo(players" .: also .: ")")
            @Method(message, "FireExcept", except, "", "fireExcept(except" .: also .: ")")
        }
        @Method(message, "Connect", array<string>(handler .: "()"), "RBXScriptConnection", "connect(handler)")
        @Method(message, "Once", array<string>(handler .: "()"), "RBXScriptConnection", "once(handler)")
    }

    void File() {
        for (Flare.Message message in @Contract.Messages) {
            if (@Api.Has(message.Name) or message.Name == "Flare" or message.Name == "Clpp") {
                @Error(message.Line, "'" .: message.Name .: "' já é um nome da Roblox ou do Cluaupp: escolha outro")
            }
        }
        for (Flare.Choice choice in @Contract.Enums) {
            if (@Api.Has(choice.Name)) {
                @Error(choice.Line, "'" .: choice.Name .: "' já é um nome da Roblox: escolha outro")
            }
        }
        @At = 0
        @Line("const contract = Flare.open(script)")
        @Line("")
        @Structs()
        for (Flare.Message message in @Contract.Messages) {
            if (message.Kind != "struct") {
                @Exchange(message)
            }
        }
        @At = 0
        @Line("contract:listen()")
    }
}

export Output Write(Flare.Contract contract, Api.Model api, dictionary<string, string> returns) {
    Writer writer = Writer { Contract = contract, Api = api, Returns = returns }
    writer.File()
    return Output { Rows = writer.Rows, Errors = writer.Errors }
}

<< Um método que uma mensagem ganha, com `$` no lugar do tipo dela.
export def Method {
    << Quem pode chamar: "client" ou "server".
    string Side
    array<string> Params
    string Result = "void"
}

<< Fire, Connect... de uma mensagem. `self` e `returns` são os tipos no emissor.
export dictionary<string, Method> Methods(Flare.Message message, string self, string returns) {
    array<string> data = {}
    if (len(message.Fields) > 0) {
        push(data, self)
    }
    array<string> received = {}
    if (message.From == "client") {
        push(received, "rbx$Player")
    }
    for (string part in data) {
        push(received, part)
    }
    string other = "client"
    if (message.From == "client") {
        other = "server"
    }
    dictionary<string, Method> methods = {}
    if (message.Kind == "query") {
        push(received, returns)
        methods["Invoke"] = Method { Side = "client", Params = data, Result = returns }
        methods["On"] = Method { Side = "server", Params = array<string>("func<" .: Text.join(received, ",") .: ">") }
        return methods
    }
    if (message.From == "client") {
        methods["Fire"] = Method { Side = "client", Params = data }
    } else {
        array<string> one = array<string>("rbx$Player")
        array<string> many = array<string>("array<rbx$Player>")
        for (string part in data) {
            push(one, part)
            push(many, part)
        }
        methods["Fire"] = Method { Side = "server", Params = one }
        methods["FireAll"] = Method { Side = "server", Params = data }
        methods["FireList"] = Method { Side = "server", Params = many }
        methods["FireExcept"] = Method { Side = "server", Params = one }
    }
    push(received, "void")
    array<string> handler = array<string>("func<" .: Text.join(received, ",") .: ">")
    methods["Connect"] = Method { Side = other, Params = handler, Result = "rbx$RBXScriptConnection" }
    methods["Once"] = Method { Side = other, Params = handler, Result = "rbx$RBXScriptConnection" }
    return methods
}
