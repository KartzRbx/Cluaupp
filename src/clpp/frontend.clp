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
link "./hints.clp" as Hints
link "../emit/names.clp" as Names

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
    << Um .luau ou .lua que já existia (Fusion, React...): ninguém o traduz, e
    << para a CL++ ele é `any`. Só o texto dele interessa.
    bool IsLuau
    string Source
    << As funções que o próprio módulo declara com `:` (`function Loja:Abrir()`).
    dictionary<string, bool> Methods
    << Os links deste arquivo que são módulos Luau.
    dictionary<string, bool> LuauLinks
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

export bool IsLuauFile(string path) {
    return Text.endsWith(path, ".luau") or Text.endsWith(path, ".lua")
}

<< O arquivo Luau que um link pede: ele mesmo, ou o init da pasta ("": nenhum).
string LuauOf(string path) {
    if (IsLuauFile(path)) {
        return path
    }
    for (string name in array<string>("init.luau", "init.lua")) {
        if (Exists(path .: "/" .: name)) {
            return path .: "/" .: name
        }
    }
    return ""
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

<< Os métodos do que o módulo devolve: em `return Loja`, os `function Loja:X(`.
dictionary<string, bool> MethodsIn(string source) {
    array<string> lines = Text.split(Text.replace(source, "\r", ""), "\n")
    string owner = ""
    for (string line in lines) {
        if (Text.startsWith(line, "return ")) {
            owner = Text.split(Text.trim(line[7 .. len(line)]), " ")[0]
        }
    }
    dictionary<string, bool> methods = {}
    string start = "function " .: owner .: ":"
    for (string line in lines) {
        number open = Text.indexOf(line, "(")
        if (owner != "" and Text.startsWith(line, start) and open > 0) {
            methods[Text.trim(Text.split(line[len(start) .. len(line)], "(")[0])] = true
        }
    }
    return methods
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
            push(@Result.Errors, @Hinted(path, problem, text))
        }
        for (string message in module.Errors) {
            push(@Result.Errors, @Hinted(path, message, text))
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

    << Um módulo Luau entra sem passar pelo parser.
    number LoadLuau(string path, string from) {
        if (find(@Known, path)) {
            return @Known[path]
        }
        if (not Exists(path)) {
            push(@Result.Errors, from .: ": arquivo não encontrado: " .: path)
            return -1
        }
        string source = ""
        try {
            source = Fs.read(path)
        } catch {
            push(@Result.Errors, from .: ": não deu para ler " .: path .: ": ele precisa ser um texto em UTF-8")
            return -1
        }
        string file = path[Text.lastIndexOf(path, "/") + 1 .. len(path)]
        string name = file[0 .. Text.lastIndexOf(file, ".")]
        string mode = "module"
        for (string side in array<string>("server", "client")) {
            if (Text.endsWith(name, "." .: side)) {
                mode = side
                name = name[0 .. len(name) - len(side) - 1]
            }
        }
        if (name == "init" and Folder(path) != "") {
            << O Rojo dá ao init o nome da pasta.
            name = Folder(path)
            name = name[Text.lastIndexOf(name, "/") + 1 .. len(name)]
        }
        number id = len(@Result.Units)
        @Known[path] = id
        Unit unit = Unit {
            Id = id, Path = path, Name = name, Mode = mode, Side = "shared", IsScript = mode != "module",
            Module = Ast.Module { Name = name }, IsLuau = true, Source = source, Methods = MethodsIn(source)
        }
        if (unit.IsScript) {
            unit.Side = mode
        }
        push(@Result.Units, unit)
        return id
    }

    << O erro do parser e, quando a linha parece Luau, como se escreve em CL++.
    string Hinted(string path, string message, string text) {
        string placed = @Place(path, message)
        string rest = placed[len(path) + 1 .. len(placed)]
        string line = Text.split(rest, ":")[0]
        array<string> lines = Text.split(text, "\n")
        if (Text.endsWith(path, ".flare") or not Text.isNumber(line)) {
            return placed
        }
        number at = Text.toNumber(line)
        if (at < 1 or at > len(lines)) {
            return placed
        }
        string help = Hints.For(lines[at - 1])
        return help == "" ? placed : placed .: " (" .: help .: ")"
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
        string luau = LuauOf(file)
        number id = -1
        if (luau != "") {
            id = @LoadLuau(luau, where)
        } else if (not Text.endsWith(file, ".clp") and not Text.endsWith(file, ".flare") and Exists(file)) {
            push(@Result.Errors, where .: ": " .: file .: " não tem um init.luau: ligue um arquivo de dentro dela")
        } else {
            id = @Load(file, where)
        }
        if (id < 0) {
            return
        }
        if (@Result.Units[id].IsLuau and node.Name == "") {
            << O checker leria o arquivo atrás do nome: ele fica pronto aqui.
            node.Name = @Result.Units[id].Name
            if (not Names.IsIdentifier(node.Name)) {
                push(@Result.Errors, where .: ": '" .: node.Name .: "' não serve de nome: escreva link \"" .: target .: "\" as Nome")
                return
            }
        }
        if (@Result.Units[id].IsLuau) {
            unit.LuauLinks[node.Name] = true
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
        if (IsLuauFile(path)) {
            loader.LoadLuau(Normalize(path), path)
        } else {
            loader.Load(Normalize(path), path)
        }
    }
    return loader.Result
}

export number LineOf(Unit unit, Ast.Node node) {
    if (node.StartToken >= 0 and node.StartToken < len(unit.Tokens)) {
        return unit.Tokens[node.StartToken].Line
    }
    return 0
}
