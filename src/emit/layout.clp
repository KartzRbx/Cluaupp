<<[ Quebra uma linha do Luau que passa de 120 colunas, do jeito do StyLua:
    um argumento por linha, `and`, `or` e `..` no começo da linha seguinte.

    Recebe um comando já escrito e devolve o mesmo comando: só os espaços
    mudam. O corpo de uma função já veio quebrado e só anda de lado. O que não
    dá para quebrar (um texto enorme) fica como está.
]>>
!as Layout

link @clpp.text as Text

const number LIMIT = 120
const number TAB = 4

<< Do mais fraco para o mais forte: a quebra é sempre no mais fraco.
const array<array<string>> OPERATORS = {
    { "or" }, { "and" }, { "==", "~=", "<", "<=", ">", ">=" }, { ".." }, { "+", "-" }, { "*", "/", "//", "%" }
}
const array<string> HEADS = { "if", "elseif", "while", "for" }

def Piece {
    << "text", "space", "word", "op", "set", "comma", "group" ou "function".
    string Kind
    string Text
    << "group": o que abre, o que fecha e cada item. Numa "function", o
    << primeiro item é o grupo dos parâmetros.
    string Close
    array<array<Piece>> Items
    << Já veio aberto, com um item por linha.
    bool Broken
    << Tem vírgula depois do último item.
    bool Trailing
    << "{ a }", e não "{a}".
    bool Padded
    << "function": as linhas do corpo, sem os tabs de fora.
    array<string> Lines
}

string Tabs(number count) {
    return Text.repeat("\t", count)
}

bool IsWordChar(string c) {
    return Text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", c)
}

number LeadingTabs(string line) {
    number count = 0
    while (count < len(line) and line[count] == "\t") {
        count += 1
    }
    return count
}

number Width(string line) {
    number tabs = LeadingTabs(line)
    return tabs * TAB + len(line) - tabs
}

<< ---------------------------------------------------------------- leitura

def Reader {
    array<string> Chars
    number At
    << Um pedaço que este arquivo não sabe ler: a linha fica como estava.
    bool Failed

    string Peek(number ahead) {
        if (@At + ahead < len(@Chars)) {
            return @Chars[@At + ahead]
        }
        return ""
    }

    string Slice(number from) {
        return Text.join(@Chars[from .. @At], "")
    }

    << Um texto entre aspas, com o que estiver dentro de cada { } da crase.
    void SkipText() {
        string quote = @Peek(0)
        @At += 1
        while (@At < len(@Chars) and @Peek(0) != quote) {
            if (@Peek(0) == "\\") {
                @At += 2
            } else if (quote == "`" and @Peek(0) == "{") {
                @SkipHole()
            } else {
                @At += 1
            }
        }
        @At += 1
    }

    void SkipHole() {
        number depth = 0
        while (@At < len(@Chars)) {
            string c = @Peek(0)
            if (c == "\"" or c == "`") {
                @SkipText()
                continue
            }
            @At += 1
            if (c == "{") {
                depth += 1
            } else if (c == "}") {
                depth -= 1
                if (depth == 0) {
                    return
                }
            }
        }
    }

    string Word() {
        number from = @At
        while (@At < len(@Chars) and IsWordChar(@Peek(0))) {
            @At += 1
        }
        return @Slice(from)
    }

    string RestOfLine() {
        number from = @At
        while (@At < len(@Chars) and @Peek(0) != "\n") {
            @At += 1
        }
        return @Slice(from)
    }

    << Pula espaços e linhas novas; diz se havia uma linha nova.
    bool SkipBlank() {
        bool broke = false
        while (@Peek(0) == " " or @Peek(0) == "\t" or @Peek(0) == "\n") {
            if (@Peek(0) == "\n") {
                broke = true
            }
            @At += 1
        }
        return broke
    }

    << Os pedaços até `close` ou, com "", até o fim.
    array<Piece> Pieces(string close) {
        array<Piece> pieces = {}
        while (@At < len(@Chars) and not @Failed) {
            string c = @Peek(0)
            if (c == close or (close != "" and c == ",")) {
                break
            }
            if (c == " " or c == "\n" or c == "\t") {
                @SkipBlank()
                push(pieces, Piece { Kind = "space", Text = " " })
            } else if (c == "\"" or c == "`") {
                number from = @At
                @SkipText()
                push(pieces, Piece { Kind = "text", Text = @Slice(from) })
            } else if (c == "(") {
                push(pieces, @Group("(", ")"))
            } else if (c == "{") {
                push(pieces, @Group("{", "}"))
            } else if (c == "[") {
                push(pieces, @Group("[", "]"))
            } else if (c == "<" and @Peek(1) != " " and @Peek(1) != "=") {
                push(pieces, @Group("<", ">"))
            } else if (c == ")" or c == "}" or c == "]" or c == "\0" or (c == "-" and @Peek(1) == "-")) {
                @Failed = true
            } else if (c == ",") {
                @At += 1
                push(pieces, Piece { Kind = "comma", Text = "," })
            } else if (IsWordChar(c)) {
                string word = @Word()
                if (word == "function" and @Peek(0) == "(") {
                    push(pieces, @Function())
                } else {
                    push(pieces, Piece { Kind = "word", Text = word })
                }
            } else {
                number from = @At
                while (@At < len(@Chars) and Text.contains("=<>~+-*/%.:#|&?;^@", @Peek(0)) and not (@Peek(0) == "-" and @Peek(1) == "-")) {
                    @At += 1
                }
                if (@At == from) {
                    @Failed = true
                } else {
                    push(pieces, Piece { Kind = "text", Text = @Slice(from) })
                }
            }
        }
        return Joined(Trimmed(pieces))
    }

    Piece Group(string open, string close) {
        Piece group = Piece { Kind = "group", Text = open, Close = close }
        @At += 1
        group.Padded = @Peek(0) == " "
        group.Broken = @SkipBlank()
        if (group.Broken) {
            group.Padded = open == "{"
        }
        while (not @Failed) {
            if (@Peek(0) == close) {
                @At += 1
                return group
            }
            if (@At >= len(@Chars)) {
                break
            }
            push(group.Items, @Pieces(close))
            group.Trailing = @Peek(0) == ","
            if (group.Trailing) {
                @At += 1
                @SkipBlank()
            }
        }
        << Um comando em pedaços, como `pcall(function()`.
        @Failed = true
        return group
    }

    << Depois de `function`: os parâmetros, a resposta e o corpo.
    Piece Function() {
        Piece made = Piece { Kind = "function", Text = "function" }
        array<Piece> params = { @Group("(", ")") }
        push(made.Items, params)
        number from = @At
        number depth = 1
        while (@At < len(@Chars) and @Peek(0) != "\n") {
            string c = @Peek(0)
            if (c == "\"" or c == "`") {
                @SkipText()
            } else if (IsWordChar(c)) {
                string word = @Word()
                if (word == "function") {
                    depth += 1
                } else if (word == "end") {
                    depth -= 1
                    if (depth == 0) {
                        << Numa linha só.
                        made.Close = @Slice(from)
                        return made
                    }
                }
            } else {
                @At += 1
            }
        }
        made.Close = @Slice(from)
        @At += 1
        number outside = -1
        while (@At < len(@Chars)) {
            number start = @At
            string line = @RestOfLine()
            if (outside < 0) {
                outside = LeadingTabs(line) - 1
            }
            if (LeadingTabs(line) == outside and Text.startsWith(line, Tabs(outside) .: "end")) {
                << O que vem depois do `end` ainda é do comando.
                @At = start + outside + 3
                return made
            }
            if (line != "" and LeadingTabs(line) < outside) {
                break
            }
            if (line != "") {
                line = line[outside .. len(line)]
            }
            push(made.Lines, line)
            @At += 1
        }
        @Failed = true
        return made
    }
}

array<Piece> Trimmed(array<Piece> pieces) {
    number from = 0
    number to = len(pieces)
    while (from < to and pieces[from].Kind == "space") {
        from += 1
    }
    while (to > from and pieces[to - 1].Kind == "space") {
        to -= 1
    }
    return pieces[from .. to]
}

<< ` and `, ` + ` e ` = ` viram um pedaço só, com os espaços deles.
array<Piece> Joined(array<Piece> pieces) {
    array<Piece> out = {}
    number i = 0
    while (i < len(pieces)) {
        Piece piece = pieces[i]
        if (piece.Kind == "space" and i + 2 < len(pieces) and pieces[i + 2].Kind == "space") {
            string text = pieces[i + 1].Text
            string kind = ""
            if (pieces[i + 1].Kind == "word" or pieces[i + 1].Kind == "text") {
                for (array<string> level in OPERATORS) {
                    if (find(level, text) >= 0) {
                        kind = "op"
                    }
                }
                if (find({ "=", "+=", "-=", "*=", "/=", "..=" }, text) >= 0) {
                    kind = "set"
                }
            }
            if (kind != "") {
                push(out, Piece { Kind = kind, Text = text })
                i += 3
                continue
            }
        }
        push(out, piece)
        i += 1
    }
    return out
}

<< ---------------------------------------------------------------- escrita

<< Do jeito que veio, com o corpo das funções no lugar novo.
string Inline(array<Piece> pieces, number indent) {
    string out = ""
    for (Piece piece in pieces) {
        match (piece.Kind) {
            "op", "set" => out = out .: " " .: piece.Text .: " "
            "group" => {
                if (piece.Broken) {
                    out = out .: Opened(piece, indent)
                } else {
                    array<string> items = {}
                    for (array<Piece> item in piece.Items) {
                        push(items, Inline(item, indent))
                    }
                    string inner = Text.join(items, ", ")
                    if (piece.Padded and len(items) > 0) {
                        inner = " " .: inner .: " "
                    }
                    out = out .: piece.Text .: inner .: piece.Close
                }
            }
            "function" => out = out .: "function" .: Inline(piece.Items[0], indent) .: Rest(piece, indent)
            _ => out = out .: piece.Text
        }
    }
    return out
}

<< O que vem depois dos parâmetros de uma função.
string Rest(Piece piece, number indent) {
    if (len(piece.Lines) == 0) {
        return piece.Close
    }
    string out = piece.Close
    for (string line in piece.Lines) {
        out = out .: "\n"
        if (line != "") {
            out = out .: Tabs(indent) .: line
        }
    }
    return out .: "\n" .: Tabs(indent) .: "end"
}

<< A primeira e a última linha cabem? As do meio cada pedaço já conferiu.
bool EdgesFit(string text, number indent, number before, number after) {
    array<string> lines = Text.split(text, "\n")
    number first = indent * TAB + before + Width(lines[0])
    if (len(lines) == 1) {
        return first + after <= LIMIT
    }
    return first <= LIMIT and Width(lines[len(lines) - 1]) + after <= LIMIT
}

<< Todas as linhas deste comando cabem? As do corpo de uma função têm a marca
<< da linha do .clp e já passaram por aqui.
bool Fits(string text, number indent, number before, number after) {
    for (string line in Text.split(text, "\n")) {
        if (Width(line) > LIMIT and not Text.contains(line, "\0")) {
            return false
        }
    }
    return EdgesFit(text, indent, before, after)
}

<< Um grupo com um item por linha.
string Opened(Piece group, number indent) {
    if (len(group.Items) == 0) {
        return group.Text .: group.Close
    }
    if (group.Text == "(") {
        << `f({` e `setmetatable({ ... }, Hero)`: só a tabela abre.
        number table = -1
        bool simple = true
        number i = 0
        for (array<Piece> item in group.Items) {
            if (len(item) == 1 and item[0].Text == "{" and table < 0) {
                table = i
            } else {
                for (Piece piece in item) {
                    if (piece.Kind == "group" or piece.Kind == "function") {
                        simple = false
                    }
                }
            }
            i += 1
        }
        if (table >= 0 and simple) {
            array<string> items = {}
            i = 0
            for (array<Piece> item in group.Items) {
                if (i == table) {
                    push(items, Opened(item[0], indent))
                } else {
                    push(items, Inline(item, indent))
                }
                i += 1
            }
            string hugged = "(" .: Text.join(items, ", ") .: ")"
            if (EdgesFit(hugged, indent, 0, 0)) {
                return hugged
            }
        }
    }
    string out = group.Text .: "\n"
    number at = 0
    for (array<Piece> item in group.Items) {
        at += 1
        string comma = ","
        << Um tipo `{ T }` não aceita a vírgula do fim.
        if (at == len(group.Items) and not group.Trailing and (group.Text != "{" or (at == 1 and not HasName(item)))) {
            comma = ""
        }
        out = out .: Tabs(indent + 1) .: Assigned(item, indent + 1, 0, len(comma)) .: comma .: "\n"
    }
    return out .: Tabs(indent) .: group.Close
}

<< `nome = valor` ou `nome: tipo`.
bool HasName(array<Piece> item) {
    for (Piece piece in item) {
        if (piece.Kind == "set" or (piece.Kind == "text" and piece.Text == ":")) {
            return true
        }
    }
    return false
}

<< Uma expressão. `before` e `after`: o que já está na linha antes dela e o que
<< ainda vem depois. `hang`: quantos tabs a mais têm as linhas dos operadores.
string Expression(array<Piece> pieces, number indent, number before, number after, number hang) {
    string flat = Inline(pieces, indent)
    if (len(pieces) == 0 or Fits(flat, indent, before, after)) {
        return flat
    }
    if (pieces[0].Kind == "word" and pieces[0].Text == "if") {
        return Choice(pieces, indent, before, after)
    }
    for (array<string> level in OPERATORS) {
        array<array<Piece>> parts = {}
        array<string> names = {}
        array<Piece> part = {}
        for (Piece piece in pieces) {
            if (piece.Kind == "op" and find(level, piece.Text) >= 0) {
                push(parts, part)
                push(names, piece.Text)
                part = {}
            } else {
                push(part, piece)
            }
        }
        if (len(names) == 0) {
            continue
        }
        push(parts, part)
        string out = Expression(parts[0], indent, before, 0, hang)
        number i = 1
        for (string name in names) {
            number rest = 0
            if (i == len(names)) {
                rest = after
            }
            out = out .: "\n" .: Tabs(indent + hang) .: name .: " " .: Expression(parts[i], indent + hang, len(name) + 1, rest, 1)
            i += 1
        }
        return out
    }
    return Chain(pieces, indent, before, after)
}

<< `if a then b else c`, com o then e o else embaixo.
string Choice(array<Piece> pieces, number indent, number before, number after) {
    number depth = 0
    number then = -1
    number other = -1
    number i = 0
    for (Piece piece in pieces) {
        if (piece.Kind == "word") {
            if (piece.Text == "if") {
                depth += 1
            } else if (piece.Text == "then" and depth == 1 and then < 0) {
                then = i
            } else if (piece.Text == "else") {
                if (depth == 1 and other < 0) {
                    other = i
                }
                depth -= 1
            }
        }
        i += 1
    }
    if (then < 0 or other < then) {
        return Inline(pieces, indent)
    }
    string start = "\n" .: Tabs(indent + 1)
    return "if " .: Expression(Trimmed(pieces[1 .. then]), indent, before + 3, 0, 2)
        .: start .: "then " .: Expression(Trimmed(pieces[then + 1 .. other]), indent + 1, 5, 0, 1)
        .: start .: "else " .: Expression(Trimmed(pieces[other + 1 .. len(pieces)]), indent + 1, 5, after, 1)
}

<< `a:b(...):c({ ... })`, uma função com nome ou um tipo: abre os grupos, o
<< mais comprido primeiro, até as pontas caberem.
string Chain(array<Piece> pieces, number indent, number before, number after) {
    dictionary<number, bool> open = {}
    string flat = Inline(pieces, indent)
    while (true) {
        number widest = -1
        number size = 0
        number i = 0
        for (Piece piece in pieces) {
            bool breaks = piece.Kind == "function" or piece.Text == "(" or piece.Text == "{"
            if (breaks and piece.Kind != "text" and not find(open, i) and not piece.Broken) {
                array<Piece> alone = { piece }
                if (piece.Kind == "function") {
                    alone = piece.Items[0]
                }
                number width = len(Inline(alone, 0))
                if (width > size and len(alone[0].Items) > 0) {
                    size = width
                    widest = i
                }
            }
            i += 1
        }
        if (widest < 0) {
            return flat
        }
        open[widest] = true
        string out = ""
        i = 0
        for (Piece piece in pieces) {
            if (not find(open, i)) {
                array<Piece> alone = { piece }
                out = out .: Inline(alone, indent)
            } else if (piece.Kind == "function") {
                out = out .: "function" .: Opened(piece.Items[0][0], indent) .: Rest(piece, indent)
            } else {
                out = out .: Opened(piece, indent)
            }
            i += 1
        }
        if (EdgesFit(out, indent, before, after)) {
            << Um texto sozinho que não cabe nem na linha dele: não melhora.
            Piece group = pieces[widest]
            if (group.Kind == "group" and len(group.Items) == 1 and len(open) == 1 and len(group.Items[0]) == 1 and group.Items[0][0].Kind == "text" and not Fits(out, indent, before, after)) {
                return flat
            }
            return out
        }
    }
    return flat
}

<< `lugar = valor`, ou só uma expressão.
string Assigned(array<Piece> pieces, number indent, number before, number after) {
    string flat = Inline(pieces, indent)
    if (Fits(flat, indent, before, after)) {
        return flat
    }
    number at = 0
    while (at < len(pieces) and pieces[at].Kind != "set") {
        at += 1
    }
    if (at == len(pieces)) {
        return Expression(pieces, indent, before, after, 1)
    }
    string head = Chain(pieces[0 .. at], indent, before, 3)
    if (EdgesFit(Inline(pieces[0 .. at], indent), indent, before, 3)) {
        head = Inline(pieces[0 .. at], indent)
    }
    head = head .: " " .: pieces[at].Text
    array<Piece> value = pieces[at + 1 .. len(pieces)]
    array<string> lines = Text.split(head, "\n")
    number used = Width(lines[len(lines) - 1]) + 1
    if (len(lines) == 1) {
        used += before
    } else {
        used -= indent * TAB
    }
    string written = Expression(value, indent, used, after, 1)
    if (Fits(written, indent, used, after)) {
        return head .: " " .: written
    }
    << O valor inteiro cabe na linha de baixo?
    string below = Expression(value, indent + 1, 0, after, 1)
    if (Fits(below, indent + 1, 0, after)) {
        return head .: "\n" .: Tabs(indent + 1) .: below
    }
    return head .: " " .: written
}

<< `if cond then`, `while cond do` e `for x in lista do`: o meio desce inteiro.
string Header(array<Piece> pieces, number indent) {
    number from = 1
    if (pieces[0].Text == "for") {
        while (from < len(pieces) and not (pieces[from].Kind == "word" and pieces[from].Text == "in")) {
            from += 1
        }
        if (from == len(pieces)) {
            return Chain(pieces, indent, 0, 0)
        }
        from += 1
    }
    number last = len(pieces) - 1
    return Inline(Trimmed(pieces[0 .. from]), indent) .: "\n" .: Tabs(indent + 1)
        .: Expression(Trimmed(pieces[from .. last]), indent + 1, 0, 0, 0) .: "\n" .: Tabs(indent) .: pieces[last].Text
}

<< O comando `text`, escrito com `indent` tabs antes, em linhas que cabem.
export string Break(string text, number indent) {
    bool long = false
    number i = 0
    for (string line in Text.split(text, "\n")) {
        number width = Width(line)
        if (i == 0) {
            width += indent * TAB
        }
        if (width > LIMIT and not Text.contains(line, "\0")) {
            long = true
        }
        i += 1
    }
    if (not long) {
        return text
    }
    Reader reader = Reader { Chars = Text.chars(text) }
    array<Piece> pieces = reader.Pieces("")
    if (reader.Failed or len(pieces) < 2) {
        return text
    }
    string first = ""
    if (pieces[0].Kind == "word") {
        first = pieces[0].Text
    }
    string last = pieces[len(pieces) - 1].Text
    if (find(HEADS, first) >= 0 and (last == "then" or last == "do")) {
        return Header(pieces, indent)
    }
    if (first == "return" or first == "until") {
        << `return "return", valor`, dentro de um pcall.
        number from = 1
        i = 0
        for (Piece piece in pieces) {
            i += 1
            if (piece.Kind == "comma") {
                from = i
            }
        }
        string head = Inline(Trimmed(pieces[0 .. from]), indent) .: " "
        return head .: Expression(Trimmed(pieces[from .. len(pieces)]), indent, len(head), 0, 1)
    }
    return Assigned(pieces, indent, 0, 0)
}
