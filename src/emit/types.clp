<<[ Tipos como texto: `array<number>`, `func<number, void>`, `3$Hero`.
    `3$Hero` é o Hero do arquivo de Id 3; "" é um tipo que não se sabe.
]>>
!as Types

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast

const array<string> INTS = array<string>("number", "i8", "i16", "i32", "i64", "u8", "u16", "u32", "u64")
const array<string> FLOATS = array<string>("float", "f16", "f32", "f64")
const array<string> BUILT_IN = array<string>(
    "number", "i8", "i16", "i32", "i64", "u8", "u16", "u32", "u64", "float", "f16", "f32", "f64",
    "string", "bool", "void", "any", "auto", "null", "func", "array", "dictionary", "optional", "signal"
)

export bool IsInt(string type) {
    return find(INTS, type) >= 0
}

export bool IsUnsigned(string type) {
    return IsInt(type) and type[0 .. 1] == "u"
}

export bool IsFloat(string type) {
    return find(FLOATS, type) >= 0
}

export bool IsNumeric(string type) {
    return IsInt(type) or IsFloat(type)
}

export bool IsBuiltIn(string name) {
    return find(BUILT_IN, name) >= 0
}

export string Base(string type) {
    number open = Text.indexOf(type, "<")
    if (open < 0) {
        return type
    }
    return type[0 .. open]
}

<< `pair<a, b<c, d>>` -> { "a", "b<c, d>" }
export array<string> Args(string type) {
    array<string> parts = {}
    number open = Text.indexOf(type, "<")
    if (open < 0) {
        return parts
    }
    string inner = type[open + 1 .. len(type) - 1]
    number depth = 0
    string part = ""
    for (string c in Text.chars(inner)) {
        if (c == "<") {
            depth += 1
        } else if (c == ">") {
            depth -= 1
        }
        if (c == "," and depth == 0) {
            push(parts, Text.trim(part))
            part = ""
        } else {
            part = part .: c
        }
    }
    push(parts, Text.trim(part))
    return parts
}

export string Arg(string type, number index) {
    array<string> args = Args(type)
    if (index < len(args)) {
        return args[index]
    }
    return ""
}

export bool IsOptional(string type) {
    return Text.startsWith(type, "optional<")
}

<< `optional<T>` -> T; os outros ficam iguais.
export string Strip(string type) {
    if (IsOptional(type)) {
        return Strip(Arg(type, 0))
    }
    return type
}

<< O tipo que um nó de tipo da árvore escreve ("{}" para um tipo objeto).
export string FromNode(Ast.Node node) {
    match (node.Kind) {
        Ast.NodeKind::TypeReference => {
            if (len(node.Children) == 0) {
                return node.TypeName
            }
            array<string> parts = {}
            for (Ast.Node child in node.Children) {
                push(parts, FromNode(child))
            }
            return node.TypeName .: "<" .: Text.join(parts, ",") .: ">"
        }
        Ast.NodeKind::TypeofType => {
            return "typeof:" .: PathOf(node.Children[0])
        }
        _ => {
            return "{}"
        }
    }
    return ""
}

<< `ada.At` -> "ada.At"
string PathOf(Ast.Node node) {
    if (node.Kind == Ast.NodeKind::MemberExpression) {
        return PathOf(node.Children[0]) .: "." .: node.Name
    }
    return node.Name
}

<< i8..i32 e u8..u32 dão a volta ao serem guardados; f16 e f32 arredondam.
export bool IsSized(string type) {
    return IsNumeric(type) and type != "number" and type != "float" and not Text.endsWith(type, "64")
}

<< Tem um tamanho escrito (i8, u16, f32, i64...): dentro de um array vai para
<< um buffer.
export bool IsCompact(string type) {
    return IsNumeric(type) and type != "number" and type != "float"
}

<< Bytes no buffer. O Luau não tem f16 em buffer: ele ocupa um f32.
export number Bytes(string type) {
    match (type) {
        "i8", "u8", "bool" => return 1
        "i16", "u16" => return 2
        "i32", "u32", "f32", "f16" => return 4
        _ => {}
    }
    return 8
}

<< O nome no `buffer.readX`: inteiros de 64 bits usam f64, como o Luau.
export string Access(string type) {
    match (type) {
        "i8", "u8", "i16", "u16", "i32", "u32", "f32" => return type
        "f16" => return "f32"
        "bool" => return "u8"
        _ => {}
    }
    return "f64"
}

export number Lowest(string type) {
    match (type) {
        "i8" => return -128
        "i16" => return -32768
        "i32" => return -2147483648
        "i64" => return -9007199254740991
        _ => {}
    }
    return 0
}

export number Highest(string type) {
    match (type) {
        "i8" => return 127
        "u8" => return 255
        "i16" => return 32767
        "u16" => return 65535
        "i32" => return 2147483647
        "u32" => return 4294967295
        _ => {}
    }
    return 9007199254740991
}

<< Troca nomes inteiros dentro de um tipo: T por number em `array<T>`.
export string Substitute(string type, dictionary<string, string> values) {
    string out = ""
    string word = ""
    for (string c in Text.chars(type .: " ")) {
        if (c == "<" or c == ">" or c == "," or c == " " or c == "|") {
            if (word != "" and find(values, word)) {
                word = values[word]
            }
            out = out .: word .: c
            word = ""
        } else {
            word = word .: c
        }
    }
    return Text.trim(out)
}
