<<[ Quem vem do Luau escreve Luau sem perceber. O parser da CL++ só diz o que
    esperava; aqui a linha com erro ganha o jeito certo de escrever.
]>>
!as Hints

link @clpp.text as Text

const string WORD = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"

<< Um nome que não existe na CL++ -> o que usar.
export const dictionary<string, string> VALUES = {
    ["nil"] = "o nada da CL++ é null",
    ["self"] = "dentro de um def, um campo é @Nome e o próprio objeto é @this",
    ["game"] = "use Game, ou link @roblox.Players as Players para um serviço",
    ["script"] = "use Script",
    ["math"] = "escreva link @clpp.math as Math no começo do arquivo",
    ["string"] = "escreva link @clpp.text as Text no começo do arquivo",
    ["table"] = "use push, remove, find e sort, ou link @clpp.table as Table"
}

export const dictionary<string, string> TYPES = {
    ["local"] = "uma variável começa pelo tipo: number x = 1, ou auto x = 1",
    ["let"] = "uma variável começa pelo tipo: number x = 1, ou auto x = 1",
    ["var"] = "uma variável começa pelo tipo: number x = 1, ou auto x = 1",
    ["boolean"] = "use bool",
    ["int"] = "use number",
    ["double"] = "use float",
    ["table"] = "use array<T>, dictionary<K, V> ou um def"
}

<< A linha sem o que está entre aspas e sem o comentário do fim.
string Bare(string line) {
    string out = ""
    string quote = ""
    array<string> letters = Text.chars(line)
    number i = 0
    while (i < len(letters)) {
        string c = letters[i]
        if (quote != "") {
            if (c == "\\") {
                i += 1
            } else if (c == quote) {
                quote = ""
                out = out .: "\""
            }
        } else if (c == "\"" or c == "'" or c == "`") {
            quote = c
            out = out .: "\""
        } else if (c == "<" and i + 1 < len(letters) and letters[i + 1] == "<") {
            return out
        } else {
            out = out .: c
        }
        i += 1
    }
    return out
}

bool HasWord(string line, string word) {
    string clean = ""
    for (string c in Text.chars(line)) {
        clean = clean .: (Text.contains(WORD, c) ? c : " ")
    }
    return Text.contains(" " .: clean .: " ", " " .: word .: " ")
}

<< `part:Destroy(`: nome, dois pontos, nome e parêntese, sem espaços. O nome do
<< método, ou "".
string LuauMethod(string line) {
    array<string> parts = Text.split(line, ":")
    for (number i in 1 .. len(parts)) {
        string before = parts[i - 1]
        if (before == "" or not Text.contains(WORD .: ")]\"", before[len(before) - 1 .. len(before)])) {
            continue
        }
        number open = Text.indexOf(parts[i], "(")
        if (open <= 0) {
            continue
        }
        string name = parts[i][0 .. open]
        bool plain = true
        for (string c in Text.chars(name)) {
            plain = plain and Text.contains(WORD, c)
        }
        if (plain) {
            return name
        }
    }
    return ""
}

<< O que dizer sobre uma linha que o parser não entendeu, ou "".
export string For(string written) {
    string line = Bare(written)
    string method = LuauMethod(line)
    if (method != "") {
        return "um método é chamado com ponto: ." .: method .: "(...)"
    }
    if (HasWord(line, "function")) {
        return "uma função é func(BasePart hit) { ... }"
    }
    if (HasWord(line, "then") or HasWord(line, "elseif")) {
        return "um if é if (condição) { ... } else { ... }"
    }
    if (Text.contains(line, "~=")) {
        return "diferente é !="
    }
    if (Text.contains(line, "&&") or Text.contains(line, "||")) {
        return "use and e or"
    }
    if (Text.contains(line, "#")) {
        return "o tamanho é len(lista)"
    }
    if (Text.contains(line, "=>") and HasWord(line, "func")) {
        return "uma função é func(BasePart hit) { ... }, sem =>"
    }
    if (HasWord(line, "match") and not Text.startsWith(Text.trim(line), "match")) {
        return "um match não é um valor: escreva o return, ou mude a variável, dentro de cada caso"
    }
    if (HasWord(line, "new")) {
        return "sem new: Vector3(1, 2, 3), ou Part { Name = \"A\" }"
    }
    if (HasWord(line, "func")) {
        number from = Text.indexOf(line, "func(") + 5
        if (from >= 5) {
            for (string param in Text.split(Text.split(line[from .. len(line)], ")")[0], ",")) {
                if (Text.trim(param) != "" and not Text.contains(Text.trim(param), " ")) {
                    return "cada parâmetro tem um tipo: func(BasePart hit) { ... }"
                }
            }
        }
    }
    return ""
}
