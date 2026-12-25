<<[ Lê um contrato `.flare` (docs/flare.md): eventos, perguntas, structs e enums.

    Além da árvore, escreve o mesmo contrato em CL++ (`Code`): um def por
    mensagem, na mesma linha do `.flare`. É assim que o resto do Cluaupp
    conhece os tipos, e um erro neles já cai na linha certa.
]>>
!as Flare

link @clpp.text as Text

const string LETTERS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_"
const string DIGITS = "0123456789"
const array<string> STARTS = array<string>("event", "query", "struct", "enum")
<< Os métodos que a mensagem ganha: um campo com esse nome os esconderia.
const array<string> TAKEN = array<string>("Fire", "FireAll", "FireList", "FireExcept", "Connect", "Once", "Invoke", "On")
const array<string> INTS = array<string>("u8", "u16", "u32", "i8", "i16", "i32", "number")
const array<string> FLOATS = array<string>("f32", "f64", "float")
const array<string> SIMPLE = array<string>("bool", "string")
const dictionary<string, number> GENERIC = { ["array"] = 1, ["optional"] = 1, ["dictionary"] = 2 }

def Token {
    string Text
    << "word", "number", "mark" ou "end".
    string Kind
    number Line
    << O primeiro da linha: onde a leitura recomeça depois de um erro.
    bool Starts
}

<< Um tipo: `string(1..40)`, `array<u16>(0..20)`.
export def Shape {
    string Name
    array<Shape> Args
    << Os limites como foram escritos; "" sem limite.
    string Low
    string High
    number Line
}

export def Member {
    string Name
    Shape Type
    number Line
}

export def Message {
    << "event", "query" ou "struct".
    string Kind
    string Name
    << "client" ou "server": quem envia.
    string From
    bool IsReliable = true
    << Chamadas por segundo de cada jogador.
    string Rate = "60"
    array<Member> Fields
    optional<Shape> Returns = null
    number Line
}

export def Choice {
    string Name
    array<string> Values
    number Line
}

export def Contract {
    array<Message> Messages
    array<Choice> Enums
    << "linha: mensagem"
    array<string> Errors
    string Code
}

export bool IsInt(string name) {
    return find(INTS, name) >= 0
}

export bool IsNumeric(string name) {
    return IsInt(name) or find(FLOATS, name) >= 0
}

<< O menor e o maior valor de um inteiro com tamanho.
array<number> Limits(string name) {
    match (name) {
        "u8" => return array<number>(0, 255)
        "u16" => return array<number>(0, 65535)
        "u32" => return array<number>(0, 4294967295)
        "i8" => return array<number>(-128, 127)
        "i16" => return array<number>(-32768, 32767)
        "i32" => return array<number>(-2147483648, 2147483647)
        _ => {}
    }
    return array<number>(-9007199254740991, 9007199254740991)
}

bool IsPart(string c, string set) {
    return c != "" and Text.contains(set, c)
}

array<Token> Split(string source, array<string> errors) {
    array<Token> tokens = {}
    number line = 0
    for (string raw in Text.split(source, "\n")) {
        line += 1
        array<string> chars = Text.chars(raw)
        push(chars, "")
        bool starts = true
        number i = 0
        while (i < len(chars) - 1) {
            string c = chars[i]
            string next = chars[i + 1]
            if (c == " " or c == "\t" or c == "\r") {
                i += 1
                continue
            }
            if (c == "<" and next == "<") {
                break
            }
            string word = ""
            string kind = "mark"
            if (IsPart(c, LETTERS)) {
                kind = "word"
                << O ponto entra em `Enum.Material`.
                while (IsPart(chars[i], LETTERS .: DIGITS) or (chars[i] == "." and IsPart(chars[i + 1], LETTERS))) {
                    word = word .: chars[i]
                    i += 1
                }
            } else if (IsPart(c, DIGITS) or (c == "-" and IsPart(next, DIGITS))) {
                kind = "number"
                word = c
                i += 1
                << `1..40` são dois números: só um ponto seguido de dígito entra.
                while (IsPart(chars[i], DIGITS) or (chars[i] == "." and IsPart(chars[i + 1], DIGITS) and not Text.contains(word, "."))) {
                    word = word .: chars[i]
                    i += 1
                }
            } else if (c == "." and next == ".") {
                word = ".."
                i += 2
            } else if (Text.contains("{}()<>:,", c)) {
                word = c
                i += 1
            } else {
                push(errors, line .: ": não entendi '" .: c .: "'")
                i += 1
                continue
            }
            push(tokens, Token { Text = word, Kind = kind, Line = line, Starts = starts })
            starts = false
        }
    }
    push(tokens, Token { Text = "o fim do arquivo", Kind = "end", Line = line, Starts = true })
    return tokens
}

<< O nome mais parecido, para o "você quis dizer".
export string Closest(string name, array<string> known) {
    string wanted = Text.lower(name)
    for (string other in known) {
        string lower = Text.lower(other)
        if (lower == wanted or (len(wanted) > 2 and len(lower) > 2 and (Text.startsWith(lower, wanted) or Text.startsWith(wanted, lower)))) {
            return " (você quis dizer '" .: other .: "'?)"
        }
    }
    << `int` e `double` vêm de outras linguagens.
    match (wanted) {
        "int", "integer" => return " (você quis dizer 'i32'?)"
        "double" => return " (você quis dizer 'f64'?)"
        "boolean" => return " (você quis dizer 'bool'?)"
        "i64", "u64" => return " (use 'number', um inteiro de até 53 bits)"
        "f16" => return " (use 'f32')"
        "any" => return ": o contrato precisa do tipo certo para conferir"
        _ => {}
    }
    return ""
}

def Reader {
    array<Token> Tokens
    number At
    Contract Result
    << Um erro só por bloco: o resto dele costuma ser consequência.
    bool Failed

    Token Now() {
        return @Tokens[@At]
    }

    void Error(number line, string message) {
        push(@Result.Errors, line .: ": " .: message)
    }

    void Fail(string wanted) {
        if (not @Failed) {
            Token now = @Now()
            string seen = "'" .: now.Text .: "'"
            if (now.Kind == "end") {
                seen = now.Text
            }
            @Error(now.Line, "esperava " .: wanted .: ", veio " .: seen)
        }
        @Failed = true
    }

    void Next() {
        if (@At < len(@Tokens) - 1) {
            @At += 1
        }
    }

    bool Take(string text) {
        Token now = @Now()
        if (not @Failed and now.Kind != "end" and now.Text == text) {
            @Next()
            return true
        }
        return false
    }

    void Expect(string text) {
        if (not @Take(text)) {
            @Fail("'" .: text .: "'")
        }
    }

    string Word(string wanted) {
        Token now = @Now()
        if (@Failed or now.Kind != "word") {
            @Fail(wanted)
            return ""
        }
        @Next()
        return now.Text
    }

    string Number() {
        Token now = @Now()
        if (@Failed or now.Kind != "number") {
            @Fail("um número")
            return "0"
        }
        @Next()
        return now.Text
    }

    Shape Type() {
        Shape shape = Shape { Line = @Now().Line }
        shape.Name = @Word("um tipo")
        if (@Take("<")) {
            push(shape.Args, @Type())
            while (@Take(",")) {
                push(shape.Args, @Type())
            }
            @Expect(">")
        }
        if (@Take("(")) {
            shape.Low = @Number()
            @Expect("..")
            shape.High = @Number()
            @Expect(")")
        }
        return shape
    }

    << `{ item: string, amount: u8 }`; a vírgula é opcional no fim da linha.
    array<Member> Members() {
        array<Member> members = {}
        @Expect("{")
        while (not @Failed and @Now().Text != "}") {
            Member member = Member { Line = @Now().Line }
            member.Name = @Word("o nome de um campo")
            @Expect(":")
            member.Type = @Type()
            push(members, member)
            if (not @Take(",") and @Now().Text != "}" and not @Now().Starts) {
                @Fail("',' ou '}'")
            }
        }
        @Expect("}")
        return members
    }

    void Option(Message message, array<string> given) {
        Token at = @Now()
        string name = @Word("from, data, rate, reliable ou returns")
        if (@Failed) {
            return
        }
        if (find(given, name) >= 0) {
            @Error(at.Line, "'" .: name .: "' aparece duas vezes em " .: message.Name)
        }
        push(given, name)
        @Expect(":")
        match (name) {
            "data" => message.Fields = @Members()
            "rate" => message.Rate = @Number()
            "from" => {
                Token side = @Now()
                match (@Word("Client ou Server")) {
                    "Client" => message.From = "client"
                    "Server" => message.From = "server"
                    _ => {
                        if (not @Failed) {
                            @Error(side.Line, "from é Client ou Server, não '" .: side.Text .: "'")
                            message.From = "client"
                        }
                    }
                }
            }
            "reliable" => {
                Token value = @Now()
                match (@Word("true ou false")) {
                    "true" => message.IsReliable = true
                    "false" => message.IsReliable = false
                    _ => {
                        if (not @Failed) {
                            @Error(value.Line, "reliable é true ou false, não '" .: value.Text .: "'")
                        }
                    }
                }
            }
            "returns" => message.Returns = @Type()
            _ => {
                @Error(at.Line, "'" .: name .: "' não existe" .: Closest(name, array<string>("from", "data", "rate", "reliable", "returns")))
                @Failed = true
            }
        }
        @Take(",")
        if (message.Kind == "query" and (name == "from" or name == "reliable")) {
            @Error(at.Line, "uma query não tem '" .: name .: "': quem pergunta é sempre o cliente")
        } else if (message.Kind == "event" and name == "returns") {
            @Error(at.Line, "um event não tem 'returns': para uma resposta, use query")
        }
    }

    void Exchange(string kind, number line) {
        Message message = Message { Kind = kind, Line = line }
        if (kind == "query") {
            message.From = "client"
        }
        message.Name = @Word("o nome")
        array<string> given = {}
        @Expect("{")
        while (not @Failed and @Now().Text != "}") {
            @Option(message, given)
        }
        @Expect("}")
        if (@Failed) {
            return
        }
        if (message.From == "") {
            @Error(line, message.Name .: " precisa de 'from: Client' ou 'from: Server'")
            message.From = "client"
        }
        if (kind == "query" and message.Returns == null) {
            @Error(line, message.Name .: " precisa de 'returns: tipo'")
        }
        if (find(given, "rate") >= 0) {
            if (message.From == "server") {
                @Error(line, "'rate' limita o que o cliente envia, e " .: message.Name .: " sai do servidor")
            } else if (Text.toNumber(message.Rate) <= 0.0) {
                @Error(line, "rate precisa ser maior que zero")
            }
        }
        push(@Result.Messages, message)
    }

    void Enum(number line) {
        Choice choice = Choice { Name = @Word("o nome do enum"), Line = line }
        @Expect("{")
        while (not @Failed and @Now().Text != "}") {
            string value = @Word("um valor do enum")
            if (find(choice.Values, value) >= 0) {
                @Error(line, choice.Name .: " tem '" .: value .: "' duas vezes")
            }
            push(choice.Values, value)
            if (not @Take(",") and @Now().Text != "}" and not @Now().Starts) {
                @Fail("',' ou '}'")
            }
        }
        @Expect("}")
        if (@Failed) {
            return
        }
        if (len(choice.Values) == 0 or len(choice.Values) > 255) {
            @Error(line, choice.Name .: " precisa ter de 1 a 255 valores")
        }
        push(@Result.Enums, choice)
    }

    << `palavra Nome {` no início de uma linha: um bloco, conhecido ou não.
    bool IsBlock() {
        if (not @Now().Starts or @Now().Kind != "word") {
            return false
        }
        if (find(STARTS, @Now().Text) >= 0) {
            return true
        }
        return @At + 2 < len(@Tokens) and @Tokens[@At + 1].Kind == "word" and @Tokens[@At + 2].Text == "{"
    }

    void File() {
        while (@Now().Kind != "end") {
            @Failed = false
            Token start = @Now()
            if (find(STARTS, start.Text) < 0) {
                @Fail("event, query, struct ou enum")
            } else {
                @Next()
                match (start.Text) {
                    "enum" => @Enum(start.Line)
                    "struct" => {
                        Message message = Message { Kind = "struct", Line = start.Line, Name = @Word("o nome da struct") }
                        message.Fields = @Members()
                        if (not @Failed) {
                            push(@Result.Messages, message)
                        }
                    }
                    _ => @Exchange(start.Text, start.Line)
                }
            }
            if (@Failed) {
                @Next()
                while (@Now().Kind != "end" and not @IsBlock()) {
                    @Next()
                }
            }
        }
    }
}

<< Confere os nomes e os limites depois que o arquivo inteiro foi lido.
def Checker {
    Contract Result
    array<string> Structs
    array<string> Enums

    void Error(number line, string message) {
        push(@Result.Errors, line .: ": " .: message)
    }

    void Range(Shape shape) {
        if (shape.Low == "") {
            return
        }
        float low = Text.toNumber(shape.Low)
        float high = Text.toNumber(shape.High)
        if (low > high) {
            @Error(shape.Line, "o limite " .: shape.Low .: ".." .: shape.High .: " está ao contrário")
        }
        if (IsNumeric(shape.Name)) {
            if (IsInt(shape.Name)) {
                array<number> limits = Limits(shape.Name)
                if (Text.contains(shape.Low .: shape.High, ".")) {
                    @Error(shape.Line, shape.Name .: " é inteiro: o limite não pode ter ponto")
                } else if (low < limits[0] or high > limits[1]) {
                    @Error(shape.Line, shape.Name .: " vai de " .: limits[0] .: " a " .: limits[1] .: ": o limite " .: shape.Low .: ".." .: shape.High .: " não cabe")
                }
            }
            return
        }
        if (find(array<string>("string", "array", "dictionary"), shape.Name) < 0) {
            @Error(shape.Line, shape.Name .: " não aceita limite")
        } else if (Text.contains(shape.Low .: shape.High, ".") or low < 0 or high > 65535) {
            @Error(shape.Line, "o tamanho de " .: shape.Name .: " vai de 0 a 65535")
        }
    }

    void Type(Shape shape) {
        number wanted = 0
        if (find(GENERIC, shape.Name)) {
            wanted = GENERIC[shape.Name]
        }
        if (len(shape.Args) != wanted) {
            if (wanted == 0) {
                @Error(shape.Line, shape.Name .: " não leva tipo entre < >")
            } else {
                @Error(shape.Line, shape.Name .: " precisa de " .: wanted .: " tipo(s) entre < >")
            }
            return
        }
        @Range(shape)
        if (wanted == 0 and not IsNumeric(shape.Name) and find(SIMPLE, shape.Name) < 0 and IsPart(shape.Name[0 .. 1], "abcdefghijklmnopqrstuvwxyz_")) {
            @Error(shape.Line, "tipo desconhecido '" .: shape.Name .: "'" .: Closest(shape.Name, array<string>("u8", "u16", "u32", "i8", "i16", "i32", "f32", "f64", "number", "bool", "string", "array", "optional", "dictionary")))
            return
        }
        for (Shape arg in shape.Args) {
            if (shape.Name == "optional" and arg.Name == "optional") {
                @Error(shape.Line, "optional dentro de optional não faz diferença")
            }
            if (shape.Name == "array" and arg.Name == "optional") {
                @Error(shape.Line, "um array não guarda vazios: tire o optional de dentro")
            }
            @Type(arg)
        }
        if (shape.Name == "dictionary") {
            string key = shape.Args[0].Name
            if (key != "string" and not IsNumeric(key) and key != "Player") {
                @Error(shape.Line, "a chave de um dictionary é string, número ou Player, não " .: key)
            }
            if (shape.Args[1].Name == "optional") {
                @Error(shape.Line, "um dictionary não guarda vazios: tire o optional de dentro")
            }
        }
        for (Message message in @Result.Messages) {
            if (message.Kind != "struct" and message.Name == shape.Name) {
                @Error(shape.Line, shape.Name .: " é um " .: message.Kind .: ": para usar como campo, faça uma struct")
            }
        }
    }

    << Uma struct dentro dela mesma, sem optional nem array no caminho, não acaba.
    bool Contains(Shape shape, string name, array<string> seen) {
        if (find(@Structs, shape.Name) < 0 or find(seen, shape.Name) >= 0) {
            return false
        }
        if (shape.Name == name) {
            return true
        }
        push(seen, shape.Name)
        for (Message message in @Result.Messages) {
            if (message.Kind == "struct" and message.Name == shape.Name) {
                for (Member member in message.Fields) {
                    if (@Contains(member.Type, name, seen)) {
                        return true
                    }
                }
            }
        }
        return false
    }

    void Name(string name, number line, array<string> used) {
        if (find(used, name) >= 0) {
            @Error(line, "'" .: name .: "' já existe neste contrato")
        }
        if (Text.contains(name, ".") or IsPart(name[0 .. 1], "abcdefghijklmnopqrstuvwxyz_")) {
            @Error(line, "'" .: name .: "' precisa começar com letra maiúscula e não ter ponto")
        }
        push(used, name)
    }

    void File() {
        array<string> used = {}
        number exchanges = 0
        for (Choice choice in @Result.Enums) {
            @Name(choice.Name, choice.Line, used)
            push(@Enums, choice.Name)
        }
        for (Message message in @Result.Messages) {
            @Name(message.Name, message.Line, used)
            if (message.Kind == "struct") {
                push(@Structs, message.Name)
                << Um item vazio não ocupa bytes: uma lista deles seria um ataque barato.
                if (len(message.Fields) == 0) {
                    @Error(message.Line, message.Name .: " precisa de pelo menos um campo")
                }
            } else {
                exchanges += 1
            }
        }
        if (exchanges > 255) {
            @Error(1, "um contrato tem no máximo 255 eventos e queries: divida em dois arquivos")
        }
        for (Message message in @Result.Messages) {
            array<string> names = {}
            for (Member member in message.Fields) {
                if (find(names, member.Name) >= 0) {
                    @Error(member.Line, message.Name .: " tem o campo '" .: member.Name .: "' duas vezes")
                }
                if (find(TAKEN, member.Name) >= 0 or Text.startsWith(member.Name, "__") or Text.contains(member.Name, ".")) {
                    @Error(member.Line, "um campo não pode se chamar '" .: member.Name .: "'")
                }
                push(names, member.Name)
                @Type(member.Type)
                if (message.Kind == "struct" and @Contains(member.Type, message.Name, array<string>())) {
                    @Error(member.Line, message.Name .: " contém ela mesma: use optional<...> ou array<...>")
                }
            }
            optional<Shape> returns = message.Returns
            if (returns != null) {
                @Type(returns)
            }
        }
    }
}

<< O tipo na CL++, sem os limites.
export string TypeText(Shape shape) {
    if (len(shape.Args) == 0) {
        return shape.Name
    }
    array<string> parts = {}
    for (Shape arg in shape.Args) {
        push(parts, TypeText(arg))
    }
    return shape.Name .: "<" .: Text.join(parts, ", ") .: ">"
}

string Translate(Contract contract, number total) {
    array<string> lines = {}
    for (number i in 0 .. total) {
        push(lines, "")
    }
    for (Choice choice in contract.Enums) {
        lines[choice.Line - 1] = lines[choice.Line - 1] .: "export enum class " .: choice.Name .: " { " .: Text.join(choice.Values, ", ") .: " } "
    }
    for (Message message in contract.Messages) {
        array<string> fields = {}
        for (Member member in message.Fields) {
            push(fields, TypeText(member.Type) .: " " .: member.Name)
        }
        lines[message.Line - 1] = lines[message.Line - 1] .: "export def " .: message.Name .: " { " .: Text.join(fields, "; ") .: " } "
    }
    return Text.join(lines, "\n") .: "\n"
}

export Contract Parse(string source) {
    Contract contract = Contract {}
    Reader reader = Reader { Tokens = Split(source, contract.Errors), Result = contract }
    reader.File()
    Checker checker = Checker { Result = contract }
    checker.File()
    if (len(contract.Errors) > 0) {
        return contract
    }
    contract.Code = Translate(contract, len(Text.split(source, "\n")))
    return contract
}
