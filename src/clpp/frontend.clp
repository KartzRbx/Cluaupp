<<[ A ponte com a CL++: lê um arquivo e os que ele liga, usando o lexer e o
    parser da própria CL++ (pacote `clpp`, ver docs/arquitetura.md).

    Cada arquivo vira um Unit, com as declarações já separadas por nome.
]>>
!as Frontend

link @clpp.env as Env
link @clpp.fs as Fs
link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "pkg:clpp/lexer/token.clp" as TokenModule
link "pkg:clpp/lexer/lexer.clp" as Lexing
link "pkg:clpp/parser/parser.clp" as Parsing
link "../flare/parse.clp" as Flare

const string WORD = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"

export def Unit {
    number Id
    string Path
    << O nome do módulo: `!as Nome`, ou o nome do arquivo.
    string Name
    << "module", "server" ou "client".
    string Mode
    << Quem pode ligar este arquivo: "shared", "server" ou "client". Num
    << projeto, a pasta também decide (src/utils/project.clp).
    string Side
    << Um !server ou !client que não exporta nada: Script ou LocalScript.
    << Com `export` ou `return valor`, é um módulo daquele lado.
    bool IsScript
    bool IsNative
    Ast.Module Module
    array<TokenModule.Token> Tokens
    dictionary<string, Ast.Node> Defs
    dictionary<string, Ast.Node> Enums
    dictionary<string, Ast.Node> Aliases
    dictionary<string, Ast.Node> Functions
    dictionary<string, Ast.Node> Globals
    << `return ...` no fim do arquivo: o valor que o módulo é.
    optional<Ast.Node> Result = null
    << Nome do link -> Id do arquivo ligado.
    dictionary<string, number> Links
    << Nome do link -> linha onde ele está.
    dictionary<string, number> LinkLines
    << Nome do link -> módulo da biblioteca padrão ("math").
    dictionary<string, string> Natives
    << Nome do link -> serviço ou biblioteca da Roblox ("Players").
    dictionary<string, string> Roblox
    << Um contrato .flare: Module é a tradução dele para CL++.
    optional<Flare.Contract> Contract = null
}

<< Módulos da biblioteca padrão com código em CL++ que servem no Roblox.
const array<string> WRITTEN = array<string>("vec", "collections")

bool Exists(string path) {
    try {
        return Fs.exists(path)
    } catch {
        return false
    }
    return false
}

<< `pkg:nome/arquivo.clp`: em clpp_packages, ao lado do clpp.toml mais perto.
string PackageFile(string target, string from) {
    string rest = target[4 .. len(target)]
    number slash = Text.indexOf(rest, "/")
    if (slash < 0) {
        return target
    }
    string folder = from
    while (true) {
        string base = ""
        if (folder != "") {
            base = folder .: "/"
        }
        if (Exists(base .: "clpp.toml")) {
            string root = base .: "clpp_packages/" .: rest[0 .. slash]
            if (Exists(root .: ".path")) {
                string place = Text.trim(Fs.read(root .: ".path"))
                if (Text.startsWith(place, "/") or Text.contains(place, ":")) {
                    root = place
                } else {
                    root = base .: place
                }
            }
            return Normalize(root .: rest[slash .. len(rest)])
        }
        if (folder == "") {
            return target
        }
        folder = Folder(folder)
    }
    return target
}

export def Program {
    array<Unit> Units
    << "arquivo:linha: mensagem"
    array<string> Errors
}

<< `a/b/../c` -> `a/c`.
export string Normalize(string path) {
    string clean = Text.replace(path, "\\", "/")
    array<string> parts = {}
    for (string part in Text.split(clean, "/")) {
        if (part == ".." and len(parts) > 0 and parts[len(parts) - 1] != "..") {
            pop(parts)
        } else if (part != "." and part != "") {
            push(parts, part)
        }
    }
    string joined = Text.join(parts, "/")
    if (Text.startsWith(clean, "/")) {
        return "/" .: joined
    }
    return joined
}

export string Folder(string path) {
    number slash = Text.lastIndexOf(path, "/")
    if (slash < 0) {
        return ""
    }
    return path[0 .. slash]
}

export string Stem(string path) {
    string name = path[Text.lastIndexOf(path, "/") + 1 .. len(path)]
    if (Text.endsWith(name, ".flare")) {
        return name[0 .. len(name) - 6]
    }
    if (Text.endsWith(name, ".clp")) {
        return name[0 .. len(name) - 4]
    }
    return name
}

<< As diretivas do Cluaupp (`!server`...) não são da CL++: viram comentário
<< antes do lexer, sem mudar o número das linhas.
def Head {
    string Source
    string Mode
    string Name
    bool IsNative
}

Head ReadHead(string text) {
    Head head = Head { Source = text, Mode = "module" }
    array<string> lines = Text.split(text, "\n")
    bool block = false
    bool changed = false
    number i = 0
    while (i < len(lines)) {
        string line = Text.trim(lines[i])
        if (block) {
            block = not (Text.contains(line, "]>>") or Text.contains(line, "}>>"))
        } else if (Text.startsWith(line, "<<[") or Text.startsWith(line, "<<{")) {
            block = not (Text.contains(line, "]>>") or Text.contains(line, "}>>"))
        } else if (line == "!server" or line == "!client" or line == "!module") {
            head.Mode = line[1 .. len(line)]
            lines[i] = "<< " .: line
            changed = true
        } else if (line == "!native") {
            head.IsNative = true
            lines[i] = "<< " .: line
            changed = true
        } else if (Text.startsWith(line, "!as ")) {
            head.Name = Text.trim(Text.replace(line[4 .. len(line)], ";", ""))
        } else if (line != "" and not Text.startsWith(line, "<<")) {
            break
        }
        i += 1
    }
    if (changed) {
        head.Source = Text.join(lines, "\n")
    }
    return head
}

def Loader {
    Program Result
    dictionary<string, number> Known

    number Load(string path, string from) {
        if (find(@Known, path)) {
            return @Known[path]
        }
        bool found = false
        try {
            found = Fs.exists(path)
        } catch {
            found = false
        }
        if (not found) {
            push(@Result.Errors, from .: ": arquivo não encontrado: " .: path)
            return -1
        }
        string text = Text.replace(Fs.read(path), "\r", "")
        optional<Flare.Contract> contract = null
        if (Text.endsWith(path, ".flare")) {
            Flare.Contract read = Flare.Parse(text)
            for (string error in read.Errors) {
                push(@Result.Errors, path .: ":" .: error)
            }
            contract = read
            text = read.Code
        }
        Head head = ReadHead(text)
        if (head.Name == "") {
            head.Name = Stem(path)
        }
        number id = len(@Result.Units)
        @Known[path] = id
        auto tokens = array<TokenModule.Token>()
        Ast.Module module = Ast.Module { Name = head.Name }
        try {
            tokens = Lexing.Lex(head.Source)
            module = Parsing.ParseAllFile(path, head.Source, tokens)
        } catch (problem) {
            push(@Result.Errors, @Place(path, problem))
        }
        for (string message in module.Errors) {
            push(@Result.Errors, @Place(path, message))
        }
        Unit unit = Unit {
            Id = id, Path = path, Name = head.Name, Mode = head.Mode, IsNative = head.IsNative,
            Module = module, Tokens = tokens, Side = "shared", Contract = contract
        }
        push(@Result.Units, unit)
        for (Ast.Node node in module.Declarations) {
            @Index(unit, node)
        }
        for (string name in unit.Defs) {
            @Bases(unit, unit.Defs[name])
        }
        if (head.Mode != "module") {
            unit.Side = head.Mode
            unit.IsScript = unit.Result == null
            for (Ast.Node node in module.Declarations) {
                if (node.IsExported) {
                    unit.IsScript = false
                }
            }
        }
        return id
    }

    << "mensagem at 3:5" -> "arquivo:3: mensagem".
    string Place(string path, string message) {
        number at = Text.lastIndexOf(message, " at ")
        if (at < 0) {
            return path .: ": " .: message
        }
        string line = Text.split(message[at + 4 .. len(message)], ":")[0]
        if (not Text.isNumber(line)) {
            << "... not at the top of a file (3:5)"
            number open = Text.lastIndexOf(message, " (")
            if (open < at) {
                return path .: ": " .: message
            }
            return path .: ":" .: Text.split(message[open + 2 .. len(message)], ":")[0] .: ": " .: message[0 .. open]
        }
        return path .: ":" .: line .: ": " .: message[0 .. at]
    }

    << Um def que herda dele mesmo, direto ou por outro: o erro solta a base,
    << para ninguém dar voltas atrás dela.
    void Bases(Unit unit, Ast.Node node) {
        array<string> seen = { node.Name }
        string base = node.Value
        while (find(unit.Defs, base)) {
            if (base == node.Name) {
                push(@Result.Errors, unit.Path .: ":" .: LineOf(unit, node) .: ": " .: node.Name .: " herda dele mesmo")
                node.Value = ""
                return
            }
            if (find(seen, base) >= 0) {
                return
            }
            push(seen, base)
            base = unit.Defs[base].Value
        }
    }

    void Index(Unit unit, Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::DefDeclaration => unit.Defs[node.Name] = node
            Ast.NodeKind::EnumDeclaration => unit.Enums[node.Name] = node
            Ast.NodeKind::TypeDeclaration => unit.Aliases[node.Name] = node
            Ast.NodeKind::FunctionDeclaration => unit.Functions[node.Name] = node
            Ast.NodeKind::VariableDeclaration => unit.Globals[node.Name] = node
            Ast.NodeKind::LinkDeclaration => @Link(unit, node)
            Ast.NodeKind::ReturnStatement => {
                if (len(node.Children) > 0) {
                    unit.Result = node.Children[0]
                }
            }
            _ => {}
        }
    }

    void Link(Unit unit, Ast.Node node) {
        string target = Text.replace(Text.replace(node.Value, "\"", ""), "'", "")
        string where = unit.Path .: ":" .: unit.Tokens[node.StartToken].Line
        if (Text.startsWith(target, "@")) {
            number dot = Text.indexOf(target, ".")
            if (dot < 0) {
                push(@Result.Errors, where .: ": link desconhecido: " .: target)
                return
            }
            string name = target[dot + 1 .. len(target)]
            string alias = node.Name
            if (alias == "") {
                alias = Text.upper(name[0 .. 1]) .: name[1 .. len(name)]
            }
            << vec e collections são escritos em CL++: entram como arquivos.
            string source = Env.get("CLPP_STD") .: "/" .: name .: ".clp"
            if (find(WRITTEN, name) >= 0 and Text.startsWith(target, "@clpp.")) {
                number id = @Load(Normalize(source), where)
                if (id >= 0) {
                    unit.Links[alias] = id
                    unit.LinkLines[alias] = unit.Tokens[node.StartToken].Line
                }
            } else if (Text.startsWith(target, "@roblox.")) {
                unit.Roblox[alias] = name
                unit.LinkLines[alias] = unit.Tokens[node.StartToken].Line
            } else {
                unit.Natives[alias] = name
            }
            return
        }
        string file = Normalize(Folder(unit.Path) .: "/" .: target)
        if (Folder(unit.Path) == "") {
            file = Normalize(target)
        }
        if (Text.startsWith(target, "pkg:")) {
            file = PackageFile(target, Folder(unit.Path))
        }
        number id = @Load(file, where)
        if (id < 0) {
            return
        }
        string alias = node.Name
        if (alias == "") {
            alias = @Result.Units[id].Name
        }
        unit.Links[alias] = id
        unit.LinkLines[alias] = unit.Tokens[node.StartToken].Line
    }
}

<< Lê `path` e tudo que ele liga. A Unit 0 é o próprio arquivo.
export Program Load(string path) {
    Loader loader = Loader { Result = Program {} }
    loader.Load(Normalize(path), path)
    return loader.Result
}

<< Vários arquivos num programa só; o que é ligado por muitos é lido uma vez.
export Program LoadAll(array<string> paths) {
    Loader loader = Loader { Result = Program {} }
    for (string path in paths) {
        loader.Load(Normalize(path), path)
    }
    return loader.Result
}

export number LineOf(Unit unit, Ast.Node node) {
    if (node.StartToken >= 0 and node.StartToken < len(unit.Tokens)) {
        return unit.Tokens[node.StartToken].Line
    }
    return 0
}
