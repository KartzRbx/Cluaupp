<< Nomes, textos e números escritos em Luau.
!as Names

link @clpp.text as Text

const array<string> KEYWORDS = array<string>(
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local",
    "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"
)
<< Globais do Luau que o código gerado usa: uma variável com esse nome as
<< esconderia.
const array<string> GLOBALS = array<string>(
    "math", "table", "string", "utf8", "bit32", "os", "task", "print", "warn", "error", "pcall", "type",
    "typeof", "next", "assert", "tostring", "tonumber", "setmetatable", "getmetatable", "require", "game",
    "workspace", "script", "self", "buffer", "coroutine", "debug", "Instance", "Enum", "Clpp", "Module"
)

<< Um campo: só as palavras do Luau mudam.
export string Member(string name) {
    if (find(KEYWORDS, name) >= 0) {
        return name .: "_"
    }
    return name
}

<< Uma variável, função ou tipo do arquivo.
export string Local(string name) {
    if (find(KEYWORDS, name) >= 0 or find(GLOBALS, name) >= 0) {
        return name .: "_"
    }
    return name
}

<< O nome de variável de uma classe: Part -> part, UIListLayout -> uiListLayout.
export string Variable(string kind) {
    number upper = 0
    while (upper < len(kind) and Text.lower(kind[upper]) != kind[upper]) {
        upper += 1
    }
    if (upper > 1 and upper < len(kind)) {
        << A última maiúscula já é da palavra seguinte.
        upper -= 1
    }
    return Text.lower(kind[0 .. upper]) .: kind[upper .. len(kind)]
}

export bool IsIdentifier(string text) {
    if (text == "" or find(KEYWORDS, text) >= 0 or Text.contains("0123456789", text[0 .. 1])) {
        return false
    }
    for (string c in Text.chars(text)) {
        if (not Text.contains("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_", c)) {
            return false
        }
    }
    return true
}

<< Um texto da CL++ (com as aspas e os escapes do código) -> o valor.
export string Decode(string literal) {
    string out = ""
    bool escaped = false
    for (string c in Text.chars(literal[1 .. len(literal) - 1])) {
        if (escaped) {
            match (c) {
                "n" => out = out .: "\n"
                "r" => out = out .: "\r"
                "t" => out = out .: "\t"
                "0" => out = out .: "\0"
                _ => out = out .: c
            }
            escaped = false
        } else if (c == "\\") {
            escaped = true
        } else {
            out = out .: c
        }
    }
    return out
}

<< Um valor -> texto do Luau, com aspas duplas.
export string Quote(string value) {
    string out = ""
    for (string c in Text.chars(value)) {
        match (c) {
            "\n" => out = out .: "\\n"
            "\r" => out = out .: "\\r"
            "\t" => out = out .: "\\t"
            "\0" => out = out .: "\\000"
            "\"" => out = out .: "\\\""
            "\\" => out = out .: "\\\\"
            _ => out = out .: c
        }
    }
    return "\"" .: out .: "\""
}
