<<[ Transforma um arquivo da CL++ (Frontend.Unit) em Luau `--!strict`.

    Contrato: docs/sintaxe.md (o que vira o quê) e docs/saida-luau.md (como
    sai). Recebe a árvore e devolve texto; não toca em arquivos.

    Cada expressão vira um Ex: o código, a precedência dele no Luau (para só
    pôr parênteses onde mudam o sentido) e o tipo da CL++, que decide entre
    `/` e `idiv`, `.` e `:`, `a[i + 1]` e `d[k]`.
]>>
!as Emitter

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api
link "./types.clp" as Types
link "./names.clp" as Names
link "./natives.clp" as Natives
link "./resizes.clp" as Resizes
link "./layout.clp" as Layout
link "../flare/parse.clp" as Flare
link "../flare/emit.clp" as FlareEmit
link "../target/declared.clp" as Declared

<< Precedência no Luau, da mais fraca para a mais forte.
const number P_IF = 0
const number P_OR = 1
const number P_AND = 2
const number P_COMPARE = 3
const number P_CONCAT = 4
const number P_ADD = 5
const number P_MUL = 6
const number P_UNARY = 7
const number P_CAST = 8
<< Literais: valem em qualquer conta, mas pedem parênteses antes de `.` ou `(`.
const number P_LITERAL = 9
const number P_PREFIX = 10

def Ex {
    string Code
    number Prec
    string Type
    << Um texto escrito no código: o valor, para juntar com os vizinhos.
    bool IsText
    string Value
    << Nunca negativo: pode usar `//` e `%` do Luau direto.
    bool Positive
    << Uma propriedade da Roblox que pode ser nil (Parent), sem um teste antes.
    bool MayBeNull
}

def Field {
    string Name
    string Type
    << O arquivo onde o def do campo foi declarado.
    number Unit
    string Owner
    Ast.Node Node
}

def Found {
    << "field", "method" ou "".
    string Kind
    string Type
    array<string> Params
    << Cada jeito de chamar um método da Roblox, como o índice escreve.
    array<string> Forms
}

<< Um trecho dentro de um pcall: `return`, `break` e `continue` saem por sinais.
def Protection {
    bool UsesReturn
    bool UsesBreak
    bool UsesContinue
    << "" no primeiro pcall da função, depois "2", "3"...
    string Suffix
    << Laços abertos dentro do trecho: neles o break continua normal.
    number Loops
}

export def Options {
    << Leituras conferidas, com os erros da CL++ (`cluaupp emit --checked`).
    bool IsChecked
    << Como o arquivo alcança o módulo Clpp.
    string RuntimePath
    << Nome do link -> o que vai dentro do require.
    dictionary<string, string> Requires
    << O caminho do .clp escrito no topo; vazio: o do próprio arquivo.
    string Source
}

<< As funções do task que o Cluaupp põe na linguagem, como push e pop. defer já
<< é palavra da CL++: fica em Task.defer.
const array<string> TASKS = { "cancel", "delay", "spawn", "wait" }

<< As funções da CL++ que não precisam de link.
const array<string> BUILT_INS = {
    "assert", "assertEqual", "find", "freeze", "insert", "isfreeze", "len", "pop", "post", "push", "remove", "report", "sort",
    "unfreeze", "warn"
}

<< Os tipos de dado da Roblox que um atributo guarda.
const array<string> ATTRIBUTES = {
    "BrickColor", "CFrame", "Color3", "ColorSequence", "Font", "NumberRange", "NumberSequence", "Rect", "UDim", "UDim2",
    "Vector2", "Vector3"
}

<< O que separa uma linha gerada do número da linha do .clp de onde ela veio.
<< Só existe durante a geração: um texto com \0 sai escrito como \000.
const string MARK = "\0"

<< Até quantas instâncias uma árvore fica num bloco só.
const number MAX_FLAT = 100

export def Output {
    string Code
    << Para cada linha do Luau, a do .clp (0: nenhuma).
    array<number> Map
    array<string> Errors
}

<< Um valor que a CL++ não conhece: o que se lê dele também não.
bool IsAny(string type) {
    return Types.Strip(type) == "any"
}

<< Quantas vezes um nome é usado dentro de um trecho.
number CountName(Ast.Node node, string name) {
    number count = 0
    if (node.Kind == Ast.NodeKind::IdentifierExpression and node.Name == name and node.Value != "bare") {
        count = 1
    }
    for (Ast.Node child in node.Children) {
        count += CountName(child, name)
    }
    return count
}

<< Uma lista `const` que o código muda (`push(LIST, 1)`, `MAP["a"] = 2`): o
<< const só prende o nome, então ela não pode sair congelada.
bool ChangesList(Ast.Node node, string name) {
    optional<Ast.Node> place = null
    if (node.Kind == Ast.NodeKind::Assignment or (node.Kind == Ast.NodeKind::UnaryExpression and node.TypeName == "postfix")) {
        if (node.Children[0].Kind == Ast.NodeKind::MemberExpression and node.Children[0].Name == "[]") {
            place = node.Children[0].Children[0]
        }
    } else if (node.Kind == Ast.NodeKind::CallExpression and len(node.Children) > 1 and find(array<string>("push", "pop", "insert", "remove", "sort"), node.Children[0].Name) >= 0) {
        place = node.Children[1]
    }
    if (place != null and place.Name == name) {
        return true
    }
    for (Ast.Node child in node.Children) {
        if (ChangesList(child, name)) {
            return true
        }
    }
    return false
}

<< O mesmo lugar, escrito igual: `a` e `a`, `@Items` e `@Items`.
bool SamePlace(Ast.Node a, Ast.Node b) {
    if (a.Kind != b.Kind or a.Name != b.Name) {
        return false
    }
    match (a.Kind) {
        Ast.NodeKind::IdentifierExpression, Ast.NodeKind::ThisExpression => return true
        Ast.NodeKind::MemberExpression => return a.Name != "[]" and SamePlace(a.Children[0], b.Children[0])
        _ => {}
    }
    return false
}

def Emitter {
    Frontend.Program Program
    Frontend.Unit Unit
    Options Settings
    Api.Model Api
    array<string> Errors
    array<string> Lines
    number Indent
    << Variáveis locais e seus tipos, a mais interna por último.
    array<dictionary<string, string>> Scopes
    << Variáveis reatribuídas na função atual: uma lambda leva uma cópia.
    dictionary<string, bool> Mutated
    << `nome:token` das lambdas que são as únicas a usar a variável: sem cópia.
    dictionary<string, bool> Owned
    << Nomes criados para instâncias soltas no código do arquivo.
    dictionary<string, bool> Loose
    << Variáveis do arquivo vistas de fora dele: moram em `Module`.
    dictionary<string, bool> Live
    array<Protection> Protections
    << Quantos pcall a função atual já tem: cada um com os próprios nomes.
    number Attempts
    string ThisType
    string ReturnType
    bool UsesClpp
    bool InModuleBody
    << O tipo do último `return` escrito: o de um comptime.
    string SeenReturn
    << Cada comptime roda uma vez, antes do código solto.
    array<string> ComptimeNames
    array<string> ComptimeLines
    << Como salvar cada def: o tipo -> o nome da constante, e o código delas.
    dictionary<string, string> Schemas
    array<string> SchemaLines
    << O comando que está saindo é o último do bloco dele.
    bool IsTail
    << Os enums já escritos, e o que falta ligar entre eles.
    array<string> ReadyEnums
    array<string> LateShapes
    << Os defs que estão sendo descritos agora: um dentro dele mesmo não dá.
    array<string> Describing
    << O nome do HttpService que o @clpp.json pediu, ou "".
    string JsonService
    << A linha do .clp que está virando Luau, e a de cada linha pronta.
    number At
    array<number> Map
    << Os nomes que a árvore de instâncias atual já usou.
    dictionary<string, bool> TreeNames
    << O começo de um bloco: a próxima instância não pede linha em branco.
    bool IsFresh
    << O filho de cima ocupou uma linha só: o próximo desses fica colado nele.
    bool IsShort
    << Com instâncias demais, cada filho tem o próprio bloco (o Luau aceita 200
    << variáveis por função).
    bool IsHugeTree
    << A árvore que pode ser criada antes do comando atual (o token dela), e a
    << variável onde ela ficou.
    number Hoist = -1
    string Hoisted
    << As variáveis que algum lugar do arquivo muda.
    optional<dictionary<string, bool>> Changed = null

    << ------------------------------------------------------------ escrita

    void Error(Ast.Node node, string message) {
        string entry = @Unit.Path .: ":" .: Frontend.LineOf(@Unit, node) .: ": " .: message
        if (find(@Errors, entry) < 0) {
            push(@Errors, entry)
        }
    }

    string Tabs() {
        return Text.repeat("\t", @Indent)
    }

    void Line(string text) {
        if (text == "") {
            push(@Lines, "")
            return
        }
        string line = text
        << No começo de um bloco não há linha de cima para emendar (e um `;` ali
        << seria erro de sintaxe).
        if (Text.startsWith(text, "(") and len(@Lines) > 0 and Text.startsWith(@Lines[len(@Lines) - 1], @Tabs())) {
            << Senão o Luau leria uma chamada da linha de cima.
            line = ";" .: text
        }
        string mark = MARK .: @At
        array<string> rows = {}
        for (string row in Text.split(Layout.Break(line, @Indent), "\n")) {
            << O corpo de uma função já tem as marcas dele.
            if (row != "" and not Text.contains(row, MARK)) {
                row = row .: mark
            }
            push(rows, row)
        }
        push(@Lines, @Tabs() .: Text.join(rows, "\n"))
    }

    void AtNode(Ast.Node node) {
        number line = Frontend.LineOf(@Unit, node)
        if (line > 0) {
            @At = line
        }
    }

    string Runtime(string name) {
        @UsesClpp = true
        return "Clpp." .: name
    }

    Ex Make(string code, number prec, string type) {
        return Ex { Code = code, Prec = prec, Type = type }
    }

    string Wrap(Ex value, number prec) {
        << `x :: T < y` seria lido como um tipo genérico.
        if (value.Prec < prec or (value.Prec == P_CAST and prec > P_IF)) {
            return "(" .: value.Code .: ")"
        }
        return value.Code
    }

    << ------------------------------------------------------------ escopos

    void Open() {
        push(@Scopes, dictionary<string, string>())
    }

    void Close() {
        pop(@Scopes)
    }

    void Declare(string name, string type) {
        if (len(@Scopes) == 0) {
            return
        }
        dictionary<string, string> scope = @Scopes[len(@Scopes) - 1]
        scope[name] = type
        scope["cast:" .: name] = ""
        scope["positive:" .: name] = ""
    }

    bool IsLocal(string name) {
        for (dictionary<string, string> scope in @Scopes) {
            if (find(scope, name)) {
                return true
            }
        }
        return false
    }

    string LocalType(string name) {
        number i = len(@Scopes) - 1
        while (i >= 0) {
            dictionary<string, string> scope = @Scopes[i]
            if (find(scope, name)) {
                return scope[name]
            }
            i -= 1
        }
        return ""
    }

    << ------------------------------------------------------------ tipos

    << Um nome escrito em `unit` -> o mesmo tipo visto de qualquer arquivo.
    string Qualify(string written, Frontend.Unit unit) {
        if (written == "" or written == "auto") {
            return ""
        }
        if (Text.startsWith(written, "typeof:")) {
            array<string> path = Text.split(written[7 .. len(written)], ".")
            string current = @NameType(path[0])
            number i = 1
            while (i < len(path)) {
                current = @Member(current, path[i]).Type
                i += 1
            }
            return current
        }
        dictionary<string, string> names = { ["auto"] = "any" }
        string word = ""
        for (string c in Text.chars(written .: " ")) {
            if (c == "<" or c == ">" or c == "," or c == " " or c == "|") {
                if (word != "" and not Types.IsBuiltIn(word)) {
                    names[word] = @QualifyName(word, unit)
                }
                word = ""
            } else {
                word = word .: c
            }
        }
        return @Resolve(Types.Substitute(written, names))
    }

    string QualifyName(string name, Frontend.Unit unit) {
        if (Text.contains(name, "$")) {
            return name
        }
        number dot = Text.indexOf(name, ".")
        if (dot > 0) {
            string alias = name[0 .. dot]
            if (alias == "Enum" and find(@Api.Enums, name[dot + 1 .. len(name)])) {
                return "rbx$" .: name
            }
            if (find(unit.LuauLinks, alias)) {
                return "any"
            }
            if (find(unit.Links, alias)) {
                return unit.Links[alias] .: "$" .: name[dot + 1 .. len(name)]
            }
            return name
        }
        if (find(unit.Defs, name) or find(unit.Enums, name) or find(unit.Aliases, name)) {
            return unit.Id .: "$" .: name
        }
        if (@Api.Has(name)) {
            return "rbx$" .: name
        }
        return name
    }

    << ------------------------------------------------------------ Roblox

    << `Part`, de `rbx$Part`; "" quando o tipo não é da Roblox.
    string RobloxName(string type) {
        string plain = Types.Strip(type)
        if (Text.startsWith(plain, "rbx$")) {
            return plain[4 .. len(plain)]
        }
        return ""
    }

    << Uma classe (Part), e não um tipo de dado (Vector3) nem um enum.
    bool IsInstance(string type) {
        optional<Api.Class> known = @Api.Get(@RobloxName(type))
        return known != null and known.Kind == "class"
    }

    << Um tipo do índice da API visto pelo emissor: Part -> rbx$Part.
    string ApiType(string written) {
        dictionary<string, string> names = {}
        string word = ""
        for (string c in Text.chars(written .: " ")) {
            if (c == "<" or c == ">" or c == "," or c == " ") {
                if (word != "" and not Types.IsBuiltIn(word)) {
                    names[word] = "any"
                    if (word == "RBXScriptSignal") {
                        << GetPropertyChangedSignal: um evento que não entrega nada.
                        names[word] = "signal<>"
                    } else if (@Api.Has(word) or (Text.startsWith(word, "Enum.") and find(@Api.Enums, word[5 .. len(word)]))) {
                        names[word] = "rbx$" .: word
                    } else if (word == "RBXScriptSignal") {
                        << GetPropertyChangedSignal e GetAttributeChangedSignal.
                        names[word] = "signal"
                    }
                }
                word = ""
            } else {
                word = word .: c
            }
        }
        return Types.Substitute(written, names)
    }

    array<string> ApiTypes(array<string> written) {
        array<string> types = {}
        for (string type in written) {
            push(types, @ApiType(type))
        }
        return types
    }

    Found ApiMember(string type, string name) {
        if (Types.Base(type) == "signal" or @RobloxName(type) == "RBXScriptSignal") {
            return @SignalMember(type, name)
        }
        optional<Api.Member> member = @Api.Find(@RobloxName(type), name)
        if (member == null) {
            return Found { Kind = "" }
        }
        if (member.Kind == "event") {
            return Found { Kind = "field", Type = "signal<" .: Text.join(@ApiTypes(member.Params), ",") .: ">" }
        }
        if (member.Type == "RBXScriptSignal") {
            << part.GetPropertyChangedSignal("Position"): um evento como os outros.
            string given = Text.startsWith(name, "GetInstance") ? "rbx$Instance" : ""
            return Found { Kind = "method", Type = "signal<" .: given .: ">", Params = @ApiTypes(member.Params) }
        }
        string kind = "field"
        if (member.Kind == "method") {
            kind = "method"
        }
        Found found = Found { Kind = kind, Type = @ApiType(member.Type), Params = @ApiTypes(member.Params) }
        if (kind == "method") {
            found.Forms = @FormsOf(member)
        }
        return found
    }

    array<string> FormsOf(Api.Member member) {
        if (len(member.Forms) > 0) {
            return member.Forms
        }
        << O dump escreve `...` e "qualquer valor" do mesmo jeito: `any`. No fim
        << da lista, os dois podem faltar.
        string form = ""
        bool ending = true
        number i = len(member.Params) - 1
        while (i >= 0) {
            string type = member.Params[i]
            if (type != "any" and not Types.IsOptional(type)) {
                ending = false
            }
            if (type == "any" and i == len(member.Params) - 1) {
                type = "any..."
            } else if (type == "any" and ending) {
                type = "optional<any>"
            }
            form = Text.trim(type .: " " .: form)
            i -= 1
        }
        return array<string>(form)
    }

    << Um evento: signal<BasePart> tem Connect, Once, Wait...
    Found SignalMember(string type, string name) {
        array<string> given = Types.Args(type)
        match (name) {
            "Connect", "Once", "ConnectParallel" => {
                array<string> parts = {}
                for (string part in given) {
                    push(parts, part)
                }
                push(parts, "void")
                return Found { Kind = "method", Type = "rbx$RBXScriptConnection", Params = array<string>("func<" .: Text.join(parts, ",") .: ">") }
            }
            "Wait" => {
                string result = "void"
                if (len(given) > 0) {
                    result = given[0]
                }
                return Found { Kind = "method", Type = result }
            }
            _ => {}
        }
        return Found { Kind = "" }
    }

    << Confere se o membro existe antes de escrever o acesso.
    void CheckMember(Ast.Node node, string owner, Found found) {
        string name = @RobloxName(owner)
        if (found.Kind != "") {
            return
        }
        string help = ""
        if (name == "") {
            string plain = Types.Strip(owner)
            string base = Types.Base(plain)
            match (base) {
                "signal" => name = "um evento"
                "string" => help = ": use as funções de @clpp.text"
                "array" => help = ": use len, push, pop... e as funções de @clpp.table"
                "dictionary" => help = ": use [\"" .: node.Name .: "\"]"
                "bool", "func", "void" => {}
                _ => {
                    if (@EnumOf(plain) != null) {
                        help = ": use match para ler os campos"
                    } else if (not Types.IsNumeric(base) and @DefOf(plain) == null) {
                        << Um T ou um tipo que não se sabe.
                        return
                    }
                }
            }
            if (name == "") {
                name = @Shown(plain)
            }
        }
        if (@IsInstance(owner)) {
            help = " (para um filho, use FindFirstChild ou WaitForChild)"
        }
        @Error(node, name .: " não tem '" .: node.Name .: "'" .: help)
    }

    << game, workspace, script, task e coroutine, quando o arquivo não tem nada com esse nome.
    optional<Ex> RobloxGlobal(string name) {
        if (not @Api.IsLoaded()) {
            return null
        }
        match (name) {
            "Game" => return @Make("game", P_PREFIX, "rbx$DataModel")
            "Workspace" => return @Make("workspace", P_PREFIX, "rbx$Workspace")
            "Script" => return @Make("script", P_PREFIX, "rbx$Instance")
            "Task" => return @Make("task", P_PREFIX, "rbx$task")
            "Coroutine" => return @Make("coroutine", P_PREFIX, "rbx$coroutine")
            _ => {}
        }
        return null
    }

    << O nome de um tipo de dado usado como valor: Vector3.zero, CFrame.Angles().
    optional<Api.Class> StaticOf(Ast.Node node) {
        if (node.Kind != Ast.NodeKind::IdentifierExpression or @IsLocal(node.Name) or find(@Unit.Globals, node.Name) or find(@Unit.Functions, node.Name)) {
            return null
        }
        string name = node.Name
        if (find(@Unit.Roblox, name)) {
            name = @Unit.Roblox[name]
        } else if (find(@Unit.Links, name) or find(@Unit.Natives, name)) {
            return null
        } else if (name == "Task" or name == "Coroutine") {
            << As bibliotecas do Luau: na CL++, com maiúscula, como o Game.
            if (find(@Unit.Defs, name) or find(@Unit.Enums, name)) {
                return null
            }
            name = Text.lower(name)
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null and known.Kind != "class") {
            return known
        }
        return null
    }

    << Só as classes que os scripts podem criar.
    bool CheckCreatable(Ast.Node node, string type) {
        optional<Api.Class> known = @Api.Get(@RobloxName(type))
        if (known == null or known.Kind != "class" or not known.IsCreatable) {
            @Error(node, @RobloxName(type) .: " não pode ser criado com { }")
            return false
        }
        return true
    }

    << O valor de uma propriedade; `Parent` separado, para ficar por último.
    Ex Property(Ast.Node field, string type) {
        Found found = @ApiMember(type, field.Name)
        if (found.Kind == "" and @IsInstance(type)) {
            Ast.Node value = field.Children[0]
            string help = ""
            if (value.Kind == Ast.NodeKind::ArrayLiteral or value.Kind == Ast.NodeKind::ObjectConstruction) {
                help = " (os filhos vão em Children = { ... })"
            }
            @Error(field, @RobloxName(type) .: " não tem '" .: field.Name .: "'" .: help)
        } else {
            @CheckMember(field, type, found)
        }
        @CheckWritable(field, type)
        Ex value = @Fit(field.Children[0], found.Type)
        @CheckValue(field, @RobloxName(type) .: "." .: field.Name, found.Type, value.Type)
        return value
    }

    << Um valor da Roblox que nunca serve ali: o checker da CL++ não conhece os
    << tipos dela. Na dúvida, fica calado.
    void CheckValue(Ast.Node node, string place, string wanted, string given) {
        string to = Types.Strip(wanted)
        string from = Types.Strip(given)
        if (to == from or @KindOf(to) == "" or @KindOf(from) == "") {
            return
        }
        bool fits = @KindOf(to) == @KindOf(from)
        if (fits and @KindOf(to) == "Roblox") {
            string target = @RobloxName(to)
            string actual = @RobloxName(from)
            fits = target == actual or @Api.IsA(actual, target) or @Api.IsA(target, actual)
        }
        if (not fits) {
            @Error(node, place .: " é " .: @Shown(to) .: ", veio " .: @Shown(from))
        }
    }

    << O grupo de um tipo, ou "" quando não dá para comparar.
    string KindOf(string type) {
        string base = Types.Base(type)
        if (Types.IsNumeric(base)) {
            return "number"
        }
        if (@RobloxName(type) != "") {
            return "Roblox"
        }
        if (@DefOf(type) != null) {
            return "def"
        }
        if (@EnumOf(type) != null) {
            return "enum " .: base
        }
        if (find(array<string>("string", "bool", "array", "dictionary", "func", "signal", "void"), base) >= 0) {
            return base
        }
        return ""
    }

    << Só quando a Roblox está no meio: o resto a CL++ já conferiu.
    void CheckAssigned(Ast.Node node, string place, string wanted, string given) {
        if (@RobloxName(wanted) != "" or @RobloxName(given) != "" or (@EnumOf(wanted) != null and @EnumOf(given) != null)) {
            @CheckValue(node, place, wanted, given)
        }
    }

    void CheckWritable(Ast.Node node, string owner) {
        optional<Api.Member> member = @Api.Find(@RobloxName(owner), node.Name)
        if (member != null and (member.IsReadOnly or member.Kind == "event" or member.Kind == "method")) {
            @Error(node, @RobloxName(owner) .: "." .: node.Name .: " não pode ser mudado")
        }
    }

    << `Part p = Part { ... }`: uma linha por propriedade.
    void NewInstance(Ast.Node node, string word, string name, string type) {
        if (not @CheckCreatable(node, type)) {
            return
        }
        @Line(word .: name .: " = Instance.new(" .: Names.Quote(@RobloxName(type)) .: ")")
        @Properties(node, name, type)
    }

    void Properties(Ast.Node node, string name, string type) {
        dictionary<string, bool> names = @TreeNames
        bool huge = @IsHugeTree
        @TreeNames = { [name] = true }
        @IsHugeTree = @TreeSize(node) > MAX_FLAT
        @Fill(node, name, type, "", true)
        @TreeNames = names
        @IsHugeTree = huge
    }

    << Propriedades, filhos, eventos e, por último, o Parent: nada replica pela
    << metade. Com `scoped`, os filhos ficam num bloco só deles.
    void Fill(Ast.Node node, string name, string type, string given, bool scoped) {
        string parent = given
        number line = @At
        number parentLine = @At
        optional<Ast.Node> children = null
        array<Ast.Node> events = {}
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node field = node.Children[i]
            i += 1
            @AtNode(field)
            if (field.Name == "Children") {
                children = field.Children[0]
            } else if (@IsEvent(type, field.Name)) {
                push(events, field)
            } else if (field.Name == "Parent") {
                parent = @Property(field, type).Code
                parentLine = @At
            } else {
                @Line(name .: "." .: field.Name .: " = " .: @Property(field, type).Code)
            }
        }
        bool gap = false
        if (children != null) {
            @At = line
            if (scoped) {
                @Line("do")
                @Indent += 1
            }
            @IsFresh = scoped
            @IsShort = false
            @Child(children, name)
            @IsFresh = false
            @IsShort = false
            if (scoped) {
                @Indent -= 1
                @At = line
                @Line("end")
            } else {
                gap = true
            }
        }
        for (Ast.Node field in events) {
            @AtNode(field)
            if (gap) {
                @Line("")
                gap = false
            }
            @Line(name .: "." .: field.Name .: ":Connect(" .: @Handler(field, type) .: ")")
        }
        if (parent != "") {
            if (gap) {
                @Line("")
            }
            @At = parentLine
            @Line(name .: ".Parent = " .: parent)
        }
        @At = line
    }

    bool IsEvent(string type, string name) {
        optional<Api.Member> member = @Api.Find(@RobloxName(type), name)
        return member != null and member.Kind == "event"
    }

    << `Activated = func() { ... }`: a função, com os tipos que o Connect espera.
    string Handler(Ast.Node field, string type) {
        string event = @ApiMember(type, field.Name).Type
        Found connect = @SignalMember(event, "Connect")
        Ex handler = @Fit(field.Children[0], connect.Params[0])
        if (handler.Type != "" and Types.Base(handler.Type) != "func") {
            @Error(field, @RobloxName(type) .: "." .: field.Name .: " é um evento: dê uma função, como func() { ... }")
        }
        @CheckHandler(field, field.Name, Types.Args(event), handler.Type)
        return handler.Code
    }

    << Tem filhos ou eventos: é criada linha por linha, em qualquer lugar.
    bool IsTree(Ast.Node node) {
        if (node.Kind != Ast.NodeKind::ObjectConstruction) {
            return false
        }
        string type = @ScopeType(node.Children[0])
        if (not @IsInstance(type)) {
            return false
        }
        number i = 1
        while (i < len(node.Children)) {
            if (node.Children[i].Name == "Children" or @IsEvent(type, node.Children[i].Name)) {
                return true
            }
            i += 1
        }
        return false
    }

    << Quantas variáveis a árvore pode criar.
    number TreeSize(Ast.Node node) {
        number size = 1
        match (node.Kind) {
            Ast.NodeKind::ObjectConstruction => {
                for (Ast.Node field in node.Children) {
                    if (field.Kind == Ast.NodeKind::FieldInitializer and field.Name == "Children") {
                        size += @TreeSize(field.Children[0])
                    }
                }
            }
            Ast.NodeKind::ArrayLiteral, Ast.NodeKind::ConditionalExpression => {
                for (Ast.Node child in node.Children) {
                    size += @TreeSize(child)
                }
            }
            _ => {}
        }
        return size
    }

    << Cria a árvore a partir da linha atual e devolve a variável da raiz.
    string BuildTree(Ast.Node node, string type) {
        if (not @CheckCreatable(node, type)) {
            return "nil"
        }
        dictionary<string, bool> names = @TreeNames
        bool huge = @IsHugeTree
        @TreeNames = dictionary<string, bool>()
        @IsHugeTree = @TreeSize(node) > MAX_FLAT
        string name = @TreeName(@NameOfInstance(node, type))
        @Line("const " .: name .: " = Instance.new(" .: Names.Quote(@RobloxName(type)) .: ")")
        @Fill(node, name, type, "", false)
        @TreeNames = names
        @IsHugeTree = huge
        return name
    }

    << O `Name` escrito, quando dá uma variável; senão, a classe.
    string NameOfInstance(Ast.Node node, string type) {
        for (Ast.Node field in node.Children) {
            if (field.Kind == Ast.NodeKind::FieldInitializer and field.Name == "Name" and field.Children[0].Kind == Ast.NodeKind::LiteralExpression) {
                string value = field.Children[0].Value
                if (Text.startsWith(value, "\"") or Text.startsWith(value, "'")) {
                    string text = Names.Decode(value)
                    string name = Names.Camel(text)
                    if (Names.IsPlain(text) and Names.IsIdentifier(name)) {
                        return name
                    }
                }
            }
        }
        return Names.Camel(@RobloxName(type))
    }

    << Uma variável nova: frame, frame2... Nunca esconde uma do arquivo.
    string TreeName(string base) {
        string name = base
        number copy = 2
        while (find(@TreeNames, name) or @IsLocal(name) or @IsTaken(name) or find(@Unit.Roblox, name) or find(@Unit.Natives, name)) {
            name = base .: copy
            copy += 1
        }
        @TreeNames[name] = true
        return Names.Local(name)
    }

    << Uma linha em branco entre um filho e o próximo, menos entre os de uma linha.
    void Gap(bool short) {
        if (not @IsFresh and not (short and @IsShort)) {
            @Line("")
        }
        @IsFresh = false
        @IsShort = short
    }

    << Põe um filho, ou uma lista deles, dentro de `parent`.
    void Child(Ast.Node node, string parent) {
        @AtNode(node)
        match (node.Kind) {
            Ast.NodeKind::ArrayLiteral => {
                for (Ast.Node item in node.Children) {
                    @Child(item, parent)
                }
                return
            }
            Ast.NodeKind::ConditionalExpression => {
                @ChildIf(node, parent)
                return
            }
            Ast.NodeKind::ObjectConstruction => {
                string type = @ScopeType(node.Children[0])
                if (@IsInstance(type)) {
                    @NewChild(node, type, parent)
                    return
                }
                if (@DefOf(type) == null) {
                    @Error(node, "'" .: node.Children[0].Name .: "' não é uma classe da Roblox")
                    return
                }
            }
            _ => {}
        }
        if (@IsNothing(node)) {
            return
        }
        Ex value = @Expression(node, "")
        bool isMaybe = Types.IsOptional(value.Type)
        string type = Types.Strip(value.Type)
        bool isList = Types.Base(type) == "array"
        if (isList) {
            type = Types.Arg(type, 0)
        }
        if (not @IsInstance(type)) {
            if (type == "" or type == "any") {
                @Error(node, "não dá para saber se este filho é uma instância: guarde numa variável com tipo, como Frame x = ...")
            } else {
                @Error(node, "um filho tem de ser uma instância, e este valor é " .: @Shown(value.Type))
            }
            return
        }
        string code = value.Code
        << `Achar()?.Parent` não existe no Luau: o valor precisa de um nome.
        bool named = node.Kind != Ast.NodeKind::IdentifierExpression and (isMaybe or (not isList and (value.Prec != P_PREFIX or Text.startsWith(code, "("))))
        @Gap(not named and not isMaybe and not isList and not Text.contains(code, "\n"))
        if (named) {
            string base = "children"
            if (not isList) {
                base = Names.Camel(@RobloxName(type))
            }
            string name = @TreeName(base)
            @Line("const " .: name .: " = " .: code)
            code = name
        }
        if (isMaybe) {
            @Line("if " .: code .: " then")
            @Indent += 1
        }
        if (isList) {
            string item = @TreeName("child")
            @Line("for _, " .: item .: " in " .: code .: " do")
            @Indent += 1
            if (Types.IsOptional(type)) {
                @Line("if " .: item .: " then")
                @Line("\t" .: item .: ".Parent = " .: parent)
                @Line("end")
            } else {
                @Line(item .: ".Parent = " .: parent)
            }
            @Indent -= 1
            @Line("end")
        } else {
            @Line(code .: ".Parent = " .: parent)
        }
        if (isMaybe) {
            @Indent -= 1
            @Line("end")
        }
    }

    << `null` ou `{ }`: nenhum filho.
    bool IsNothing(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::LiteralExpression) {
            return node.Value == "null"
        }
        return node.Kind == Ast.NodeKind::DictionaryLiteral and len(node.Children) == 0
    }

    void NewChild(Ast.Node node, string type, string parent) {
        for (Ast.Node field in node.Children) {
            if (field.Kind == Ast.NodeKind::FieldInitializer and field.Name == "Parent") {
                @Error(field, "tire o Parent: um filho escrito em Children já fica dentro de quem o contém")
                return
            }
        }
        if (not @CheckCreatable(node, type)) {
            return
        }
        @Gap(false)
        if (@IsHugeTree) {
            @Line("do")
            @Indent += 1
        }
        string name = @TreeName(@NameOfInstance(node, type))
        @Line("const " .: name .: " = Instance.new(" .: Names.Quote(@RobloxName(type)) .: ")")
        @Fill(node, name, type, parent, false)
        if (@IsHugeTree) {
            @Indent -= 1
            @Line("end")
        }
    }

    << `ok ? Frame { } : null`: o filho só é criado quando a condição vale.
    void ChildIf(Ast.Node node, string parent) {
        Ast.Node test = node.Children[0]
        bool hasYes = not @IsNothing(node.Children[1])
        bool hasNo = not @IsNothing(node.Children[2])
        if (not hasYes and not hasNo) {
            return
        }
        @Gap(false)
        if (hasYes) {
            @Line("if " .: @Condition(test).Code .: " then")
            @ChildBranch(node, true, parent)
            if (hasNo) {
                @Line("else")
            }
        } else {
            @Line("if " .: @Negated(test) .: " then")
        }
        if (hasNo) {
            @ChildBranch(node, false, parent)
        }
        @Line("end")
    }

    void ChildBranch(Ast.Node node, bool holds, string parent) {
        Ast.Node child = node.Children[2]
        if (holds) {
            child = node.Children[1]
        }
        number line = @At
        @Open()
        @Narrow(node.Children[0], holds)
        @Indent += 1
        @IsFresh = true
        @Child(child, parent)
        @IsFresh = false
        @IsShort = false
        @Indent -= 1
        @Close()
        @At = line
    }

    << Uma árvore como valor: já criada nas linhas de cima, quando a ordem das
    << contas não muda; senão, dentro de uma função chamada ali mesmo.
    Ex TreeValue(Ast.Node node, string type) {
        if (node.StartToken == @Hoist) {
            if (@Hoisted == "") {
                @Hoisted = @BuildTree(node, type)
                @Line("")
            }
            return @Make(@Hoisted, P_PREFIX, type)
        }
        array<string> saved = @Lines
        bool fresh = @IsFresh
        @Lines = {}
        @Indent += 1
        string name = @BuildTree(node, type)
        @Line("")
        @Line("return " .: name)
        string body = Text.join(@Lines, "\n")
        @Indent -= 1
        @Lines = saved
        @IsFresh = fresh
        return @Make("(function(): " .: @RobloxName(type) .: "\n" .: body .: "\n" .: @Tabs() .: "end)()", P_PREFIX, type)
    }

    << A árvore que o comando pode criar antes de tudo (o token dela), ou -1:
    << `Mount(Frame { ... })`, `push(lista, Frame { ... })`, `@Root = Frame { ... }`.
    number TreeIn(Ast.Node node) {
        if (@IsTree(node)) {
            return node.StartToken
        }
        array<Ast.Node> before = {}
        if (node.Kind == Ast.NodeKind::Assignment and node.Name == "=") {
            before = { node.Children[0] }
        } else if (node.Kind == Ast.NodeKind::CallExpression) {
            before = { node.Children[0] }
            if (node.Children[0].Kind == Ast.NodeKind::MemberExpression) {
                before = { node.Children[0].Children[0] }
            }
        } else {
            return -1
        }
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node value = node.Children[i]
            number found = @TreeIn(value)
            if (found >= 0) {
                bool quiet = @IsQuiet(value)
                for (Ast.Node other in before) {
                    if (not @IsSettled(other, quiet)) {
                        return -1
                    }
                }
                return found
            }
            push(before, value)
            i += 1
        }
        return -1
    }

    << Lido antes ou depois da árvore, dá o mesmo valor? Com `quiet`, a árvore não
    << chama nada que possa mudar uma variável.
    bool IsSettled(Ast.Node node, bool quiet) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression, Ast.NodeKind::ThisExpression => return true
            Ast.NodeKind::IdentifierExpression => return quiet or not find(@ChangedNames(), node.Name)
            Ast.NodeKind::MemberExpression => {
                for (Ast.Node child in node.Children) {
                    if (not @IsSettled(child, quiet)) {
                        return false
                    }
                }
                return quiet
            }
            _ => {}
        }
        return false
    }

    << Só cria valores: nenhuma função do jogo roda enquanto a árvore é montada.
    bool IsQuiet(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::LambdaExpression) {
            return true
        }
        if (node.Kind == Ast.NodeKind::CallExpression) {
            Ast.Node callee = node.Children[0]
            bool known = @StaticOf(callee) != null
            if (callee.Kind == Ast.NodeKind::MemberExpression) {
                known = @StaticOf(callee.Children[0]) != null
            }
            if (not known) {
                return false
            }
        }
        for (Ast.Node child in node.Children) {
            if (not @IsQuiet(child)) {
                return false
            }
        }
        return true
    }

    dictionary<string, bool> ChangedNames() {
        optional<dictionary<string, bool>> known = @Changed
        if (known != null) {
            return known
        }
        dictionary<string, bool> names = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            @CollectMutated(node, names)
        }
        @Changed = names
        return names
    }

    << No meio de uma expressão: o módulo Clpp cria e preenche.
    Ex CreateInstance(Ast.Node node, string type) {
        if (not @CheckCreatable(node, type)) {
            return @Make("nil", P_LITERAL, type)
        }
        array<string> parts = {}
        string parent = ""
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node field = node.Children[i]
            string code = @Property(field, type).Code
            if (field.Name == "Parent") {
                parent = ", " .: code
            } else {
                push(parts, field.Name .: " = " .: code)
            }
            i += 1
        }
        string name = Names.Quote(@RobloxName(type))
        if (len(parts) == 0 and parent == "") {
            return @Make("Instance.new(" .: name .: ")", P_PREFIX, type)
        }
        string table = "{}"
        if (len(parts) > 0) {
            table = @Table(parts)
        }
        return @Make(@Runtime("create") .: "(" .: name .: ", " .: table .: parent .: ") :: " .: @RobloxName(type), P_CAST, type)
    }

    << FindFirstChild e companhia: o tipo vem da variável à esquerda, ou do
    << nome da classe no FindFirstChildOfClass.
    optional<Ex> FindChild(Ast.Node node, string method, string code, string wanted) {
        string target = @RobloxName(wanted)
        match (method) {
            "FindFirstChildOfClass", "FindFirstChildWhichIsA", "FindFirstAncestorOfClass", "FindFirstAncestorWhichIsA" => {
                if (len(node.Children) < 2) {
                    << A falta do nome já virou um erro.
                    return null
                }
                Ast.Node name = node.Children[1]
                if (name.Kind != Ast.NodeKind::LiteralExpression) {
                    return @Make(code, P_PREFIX, "optional<rbx$Instance>")
                }
                string found = Names.Decode(name.Value)
                if (not @Api.IsA(found, "Instance")) {
                    @Error(node, "a classe '" .: found .: "' não existe")
                    return null
                }
                return @Make(code .: " :: " .: found .: "?", P_CAST, "optional<rbx$" .: found .: ">")
            }
            "FindFirstChild", "FindFirstAncestor" => {
                if (target != "" and not Types.IsOptional(wanted)) {
                    @Error(node, method .: " pode ser null: use optional<" .: target .: ">")
                }
                if (target == "" or target == "Instance") {
                    return @Make(code, P_PREFIX, "optional<rbx$Instance>")
                }
                return @Make(@Runtime("cast") .: "(" .: code .: ", " .: Names.Quote(target) .: ") :: " .: target .: "?", P_CAST, "optional<rbx$" .: target .: ">")
            }
            "WaitForChild" => {
                if (target == "") {
                    target = "Instance"
                }
                if (len(node.Children) > 2) {
                    return @Make(@Runtime("cast") .: "(" .: code .: ", " .: Names.Quote(target) .: ") :: " .: target .: "?", P_CAST, "optional<rbx$" .: target .: ">")
                }
                if (target == "Instance") {
                    return @Make(code, P_PREFIX, "rbx$Instance")
                }
                return @Make(code .: " :: " .: target, P_CAST, "rbx$" .: target)
            }
            "GetAttribute" => return @Attribute(node, code, wanted)
            "Clone" => {
                if (target != "" and @IsInstance(wanted)) {
                    return @Make(code .: " :: " .: target, P_CAST, "rbx$" .: target)
                }
            }
            _ => {}
        }
        return null
    }

    << GetAttribute: o valor, se ele for do tipo da variável à esquerda.
    optional<Ex> Attribute(Ast.Node node, string code, string wanted) {
        string plain = Types.Strip(wanted)
        if (plain == "" or plain == "any") {
            return null
        }
        string kind = @AttributeKind(node, plain)
        if (kind == "") {
            return null
        }
        if (not Types.IsOptional(wanted)) {
            @Error(node, "GetAttribute pode ser null: use optional<" .: @Shown(plain) .: "> (com um padrão: v != null ? v : padrão)")
        }
        return @Make(@Runtime("attribute") .: "(" .: code .: ", " .: kind .: ") :: " .: @TypeText(plain) .: "?", P_CAST, "optional<" .: plain .: ">")
    }

    << Como o Clpp.attribute confere o tipo; "" com erro quando não cabe num
    << atributo.
    string AttributeKind(Ast.Node node, string type) {
        string roblox = @RobloxName(type)
        if (Types.IsSized(type) and Types.IsInt(type)) {
            return "\"number\", " .: Types.Lowest(type) .: ", " .: Types.Highest(type)
        }
        if (Types.IsInt(type)) {
            return "\"number\""
        }
        if (Types.IsFloat(type)) {
            return "\"float\""
        }
        if (type == "string" or type == "bool") {
            return Names.Quote(type)
        }
        if (Text.startsWith(roblox, "Enum.")) {
            return roblox
        }
        if (find(ATTRIBUTES, roblox) >= 0) {
            return Names.Quote(roblox)
        }
        @Error(node, "um atributo não guarda " .: @Shown(type) .: ": só texto, número, bool, enum e tipos como Vector3 e Color3")
        return ""
    }

    << O arquivo e o nome de `3$Hero` (null quando não é um tipo de arquivo).
    optional<Frontend.Unit> UnitOf(string type) {
        number mark = Text.indexOf(Types.Base(type), "$")
        if (mark <= 0 or Text.startsWith(type, "rbx$")) {
            return null
        }
        return @Program.Units[Text.toNumber(type[0 .. mark])]
    }

    string NameOf(string type) {
        string base = Types.Base(type)
        return base[Text.indexOf(base, "$") + 1 .. len(base)]
    }

    << `def Id = number` some; um tipo objeto (`{ Name: string }`) fica.
    string Resolve(string type) {
        if (Text.contains(type, "<")) {
            if (not Text.contains(type, "$")) {
                return type
            }
            array<string> parts = {}
            for (string arg in Types.Args(type)) {
                push(parts, @Resolve(arg))
            }
            return Types.Base(type) .: "<" .: Text.join(parts, ",") .: ">"
        }
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (unit != null) {
            string name = @NameOf(type)
            if (find(unit.Aliases, name)) {
                string target = Types.FromNode(unit.Aliases[name].Children[0])
                if (not Text.contains(target, "{}")) {
                    return @Qualify(target, unit)
                }
            }
        }
        return type
    }

    optional<Ast.Node> DefOf(string type) {
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (unit != null) {
            string name = @NameOf(type)
            if (find(unit.Defs, name)) {
                return unit.Defs[name]
            }
        }
        return null
    }

    optional<Ast.Node> EnumOf(string type) {
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (unit != null) {
            string name = @NameOf(type)
            if (find(unit.Enums, name)) {
                return unit.Enums[name]
            }
        }
        return null
    }

    string BaseDef(string type) {
        optional<Ast.Node> node = @DefOf(type)
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (node != null and unit != null and node.Value != "") {
            return @Qualify(node.Value, unit)
        }
        return ""
    }

    bool Inherits(string type, string base) {
        string current = type
        while (current != "") {
            if (Types.Base(current) == Types.Base(base)) {
                return true
            }
            current = @BaseDef(current)
        }
        return false
    }

    << T -> number, quando o tipo é Box<number>.
    dictionary<string, string> TypeArguments(string type) {
        dictionary<string, string> values = {}
        optional<Ast.Node> node = @DefOf(type)
        if (node != null and node.TypeName != "") {
            array<string> args = Types.Args(type)
            number i = 0
            for (string param in Text.split(node.TypeName, ",")) {
                if (i < len(args)) {
                    values[Text.trim(param)] = args[i]
                }
                i += 1
            }
        }
        return values
    }

    << Os campos do def, os da base primeiro.
    array<Field> Fields(string type) {
        array<Field> fields = {}
        string base = @BaseDef(type)
        if (base != "") {
            fields = @Fields(base)
        }
        optional<Ast.Node> node = @DefOf(type)
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (node != null and unit != null) {
            dictionary<string, string> values = @TypeArguments(type)
            for (Ast.Node child in node.Children) {
                if (child.Kind == Ast.NodeKind::FieldDeclaration) {
                    string written = Types.Substitute(@Qualify(child.TypeName, unit), values)
                    Field field = Field {
                        Name = child.Name, Type = written, Unit = unit.Id, Owner = Types.Base(type), Node = child
                    }
                    << Redeclarar um campo da base troca o tipo e o padrão dele.
                    number at = len(fields) - 1
                    while (at >= 0 and fields[at].Name != child.Name) {
                        at -= 1
                    }
                    if (at >= 0) {
                        fields[at] = field
                    } else {
                        push(fields, field)
                    }
                }
            }
        }
        return fields
    }

    << O membro de um valor desse tipo: campo ou método, e o tipo dele.
    Found Member(string owner, string name) {
        string type = Types.Strip(owner)
        if (Text.startsWith(type, "rbx$") or Types.Base(type) == "signal") {
            return @ApiMember(type, name)
        }
        number steps = 0
        while (type != "" and steps < 32) {
            optional<Ast.Node> node = @DefOf(type)
            optional<Frontend.Unit> unit = @UnitOf(type)
            if (unit == null) {
                break
            }
            if (node == null) {
                return @ObjectMember(unit, @NameOf(type), name)
            }
            dictionary<string, string> values = @TypeArguments(type)
            for (Ast.Node child in node.Children) {
                if (child.Name != name) {
                    continue
                }
                string written = Types.Substitute(@Qualify(child.TypeName, unit), values)
                if (child.Kind == Ast.NodeKind::FieldDeclaration) {
                    return Found { Kind = "field", Type = written }
                }
                array<string> params = {}
                for (Ast.Node param in child.Children) {
                    if (param.Kind == Ast.NodeKind::Parameter) {
                        push(params, Types.Substitute(@Qualify(param.TypeName, unit), values))
                    }
                }
                return Found { Kind = "method", Type = written, Params = params }
            }
            type = @BaseDef(type)
            steps += 1
        }
        return Found { Kind = "" }
    }

    << Um membro de `def Named = { ... }` ou de `A & { ... }`.
    Found ObjectMember(Frontend.Unit unit, string alias, string name) {
        if (find(unit.Aliases, alias)) {
            return @ShapeMember(unit, unit.Aliases[alias].Children[0], name)
        }
        return Found { Kind = "" }
    }

    Found ShapeMember(Frontend.Unit unit, Ast.Node shape, string name) {
        match (shape.Kind) {
            Ast.NodeKind::TypeIntersection => {
                for (Ast.Node part in shape.Children) {
                    Found found = @ShapeMember(unit, part, name)
                    if (found.Kind != "") {
                        return found
                    }
                }
            }
            Ast.NodeKind::TypeReference => {
                return @Member(@Qualify(Types.FromNode(shape), unit), name)
            }
            Ast.NodeKind::ObjectType => {
                for (Ast.Node field in shape.Children) {
                    if (field.Name == name) {
                        if (field.Value == "method") {
                            return Found { Kind = "method", Type = @Qualify(field.TypeName, unit) }
                        }
                        if (len(field.Children) == 0) {
                            return Found { Kind = "field", Type = @Qualify(field.TypeName, unit) }
                        }
                        return Found { Kind = "field", Type = @Qualify(Types.FromNode(field.Children[0]), unit) }
                    }
                }
            }
            _ => {}
        }
        return Found { Kind = "" }
    }

    << O nome de um tipo ou tabela de outro arquivo: `Units.Hero`.
    string Reference(string type) {
        if (Text.startsWith(type, "rbx$")) {
            return @NameOf(type)
        }
        optional<Frontend.Unit> unit = @UnitOf(type)
        string name = Names.Local(@NameOf(type))
        if (unit == null or unit.Id == @Unit.Id) {
            return name
        }
        for (string alias in @Unit.Links) {
            if (@Unit.Links[alias] == unit.Id) {
                return Names.Local(alias) .: "." .: name
            }
        }
        return ""
    }

    << O tipo da CL++ escrito em Luau.
    string TypeText(string type) {
        string base = Types.Base(type)
        array<string> args = Types.Args(type)
        if (Types.IsNumeric(base)) {
            return "number"
        }
        match (base) {
            "string" => return "string"
            "bool" => return "boolean"
            "void" => return "()"
            "null" => return "nil"
            "signal" => return "RBXScriptSignal"
            "", "any", "auto" => return "any"
            "optional" => {
                string inner = @TypeText(Types.Arg(type, 0))
                if (Text.startsWith(inner, "(")) {
                    return "(" .: inner .: ")?"
                }
                if (inner == "any" or Text.endsWith(inner, "?")) {
                    return inner
                }
                return inner .: "?"
            }
            "array" => {
                if (@PackKind(type) != "") {
                    return @Runtime("Packed") .: "<" .: @TypeText(Types.Arg(type, 0)) .: ">"
                }
                return "{ " .: @TypeText(Types.Arg(type, 0)) .: " }"
            }
            "dictionary" => {
                return "{ [" .: @TypeText(Types.Arg(type, 0)) .: "]: " .: @TypeText(Types.Arg(type, 1)) .: " }"
            }
            "func" => {
                if (len(args) == 0) {
                    return "(...any) -> ...any"
                }
                array<string> params = {}
                number i = 0
                while (i < len(args) - 1) {
                    if (args[i] != "void") {
                        push(params, @TypeText(args[i]))
                    }
                    i += 1
                }
                return "(" .: Text.join(params, ", ") .: ") -> " .: @TypeText(args[len(args) - 1])
            }
            _ => {}
        }
        string name = base
        if (Text.contains(base, "$")) {
            name = @Reference(base)
            if (name == "") {
                << Um tipo que chega por outro arquivo, sem link direto.
                return "any"
            }
        } else if (Text.contains(base, ".")) {
            return "any"
        }
        if (len(args) == 0) {
            << `Box` sem os tipos: o Luau exige todos.
            optional<Ast.Node> node = @DefOf(base)
            if (node != null and node.TypeName != "") {
                for (string param in Text.split(node.TypeName, ",")) {
                    push(args, "any")
                }
            }
        }
        if (len(args) > 0) {
            array<string> parts = {}
            for (string arg in args) {
                push(parts, @TypeText(arg))
            }
            return name .: "<" .: Text.join(parts, ", ") .: ">"
        }
        return name
    }

    << O tipo de um nome: local, variável do arquivo ou função.
    string NameType(string name) {
        if (@IsLocal(name)) {
            return @LocalType(name)
        }
        if (find(@Unit.Globals, name)) {
            return @GlobalType(@Unit, name)
        }
        if (find(@Unit.Functions, name)) {
            return @FunctionType(@Unit, @Unit.Functions[name])
        }
        return ""
    }

    string GlobalType(Frontend.Unit unit, string name) {
        Ast.Node node = unit.Globals[name]
        if (not node.IsAuto) {
            return @Qualify(node.TypeName, unit)
        }
        if (len(node.Children) == 0) {
            return ""
        }
        return @TypeIn(unit, node.Children[0])
    }

    << O tipo de uma expressão de outro arquivo, visto de lá.
    string TypeIn(Frontend.Unit unit, Ast.Node value) {
        Frontend.Unit saved = @Unit
        array<dictionary<string, string>> scopes = @Scopes
        @Unit = unit
        @Scopes = {}
        string type = @TypeOf(value)
        @Unit = saved
        @Scopes = scopes
        return type
    }

    string FunctionType(Frontend.Unit unit, Ast.Node node) {
        array<string> parts = {}
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                string type = @Qualify(child.TypeName, unit)
                if (type == "") {
                    type = "any"
                }
                push(parts, type)
            }
        }
        string result = @Qualify(node.TypeName, unit)
        if (result == "") {
            result = "any"
        }
        push(parts, result)
        return "func<" .: Text.join(parts, ",") .: ">"
    }

    << O tipo de uma expressão, sem deixar rastro na saída.
    string TypeOf(Ast.Node node) {
        array<string> errors = @Errors
        bool uses = @UsesClpp
        number hoist = @Hoist
        @Errors = {}
        @Hoist = -1
        string type = @Expression(node, "").Type
        @Errors = errors
        @Hoist = hoist
        @UsesClpp = uses
        return type
    }

    << ------------------------------------------------------------ texto

    << ------------------------------------------------------------ buffers

    << Um array que mora num buffer: "i16", "f32"..., "record" para um value def
    << só de campos compactos, ou "" quando é uma tabela comum.
    string PackKind(string type) {
        string plain = Types.Strip(type)
        if (Types.Base(plain) != "array") {
            return ""
        }
        string element = Types.Arg(plain, 0)
        if (Types.IsCompact(element)) {
            return element
        }
        if (@RecordSize(element) > 0) {
            return "record"
        }
        return ""
    }

    << Quantos bytes um value def ocupa num buffer (0: não cabe em um).
    number RecordSize(string type) {
        optional<Ast.Node> node = @DefOf(type)
        if (node == null or not node.IsValue or node.TypeName != "") {
            return 0
        }
        number size = 0
        bool compact = false
        for (Field field in @Fields(type)) {
            if (not Types.IsNumeric(field.Type) and field.Type != "bool") {
                return 0
            }
            if (Types.IsCompact(field.Type)) {
                compact = true
            }
            size += Types.Bytes(field.Type)
        }
        if (not compact) {
            return 0
        }
        return size
    }

    << O tipo de dentro ainda não é conhecido (T, auto): pode ser um buffer.
    bool IsOpen(string type) {
        string plain = Types.Strip(type)
        if (Types.Base(plain) != "array") {
            return plain == ""
        }
        string element = Types.Arg(plain, 0)
        return element == "" or element == "any" or (not Types.IsBuiltIn(Types.Base(element)) and not Text.contains(element, "$"))
    }

    << `Clpp.packed("i16", { 1, 2 })`
    string Packed(string type, string items) {
        string kind = @PackKind(type)
        string layout = Names.Quote(kind)
        if (kind == "record") {
            layout = @Reference(Types.Arg(Types.Strip(type), 0)) .: ".__layout"
        }
        if (items == "" or items == "{}") {
            return @Runtime("packed") .: "(" .: layout .: ")"
        }
        return @Runtime("packed") .: "(" .: layout .: ", " .: items .: ")"
    }

    << Onde o item começa no buffer: `i * 2`, já calculado quando é um literal.
    string Offset(Ast.Node index, number size, number extra) {
        if (index.Kind == Ast.NodeKind::LiteralExpression and (index.Value == "0" or @IsPositiveLiteral(index))) {
            return "" .: (Text.toNumber(index.Value) * size + extra)
        }
        Ex value = @Expression(index, "number")
        string code = value.Code
        if (size > 1) {
            code = @Wrap(value, P_MUL) .: " * " .: size
        } else if (extra > 0) {
            code = @Wrap(value, P_ADD)
        }
        if (extra > 0) {
            return code .: " + " .: extra
        }
        return code
    }

    << `lista[i].Campo` de um array de registros: lê só o campo.
    optional<Ex> RecordField(Ast.Node node) {
        Ast.Node owner = node.Children[0]
        if (@Settings.IsChecked or owner.Kind != Ast.NodeKind::MemberExpression or owner.Name != "[]") {
            return null
        }
        string type = @TypeOf(owner.Children[0])
        if (@PackKind(type) != "record" or @TypeOf(owner.Children[1]) == "") {
            return null
        }
        string element = Types.Arg(Types.Strip(type), 0)
        number offset = 0
        for (Field field in @Fields(element)) {
            if (field.Name == node.Name) {
                string code = "buffer.read" .: Types.Access(field.Type) .: "(" .: @Wrap(@Expression(owner.Children[0], ""), P_PREFIX) .: ".data, " .: @Offset(owner.Children[1], @RecordSize(element), offset) .: ")"
                if (field.Type == "bool") {
                    return @Make(code .: " ~= 0", P_COMPARE, "bool")
                }
                return Ex { Code = code, Prec = P_PREFIX, Type = field.Type, Positive = Types.IsUnsigned(field.Type) }
            }
            offset += Types.Bytes(field.Type)
        }
        return null
    }

    << O comando que guarda `value` em um lugar, no buffer ou na tabela.
    string Store(Ast.Node place, string value) {
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name == "[]") {
            Ex owner = @Expression(place.Children[0], "")
            string kind = @PackKind(owner.Type)
            if (kind != "") {
                string list = @Wrap(owner, P_PREFIX)
                if (kind == "record" or @Settings.IsChecked) {
                    return @Runtime("set") .: "(" .: owner.Code .: ", " .: @Expression(place.Children[1], "number").Code .: ", " .: value .: ")"
                }
                string stored = value
                if (kind == "f16") {
                    stored = @Runtime("f16") .: "(" .: value .: ")"
                }
                return "buffer.write" .: Types.Access(kind) .: "(" .: list .: ".data, " .: @Offset(place.Children[1], Types.Bytes(kind), 0) .: ", " .: stored .: ")"
            }
            if (@Settings.IsChecked and Types.Base(Types.Strip(owner.Type)) == "array") {
                return @Runtime("set") .: "(" .: owner.Code .: ", " .: @Expression(place.Children[1], "").Code .: ", " .: value .: ")"
            }
        }
        return @PlaceCode(place) .: " = " .: value
    }

    << `hit.Parent.Name`: o Luau quer saber que o Parent existe. Se não existir,
    << é um erro rodando, como na CL++.
    Ex Present(Ex value) {
        if (not value.MayBeNull) {
            return value
        }
        string type = Types.Strip(value.Type)
        return @Make(value.Code .: " :: " .: @RobloxName(type), P_CAST, type)
    }

    << `Model m = part.Parent`: o Luau só aceita uma classe mais específica com
    << uma conversão. Numa optional, o que não é da classe vira nil.
    Ex AsClass(Ex value, string type) {
        string given = @RobloxName(value.Type)
        string wanted = @RobloxName(type)
        bool narrower = given != wanted and @Api.IsA(wanted, given)
        if (Types.IsOptional(type)) {
            if (narrower) {
                return @Make(@Runtime("cast") .: "(" .: value.Code .: ", " .: Names.Quote(wanted) .: ") :: " .: wanted .: "?", P_CAST, type)
            }
        } else if (narrower or value.MayBeNull) {
            return @Make(@Wrap(value, P_LITERAL) .: " :: " .: wanted, P_CAST, type)
        }
        return value
    }

    bool IsArrayOfInstances(string type) {
        string plain = Types.Strip(type)
        return Types.Base(plain) == "array" and @IsInstance(Types.Arg(plain, 0))
    }

    << `c.PrimaryPart`, para lembrar o que um teste já provou.
    string PathOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression) {
            return node.Name
        }
        if (node.Kind == Ast.NodeKind::ThisExpression) {
            return "@"
        }
        if (node.Kind == Ast.NodeKind::MemberExpression and node.Name != "[]") {
            string owner = @PathOf(node.Children[0])
            if (owner != "") {
                return owner .: "." .: node.Name
            }
        }
        return ""
    }

    bool IsProved(Ast.Node node) {
        string path = @PathOf(node)
        return path != "" and @IsLocal(path)
    }

    << Um valor já no formato do lugar onde ele vai ficar.
    Ex Fit(Ast.Node node, string wanted) {
        return @Convert(@Expression(node, wanted), wanted)
    }

    << O segundo argumento do Clpp.text: como escrever floats e enums.
    string Shape(string type) {
        string plain = Types.Strip(type)
        if (plain == "f32" or plain == "f16") {
            return Names.Quote(plain)
        }
        if (Types.IsFloat(plain)) {
            return "\"float\""
        }
        if (@PackKind(plain) != "") {
            return ""
        }
        if (@EnumOf(plain) != null) {
            return @Reference(plain)
        }
        string inner = ""
        match (Types.Base(plain)) {
            "array" => inner = @Shape(Types.Arg(plain, 0))
            "dictionary" => inner = @Shape(Types.Arg(plain, 1))
            _ => {}
        }
        if (inner == "") {
            return ""
        }
        return "{ of = " .: inner .: " }"
    }

    << Um valor em texto do jeito da CL++. `joined`: vai para um `{...}` ou
    << `..`, onde um inteiro já sai certo.
    Ex TextOf(Ex value, bool joined) {
        if (value.Type == "string") {
            return value
        }
        if (Types.IsInt(value.Type)) {
            if (joined) {
                return value
            }
            return @Make("tostring(" .: value.Code .: ")", P_PREFIX, "string")
        }
        if (value.Type == "f32" or value.Type == "f16") {
            return @Make(@Runtime("float") .: "(" .: value.Code .: ", " .: Names.Quote(value.Type) .: ")", P_PREFIX, "string")
        }
        if (Types.IsFloat(value.Type)) {
            return @Make(@Runtime("float") .: "(" .: value.Code .: ")", P_PREFIX, "string")
        }
        if (value.Type == "bool") {
            if (joined) {
                return @Make("tostring(" .: value.Code .: ")", P_PREFIX, "string")
            }
            return @Make("tostring(" .: value.Code .: ")", P_PREFIX, "string")
        }
        string shape = @Shape(value.Type)
        if (shape != "") {
            shape = ", " .: shape
        }
        return @Make(@Runtime("text") .: "(" .: value.Code .: shape .: ")", P_PREFIX, "string")
    }

    void ConcatParts(Ast.Node node, array<Ex> parts) {
        if (node.Kind == Ast.NodeKind::BinaryExpression and node.Name == ".:") {
            @ConcatParts(node.Children[0], parts)
            @ConcatParts(node.Children[1], parts)
            return
        }
        push(parts, @Expression(node, ""))
    }

    << `"a" .: x .: "b"` -> `a{x}b`; só valores, sem texto fixo -> x .. y.
    Ex Concat(Ast.Node node) {
        array<Ex> raw = {}
        @ConcatParts(node, raw)
        array<Ex> parts = {}
        bool fixed = false
        bool dynamic = false
        for (Ex part in raw) {
            if (part.IsText) {
                if (part.Value == "") {
                    continue
                }
                fixed = true
                if (len(parts) > 0 and parts[len(parts) - 1].IsText) {
                    Ex last = parts[len(parts) - 1]
                    string value = last.Value .: part.Value
                    parts[len(parts) - 1] = Ex {
                        Code = Names.Quote(value), Prec = P_LITERAL, Type = "string", IsText = true, Value = value
                    }
                    continue
                }
                push(parts, part)
            } else {
                dynamic = true
                push(parts, part)
            }
        }
        if (len(parts) == 0) {
            return Ex { Code = "\"\"", Prec = P_LITERAL, Type = "string", IsText = true, Value = "" }
        }
        if (len(parts) == 1) {
            return @TextOf(parts[0], false)
        }
        if (fixed and dynamic) {
            string code = "`"
            array<string> pieces = {}
            for (Ex part in parts) {
                number before = len(code)
                if (part.IsText) {
                    string quoted = Names.Quote(part.Value)
                    string inner = Text.replace(quoted[1 .. len(quoted) - 1], "\\\"", "\"")
                    code = code .: Text.replace(Text.replace(inner, "`", "\\`"), "{", "\\{")
                } else {
                    string value = @TextOf(part, true).Code
                    if (Text.startsWith(value, "{")) {
                        value = "(" .: value .: ")"
                    }
                    code = code .: "{" .: value .: "}"
                }
                push(pieces, code[before .. len(code)])
            }
            if (len(code) + @Indent * 4 > 110) {
                return @LongText(parts, pieces)
            }
            return @Make(code .: "`", P_LITERAL, "string")
        }
        array<string> codes = {}
        for (Ex part in parts) {
            push(codes, @Wrap(@TextOf(part, true), P_CONCAT + 1))
        }
        return @Make(Text.join(codes, " .. "), P_CONCAT, "string")
    }

    << Um texto comprido demais para uma linha: vários, juntados com `..`.
    Ex LongText(array<Ex> parts, array<string> pieces) {
        array<string> texts = {}
        string text = ""
        bool dynamic = false
        for (number i in 0 .. len(pieces)) {
            text = text .: pieces[i]
            dynamic = dynamic or not parts[i].IsText
            bool last = i == len(pieces) - 1
            if (last or len(text) + len(pieces[i + 1]) > 80) {
                if (dynamic) {
                    push(texts, "`" .: text .: "`")
                } else {
                    push(texts, parts[i].Code)
                }
                text = ""
                dynamic = false
            }
        }
        if (len(texts) == 1) {
            return @Make(texts[0], P_LITERAL, "string")
        }
        return @Make(Text.join(texts, " .. "), P_CONCAT, "string")
    }

    << ------------------------------------------------------------ expressões

    << Uma condição: só importa se é verdadeira, não o valor.
    Ex Condition(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "and" or node.Name == "or")) {
            Ex left = @Condition(node.Children[0])
            @Open()
            @Narrow(node.Children[0], node.Name == "and")
            Ex right = @Condition(node.Children[1])
            @Close()
            return @Logical(node.Name, left, right)
        }
        Ex value = @Expression(node, "bool")
        if (node.Kind == Ast.NodeKind::CallExpression and Text.startsWith(value.Code, "(") and Text.endsWith(value.Code, "] :: any) ~= nil")) {
            << `find` de um dictionary de instâncias: o valor nunca é false.
            return @Make(value.Code[1 .. len(value.Code) - 15], P_PREFIX, "bool")
        }
        return value
    }

    Ex Logical(string op, Ex left, Ex right) {
        number prec = P_OR
        if (op == "and") {
            prec = P_AND
        }
        return @Make(@Wrap(left, prec) .: " " .: op .: " " .: @Wrap(right, prec + 1), prec, "bool")
    }

    << Um valor usado como bool: `and` e `or` da CL++ sempre dão true ou false.
    Ex Truth(Ast.Node node) {
        Ex value = @Expression(node, "bool")
        if (value.Type == "bool") {
            return value
        }
        if (Types.IsOptional(value.Type) and Types.Strip(value.Type) != "bool") {
            return @Make(@Wrap(value, P_COMPARE + 1) .: " ~= nil", P_COMPARE, "bool")
        }
        return @Make("not not " .: @Wrap(value, P_UNARY), P_UNARY, "bool")
    }

    << O contrário de uma condição, sem `not (a == b)`.
    string Negated(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::UnaryExpression and (node.Name == "not" or node.Name == "!")) {
            return @Condition(node.Children[0]).Code
        }
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "==" or node.Name == "!=")) {
            Ast.Node other = Ast.Node {
                Kind = node.Kind, Name = "==", StartToken = node.StartToken, EndToken = node.EndToken,
                Children = node.Children
            }
            if (node.Name == "==") {
                other.Name = "!="
            }
            return @Expression(other, "").Code
        }
        string opposite = @OppositeOf(node)
        if (opposite != "") {
            return @Operate(opposite, @Expression(node.Children[0], ""), @Expression(node.Children[1], ""), false).Code
        }
        Ex value = @Condition(node)
        if (@IsPresence(value)) {
            return value.Code[0 .. len(value.Code) - len(" ~= nil")] .: " == nil"
        }
        return "not " .: @Wrap(value, P_UNARY)
    }

    << `mapa[chave] ~= nil`: o contrário é `== nil`.
    bool IsPresence(Ex value) {
        return value.Prec == P_COMPARE and Text.endsWith(value.Code, " ~= nil")
    }

    << `not (a >= b)` entre inteiros é `a < b`; com float não, por causa do NaN.
    string OppositeOf(Ast.Node node) {
        dictionary<string, string> pairs = { ["<"] = ">=", [">="] = "<", [">"] = "<=", ["<="] = ">" }
        if (node.Kind == Ast.NodeKind::BinaryExpression and find(pairs, node.Name) and Types.IsInt(@TypeOf(node.Children[0])) and Types.IsInt(@TypeOf(node.Children[1]))) {
            return pairs[node.Name]
        }
        return ""
    }

    Ex Expression(Ast.Node node, string wanted) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression => return @Literal(node)
            Ast.NodeKind::IdentifierExpression => return @Identifier(node)
            Ast.NodeKind::ThisExpression => return @Make("self", P_PREFIX, @ThisType)
            Ast.NodeKind::MemberExpression => return @MemberAccess(node)
            Ast.NodeKind::ScopeExpression => return @Variant(node)
            Ast.NodeKind::CallExpression => return @Call(node, wanted)
            Ast.NodeKind::UnaryExpression => return @Unary(node)
            Ast.NodeKind::BinaryExpression => return @Binary(node)
            Ast.NodeKind::Assignment => return @AssignedValue(node)
            Ast.NodeKind::ConditionalExpression => return @Conditional(node, wanted)
            Ast.NodeKind::ArrayLiteral => return @Collection(node, wanted)
            Ast.NodeKind::DictionaryLiteral => return @Collection(node, wanted)
            Ast.NodeKind::TypedCollectionExpression => {
                return @Collection(node.Children[0], @Qualify(node.TypeName, @Unit))
            }
            Ast.NodeKind::TypedExpression => return @Typed(node)
            Ast.NodeKind::IsExpression => return @Is(node)
            Ast.NodeKind::ObjectConstruction => return @Construct(node, wanted)
            Ast.NodeKind::LambdaExpression => return @Lambda(node)
            Ast.NodeKind::ComptimeExpression => return @Comptime(node, wanted)
            _ => {
                @Error(node, "ainda sem tradução para Luau: " .: node.Kind)
            }
        }
        return @Make("nil", P_LITERAL, "")
    }

    Ex Literal(Ast.Node node) {
        string text = node.Value
        if (text == "true" or text == "false") {
            return @Make(text, P_LITERAL, "bool")
        }
        if (text == "null") {
            return @Make("nil", P_LITERAL, "null")
        }
        if (text[0] == "\"" or text[0] == "'") {
            string value = Names.Decode(text)
            return Ex { Code = Names.Quote(value), Prec = P_LITERAL, Type = "string", IsText = true, Value = value }
        }
        string type = "number"
        bool based = Text.startsWith(text, "0x") or Text.startsWith(text, "0X") or Text.startsWith(text, "0b") or Text.startsWith(text, "0B")
        if (not based and (Text.contains(text, ".") or Text.contains(text, "e") or Text.contains(text, "E"))) {
            type = "float"
        }
        return Ex { Code = text, Prec = P_LITERAL, Type = type, Positive = true }
    }

    Ex Identifier(Ast.Node node) {
        string name = node.Name
        if (@IsLocal(name)) {
            string type = @LocalType(name)
            string cast = @LocalType("cast:" .: name)
            if (cast != "") {
                return @Make("(" .: Names.Local(name) .: " :: " .: @TypeText(cast) .: ")", P_PREFIX, type)
            }
            return Ex { Code = Names.Local(name), Prec = P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) or @LocalType("positive:" .: name) != "" }
        }
        if (find(@Unit.Globals, name) or find(@Unit.Functions, name)) {
            return Ex { Code = @GlobalName(name), Prec = P_PREFIX, Type = @NameType(name), Positive = @IsPositiveLiteral(node) }
        }
        if (find(@Unit.Roblox, name)) {
            return @Make(Names.Local(name), P_PREFIX, "rbx$" .: @Unit.Roblox[name])
        }
        optional<Ex> known = @RobloxGlobal(name)
        if (known != null) {
            return known
        }
        optional<Frontend.Unit> linked = @LinkOf(node)
        if (linked != null) {
            string type = ""
            if (linked.IsLuau) {
                type = "any"
            }
            optional<Ast.Node> result = linked.Result
            if (result != null) {
                type = @TypeIn(linked, result)
            }
            return @Make(Names.Local(name), P_PREFIX, type)
        }
        @Error(node, @NotValue(name))
        return @Make(Names.Local(name), P_PREFIX, "")
    }

    string GlobalName(string name) {
        if (find(@Live, name)) {
            return "Module." .: Names.Member(name)
        }
        return Names.Local(name)
    }

    << O módulo da biblioteca padrão que um nome representa, ou "".
    string NativeOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(node.Name) and find(@Unit.Natives, node.Name)) {
            return @Unit.Natives[node.Name]
        }
        return ""
    }

    << O arquivo ligado que um nome representa.
    optional<Frontend.Unit> LinkOf(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(node.Name) and find(@Unit.Links, node.Name)) {
            return @Program.Units[@Unit.Links[node.Name]]
        }
        return null
    }

    << `base + 1`, já somado quando dá: 0 -> 1, i - 1 -> i.
    string Shifted(Ast.Node node, number by) {
        if (node.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(node.Value) and not Text.contains(node.Value, "x") and not Text.contains(node.Value, "b") and not Text.contains(node.Value, "_")) {
            return "" .: (Text.toNumber(node.Value) + by)
        }
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "+" or node.Name == "-")) {
            Ast.Node right = node.Children[1]
            if (right.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(right.Value) and not Text.contains(right.Value, "x") and not Text.contains(right.Value, ".")) {
                number total = Text.toNumber(right.Value)
                if (node.Name == "-") {
                    total = 0 - total
                }
                total += by
                Ex left = @Expression(node.Children[0], "number")
                if (total == 0) {
                    return left.Code
                }
                if (total > 0) {
                    return @Wrap(left, P_ADD) .: " + " .: total
                }
                return @Wrap(left, P_ADD) .: " - " .: (0 - total)
            }
        }
        if (by == 1 and node.Kind == Ast.NodeKind::CallExpression) {
            string found = @Expression(node, "number").Code
            if (Text.endsWith(found, " or 0) - 1")) {
                return found[0 .. len(found) - 4]
            }
        }
        string sign = " + "
        number amount = by
        if (by < 0) {
            sign = " - "
            amount = 0 - by
        }
        return @Wrap(@Expression(node, "number"), P_ADD) .: sign .: amount
    }

    << O tipo de `valor[chave]`.
    string ElementType(string type) {
        string plain = Types.Strip(type)
        match (Types.Base(plain)) {
            "string" => return "string"
            "array" => return Types.Arg(plain, 0)
            "dictionary" => return Types.Arg(plain, 1)
            "any" => return "any"
            _ => {}
        }
        return ""
    }

    << O Luau acha a chave pela identidade da tabela; a CL++, pelo conteúdo.
    void CheckKey(Ast.Node node, string type) {
        string key = Types.Arg(Types.Strip(type), 0)
        if (Types.Base(Types.Strip(type)) != "dictionary") {
            return
        }
        optional<Ast.Node> made = @DefOf(key)
        bool byContent = made != null and made.IsValue
        optional<Ast.Node> choices = @EnumOf(key)
        if (choices != null) {
            for (Ast.Node choice in choices.Children) {
                byContent = byContent or len(@VariantFields(key, choice.Name)) > 0
            }
        }
        if (byContent) {
            @Error(node, @NameOf(key) .: " não pode ser chave de um dictionary no Roblox: dois iguais seriam chaves diferentes. Use um number ou uma string tirada dele")
        }
    }

    << `lista[i]` como lugar (para ler ou guardar).
    string Place(Ast.Node node) {
        Ex owner = @Expression(node.Children[0], "")
        @CheckKey(node, owner.Type)
        if (Types.Base(Types.Strip(owner.Type)) == "array" or (Types.Base(Types.Strip(owner.Type)) != "dictionary" and Types.IsInt(@TypeOf(node.Children[1])))) {
            return @Wrap(owner, P_PREFIX) .: "[" .: @Shifted(node.Children[1], 1) .: "]"
        }
        return @Wrap(owner, P_PREFIX) .: "[" .: @Expression(node.Children[1], "").Code .: "]"
    }

    Ex MemberAccess(Ast.Node node) {
        Ast.Node owner = node.Children[0]
        optional<Ex> field = @RecordField(node)
        if (field != null) {
            return field
        }
        if (node.Name == "[]") {
            Ex target = @Expression(owner, "")
            @CheckIndexed(node, target.Type)
            string packed = @PackKind(target.Type)
            string type = @ElementType(target.Type)
            string base = Types.Base(Types.Strip(target.Type))
            Ast.Node key = node.Children[1]
            if (key.Kind == Ast.NodeKind::BinaryExpression and key.Name == "..") {
                string helper = "slice"
                string result = Types.Strip(target.Type)
                if (base == "string") {
                    helper = "sub"
                }
                return @Make(@Runtime(helper) .: "(" .: target.Code .: ", " .: @Expression(key.Children[0], "").Code .: ", " .: @Expression(key.Children[1], "").Code .: ")", P_PREFIX, result)
            }
            if (base == "string") {
                return @Make(@Runtime("char") .: "(" .: target.Code .: ", " .: @Expression(key, "").Code .: ")", P_PREFIX, "string")
            }
            if (packed != "") {
                string list = @Wrap(target, P_PREFIX)
                string code = @Runtime("at") .: "(" .: list .: ", " .: @Expression(key, "number").Code .: ")"
                if (packed != "record" and not @Settings.IsChecked) {
                    code = "buffer.read" .: Types.Access(packed) .: "(" .: list .: ".data, " .: @Offset(key, Types.Bytes(packed), 0) .: ")"
                }
                return Ex { Code = code, Prec = P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
            }
            if (@Settings.IsChecked and (base == "array" or base == "dictionary")) {
                string helper = "at"
                if (base == "dictionary") {
                    helper = "get"
                }
                return @Make(@Runtime(helper) .: "(" .: target.Code .: ", " .: @Expression(key, "").Code .: ")", P_PREFIX, type)
            }
            return @Make(@Place(node), P_PREFIX, type)
        }
        string native = @NativeOf(owner)
        if (native != "") {
            return @Native(node, native, node.Name, {})
        }
        optional<Api.Class> known = @StaticOf(owner)
        if (known != null) {
            if (not find(known.Members, node.Name)) {
                @Error(node, known.Name .: " não tem '" .: node.Name .: "'")
                return @Make("nil", P_LITERAL, "")
            }
            return @Make(known.Name .: "." .: node.Name, P_PREFIX, @ApiType(known.Members[node.Name].Type))
        }
        optional<Frontend.Unit> unit = @LinkOf(owner)
        if (unit != null and not unit.IsLuau) {
            @CheckLinked(node, unit)
            string type = ""
            if (find(unit.Globals, node.Name)) {
                type = @GlobalType(unit, node.Name)
            } else if (find(unit.Functions, node.Name)) {
                type = @FunctionType(unit, unit.Functions[node.Name])
            } else if (not find(unit.Enums, node.Name)) {
                type = @ResultMember(unit, node.Name)
            } else if (unit.Result == null) {
                @Error(node, owner.Name .: "." .: node.Name .: " é um enum: use " .: owner.Name .: "." .: node.Name .: "::Valor")
            }
            return @Make(Names.Local(owner.Name) .: "." .: Names.Member(node.Name), P_PREFIX, type)
        }
        Ex target = @Expression(owner, "")
        Found found = @Member(target.Type, node.Name)
        @CheckMember(node, target.Type, found)
        if (found.Kind == "method") {
            @Error(node, "o método '" .: node.Name .: "' só pode ser chamado, não guardado")
        }
        if (IsAny(target.Type)) {
            found.Type = "any"
        }
        return Ex {
            Code = @Wrap(@Present(target), P_PREFIX) .: "." .: Names.Member(node.Name), Prec = P_PREFIX, Type = found.Type,
            Positive = Types.IsUnsigned(found.Type), MayBeNull = Types.IsOptional(found.Type) and @IsInstance(target.Type) and not @IsProved(node)
        }
    }

    << `Link.Nome` precisa existir lá e ter export.
    void CheckLinked(Ast.Node node, Frontend.Unit unit) {
        if (find(unit.Defs, node.Name)) {
            @Error(node, "para criar um " .: node.Name .: ", use " .: node.Name .: " { Campo = valor }")
            return
        }
        optional<Ast.Node> found = null
        if (find(unit.Globals, node.Name)) {
            found = unit.Globals[node.Name]
        } else if (find(unit.Functions, node.Name)) {
            found = unit.Functions[node.Name]
        } else if (find(unit.Enums, node.Name)) {
            found = unit.Enums[node.Name]
        }
        optional<Ast.Node> result = unit.Result
        if (result != null) {
            if (result.Kind != Ast.NodeKind::DictionaryLiteral) {
                return
            }
            for (Ast.Node entry in result.Children) {
                if (entry.Children[0].Name == node.Name or entry.Children[0].Value == node.Name) {
                    return
                }
            }
        }
        if (found == null) {
            @Error(node, unit.Name .: " não tem '" .: node.Name .: "'")
        } else if (not found.IsExported) {
            @Error(node, "'" .: node.Name .: "' de " .: unit.Name .: " não tem export")
        }
    }

    << O tipo de um item da tabela que o arquivo devolve com `return { ... }`.
    string ResultMember(Frontend.Unit unit, string name) {
        optional<Ast.Node> result = unit.Result
        if (result != null and result.Kind == Ast.NodeKind::DictionaryLiteral) {
            for (Ast.Node entry in result.Children) {
                if (entry.Children[0].Name == name) {
                    return @TypeIn(unit, entry.Children[1])
                }
            }
        }
        return ""
    }

    << Guarda um valor num tipo com tamanho: dá a volta ou arredonda.
    Ex Convert(Ex value, string type) {
        if (@DefOf(Types.Strip(type)) != null and @DefOf(Types.Strip(value.Type)) != null and value.Prec != P_CAST and not @Inherits(Types.Strip(value.Type), Types.Strip(type))) {
            << A CL++ já conferiu; para o Luau são dois tipos sem relação.
            return @Make(@Wrap(value, P_LITERAL) .: " :: any", P_CAST, type)
        }
        if (value.Prec != P_CAST and @IsInstance(type) and @IsInstance(value.Type)) {
            return @AsClass(value, type)
        }
        string item = Types.Arg(Types.Strip(type), 0)
        string other = Types.Arg(Types.Strip(value.Type), 0)
        if (item != other and @IsArrayOfInstances(type) and @IsArrayOfInstances(value.Type) and value.Prec != P_CAST) {
            << params.FilterDescendantsInstances = parts: { BasePart } não é { Instance }.
            return @Make(@Wrap(value, P_LITERAL) .: " :: any", P_CAST, type)
        }
        string wanted = @PackKind(type)
        string given = @PackKind(value.Type)
        if (value.Type != "null" and (wanted != "" or given != "")) {
            if (wanted == given) {
                return value
            }
            if (wanted != "") {
                return @Make(@Packed(type, value.Code), P_PREFIX, type)
            }
            if (Types.Base(Types.Strip(type)) == "array") {
                if (@IsOpen(type)) {
                    return @Make(@Wrap(value, P_LITERAL) .: " :: any", P_CAST, value.Type)
                }
                return @Make(@Wrap(value, P_PREFIX) .: ":toTable()", P_PREFIX, type)
            }
            return value
        }
        if (not Types.IsSized(type) or value.Type == type) {
            return value
        }
        if (Types.IsInt(type) and value.Type == "number" and (value.Prec == P_LITERAL or value.Prec == P_UNARY) and Text.isNumber(value.Code)) {
            number written = Text.toNumber(value.Code)
            if (written >= Types.Lowest(type) and written <= Types.Highest(type)) {
                return value
            }
        }
        return Ex { Code = @Runtime(type) .: "(" .: value.Code .: ")", Prec = P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
    }

    << Dois enums com campos são iguais quando os campos são.
    bool NeedsSame(string type) {
        optional<Ast.Node> node = @EnumOf(Types.Strip(type))
        if (node != null) {
            for (Ast.Node member in node.Children) {
                if (len(member.Children) > 0) {
                    return true
                }
            }
        }
        return false
    }

    << O tipo de um enum escrito como `Shape` ou `Units.Shape`.
    string ScopeType(Ast.Node owner) {
        if (owner.Kind == Ast.NodeKind::MemberExpression) {
            return @Qualify(owner.Children[0].Name .: "." .: owner.Name, @Unit)
        }
        return @Qualify(owner.Name, @Unit)
    }

    Ex Variant(Ast.Node node) {
        string type = @ScopeType(node.Children[0])
        if (Text.startsWith(type, "rbx$Enum.")) {
            if (find(@Api.Enums[type[9 .. len(type)]], node.Name) < 0) {
                @Error(node, @NameOf(type) .: " não tem '" .: node.Name .: "'")
            }
            return @Make(@NameOf(type) .: "." .: node.Name, P_PREFIX, type)
        }
        if (@EnumOf(type) == null) {
            string help = ""
            if (node.Children[0].Kind == Ast.NodeKind::MemberExpression) {
                help = ": '" .: node.Children[0].Children[0].Name .: "." .: node.Children[0].Name .: "' não existe"
            }
            @Error(node, "'::' precisa de um enum" .: help)
        } else {
            @CheckVariant(node, type)
        }
        return @Make(@Reference(type) .: "." .: Names.Member(node.Name), P_PREFIX, type)
    }

    void CheckVariant(Ast.Node node, string type) {
        optional<Ast.Node> known = @EnumOf(type)
        if (known != null) {
            array<string> names = {}
            for (Ast.Node member in known.Children) {
                push(names, member.Name)
            }
            if (find(names, node.Name) < 0) {
                @Error(node, @NameOf(type) .: " não tem '" .: node.Name .: "': use " .: Text.join(names, ", "))
            }
        }
    }

    << Os argumentos de uma chamada, com os tipos que ela espera.
    array<Ex> Arguments(Ast.Node node, array<string> params) {
        array<Ex> values = {}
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

    string Join(array<Ex> values) {
        array<string> codes = {}
        for (Ex value in values) {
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

    << O tipo que uma função devolve com esses argumentos.
    string ResultType(string function, array<Ex> values) {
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
    Ex RemoteCall(Ast.Node node, Flare.Message message) {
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
            return @Make("nil", P_LITERAL, "")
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
        array<Ex> values = @Arguments(node, method.Params)
        number i = 0
        while (i < len(values) and i < len(method.Params)) {
            @CheckRemoteValue(node, name, method.Params[i], values[i].Type)
            i += 1
        }
        return @Make(@Reference(self) .: "." .: callee.Name .: "(" .: @Join(values) .: ")", P_PREFIX, method.Result)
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

    << Os argumentos de uma chamada da Roblox, contra cada jeito de chamar. Sem
    << nenhum jeito conhecido, ou com um tipo que não se sabe, fica calado.
    void CheckCall(Ast.Node node, string name, array<string> forms, array<Ex> values) {
        array<array<string>> left = {}
        array<number> counts = {}
        for (string form in forms) {
            array<string> params = {}
            if (form != "") {
                params = Text.split(form, " ")
            }
            number least = len(params)
            while (least > 0 and (Types.IsOptional(params[least - 1]) or Text.endsWith(params[least - 1], "..."))) {
                least -= 1
            }
            bool open = len(params) > 0 and Text.endsWith(params[len(params) - 1], "...")
            if (len(values) >= least and (open or len(values) <= len(params))) {
                push(left, params)
            }
            number count = least
            while (count <= len(params)) {
                if (find(counts, count) < 0) {
                    push(counts, count)
                }
                count += 1
            }
        }
        if (len(forms) == 0) {
            return
        }
        if (len(left) == 0) {
            string help = ""
            if (len(forms) == 1 and forms[0] != "") {
                help = ": use " .: name .: "(" .: Text.replace(forms[0], " ", ", ") .: ")"
            }
            @Error(node, name .: " recebe " .: @CountText(forms, counts) .: " valor(es), veio " .: len(values) .: help)
            return
        }
        number i = 0
        while (i < len(values)) {
            array<array<string>> fitting = {}
            array<string> expected = {}
            for (array<string> params in left) {
                string param = params[len(params) - 1]
                if (i < len(params)) {
                    param = params[i]
                }
                param = Text.replace(param, "...", "")
                if (@Accepts(param, node.Children[i + 1], values[i].Type)) {
                    push(fitting, params)
                }
                for (string type in Text.split(param, "|")) {
                    string shown = @Shown(Types.Strip(type))
                    if (find(expected, shown) < 0) {
                        push(expected, shown)
                    }
                }
            }
            if (len(fitting) == 0) {
                @Error(node.Children[i + 1], name .: " espera " .: Text.join(expected, " ou ") .: " no valor " .: (i + 1) .: ", veio " .: @Given(values[i].Type))
                return
            }
            left = fitting
            i += 1
        }
    }

    << "2", "1 ou mais", "de 0 a 3" ou "0, 1, 3 ou 7".
    string CountText(array<string> forms, array<number> counts) {
        sort(counts)
        number last = counts[len(counts) - 1]
        for (string form in forms) {
            if (Text.endsWith(form, "...")) {
                << O `...` pode vir vazio.
                return "" .: counts[0] .: " ou mais"
            }
        }
        if (len(counts) == 1) {
            return "" .: last
        }
        if (last - counts[0] == len(counts) - 1) {
            return "de " .: counts[0] .: " a " .: last
        }
        array<string> texts = {}
        for (number count in counts[0 .. len(counts) - 1]) {
            push(texts, "" .: count)
        }
        return Text.join(texts, ", ") .: " ou " .: last
    }

    << O tipo que veio, curto: uma função é só "func".
    string Given(string type) {
        if (Types.Base(type) == "func") {
            return "func"
        }
        return @Shown(type)
    }

    bool Accepts(string written, Ast.Node node, string actual) {
        for (string part in Text.split(written, "|")) {
            string type = @ApiType(part)
            string plain = Types.Strip(type)
            if (actual == "null") {
                << Só o `null` escrito: uma variável pode ter mudado depois.
                if (node.Kind != Ast.NodeKind::LiteralExpression or Types.IsOptional(type) or not (Types.IsNumeric(plain) or plain == "bool")) {
                    return true
                }
            } else if (@Matches(plain, Types.Strip(actual))) {
                return true
            }
        }
        return false
    }

    << Um valor `actual` pode ir onde a Roblox espera `wanted`? Na dúvida, sim.
    bool Matches(string wanted, string actual) {
        if (wanted == actual or not @IsKnown(wanted) or not @IsKnown(actual)) {
            return true
        }
        if (Types.IsNumeric(wanted) and Types.IsNumeric(actual)) {
            << O Luau tem um número só.
            return true
        }
        string base = Types.Base(wanted)
        string other = Types.Base(actual)
        if (base == "array" or base == "dictionary") {
            if (base == other) {
                array<string> inner = Types.Args(wanted)
                array<string> given = Types.Args(actual)
                number i = 0
                while (i < len(inner) and i < len(given)) {
                    if (not @Matches(Types.Strip(inner[i]), Types.Strip(given[i]))) {
                        return false
                    }
                    i += 1
                }
                return true
            }
            << No Luau tudo isso é uma tabela.
            return other == "array" or other == "dictionary" or @DefOf(actual) != null
        }
        if (base == other) {
            return true
        }
        string target = @RobloxName(wanted)
        string given = @RobloxName(actual)
        if (target == "EnumItem" or given == "EnumItem") {
            return Text.startsWith(target, "Enum") and Text.startsWith(given, "Enum")
        }
        << Uma lista da Roblox vem como Instance: quem chama sabe a classe.
        return target != "" and given != "" and (@Api.IsA(given, target) or @Api.IsA(target, given))
    }

    << T, um enum do jogo, um tipo objeto e `any` não dizem o que o valor é.
    bool IsKnown(string type) {
        string base = Types.Base(type)
        if (Text.contains(base, "$")) {
            return @RobloxName(base) != "" or @DefOf(base) != null
        }
        return Types.IsBuiltIn(base) and find(array<string>("any", "auto", "void", "null"), base) < 0
    }

    << A função de um Connect: pode receber menos do que o evento entrega, nunca
    << mais, e cada parâmetro precisa aceitar o que chega.
    void CheckHandler(Ast.Node node, string event, array<string> sent, string handler) {
        if (Types.Base(handler) != "func" or handler == "func") {
            return
        }
        array<string> takes = {}
        array<string> parts = Types.Args(handler)
        for (string part in parts[0 .. len(parts) - 1]) {
            if (part != "void") {
                push(takes, part)
            }
        }
        << `any` no fim: os valores que o outro lado mandou, quantos forem.
        bool open = len(sent) > 0 and sent[len(sent) - 1] == "any"
        if (len(takes) > len(sent) and not open) {
            @Error(node, event .: " entrega " .: len(sent) .: " valor(es), mas a função recebe " .: len(takes))
            return
        }
        number i = 0
        while (i < len(takes) and i < len(sent)) {
            if (not @Matches(Types.Strip(takes[i]), Types.Strip(sent[i]))) {
                @Error(node, event .: ": o valor " .: (i + 1) .: " é " .: @Shown(sent[i]) .: ", mas a função recebe " .: @Given(takes[i]))
            }
            i += 1
        }
    }

    << `part.Touched.Connect(f)`: owner é o tipo do evento.
    void CheckSignal(Ast.Node node, string owner, array<Ex> values) {
        Ast.Node callee = node.Children[0]
        if (callee.Name == "Wait") {
            @CheckCall(node, "Wait", array<string>(""), values)
            return
        }
        @CheckCall(node, callee.Name, array<string>("func"), values)
        if (len(values) == 1) {
            string event = "o evento"
            if (callee.Children[0].Kind == Ast.NodeKind::MemberExpression and callee.Children[0].Name != "[]") {
                event = callee.Children[0].Name
            }
            @CheckHandler(node.Children[1], event, Types.Args(owner), values[0].Type)
        }
    }

    Ex LibraryCall(Ast.Node node, Api.Class owner, string name) {
        Api.Member member = owner.Members[name]
        array<Ex> values = @Arguments(node, @ApiTypes(member.Params))
        if (member.Kind == "function") {
            string shown = name
            Ast.Node callee = node.Children[0]
            if (callee.Kind == Ast.NodeKind::MemberExpression) {
                shown = callee.Children[0].Name .: "." .: name
            }
            @CheckCall(node, shown, @FormsOf(member), values)
        }
        return @Make(owner.Name .: "." .: name .: "(" .: @Join(values) .: ")", P_PREFIX, @ApiType(member.Type))
    }

    Ex Call(Ast.Node node, string wanted) {
        Ast.Node callee = node.Children[0]
        optional<Api.Class> built = @StaticOf(callee)
        if (built != null) {
            if (not built.HasNew) {
                @Error(node, built.Name .: " não tem construtor")
            }
            array<Ex> values = @Arguments(node, {})
            @CheckCall(node, built.Name, built.Forms, values)
            return @Make(built.Name .: ".new(" .: @Join(values) .: ")", P_PREFIX, "rbx$" .: built.Name)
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
                    return @Make("nil", P_LITERAL, "")
                }
                return @LibraryCall(node, known, callee.Name)
            }
        }
        if (callee.Kind == Ast.NodeKind::ScopeExpression) {
            string type = @ScopeType(callee.Children[0])
            array<string> params = {}
            for (Field field in @VariantFields(type, callee.Name)) {
                push(params, field.Type)
            }
            @Variant(callee)
            if (len(node.Children) - 1 != len(params)) {
                @Error(node, @NameOf(type) .: "::" .: callee.Name .: " tem " .: len(params) .: " campo(s), veio " .: (len(node.Children) - 1))
            }
            return @Make(@Reference(type) .: "." .: Names.Member(callee.Name) .: "(" .: @Join(@Arguments(node, params)) .: ")", P_PREFIX, type)
        }
        if (callee.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(callee.Name) and not find(@Unit.Functions, callee.Name) and not find(@Unit.Globals, callee.Name) and not find(@Unit.Links, callee.Name)) {
            optional<Api.Class> library = @Api.Get("task")
            if (library != null and find(TASKS, callee.Name) >= 0) {
                return @LibraryCall(node, library, callee.Name)
            }
            return @BuiltIn(node, callee.Name)
        }
        if (callee.Kind == Ast.NodeKind::MemberExpression and callee.Name != "[]") {
            string native = @NativeOf(callee.Children[0])
            if (native != "") {
                array<Ex> values = @Arguments(node, {})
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
                return @Make(@Expression(callee.Children[0], "").Code .: mark .: Names.Member(callee.Name) .: "(" .: @Join(@Arguments(node, {})) .: ")", P_PREFIX, "any")
            }
            if (linked == null) {
                Ex owner = @Present(@Expression(callee.Children[0], ""))
                Found found = @Member(owner.Type, callee.Name)
                @CheckMember(callee, owner.Type, found)
                if (found.Kind == "") {
                    found.Kind = @GuessKind(callee.Name)
                    if (@IsLuauPath(callee.Children[0])) {
                        found.Kind = "field"
                    } else if (IsAny(owner.Type)) {
                        found.Kind = "method"
                    }
                }
                string mark = "."
                string result = ""
                array<Ex> values = {}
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
                if (IsAny(owner.Type)) {
                    result = "any"
                }
                if (@IsInstance(owner.Type) and found.Kind == "method") {
                    if (result == "any") {
                        result = ""
                    }
                    string code = @Wrap(owner, P_PREFIX) .: ":" .: callee.Name .: "(" .: @Join(values) .: ")"
                    if (callee.Name == "SetAttribute" and len(values) > 1) {
                        string kept = Types.Strip(values[1].Type)
                        if (kept != "" and kept != "any" and kept != "null") {
                            @AttributeKind(node.Children[2], kept)
                        }
                    }
                    optional<Ex> child = @FindChild(node, callee.Name, code, wanted)
                    if (child != null) {
                        return child
                    }
                }
                return @Make(@Wrap(owner, P_PREFIX) .: mark .: Names.Member(callee.Name) .: "(" .: @Join(values) .: ")", P_PREFIX, result)
            }
        }
        Ex function = @Expression(callee, "")
        optional<Frontend.Unit> called = @LinkOf(callee)
        if (called != null and called.Result == null and function.Type == "") {
            @Error(node, "'" .: callee.Name .: "' é um arquivo, não uma função: use " .: callee.Name .: ".Nome(...)")
        }
        string shown = "isto"
        if (callee.Name != "" and callee.Name != "[]") {
            shown = "'" .: callee.Name .: "'"
        }
        @CheckCallable(callee, shown, function.Type)
        array<Ex> values = @Arguments(node, Types.Args(function.Type))
        if (IsAny(function.Type)) {
            return @Make(@Wrap(function, P_PREFIX) .: "(" .: @Join(values) .: ")", P_PREFIX, "any")
        }
        return @Make(@Wrap(function, P_PREFIX) .: "(" .: @Join(values) .: ")", P_PREFIX, @ResultType(function.Type, values))
    }

    << `React.Children`, de `React.Children.map(...)`: um grupo de funções do
    << módulo, e não um objeto.
    bool IsLuauPath(Ast.Node node) {
        Ast.Node root = node
        while (root.Kind == Ast.NodeKind::MemberExpression and root.Name != "[]") {
            root = root.Children[0]
        }
        optional<Frontend.Unit> linked = @LinkOf(root)
        return linked != null and linked.IsLuau
    }

    << Só o que se sabe que não é uma função; na dúvida, fica calado.
    void CheckCallable(Ast.Node node, string name, string type) {
        string plain = Types.Strip(type)
        string base = Types.Base(plain)
        bool known = @RobloxName(plain) != "" or @DefOf(plain) != null or @EnumOf(plain) != null
        if (known or (Types.IsBuiltIn(base) and find(array<string>("func", "any", "auto", "null"), base) < 0)) {
            @Error(node, name .: " é " .: @Shown(plain) .: ", não uma função")
        }
    }

    << `Hero("Ana")`: o que o nome é, e como se usa.
    string NotFunction(string name) {
        if (find(@Unit.Defs, name)) {
            return "para criar um " .: name .: ", use " .: name .: " { Campo = valor }"
        }
        if (find(@Unit.Enums, name)) {
            return name .: " é um enum: use " .: name .: "::Valor"
        }
        if (find(@Unit.Natives, name)) {
            return name .: " é um módulo, não uma função: use " .: name .: ".nome(...)"
        }
        if (find(@Unit.Roblox, name)) {
            return name .: " é um serviço, não uma função"
        }
        match (name) {
            "print" => return "'print' não é uma função da CL++: use post"
            "error" => return "'error' não é uma função da CL++: use report"
            _ => {}
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null and known.IsCreatable) {
            return "para criar um " .: name .: ", use " .: name .: " { Propriedade = valor }"
        }
        return "'" .: name .: "' não é uma função do arquivo"
    }

    << Um nome que não é uma variável: o que ele é.
    string NotValue(string name) {
        if (find(@Unit.Defs, name) or find(@Unit.Enums, name)) {
            return @NotFunction(name)
        }
        if (find(@Unit.Natives, name)) {
            return name .: " é um módulo, não um valor: use " .: name .: ".nome(...)"
        }
        if (find(BUILT_INS, name) >= 0 or find(TASKS, name) >= 0) {
            return name .: " só pode ser chamada, não guardada: use " .: name .: "(...)"
        }
        if (name == "Instance") {
            return "para criar uma instância, use Part { Propriedade = valor }, com a classe dela"
        }
        if (name == "workspace") {
            return "'workspace' não existe: use Workspace, que não precisa de link"
        }
        if (name == "Enum") {
            return "um enum da Roblox se usa com o valor: Enum.Material::Neon"
        }
        optional<Api.Class> known = @Api.Get(name)
        if (known != null) {
            if (known.IsService) {
                return "'" .: name .: "' precisa de um link: link @roblox." .: name .: " as " .: name
            }
            return name .: " é um tipo, não um valor"
        }
        return "'" .: name .: "' não foi declarado"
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
    Ex Native(Ast.Node node, string module, string name, array<Ex> values) {
        string refused = Natives.Refusal(module)
        if (refused != "") {
            @Error(node, "@clpp." .: module .: " não existe no Roblox: " .: refused)
            return @Make("nil", P_LITERAL, "")
        }
        if (module == "text" and name == "format" and len(values) > 0) {
            array<string> codes = {}
            for (Ex value in values) {
                if (len(codes) > 0 and Types.IsFloat(value.Type)) {
                    push(codes, @TextOf(value, false).Code)
                } else {
                    push(codes, value.Code)
                }
            }
            return @Make(@Runtime("format") .: "(" .: Text.join(codes, ", ") .: ")", P_PREFIX, "string")
        }
        if (module == "time" and name == "sleep") {
            @Error(node, "Time.sleep trava o jogo: use wait()")
            return @Make("nil", P_LITERAL, "")
        }
        for (Ex value in values) {
            if ((module == "math" or module == "text") and @RobloxName(value.Type) != "") {
                @Error(node, "'" .: name .: "' não funciona com " .: @Shown(Types.Strip(value.Type)))
            } else if (module == "math") {
                @CheckOperand(node, name, value.Type)
            }
        }
        << As funções prontas trabalham com tabelas.
        for (Ex value in values) {
            string kind = @PackKind(value.Type)
            if (kind != "") {
                string element = Types.Arg(Types.Strip(value.Type), 0)
                if (Types.IsFloat(element)) {
                    element = "float"
                } else if (Types.IsInt(element)) {
                    element = "number"
                }
                value.Code = @Wrap(value, P_PREFIX) .: ":toTable()"
                value.Prec = P_PREFIX
                value.Type = "array<" .: element .: ">"
            }
        }
        if (@Settings.IsChecked and module == "math" and name == "sqrt") {
            return @Make(@Runtime("sqrt") .: "(" .: values[0].Code .: ")", P_PREFIX, "float")
        }
        string entry = Natives.Lookup(module, name)
        if (module == "table" and (name == "contains" or name == "indexOf") and @NeedsSame(Types.Arg(Types.Strip(values[0].Type), 0))) {
            << O table.find não compara enums com dados.
            entry = name == "contains" ? "Clpp.find($1, $2) >= 0|bool" : "Clpp.find($1, $2)|number"
        }
        if (entry == "") {
            @Error(node, "@clpp." .: module .: "." .: name .: " não existe no Roblox")
            return @Make("nil", P_LITERAL, "")
        }
        if (node.Kind == Ast.NodeKind::MemberExpression and (Text.contains(entry, "$") or Text.contains(entry, "()"))) {
            string call = node.Children[0].Name .: "." .: name
            @Error(node, call .: " só pode ser chamada, não guardada: use uma func que chama " .: call .: "(...)")
            return @Make("nil", P_LITERAL, "")
        }
        number bar = Text.lastIndexOf(entry, "|")
        string code = entry[0 .. bar]
        string type = entry[bar + 1 .. len(entry)]
        number i = len(values)
        while (i > 0) {
            Ex value = values[i - 1]
            string mark = "$" .: i
            string written = value.Code
            if (Text.contains(code, mark .: "[")) {
                written = @Wrap(value, P_PREFIX)
            } else if (Text.contains(code, "< " .: mark)) {
                written = @Wrap(value, P_COMPARE + 1)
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
        if (len(values) == 2 and (name == "min" or name == "max") and module == "math" and Types.IsFloat(values[1].Type)) {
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
        number prec = P_PREFIX
        if (Text.contains(entry, " :: ")) {
            prec = P_CAST
        } else if (Text.contains(entry, " ~= ") or Text.contains(entry, " == ") or Text.contains(entry, " < ") or Text.contains(entry, " >= ")) {
            prec = P_COMPARE
        } else if (Text.contains(entry, " - 1|")) {
            prec = P_ADD
        } else if (name == "tau" or name == "nan") {
            prec = P_MUL
        } else if (name == "epsilon") {
            prec = P_UNARY
        }
        if (@PackKind(type) != "") {
            << Uma função pronta devolve sempre uma tabela, mesmo de i16.
            return @Make(@Packed(type, code), P_PREFIX, type)
        }
        return @Make(code, prec, type)
    }

    << O nome do HttpService no arquivo: o do link, quando ele já existe.
    string HttpService() {
        for (string alias in @Unit.Roblox) {
            if (@Unit.Roblox[alias] == "HttpService") {
                return Names.Local(alias)
            }
        }
        if (@JsonService == "") {
            @JsonService = "HttpService"
            if (@Mentions("HttpService", @Unit.Module.Declarations)) {
                @JsonService = "HttpService_"
            }
        }
        return @JsonService
    }

    << Alguma coisa do arquivo já se chama assim?
    bool Mentions(string name, array<Ast.Node> nodes) {
        for (Ast.Node node in nodes) {
            if (node.Name == name or @Mentions(name, node.Children)) {
                return true
            }
        }
        return false
    }

    << Um JSON só tem textos, números, bool, null, listas e dicionários.
    void CheckJson(Ast.Node node, string name, array<Ex> values, string wanted) {
        if (name == "parse") {
            string problem = @JsonProblem(wanted, true)
            if (problem != "") {
                @Error(node, "Json.parse não devolve " .: problem)
            }
        } else if (len(values) > 0) {
            string problem = @JsonProblem(values[0].Type, false)
            if (problem != "") {
                @Error(node, "Json." .: name .: " não escreve " .: problem)
            }
        }
    }

    << O que há em `type` que não cabe num JSON, ou "".
    string JsonProblem(string type, bool parsing) {
        string plain = Types.Strip(type)
        string base = Types.Base(plain)
        match (base) {
            "func" => return "uma função"
            "signal" => return "um evento"
            "array" => return @JsonInside(Types.Arg(plain, 0), parsing)
            "dictionary" => {
                string key = Types.Arg(plain, 0)
                if (key != "string" and key != "any" and key != "") {
                    return "um dicionário com chave " .: @Shown(key) .: ": use dictionary<string, ...>"
                }
                return @JsonInside(Types.Arg(plain, 1), parsing)
            }
            _ => {}
        }
        if (@DefOf(plain) != null or @EnumOf(plain) != null or @RobloxName(plain) != "") {
            if (parsing) {
                return "um " .: @Shown(base) .: ": leia num dicionário e crie o " .: @Shown(base) .: " com os valores"
            }
            return "um " .: @Shown(base) .: ": passe um dicionário com os valores dele"
        }
        return ""
    }

    << A lista compacta de fora o gerador converte; a de dentro de outra, não.
    string JsonInside(string type, bool parsing) {
        if (@PackKind(type) != "") {
            string element = Types.Arg(Types.Strip(type), 0)
            if (Types.IsCompact(element)) {
                return "array<" .: element .: "> dentro de outra coleção: use array<number> ou array<float>"
            }
        }
        return @JsonProblem(type, parsing)
    }

    << As funções da linguagem: post, len, push...
    Ex BuiltIn(Ast.Node node, string name) {
        array<Ex> values = @Arguments(node, {})
        number least = 1
        match (name) {
            "push", "remove", "find", "assertEqual" => least = 2
            "insert" => least = 3
            _ => {}
        }
        if (name == "args") {
            @Error(node, "args() não existe no Roblox")
            return @Make("nil", P_LITERAL, "")
        }
        if (find(BUILT_INS, name) < 0) {
            @Error(node, @NotFunction(name))
            return @Make("nil", P_LITERAL, "")
        }
        if (len(values) < least) {
            @Error(node, name .: " recebe " .: least .: " valor(es), veio " .: len(values))
            return @Make("nil", P_LITERAL, "")
        }
        if (@RobloxName(values[0].Type) != "" and find(array<string>("len", "push", "pop", "insert", "remove", "find", "sort", "freeze", "unfreeze", "isfreeze"), name) >= 0) {
            string help = ""
            if (@IsInstance(values[0].Type)) {
                help = ": para os filhos, use GetChildren()"
            }
            @Error(node, name .: " não funciona com " .: @Shown(Types.Strip(values[0].Type)) .: help)
            return @Make("nil", P_LITERAL, "")
        }
        Ex first = values[0]
        string type = Types.Strip(first.Type)
        string base = Types.Base(type)
        if (@PackKind(type) != "") {
            optional<Ex> done = @PackedCall(node, name, first, type, values)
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
                Ex shown = first
                if (type != "bool") {
                    shown = @TextOf(first, true)
                }
                return @Make(target .: "(" .: shown.Code .: ")", P_PREFIX, "void")
            }
            "report" => {
                Ex value = first
                if (Types.IsNumeric(type)) {
                    value = @TextOf(first, false)
                }
                return @Make("error(" .: value.Code .: ", 0)", P_PREFIX, "void")
            }
            "len" => {
                string code = @Runtime("len") .: "(" .: first.Code .: ")"
                number prec = P_PREFIX
                if (base == "array") {
                    code = "#" .: @Wrap(first, P_UNARY)
                    prec = P_UNARY
                }
                return Ex { Code = code, Prec = prec, Type = "number", Positive = true }
            }
            "push" => {
                Ex item = @Fit(node.Children[2], Types.Arg(type, 0))
                if (open) {
                    return @Make(@Runtime("push") .: "(" .: first.Code .: ", " .: item.Code .: ")", P_PREFIX, "void")
                }
                return @Make("table.insert(" .: first.Code .: ", " .: item.Code .: ")", P_PREFIX, "void")
            }
            "pop" => {
                return @Make(@Runtime("pop") .: "(" .: first.Code .: ")", P_PREFIX, Types.Arg(type, 0))
            }
            "insert" => {
                Ex item = @Fit(node.Children[3], Types.Arg(type, 0))
                if (open) {
                    return @Make(@Runtime("insert") .: "(" .: first.Code .: ", " .: values[1].Code .: ", " .: item.Code .: ")", P_PREFIX, "void")
                }
                return @Make("table.insert(" .: first.Code .: ", " .: @Shifted(node.Children[2], 1) .: ", " .: item.Code .: ")", P_PREFIX, "void")
            }
            "remove" => {
                string helper = "remove"
                string result = Types.Arg(type, 0)
                if (base == "dictionary") {
                    helper = "removeKey"
                    result = Types.Arg(type, 1)
                }
                return @Make(@Runtime(helper) .: "(" .: @Join(values) .: ")", P_PREFIX, result)
            }
            "find" => {
                if (base == "dictionary") {
                    @CheckKey(node, type)
                    string held = Types.Arg(type, 1)
                    if (@RobloxName(held) != "" or (@DefOf(held) != null and len(@OperatorTypes(held)) > 0)) {
                        << O Luau não compara com nil um tipo que tem operadores.
                        return @Make("(" .: @Wrap(first, P_PREFIX) .: "[" .: values[1].Code .: "] :: any) ~= nil", P_COMPARE, "bool")
                    }
                    return @Make(@Wrap(first, P_PREFIX) .: "[" .: values[1].Code .: "] ~= nil", P_COMPARE, "bool")
                }
                if (base == "string") {
                    return @Make(@Runtime("indexOf") .: "(" .: @Join(values) .: ")", P_PREFIX, "number")
                }
                << Dois enums com dados iguais são tabelas diferentes.
                if (open or @NeedsSame(Types.Arg(type, 0))) {
                    return @Make(@Runtime("find") .: "(" .: @Join(values) .: ")", P_PREFIX, "number")
                }
                return @Make("(table.find(" .: @Join(values) .: ") or 0) - 1", P_ADD, "number")
            }
            "sort" => {
                if (open or Types.IsFloat(Types.Arg(type, 0))) {
                    << NaN no fim, como na CL++.
                    return @Make(@Runtime("sort") .: "(" .: first.Code .: ")", P_PREFIX, "void")
                }
                return @Make("table.sort(" .: first.Code .: ")", P_PREFIX, "void")
            }
            "freeze" => return @Make("table.freeze(" .: first.Code .: ")", P_PREFIX, type)
            "unfreeze" => return @Make(@Runtime("clone") .: "(" .: first.Code .: ")", P_PREFIX, type)
            "isfreeze" => return @Make("table.isfrozen(" .: first.Code .: ")", P_PREFIX, "bool")
            "assert" => {
                return @Make(@Runtime("assert") .: "(" .: @Condition(node.Children[1]).Code .: ", " .: @AssertMessage(values) .: ")", P_PREFIX, "void")
            }
            "assertEqual" => {
                return @Make(@Runtime("assertEqual") .: "(" .: @Join(values) .: ")", P_PREFIX, "void")
            }
            _ => {}
        }
        return @Make("nil", P_LITERAL, "")
    }

    << push, pop, len... sobre um array que mora num buffer.
    optional<Ex> PackedCall(Ast.Node node, string name, Ex list, string type, array<Ex> values) {
        string owner = @Wrap(list, P_PREFIX)
        string element = Types.Arg(type, 0)
        match (name) {
            "len" => return Ex { Code = owner .: ".count", Prec = P_PREFIX, Type = "number", Positive = true }
            "push" => return @Make(@Runtime("push") .: "(" .: list.Code .: ", " .: @Expression(node.Children[2], element).Code .: ")", P_PREFIX, "void")
            "pop" => return @Make(@Runtime("pop") .: "(" .: list.Code .: ")", P_PREFIX, element)
            "insert" => return @Make(@Runtime("insert") .: "(" .: list.Code .: ", " .: values[1].Code .: ", " .: @Expression(node.Children[3], element).Code .: ")", P_PREFIX, "void")
            "remove" => return @Make(@Runtime("remove") .: "(" .: list.Code .: ", " .: values[1].Code .: ")", P_PREFIX, element)
            "find" => return @Make(@Runtime("find") .: "(" .: list.Code .: ", " .: values[1].Code .: ")", P_PREFIX, "number")
            "sort" => return @Make(@Runtime("sort") .: "(" .: list.Code .: ")", P_PREFIX, "void")
            _ => {}
        }
        return null
    }

    string AssertMessage(array<Ex> values) {
        if (len(values) > 1) {
            return values[1].Code
        }
        return "\"\""
    }

    Ex Unary(Ast.Node node) {
        if (node.TypeName == "postfix") {
            << `x++` usado como valor: o valor de antes.
            Ex place = @Expression(node.Children[0], "")
            string step = @StepCode(node)
            return @Make("(function()\n" .: @Tabs() .: "\tlocal before = " .: place.Code .: "\n" .: @Tabs() .: "\t" .: step .: "\n" .: @Tabs() .: "\treturn before\n" .: @Tabs() .: "end)()", P_PREFIX, place.Type)
        }
        match (node.Name) {
            "-" => {
                Ex value = @Expression(node.Children[0], "")
                string code = @Wrap(value, P_UNARY)
                << `--x` seria um comentário.
                if (Text.startsWith(code, "-")) {
                    code = "(" .: code .: ")"
                }
                string type = value.Type
                if (@DefOf(type) != null) {
                    type = @Member(type, "__neg").Type
                } else {
                    @CheckOperand(node, "-", type)
                }
                return @Make("-" .: code, P_UNARY, type)
            }
            "not", "!" => {
                return @Make(@Negated(node.Children[0]), @NegatedPrecedence(node.Children[0]), "bool")
            }
            "~" => return @Make("bit32.bnot(" .: @Expression(node.Children[0], "").Code .: ")", P_PREFIX, "number")
            _ => {}
        }
        return @Expression(node.Children[0], "")
    }

    number NegatedPrecedence(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::BinaryExpression and (node.Name == "==" or node.Name == "!=" or @OppositeOf(node) != "")) {
            return P_COMPARE
        }
        if (node.Kind == Ast.NodeKind::UnaryExpression and (node.Name == "not" or node.Name == "!")) {
            return @Condition(node.Children[0]).Prec
        }
        if (@IsPresence(@Condition(node))) {
            return P_COMPARE
        }
        return P_UNARY
    }

    << 3, ou um `const number N = 3` do arquivo.
    bool IsPositiveLiteral(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and not @IsLocal(node.Name) and find(@Unit.Globals, node.Name)) {
            Ast.Node known = @Unit.Globals[node.Name]
            return known.IsConst and len(known.Children) > 0 and known.Children[0].Kind == Ast.NodeKind::LiteralExpression and @IsPositiveLiteral(known.Children[0])
        }
        return node.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(node.Value) and Text.toNumber(node.Value) > 0
    }

    Ex Binary(Ast.Node node) {
        string op = node.Name
        match (op) {
            ".:" => return @Concat(node)
            "and", "or" => {
                Ex first = @Truth(node.Children[0])
                @Open()
                @Narrow(node.Children[0], op == "and")
                Ex second = @Truth(node.Children[1])
                @Close()
                return @Logical(op, first, second)
            }
            ".." => {
                return @Make(@Runtime("range") .: "(" .: @Expression(node.Children[0], "").Code .: ", " .: @Expression(node.Children[1], "").Code .: ")", P_PREFIX, "array<number>")
            }
            _ => {}
        }
        Ex left = @Expression(node.Children[0], "")
        string wanted = left.Type
        if ((op == "==" or op == "!=") and node.Children[1].Kind == Ast.NodeKind::CallExpression) {
            << Comparar com um FindFirstChild ou GetAttribute que não achou nada vale.
            wanted = ""
        }
        Ex right = @Expression(node.Children[1], wanted)
        if (right.Type == "null" and @DefOf(left.Type) != null) {
            << Um tipo com operadores não aceita ser comparado com nil.
            left = @Make(@Wrap(left, P_LITERAL) .: " :: any", P_CAST, left.Type)
        }
        if ((op == "==" or op == "!=") and (@NeedsSame(left.Type) or @NeedsSame(right.Type)) and left.Type != "null" and right.Type != "null") {
            string same = @Runtime("same") .: "(" .: left.Code .: ", " .: right.Code .: ")"
            if (op == "!=") {
                return @Make("not " .: same, P_UNARY, "bool")
            }
            return @Make(same, P_PREFIX, "bool")
        }
        if (@DefOf(left.Type) == null and @DefOf(right.Type) == null) {
            << Com um def no meio, quem decide é o operador dele.
            if (find(array<string>("+", "-", "*", "/", "%"), op) >= 0) {
                @CheckOperand(node, op, left.Type)
                @CheckOperand(node, op, right.Type)
            } else if (find(array<string>("<", ">", "<=", ">="), op) >= 0) {
                for (string type in array<string>(left.Type, right.Type)) {
                    if (@RobloxName(type) != "" or @EnumOf(type) != null) {
                        @Error(node, "'" .: op .: "' não funciona com " .: @Shown(Types.Strip(type)))
                        break
                    }
                }
            }
        }
        return @Operate(op, left, right, @IsPositiveLiteral(node.Children[1]))
    }

    << `part["Name"]`: só texto, array e dicionário têm [ ].
    void CheckIndexed(Ast.Node node, string type) {
        if (@IsInstance(type)) {
            @Error(node, @RobloxName(type) .: " não tem [ ]: use .Nome para uma propriedade e FindFirstChild(nome) para um filho")
        } else if (@RobloxName(type) != "") {
            @Error(node, @Shown(Types.Strip(type)) .: " não tem [ ]")
        }
    }

    << Uma conta com algo que nunca é número: o Luau só falharia rodando.
    void CheckOperand(Ast.Node node, string op, string type) {
        string plain = Types.Strip(type)
        string base = Types.Base(plain)
        if (find(array<string>("string", "bool", "array", "dictionary", "func", "signal", "void"), base) >= 0 or @IsInstance(plain) or @EnumOf(plain) != null or Text.startsWith(@RobloxName(plain), "Enum.")) {
            @Error(node, "'" .: op .: "' não funciona com " .: @Shown(plain))
        }
    }

    Ex Operate(string op, Ex left, Ex right, bool safeDivisor) {
        match (op) {
            "&" => return @Make("bit32.band(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "number")
            "|" => return @Make("bit32.bor(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "number")
            "^" => return @Make("bit32.bxor(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "number")
            "shl" => return @Make("bit32.lshift(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "number")
            "shr" => return @Make("bit32.rshift(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "number")
            "==", "!=", "<", "<=", ">", ">=" => {
                string written = op
                if (op == "!=") {
                    written = "~="
                }
                string side = Types.Strip(left.Type)
                if (op != "==" and op != "!=" and side != "" and not Types.IsBuiltIn(side) and not Text.contains(side, "$")) {
                    << T: o Luau não sabe que ele tem ordem.
                    left = @Make(@Wrap(left, P_LITERAL) .: " :: any", P_CAST, left.Type)
                }
                return @Make(@Wrap(left, P_COMPARE + 1) .: " " .: written .: " " .: @Wrap(right, P_COMPARE + 1), P_COMPARE, "bool")
            }
            _ => {}
        }
        string leftType = Types.Strip(left.Type)
        if (Text.contains(leftType, "<") and @DefOf(leftType) != null) {
            << O tipo de um def genérico não leva os operadores.
            left = @Make(@Wrap(left, P_LITERAL) .: " :: any", P_CAST, left.Type)
        }
        string rightType = Types.Strip(right.Type)
        string type = @ArithmeticType(op, leftType, rightType)
        bool positive = left.Positive and right.Positive and op != "-"
        if (op == "+" or op == "-") {
            return Ex {
                Code = @Wrap(left, P_ADD) .: " " .: op .: " " .: @Wrap(right, P_ADD + 1), Prec = P_ADD, Type = type,
                Positive = positive
            }
        }
        string written = op
        if (Types.IsInt(leftType) and Types.IsInt(rightType) and op != "*") {
            if (left.Positive and safeDivisor) {
                if (op == "/") {
                    written = "//"
                }
            } else {
                string helper = "idiv"
                if (op == "%") {
                    helper = "imod"
                }
                return @Make(@Runtime(helper) .: "(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "number")
            }
        } else if (op == "%" and Types.IsNumeric(leftType)) {
            << O resto da CL++ tem o sinal do primeiro número, como o fmod.
            return @Make("math.fmod(" .: left.Code .: ", " .: right.Code .: ")", P_PREFIX, "float")
        }
        return Ex {
            Code = @Wrap(left, P_MUL) .: " " .: written .: " " .: @Wrap(right, P_MUL + 1), Prec = P_MUL, Type = type,
            Positive = positive
        }
    }

    string ArithmeticType(string op, string left, string right) {
        if (Types.IsInt(left) and Types.IsInt(right)) {
            return "number"
        }
        if (Types.IsNumeric(left) and Types.IsNumeric(right)) {
            return "float"
        }
        string method = "__add"
        match (op) {
            "-" => method = "__sub"
            "*" => method = "__mul"
            "/" => method = "__div"
            "%" => method = "__mod"
            _ => {}
        }
        if (@DefOf(left) != null) {
            return @Member(left, method).Type
        }
        if (@RobloxName(left) != "") {
            string other = right
            if (@RobloxName(right) != "") {
                other = @RobloxName(right)
            }
            return @ApiType(@Api.Operate(@RobloxName(left), op, other))
        }
        if (Types.IsNumeric(left) and @RobloxName(right) != "") {
            << 2 * v
            return @ApiType(@Api.Operate(@RobloxName(right), op, "float"))
        }
        return ""
    }

    Ex Conditional(Ast.Node node, string wanted) {
        Ex test = @Condition(node.Children[0])
        @Open()
        @Narrow(node.Children[0], true)
        Ex yes = @Fit(node.Children[1], wanted)
        @Close()
        @Open()
        @Narrow(node.Children[0], false)
        Ex no = @Fit(node.Children[2], wanted)
        @Close()
        string type = yes.Type
        if (type == "null") {
            type = "optional<" .: no.Type .: ">"
        } else if (no.Type == "null") {
            type = "optional<" .: yes.Type .: ">"
        } else if (Types.IsInt(yes.Type) and Types.IsFloat(no.Type)) {
            type = "float"
        }
        return @Make("if " .: test.Code .: " then " .: yes.Code .: " else " .: no.Code, P_IF, type)
    }

    << `{ ... }`: um array, um dicionário, ou um def quando é o tipo esperado.
    Ex Collection(Ast.Node node, string wanted) {
        string target = Types.Strip(wanted)
        if (@DefOf(target) != null) {
            array<Ast.Node> fields = {}
            for (Ast.Node entry in node.Children) {
                if (entry.Kind == Ast.NodeKind::ExpressionStatement and len(entry.Children) == 2) {
                    push(fields, Ast.Node {
                        Kind = Ast.NodeKind::FieldInitializer, Name = entry.Children[0].Name,
                        StartToken = entry.StartToken, EndToken = entry.EndToken, Children = array<Ast.Node>({ entry.Children[1] })
                    })
                }
            }
            return @Build(node, target, fields)
        }
        if (node.Kind == Ast.NodeKind::ArrayLiteral) {
            string element = ""
            if (Types.Base(target) == "array") {
                element = Types.Arg(target, 0)
            }
            array<string> codes = {}
            string found = ""
            for (Ast.Node item in node.Children) {
                Ex value = @Expression(item, element)
                if (not Types.IsNumeric(element)) {
                    value = @Convert(value, element)
                }
                if (found == "" or Types.IsFloat(value.Type)) {
                    found = value.Type
                }
                push(codes, value.Code)
            }
            string type = target
            if (Types.Base(target) != "array" and Types.Base(target) != "dictionary") {
                type = "array<" .: found .: ">"
            }
            string items = "{}"
            if (len(codes) > 0) {
                items = @Table(codes)
            }
            if (@PackKind(type) != "") {
                return @Make(@Packed(type, items), P_PREFIX, type)
            }
            return @Make(items, P_LITERAL, type)
        }
        string valueType = ""
        if (Types.Base(target) == "dictionary") {
            valueType = Types.Arg(target, 1)
        }
        array<string> codes = {}
        string key = ""
        string value = ""
        for (Ast.Node entry in node.Children) {
            Ast.Node name = entry.Children[0]
            Ex item = @Fit(entry.Children[1], valueType)
            string written = ""
            key = "string"
            if (name.Kind == Ast.NodeKind::IdentifierExpression and name.Value == "bare") {
                written = @KeyText(name.Name)
            } else {
                Ex index = @Expression(name, "")
                key = index.Type
                written = "[" .: index.Code .: "]"
                if (index.IsText) {
                    written = @KeyText(index.Value)
                }
            }
            if (value == "" or Types.IsFloat(item.Type)) {
                value = item.Type
            }
            push(codes, written .: " = " .: item.Code)
        }
        string type = target
        if (Types.Base(target) != "dictionary") {
            type = "dictionary<" .: key .: "," .: value .: ">"
        }
        if (len(codes) == 0) {
            return @Make("{}", P_LITERAL, type)
        }
        return @Make(@Table(codes), P_LITERAL, type)
    }

    string KeyText(string key) {
        if (Names.IsIdentifier(key)) {
            return key
        }
        return "[" .: Names.Quote(key) .: "]"
    }

    << `{ a, b }`, ou um item por linha quando passa de 100 colunas.
    string Table(array<string> codes) {
        string flat = "{ " .: Text.join(codes, ", ") .: " }"
        if (len(flat) + @Indent * 4 <= 100 or Text.contains(flat, "\n")) {
            return flat
        }
        string out = "{\n"
        for (string code in codes) {
            out = out .: @Tabs() .: "\t" .: code .: ",\n"
        }
        return out .: @Tabs() .: "}"
    }

    << Uma conversão que nunca dá certo: a CL++ para com esse erro.
    Ex Failed(string message, string type) {
        return @Make(@Runtime("fail") .: "(" .: Names.Quote(message) .: ")", P_PREFIX, type)
    }

    Ex Typed(Ast.Node node) {
        string type = @Qualify(node.TypeName, @Unit)
        Ex value = @Expression(node.Children[0], type)
        Ast.Node inner = node.Children[0]
        bool negative = inner.Kind == Ast.NodeKind::UnaryExpression and inner.Name == "-"
        if (negative) {
            inner = inner.Children[0]
        }
        if (Types.IsSized(type) and inner.Kind == Ast.NodeKind::LiteralExpression and Text.isNumber(inner.Value)) {
            float written = Text.toNumber(inner.Value)
            if (negative) {
                written = -written
            }
            if (type == "f16" and (written > 65504 or written < -65504)) {
                return @Failed(value.Code .: " does not fit in f16 (largest is 65504)", type)
            }
            if (Types.IsInt(type) and (written < Types.Lowest(type) or written > Types.Highest(type))) {
                return @Failed(value.Code .: " does not fit in " .: type .: " (range " .: Types.Lowest(type) .: " .. " .: Types.Highest(type) .: ")", type)
            }
        }
        if (type == "string" and Types.IsNumeric(value.Type)) {
            return @Failed("expected string, got number", type)
        }
        if (Types.IsInt(type)) {
            if (Types.IsFloat(value.Type) or not Types.IsNumeric(value.Type)) {
                return @Make(@Runtime("whole") .: "(" .: value.Code .: ")", P_PREFIX, type)
            }
            Ex kept = @Convert(value, type)
            return Ex { Code = kept.Code, Prec = kept.Prec, Type = type, Positive = value.Positive or Types.IsUnsigned(type) }
        }
        if (Types.IsSized(type)) {
            return @Convert(value, type)
        }
        if (Types.IsFloat(type) or type == value.Type or type == "") {
            return Ex { Code = value.Code, Prec = value.Prec, Type = type, Positive = value.Positive }
        }
        if (type == "string") {
            return @TextOf(value, false)
        }
        return @Make(@Wrap(value, P_LITERAL) .: " :: " .: @TypeText(type), P_CAST, type)
    }

    << Um teste de `:is<T>` sobre um valor já escrito.
    Ex TypeTest(Ex value, string type) {
        string code = value.Code
        if (Types.IsOptional(type)) {
            Ex none = @Make(@Wrap(value, P_COMPARE + 1) .: " == nil", P_COMPARE, "bool")
            return @Logical("or", none, @TypeTest(Ex { Code = code, Prec = value.Prec }, Types.Strip(type)))
        }
        if (Types.IsInt(type) and type != "number" and value.Type != type and not Types.IsFloat(value.Type)) {
            return @Make(@Runtime("isInt") .: "(" .: code .: ", " .: Types.Lowest(type) .: ", " .: Types.Highest(type) .: ")", P_PREFIX, "bool")
        }
        if (Types.IsNumeric(value.Type) and Types.IsNumeric(type)) {
            return @Make("" .: (Types.IsInt(value.Type) == Types.IsInt(type)), P_LITERAL, "bool")
        }
        if (Types.IsInt(type)) {
            return @Make(@Runtime("isWhole") .: "(" .: code .: ")", P_PREFIX, "bool")
        }
        string plain = ""
        match (Types.Base(type)) {
            "float" => plain = "number"
            "string" => plain = "string"
            "bool" => plain = "boolean"
            "func" => plain = "function"
            "null" => return @Make(@Wrap(value, P_COMPARE + 1) .: " == nil", P_COMPARE, "bool")
            "array" => {
                string element = Types.Arg(type, 0)
                if (element == "" or element == "any") {
                    return @Make(@Runtime("isArray") .: "(" .: code .: ")", P_PREFIX, "bool")
                }
                Ex test = @TypeTest(@Make("item", P_PREFIX, ""), element)
                return @Make(@Runtime("isArray") .: "(" .: code .: ", function(item: any): boolean return " .: test.Code .: " end)", P_PREFIX, "bool")
            }
            "dictionary" => return @Make(@Runtime("isDictionary") .: "(" .: code .: ")", P_PREFIX, "bool")
            _ => {}
        }
        if (Types.IsFloat(type)) {
            plain = "number"
        }
        if (plain != "") {
            return @Make("type(" .: code .: ") == \"" .: plain .: "\"", P_COMPARE, "bool")
        }
        if (@IsInstance(type)) {
            if (@IsInstance(value.Type) and not Types.IsOptional(value.Type)) {
                return @Make(@Wrap(value, P_PREFIX) .: ":IsA(" .: Names.Quote(@RobloxName(type)) .: ")", P_PREFIX, "bool")
            }
            return @Make(@Runtime("cast") .: "(" .: code .: ", " .: Names.Quote(@RobloxName(type)) .: ") ~= nil", P_COMPARE, "bool")
        }
        if (@RobloxName(type) != "") {
            return @Make("typeof(" .: code .: ") == " .: Names.Quote(@RobloxName(type)), P_COMPARE, "bool")
        }
        string helper = "isDef"
        if (@EnumOf(type) != null) {
            helper = "isEnum"
        }
        return @Make(@Runtime(helper) .: "(" .: code .: ", " .: @Reference(type) .: ")", P_PREFIX, "bool")
    }

    Ex Is(Ast.Node node) {
        Ex value = @Expression(node.Children[0], "")
        optional<Ex> all = null
        for (string written in Text.split(node.TypeName, "|")) {
            Ex test = @TypeTest(value, @Qualify(Text.trim(written), @Unit))
            if (all == null) {
                all = test
            } else {
                all = @Logical("or", all, test)
            }
        }
        Ex result = @Make("false", P_LITERAL, "bool")
        if (all != null) {
            result = all
        }
        if (node.Name == "isnt") {
            return @Make("not " .: @Wrap(result, P_UNARY), P_UNARY, "bool")
        }
        return result
    }

    << ------------------------------------------------------------ objetos

    Ex Construct(Ast.Node node, string wanted) {
        Ast.Node path = node.Children[0]
        string type = @ScopeType(path)
        if (path.TypeName != "") {
            type = @Qualify(path.TypeName, @Unit)
        }
        if (Types.Base(Types.Strip(wanted)) == type) {
            type = Types.Strip(wanted)
        }
        if (@IsTree(node)) {
            return @TreeValue(node, type)
        }
        if (@RobloxName(type) != "") {
            return @CreateInstance(node, type)
        }
        if (@DefOf(type) == null) {
            @Error(node, "'" .: path.Name .: "' não é um def")
            return @Make("nil", P_LITERAL, "")
        }
        array<Ast.Node> fields = {}
        number i = 1
        while (i < len(node.Children)) {
            push(fields, node.Children[i])
            i += 1
        }
        return @Build(node, type, fields)
    }

    << O valor inicial de um tipo, ou "nil".
    string ZeroValue(string type) {
        if (Types.IsNumeric(type)) {
            return "0"
        }
        if (@PackKind(type) != "") {
            return @Packed(type, "")
        }
        match (Types.Base(type)) {
            "string" => return "\"\""
            "bool" => return "false"
            "array", "dictionary" => return "{}"
            _ => {}
        }
        return "nil"
    }

    << O valor não depende da hora em que é calculado: literais, constantes e os
    << tipos de dados da Roblox (Color3.fromRGB, Vector3.zero, Enum.X::Y).
    bool IsPure(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::LiteralExpression => return true
            Ast.NodeKind::ArrayLiteral, Ast.NodeKind::DictionaryLiteral, Ast.NodeKind::TypedCollectionExpression, Ast.NodeKind::ExpressionStatement, Ast.NodeKind::UnaryExpression, Ast.NodeKind::TypedExpression => {
                if (node.TypeName == "postfix") {
                    return false
                }
                for (Ast.Node child in node.Children) {
                    if (not @IsPure(child)) {
                        return false
                    }
                }
                return true
            }
            Ast.NodeKind::BinaryExpression => {
                return node.Name != ".." and @IsPure(node.Children[0]) and @IsPure(node.Children[1])
            }
            Ast.NodeKind::IdentifierExpression => {
                return node.Value == "bare" or (not @IsLocal(node.Name) and find(@Unit.Globals, node.Name) and @IsConstant(@Unit.Globals[node.Name]))
            }
            Ast.NodeKind::MemberExpression => {
                if (node.Name == "[]") {
                    return false
                }
                optional<Frontend.Unit> linked = @LinkOf(node.Children[0])
                if (linked != null) {
                    return find(linked.Globals, node.Name) and linked.Globals[node.Name].IsConst
                }
                return @NativeOf(node.Children[0]) == "math" or @IsDataType(node.Children[0])
            }
            Ast.NodeKind::ScopeExpression => return Text.startsWith(@ScopeType(node.Children[0]), "rbx$Enum.")
            Ast.NodeKind::CallExpression => {
                Ast.Node maker = node.Children[0]
                if (maker.Kind == Ast.NodeKind::MemberExpression and maker.Name != "[]") {
                    maker = maker.Children[0]
                }
                if (not @IsDataType(maker)) {
                    return false
                }
                for (Ast.Node argument in node.Children[1 .. len(node.Children)]) {
                    if (not @IsPure(argument)) {
                        return false
                    }
                }
                return true
            }
            _ => {}
        }
        return false
    }

    << Vector3, Color3, TweenInfo...: não as bibliotecas (task) nem as classes.
    bool IsDataType(Ast.Node node) {
        optional<Api.Class> known = @StaticOf(node)
        return known != null and known.Kind == "type"
    }

    << Um padrão que qualquer arquivo pode escrever: não usa nomes deste.
    bool IsPortable(Ast.Node value, string type) {
        if (value.Kind == Ast.NodeKind::ArrayLiteral) {
            return len(value.Children) == 0 and @DefOf(Types.Strip(type)) == null
        }
        dictionary<string, bool> names = {}
        @CollectNames(value, names)
        for (string name in names) {
            if (find(@Unit.Globals, name) or find(@Unit.Links, name) or find(@Unit.Natives, name)) {
                return false
            }
        }
        return value.Kind == Ast.NodeKind::LiteralExpression or (@RobloxName(type) != "" and @IsPure(value))
    }

    << Algum arquivo do programa muda esta lista `const`?
    bool IsChangedList(Ast.Node node) {
        for (Frontend.Unit unit in @Program.Units) {
            if (unit.Path != @Unit.Path and not node.IsExported) {
                continue
            }
            for (Ast.Node child in unit.Module.Declarations) {
                if (ChangesList(child, node.Name)) {
                    return true
                }
            }
        }
        return false
    }

    << Um `{ ... }` que cria um def do projeto precisa da definição dele, que
    << vem depois das constantes.
    bool IsConstant(Ast.Node node) {
        return node.IsConst and len(node.Children) > 0 and @IsPure(node.Children[0]) and not Text.contains(Text.replace(@Qualify(node.TypeName, @Unit), "rbx$", ""), "$")
    }

    << Um `{ ... }` que cria um def (ou uma lista com alguns) só funciona depois
    << das definições. Uma lista vazia não cria nenhum.
    bool NeedsDef(Ast.Node node, string type) {
        if (not Text.contains(type, "$") or node.Kind == Ast.NodeKind::LiteralExpression) {
            return false
        }
        return len(node.Children) > 0 or (Types.Base(type) != "array" and Types.Base(type) != "dictionary")
    }

    << ------------------------------------------------------------ salvar

    << O Schema<T> das libs: o gerador preenche, porque só ele sabe os campos
    << de T.
    bool IsSchema(string type) {
        optional<Frontend.Unit> unit = @UnitOf(type)
        return unit != null and @NameOf(type) == "Schema"
            and (Text.endsWith(unit.Path, "cluaupp/Schema.clp") or Text.endsWith(unit.Path, "libs/Schema.clp"))
    }

    << A constante que descreve um def: os campos, e como criar um novo.
    string SchemaOf(Ast.Node node, string type) {
        if (find(@Schemas, type)) {
            return @Schemas[type]
        }
        if (find(@Describing, type) >= 0) {
            @Error(node, "não dá para salvar um " .: @NameOf(type) .: " dentro dele mesmo")
            return "nil"
        }
        string owner = @Reference(type)
        if (owner == "") {
            optional<Frontend.Unit> unit = @UnitOf(type)
            if (unit != null) {
                @Error(node, "para salvar um " .: @NameOf(type) .: ", este arquivo precisa do link de " .: unit.Path)
            }
            return "nil"
        }
        push(@Describing, type)
        number indent = @Indent
        @Indent = 1
        array<string> fields = {}
        for (Field field in @Fields(type)) {
            string shape = @SavedAs(node, @NameOf(type) .: "." .: field.Name, field.Type)
            push(fields, "\t\t{ " .: Names.Quote(Names.Member(field.Name)) .: ", " .: shape .: " },")
        }
        @Indent = 2
        string made = @Build(node, type, array<Ast.Node>()).Code
        @Indent = indent
        pop(@Describing)
        string name = @NameOf(type) .: "Schema"
        number copy = 2
        while (@IsTaken(name)) {
            name = @NameOf(type) .: "Schema" .: copy
            copy += 1
        }
        @Schemas[type] = name
        for (string line in array<string>("const " .: name .: " = " .: @Runtime("schema") .: "({", "\tdef = " .: owner .: ",", "\tnew = function(): " .: owner, "\t\treturn " .: made, "\tend,", "\tfields = {")) {
            push(@SchemaLines, line)
        }
        for (string line in fields) {
            push(@SchemaLines, line)
        }
        push(@SchemaLines, "\t},")
        push(@SchemaLines, "})")
        push(@SchemaLines, "")
        return name
    }

    bool IsTaken(string name) {
        for (string type in @Schemas) {
            if (@Schemas[type] == name) {
                return true
            }
        }
        return find(@Unit.Globals, name) or find(@Unit.Functions, name) or find(@Unit.Defs, name)
            or find(@Unit.Enums, name) or find(@Unit.Links, name) or find(@Unit.Aliases, name)
    }

    << Como um campo é salvo; `place` é o nome dele nas mensagens.
    string SavedAs(Ast.Node node, string place, string type) {
        if (Types.IsNumeric(type) or type == "string" or type == "bool" or type == "any") {
            return Names.Quote(type)
        }
        string roblox = @RobloxName(type)
        if (find(array<string>("Vector3", "Vector2", "CFrame", "Color3", "UDim2"), roblox) >= 0 and not Types.IsOptional(type)) {
            return Names.Quote(roblox)
        }
        match (Types.Base(type)) {
            "optional" => return "{ kind = \"optional\", of = " .: @SavedAs(node, place, Types.Arg(type, 0)) .: " }"
            "array" => {
                string element = Types.Arg(type, 0)
                if (Types.IsOptional(element)) {
                    @Error(node, place .: ": uma lista com null no meio não pode ser salva")
                    return "nil"
                }
                string made = "{ kind = \"array\", of = " .: @SavedAs(node, place, element)
                string kind = @PackKind(type)
                if (kind == "record") {
                    made = made .: ", layout = " .: @Reference(element) .: ".__layout"
                } else if (kind != "") {
                    made = made .: ", layout = " .: Names.Quote(kind)
                }
                return made .: " }"
            }
            "dictionary" => {
                string key = Types.Arg(type, 0)
                if (key != "string" and not Types.IsInt(key)) {
                    @Error(node, place .: ": só dá para salvar um dicionário com chave string ou número inteiro")
                    return "nil"
                }
                return "{ kind = \"dictionary\", key = " .: Names.Quote(key) .: ", of = " .: @SavedAs(node, place, Types.Arg(type, 1)) .: " }"
            }
            _ => {}
        }
        if (@DefOf(type) != null) {
            return @SchemaOf(node, type)
        }
        optional<Ast.Node> choice = @EnumOf(type)
        if (choice != null) {
            array<string> variants = {}
            for (Ast.Node member in choice.Children) {
                array<string> fields = {}
                for (Field field in @VariantFields(type, member.Name)) {
                    push(fields, "{ " .: Names.Quote(Names.Member(field.Name)) .: ", " .: @SavedAs(node, place .: "::" .: member.Name, field.Type) .: " }")
                }
                if (len(fields) > 0) {
                    push(variants, Names.Member(member.Name) .: " = { " .: Text.join(fields, ", ") .: " }")
                }
            }
            string enumName = @Reference(type)
            if (enumName == "") {
                @Error(node, place .: ": este arquivo precisa do link de onde está o enum " .: @NameOf(type))
                return "nil"
            }
            if (len(variants) == 0) {
                return "{ kind = \"enum\", enum = " .: enumName .: " }"
            }
            return "{ kind = \"enum\", enum = " .: enumName .: ", fields = { " .: Text.join(variants, ", ") .: " } }"
        }
        @Error(node, place .: " (" .: @Shown(type) .: ") não pode ser salvo")
        return "nil"
    }

    << O valor padrão de um campo. Quando depende do arquivo do def, ele é uma
    << função lá: `Hero.default_Items()`.
    string DefaultOf(Ast.Node node, Field field) {
        if (@IsSchema(field.Type)) {
            return @NewSchema(node, field.Type).Code
        }
        if (len(field.Node.Children) == 0) {
            return @ZeroValue(field.Type)
        }
        if (field.Unit == @Unit.Id) {
            array<dictionary<string, string>> saved = @Scopes
            @Scopes = {}
            string code = @Fit(field.Node.Children[0], field.Type).Code
            @Scopes = saved
            return code
        }
        Frontend.Unit here = @Unit
        array<dictionary<string, string>> saved = @Scopes
        @Unit = @Program.Units[field.Unit]
        @Scopes = {}
        string code = ""
        Ast.Node value = field.Node.Children[0]
        if (@IsPortable(value, field.Type)) {
            code = @Fit(field.Node.Children[0], field.Type).Code
        }
        @Unit = here
        @Scopes = saved
        if (code == "") {
            code = @Reference(field.Owner) .: ".default_" .: field.Name .: "()"
        }
        return code
    }

    Ex NewSchema(Ast.Node node, string type) {
        string saved = Types.Arg(type, 0)
        if (@DefOf(saved) == null) {
            string shown = @Shown(saved)
            if (saved == "") {
                shown = "o tipo não foi dito"
            }
            @Error(node, "só um def pode ser salvo, não " .: shown .: ": escreva o def entre < >")
            return @Make("nil :: any", P_CAST, type)
        }
        return @Make(@SchemaOf(node, saved) .: " :: any", P_CAST, type)
    }

    Ex Build(Ast.Node node, string type, array<Ast.Node> given) {
        if (@IsSchema(type)) {
            return @NewSchema(node, type)
        }
        dictionary<string, string> codes = {}
        array<Field> fields = @Fields(type)
        for (Ast.Node field in given) {
            string wanted = ""
            for (Field known in fields) {
                if (known.Name == field.Name) {
                    wanted = known.Type
                }
            }
            codes[field.Name] = @Fit(field.Children[0], wanted).Code
        }
        array<string> parts = {}
        for (Field field in fields) {
            string code = ""
            if (find(codes, field.Name)) {
                code = codes[field.Name]
            } else {
                code = @DefaultOf(node, field)
            }
            if (code != "nil") {
                push(parts, Names.Member(field.Name) .: " = " .: code)
            }
        }
        string table = "{}"
        if (len(parts) > 0) {
            table = @Table(parts)
        }
        string made = "setmetatable(" .: table .: ", " .: @Reference(type) .: ")"
        optional<Ast.Node> definition = @DefOf(type)
        if (definition != null and definition.IsValue) {
            made = "table.freeze(" .: made .: ")"
        }
        return @Make(made .: " :: any", P_CAST, type)
    }

    << ------------------------------------------------------------ funções

    << Os nomes que o corpo reatribui.
    void CollectMutated(Ast.Node node, dictionary<string, bool> names) {
        bool changes = node.Kind == Ast.NodeKind::Assignment or (node.Kind == Ast.NodeKind::UnaryExpression and node.TypeName == "postfix")
        if (changes and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression) {
            names[node.Children[0].Name] = true
        }
        for (Ast.Node child in node.Children) {
            @CollectMutated(child, names)
        }
    }

    void CollectNames(Ast.Node node, dictionary<string, bool> names) {
        if (node.Kind == Ast.NodeKind::IdentifierExpression and node.Value != "bare") {
            names[node.Name] = true
        }
        << O valor padrão de um campo roda onde o def é criado.
        if (node.Kind == Ast.NodeKind::ObjectConstruction or node.Kind == Ast.NodeKind::VariableDeclaration) {
            string type = node.TypeName
            if (node.Kind == Ast.NodeKind::ObjectConstruction) {
                type = node.Children[0].Name
            }
            names[Types.Base(Types.Strip(type))] = true
        }
        if (node.Kind == Ast.NodeKind::IsExpression or node.Kind == Ast.NodeKind::CatchClause) {
            for (string part in Text.split(node.TypeName, "|")) {
                names[Text.trim(part)] = true
            }
        }
        for (Ast.Node child in node.Children) {
            @CollectNames(child, names)
        }
    }

    << A lambda (o StartToken) que é a única a usar a variável. -1: ninguém usa;
    << -2: mais alguém usa, ou um laço cria a lambda várias vezes.
    number OwnerOf(array<Ast.Node> nodes, number start, string name) {
        number owner = -1
        for (number i in start .. len(nodes)) {
            Ast.Node node = nodes[i]
            dictionary<string, bool> used = {}
            @CollectNames(node, used)
            if (find(used, name)) {
                bool loop = node.Kind == Ast.NodeKind::ForInStatement or node.Kind == Ast.NodeKind::WhileStatement or node.Kind == Ast.NodeKind::DoWhileStatement
                if (owner != -1 or loop or node.Kind == Ast.NodeKind::IdentifierExpression) {
                    return -2
                }
                owner = node.StartToken
                if (node.Kind != Ast.NodeKind::LambdaExpression) {
                    owner = @OwnerOf(node.Children, 0, name)
                }
            }
        }
        return owner
    }

    << `(a: number, b: string): number`, declarando os parâmetros.
    string Signature(Ast.Node node, string self) {
        array<string> params = {}
        if (self != "") {
            push(params, self)
        }
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                string type = @Qualify(child.TypeName, @Unit)
                @Declare(child.Name, type)
                push(params, Names.Local(child.Name) .: ": " .: @TypeText(type))
            }
        }
        string result = "(" .: Text.join(params, ", ") .: ")"
        string type = @Qualify(node.TypeName, @Unit)
        if (type != "void") {
            result = result .: ": " .: @TypeText(type)
        }
        return result
    }

    << O corpo de uma função, com o estado de fora guardado.
    void Body(Ast.Node block, string returns) {
        string savedReturn = @ReturnType
        array<Protection> savedProtections = @Protections
        bool savedModule = @InModuleBody
        @InModuleBody = false
        @ReturnType = returns
        @Protections = {}
        number savedAttempts = @Attempts
        @Attempts = 0
        @Indent += 1
        @Statements(block.Children)
        if (returns != "void" and not @Ends(block)) {
            @Line("return nil :: any")
        }
        @Indent -= 1
        @ReturnType = savedReturn
        @Protections = savedProtections
        @Attempts = savedAttempts
        @InModuleBody = savedModule
    }

    Ex Lambda(Ast.Node node) {
        << As variáveis de fora que mudam vão por cópia, como na CL++.
        dictionary<string, bool> used = {}
        @CollectNames(node, used)
        array<string> copies = {}
        for (string name in used) {
            if (@IsLocal(name) and find(@Mutated, name) and not find(@Owned, name .: ":" .: node.StartToken)) {
                push(copies, name)
            }
        }
        array<string> saved = @Lines
        @Lines = {}
        if (len(copies) > 0) {
            @Indent += 1
        }
        @Open()
        string head = "function" .: @Signature(node, "")
        string returns = @Qualify(node.TypeName, @Unit)
        @Body(node.Children[len(node.Children) - 1], returns)
        array<string> parts = {}
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::Parameter) {
                string type = @Qualify(child.TypeName, @Unit)
                if (type == "") {
                    type = "any"
                }
                push(parts, type)
            }
        }
        if (returns == "") {
            push(parts, "any")
        } else {
            push(parts, returns)
        }
        @Close()
        string body = Text.join(@Lines, "\n")
        @Lines = saved
        string code = head .: " end"
        if (body != "") {
            code = head .: "\n" .: body .: "\n" .: @Tabs() .: "end"
        }
        string type = "func<" .: Text.join(parts, ",") .: ">"
        if (len(copies) == 0) {
            return @Make(code, P_LITERAL, type)
        }
        string out = "(function()\n"
        for (string name in copies) {
            out = out .: @Tabs() .: "local " .: Names.Local(name) .: " = " .: Names.Local(name) .: "\n"
        }
        out = out .: @Tabs() .: "return " .: code .: "\n"
        @Indent -= 1
        return @Make(out .: @Tabs() .: "end)()", P_PREFIX, type)
    }

    Ex Comptime(Ast.Node node, string wanted) {
        array<string> saved = @Lines
        array<dictionary<string, string>> scopes = @Scopes
        number indent = @Indent
        @Lines = {}
        @Scopes = {}
        @Indent = 0
        @SeenReturn = ""
        @Open()
        @Body(node.Children[0], "")
        string body = Text.join(@Lines, "\n")
        string type = @SeenReturn
        @Lines = saved
        @Scopes = scopes
        @Indent = indent
        string name = "_comptime" .: (len(@ComptimeNames) + 1)
        string call = "(function()\n" .: body .: "\nend)()"
        if (Types.Base(type) == "array" or Types.Base(type) == "dictionary") {
            call = @Runtime("deepFreeze") .: "((function()\n" .: body .: "\nend)())"
        }
        push(@ComptimeNames, "local " .: name .: ": " .: @TypeText(type))
        push(@ComptimeLines, name .: " = " .: call)
        return @Make(name, P_PREFIX, type)
    }

    << ------------------------------------------------------------ comandos

    << Sai sempre por return, break, continue ou error?
    bool Ends(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::ReturnStatement, Ast.NodeKind::BreakStatement, Ast.NodeKind::ContinueStatement => return true
            Ast.NodeKind::Block => {
                for (Ast.Node child in node.Children) {
                    if (child.Kind == Ast.NodeKind::DeferStatement) {
                        return false
                    }
                    if (@Ends(child)) {
                        return true
                    }
                }
                return false
            }
            Ast.NodeKind::IfStatement => {
                return len(node.Children) > 2 and @Ends(node.Children[1]) and @Ends(node.Children[2])
            }
            Ast.NodeKind::ExpressionStatement => {
                Ast.Node call = node.Children[0]
                return call.Kind == Ast.NodeKind::CallExpression and call.Children[0].Kind == Ast.NodeKind::IdentifierExpression and call.Children[0].Name == "report"
            }
            Ast.NodeKind::MatchStatement => {
                if (not @IsTotal(node)) {
                    return false
                }
                number i = 1
                while (i < len(node.Children)) {
                    Ast.Node arm = node.Children[i]
                    if (not @Ends(arm.Children[len(arm.Children) - 1])) {
                        return false
                    }
                    i += 1
                }
                return true
            }
            _ => {}
        }
        return false
    }

    << Um bloco; depois de um `defer`, o resto vai para um pcall.
    void Statements(array<Ast.Node> nodes) {
        @Open()
        number i = 0
        while (i < len(nodes)) {
            Ast.Node node = nodes[i]
            if (node.Kind == Ast.NodeKind::DeferStatement) {
                array<Ast.Node> rest = {}
                number j = i + 1
                while (j < len(nodes)) {
                    push(rest, nodes[j])
                    j += 1
                }
                @Defer(node, rest)
                break
            }
            if (node.Kind == Ast.NodeKind::VariableDeclaration and find(@Mutated, node.Name)) {
                number owner = @OwnerOf(nodes, i + 1, node.Name)
                @Owned[node.Name .: ":" .: owner] = true
            }
            @IsTail = i == len(nodes) - 1
            @Statement(node)
            << O que vem depois de um return nunca roda.
            if (@Ends(node)) {
                break
            }
            << `guard (x != null) else { return }`: daqui para baixo x não é null.
            if (node.Kind == Ast.NodeKind::GuardStatement) {
                @Narrow(node.Children[0], true)
            } else if (node.Kind == Ast.NodeKind::IfStatement and len(node.Children) == 2 and @Ends(node.Children[1])) {
                @Narrow(node.Children[0], false)
            }
            i += 1
        }
        @Close()
    }

    void Block(Ast.Node node) {
        @Indent += 1
        if (node.Kind == Ast.NodeKind::Block) {
            @Statements(node.Children)
        } else {
            @Statements({ node })
        }
        @Indent -= 1
    }

    << Dá a uma variável o tipo que a condição provou, no escopo aberto agora.
    void Narrow(Ast.Node node, bool holds) {
        if (node.Kind == Ast.NodeKind::UnaryExpression and (node.Name == "not" or node.Name == "!")) {
            @Narrow(node.Children[0], not holds)
            return
        }
        if (node.Kind == Ast.NodeKind::BinaryExpression and ((node.Name == "and" and holds) or (node.Name == "or" and not holds))) {
            @Narrow(node.Children[0], holds)
            @Narrow(node.Children[1], holds)
            return
        }
        Ast.Node subject = node
        string type = ""
        if (node.Kind == Ast.NodeKind::IsExpression) {
            subject = node.Children[0]
            if ((node.Name == "is") == holds and not Text.contains(node.TypeName, "|")) {
                type = @Qualify(node.TypeName, @Unit)
            }
        } else if (node.Kind == Ast.NodeKind::BinaryExpression and ((node.Name == "!=" and holds) or (node.Name == "==" and not holds))) {
            if (node.Children[1].Kind == Ast.NodeKind::LiteralExpression and node.Children[1].Value == "null") {
                subject = node.Children[0]
            }
        } else if (not holds) {
            return
        }
        if (subject.Kind == Ast.NodeKind::MemberExpression and @PathOf(subject) != "") {
            @Declare(@PathOf(subject), "proved")
        }
        if (subject.Kind != Ast.NodeKind::IdentifierExpression) {
            return
        }
        bool global = find(@Unit.Globals, subject.Name) and not find(@Live, subject.Name) and not find(@Mutated, subject.Name)
        if (not @IsLocal(subject.Name) and not global) {
            return
        }
        string before = @NameType(subject.Name)
        if (type == "") {
            type = Types.Strip(before)
        }
        if (type != before) {
            @Declare(subject.Name, type)
            if (node.Kind == Ast.NodeKind::IsExpression and (@DefOf(type) != null or @IsInstance(type))) {
                << O Luau não entende o Clpp.isDef: o uso leva o tipo junto.
                dictionary<string, string> scope = @Scopes[len(@Scopes) - 1]
                << O Luau já entende x:IsA("Part"); os outros testes, não.
                if (not (@IsInstance(type) and @IsInstance(before) and not Types.IsOptional(before))) {
                    scope["cast:" .: subject.Name] = type
                }
            }
        }
    }

    void Statement(Ast.Node node) {
        number before = @At
        @AtNode(node)
        @StatementLines(node)
        @At = before
    }

    void StatementLines(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::Block => {
                @Line("do")
                @Block(node)
                @Line("end")
            }
            Ast.NodeKind::ExpressionStatement => @Effect(node.Children[0])
            Ast.NodeKind::VariableDeclaration => @Variable(node)
            Ast.NodeKind::ReturnStatement => @Return(node)
            Ast.NodeKind::BreakStatement, Ast.NodeKind::ContinueStatement => @Jump(node)
            Ast.NodeKind::IfStatement => {
                @If(node, "if")
                @Line("end")
            }
            Ast.NodeKind::GuardStatement => {
                @Line("if " .: @Negated(node.Children[0]) .: " then")
                @Block(node.Children[1])
                @Line("end")
            }
            Ast.NodeKind::WhileStatement => {
                @Line("while " .: @Condition(node.Children[0]).Code .: " do")
                @Open()
                @Narrow(node.Children[0], true)
                @Loop(node.Children[1])
                @Close()
                @Line("end")
            }
            Ast.NodeKind::DoWhileStatement => {
                @Line("repeat")
                @Loop(node.Children[0])
                @Line("until " .: @Negated(node.Children[1]))
            }
            Ast.NodeKind::ForInStatement => @ForIn(node)
            Ast.NodeKind::MatchStatement => @Match(node)
            Ast.NodeKind::TryStatement => @Try(node)
            _ => {
                @Error(node, "ainda sem tradução para Luau: " .: node.Kind)
            }
        }
    }

    void Loop(Ast.Node body) {
        if (len(@Protections) > 0) {
            @Protections[len(@Protections) - 1].Loops += 1
        }
        @Block(body)
        if (len(@Protections) > 0) {
            @Protections[len(@Protections) - 1].Loops -= 1
        }
    }

    void If(Ast.Node node, string word) {
        @AtNode(node)
        @Line(word .: " " .: @Condition(node.Children[0]).Code .: " then")
        @Open()
        @Narrow(node.Children[0], true)
        @Block(node.Children[1])
        @Close()
        if (len(node.Children) > 2) {
            Ast.Node other = node.Children[2]
            @Open()
            @Narrow(node.Children[0], false)
            if (other.Kind == Ast.NodeKind::IfStatement) {
                @If(other, "elseif")
            } else {
                @Line("else")
                @Block(other)
            }
            @Close()
        }
    }

    << `for` sobre um intervalo, um array, as chaves de um dicionário, as letras
    << de um texto ou o Items() de um def.
    void ForIn(Ast.Node node) {
        Ast.Node item = node.Children[0]
        Ast.Node source = node.Children[1]
        string name = Names.Local(item.Name)
        string type = @Qualify(item.TypeName, @Unit)
        bool positive = false
        if (source.Kind == Ast.NodeKind::BinaryExpression and source.Name == "..") {
            string from = @Expression(source.Children[0], "number").Code
            @Line("for " .: name .: " = " .: from .: ", " .: @Shifted(source.Children[1], -1) .: " do")
            type = "number"
            Ast.Node start = source.Children[0]
            positive = (start.Value == "0" or @IsPositiveLiteral(start)) and not find(@Mutated, item.Name)
        } else {
            Ex list = @Expression(source, "")
            string plain = Types.Strip(list.Type)
            if (@Member(plain, "Items").Kind == "method") {
                plain = @Member(plain, "Items").Type
                list = @Make(@Wrap(list, P_PREFIX) .: ":Items()", P_PREFIX, plain)
            }
            if (type == "") {
                type = @ElementType(plain)
                if (Types.Base(plain) == "dictionary") {
                    type = Types.Arg(plain, 0)
                }
            }
            if (@IsInstance(plain)) {
                @Error(node, "não dá para percorrer um " .: @RobloxName(plain) .: ": use GetChildren()")
            } else if (@RobloxName(plain) != "" or @DefOf(plain) != null or @EnumOf(plain) != null) {
                @Error(node, "não dá para percorrer um " .: @Shown(plain))
            }
            if (Types.Base(plain) == "dictionary") {
                if (@ForPair(node, type, list)) {
                    return
                }
                @Line("for " .: name .: " in " .: list.Code .: " do")
            } else if (plain == "string") {
                @Line("for _, " .: name .: " in " .: @Runtime("chars") .: "(" .: list.Code .: ") do")
            } else {
                string code = list.Code
                string kind = @PackKind(plain)
                << A CL++ percorre a lista como ela era no começo.
                bool shared = source.Kind != Ast.NodeKind::IdentifierExpression or not @IsLocal(source.Name)
                bool changes = @Resizes(node.Children[2], source) or Resizes.Of(@Program).Changes(source, item.Name, node.Children[2], shared)
                bool simple = source.Kind == Ast.NodeKind::IdentifierExpression and not changes
                if (kind != "" and kind != "record" and simple) {
                    << Direto no buffer, sem chamar um iterador.
                    @Line("for _i = 0, " .: code .: ".count - 1 do")
                    string offset = "_i"
                    if (Types.Bytes(kind) > 1) {
                        offset = "_i * " .: Types.Bytes(kind)
                    }
                    @Indent += 1
                    @Line("const " .: name .: " = buffer.read" .: Types.Access(kind) .: "(" .: code .: ".data, " .: offset .: ")")
                    @Indent -= 1
                    @Open()
                    @Declare(item.Name, type)
                    @Loop(node.Children[2])
                    @Close()
                    @Line("end")
                    return
                }
                if (changes) {
                    code = (kind == "" and not @IsOpen(plain) ? "table.clone" : @Runtime("clone")) .: "(" .: code .: ")"
                }
                if (kind != "") {
                    code = @Wrap(@Make(code, list.Prec, plain), P_PREFIX) .: ":iter()"
                }
                @Line("for _, " .: name .: " in " .: code .: " do")
            }
        }
        @Open()
        @Declare(item.Name, type)
        if (positive) {
            @Scopes[len(@Scopes) - 1]["positive:" .: item.Name] = "sim"
        }
        @Loop(node.Children[2])
        @Close()
        @Line("end")
    }

    << `for (K k in d) { V v = d[k] ... }` é o `for k, v in d do` do Luau.
    bool ForPair(Ast.Node node, string type, Ex map) {
        Ast.Node key = node.Children[0]
        Ast.Node body = node.Children[2]
        if (body.Kind != Ast.NodeKind::Block or len(body.Children) == 0) {
            return false
        }
        Ast.Node first = body.Children[0]
        if (first.Kind != Ast.NodeKind::VariableDeclaration or len(first.Children) == 0 or first.Name == key.Name) {
            return false
        }
        Ast.Node read = first.Children[0]
        if (read.Kind != Ast.NodeKind::MemberExpression or read.Name != "[]" or read.Children[1].Kind != Ast.NodeKind::IdentifierExpression or read.Children[1].Name != key.Name or not SamePlace(read.Children[0], node.Children[1])) {
            return false
        }
        string held = Types.Arg(Types.Strip(map.Type), 1)
        string written = @Qualify(first.TypeName, @Unit)
        if (held == "" or (written != "" and written != held)) {
            return false
        }
        Ast.Node rest = Ast.Node {
            Kind = body.Kind, StartToken = body.StartToken, EndToken = body.EndToken, Children = body.Children[1 .. len(body.Children)]
        }
        string name = "_"
        if (CountName(rest, key.Name) > 0) {
            name = Names.Local(key.Name)
        }
        @Line("for " .: name .: ", " .: Names.Local(first.Name) .: " in " .: map.Code .: " do")
        @Open()
        @Declare(key.Name, type)
        @Declare(first.Name, held)
        @Loop(rest)
        @Close()
        @Line("end")
        return true
    }

    << O laço muda o tamanho da lista que percorre? O push só conta na própria
    << lista: juntar noutra é o uso comum.
    bool Resizes(Ast.Node node, Ast.Node list) {
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression and len(node.Children) > 1) {
            string name = node.Children[0].Name
            if (name == "push") {
                return SamePlace(node.Children[1], list)
            }
            if (name == "pop" or name == "insert" or name == "remove") {
                return Types.Base(Types.Strip(@TypeOf(node.Children[1]))) != "dictionary"
            }
        }
        for (Ast.Node child in node.Children) {
            if (@Resizes(child, list)) {
                return true
            }
        }
        return false
    }

    << Como declarar uma variável: o `const` do Luau também não deixa reatribuir.
    string Word(Ast.Node node) {
        if (node.IsConst) {
            return "const "
        }
        return "local "
    }

    void Variable(Ast.Node node) {
        string type = @Qualify(node.TypeName, @Unit)
        string code = ""
        if (@IsNewInstance(node)) {
            string made = @ScopeType(node.Children[0].Children[0])
            @NewInstance(node.Children[0], @Word(node), Names.Local(node.Name), made)
            @Declare(node.Name, made)
            return
        }
        if (len(node.Children) > 0) {
            Ex raw = @Expression(node.Children[0], type)
            @CheckAssigned(node, "'" .: node.Name .: "'", type, raw.Type)
            Ex value = @Convert(raw, type)
            code = value.Code
            if (type == "") {
                type = value.Type
                << `auto` guarda o tipo, mas não o escreve.
                @Declare(node.Name, type)
                @Line(@Word(node) .: Names.Local(node.Name) .: " = " .: code)
                return
            }
        } else {
            code = @ZeroValue(type)
        }
        @Declare(node.Name, type)
        string annotated = @Word(node) .: Names.Local(node.Name) .: ": " .: @TypeText(type)
        if (code == "nil" and not node.IsConst) {
            if (not Types.IsOptional(type) and type != "") {
                << Sem valor ainda: a CL++ garante que ela recebe um antes do uso.
                @Line(annotated)
                return
            }
        }
        @Line(annotated .: " = " .: code)
    }

    bool IsNewInstance(Ast.Node node) {
        return len(node.Children) > 0 and node.Children[0].Kind == Ast.NodeKind::ObjectConstruction and @RobloxName(@ScopeType(node.Children[0].Children[0])) != ""
    }

    << Uma expressão usada como comando. Uma árvore nela é criada antes, num
    << bloco, para as variáveis dela não sobrarem no resto da função.
    void Effect(Ast.Node node) {
        number tree = @TreeIn(node)
        if (tree < 0) {
            @EffectLine(node)
            return
        }
        bool scoped = not @IsTail
        if (scoped) {
            @Line("do")
            @Indent += 1
        }
        if (@IsTree(node)) {
            @BuildTree(node, @ScopeType(node.Children[0]))
        } else {
            number hoist = @Hoist
            string hoisted = @Hoisted
            @Hoist = tree
            @Hoisted = ""
            @EffectLine(node)
            @Hoist = hoist
            @Hoisted = hoisted
        }
        if (scoped) {
            @Indent -= 1
            @Line("end")
        }
    }

    void EffectLine(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::Assignment) {
            @Assign(node)
            return
        }
        if (node.Kind == Ast.NodeKind::UnaryExpression and node.TypeName == "postfix") {
            @Line(@StepCode(node))
            return
        }
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression and node.Children[0].Name == "unfreeze") {
            << O Luau não descongela: o nome passa a guardar uma cópia.
            Ast.Node place = node.Children[1]
            @Line(@Store(place, @Runtime("clone") .: "(" .: @Expression(place, "").Code .: ")"))
            return
        }
        if (node.Kind == Ast.NodeKind::CallExpression and node.Children[0].Name == "push" and node.Children[0].Kind == Ast.NodeKind::IdentifierExpression and len(node.Children) > 3) {
            << push(lista, a, b): um comando para cada valor.
            for (Ast.Node item in node.Children[2 .. len(node.Children)]) {
                @Effect(Ast.Node {
                    Kind = node.Kind, StartToken = node.StartToken, EndToken = node.EndToken,
                    Children = array<Ast.Node>({ node.Children[0], node.Children[1], item })
                })
            }
            return
        }
        if (node.Kind == Ast.NodeKind::ObjectConstruction and @LooseInstance(node)) {
            return
        }
        Ex value = @Expression(node, "")
        if (@Discarded(node, value)) {
            return
        }
        if (node.Kind == Ast.NodeKind::CallExpression and value.Prec == P_PREFIX and Text.endsWith(value.Code, ")") and not Text.startsWith(value.Code, "(table.find")) {
            @Line(value.Code)
        } else {
            @Line("const _ = " .: value.Code)
        }
    }

    << Um nome que ninguém usa aqui: `part`, `part2`, `part3`...
    string FreeName(string base, dictionary<string, bool> used) {
        string name = base
        number turn = 1
        while (Names.Local(name) != name or @IsLocal(name) or find(used, name) or find(@Loose, name) or find(@Unit.Globals, name) or find(@Unit.Functions, name) or find(@Unit.Links, name) or find(@Unit.Roblox, name) or find(@Unit.Natives, name)) {
            turn += 1
            name = base .: turn
        }
        return name
    }

    << `UICorner { ... }` sozinho: um nome tirado da classe, uma linha por
    << propriedade.
    bool LooseInstance(Ast.Node node) {
        string type = @ScopeType(node.Children[0])
        if (@RobloxName(type) == "") {
            return false
        }
        dictionary<string, bool> used = {}
        @CollectNames(node, used)
        string name = @FreeName(Names.Variable(@RobloxName(type)), used)
        @NewInstance(node, "const ", name, type)
        if (len(@Scopes) == 0) {
            @Loose[name] = true
        }
        @Declare(name, type)
        return true
    }

    << `remove` e `pop` sem usar a resposta: o jeito direto do Luau.
    bool Discarded(Ast.Node node, Ex value) {
        if (@Settings.IsChecked or node.Kind != Ast.NodeKind::CallExpression or node.Children[0].Kind != Ast.NodeKind::IdentifierExpression) {
            return false
        }
        if (Text.startsWith(value.Code, "Clpp.removeKey(")) {
            Ex map = @Expression(node.Children[1], "")
            @Line(@Wrap(map, P_PREFIX) .: "[" .: @Expression(node.Children[2], "").Code .: "] = nil")
            return true
        }
        bool pops = Text.startsWith(value.Code, "Clpp.pop(")
        if (not pops and not Text.startsWith(value.Code, "Clpp.remove(")) {
            return false
        }
        string type = @TypeOf(node.Children[1])
        if (Types.Base(Types.Strip(type)) != "array" or @IsOpen(type) or @PackKind(type) != "") {
            return false
        }
        string list = @Expression(node.Children[1], "").Code
        if (pops) {
            @Line("table.remove(" .: list .: ")")
        } else {
            string at = @Shifted(node.Children[2], 1)
            if (Text.startsWith(at, "(table.find(") and Text.endsWith(at, " or 0)")) {
                at = at[1 .. len(at) - 1]
            }
            @Line("table.remove(" .: list .: ", " .: at .: ")")
        }
        return true
    }

    string StepCode(Ast.Node node) {
        string sign = "+="
        if (node.Name == "--") {
            sign = "-="
        }
        string place = @Expression(node.Children[0], "").Code
        string type = @TypeOf(node.Children[0])
        @CheckOperand(node, sign[0 .. 1], type)
        Ast.Node target = node.Children[0]
        if (target.Name == "[]" and @PackKind(@TypeOf(target.Children[0])) != "") {
            return @Store(target, place .: " " .: sign[0 .. 1] .: " 1")
        }
        place = @PlaceCode(target)
        if (Types.IsSized(type)) {
            return place .: " = " .: @Runtime(type) .: "(" .: place .: " " .: sign[0 .. 1] .: " 1)"
        }
        return place .: " " .: sign .: " 1"
    }

    string PlaceCode(Ast.Node place) {
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name == "[]") {
            return @Place(place)
        }
        return @Expression(place, "").Code
    }

    void Assign(Ast.Node node) {
        Ast.Node place = node.Children[0]
        string type = @TypeOf(place)
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name != "[]") {
            string owner = @TypeOf(place.Children[0])
            if (@RobloxName(owner) != "") {
                @CheckWritable(place, owner)
            }
        }
        if (place.Kind == Ast.NodeKind::IdentifierExpression and find(@Unit.Globals, place.Name) and not @IsLocal(place.Name)) {
            type = @GlobalType(@Unit, place.Name)
        }
        if (place.Kind == Ast.NodeKind::MemberExpression and place.Name == "[]") {
            string owner = @TypeOf(place.Children[0])
            @CheckIndexed(place, owner)
            if (Types.Strip(owner) == "string") {
                @Error(place, "um texto não muda por dentro: monte outro com .:")
            }
        }
        bool packed = place.Name == "[]" and place.Kind == Ast.NodeKind::MemberExpression and @PackKind(@TypeOf(place.Children[0])) != ""
        if (packed) {
            if (node.Name == "=" and @CopyRecord(place, node.Children[1])) {
                return
            }
            << Guardar no buffer já dá a volta: não precisa converter antes.
            Ex value = @Expression(node.Children[1], type)
            if (node.Name != "=") {
                value = @Operate(node.Name[0 .. len(node.Name) - 1], @Expression(place, ""), value, @IsPositiveLiteral(node.Children[1]))
            }
            @Line(@Store(place, value.Code))
            return
        }
        if (node.Name == "=") {
            Ex raw = @Expression(node.Children[1], type)
            if (place.Kind == Ast.NodeKind::MemberExpression and place.Name != "[]" and @RobloxName(@TypeOf(place.Children[0])) != "") {
                @CheckValue(place, @RobloxName(@TypeOf(place.Children[0])) .: "." .: place.Name, type, raw.Type)
            } else {
                @CheckAssigned(place, "'" .: place.Name .: "'", type, raw.Type)
            }
            string code = @Convert(raw, type).Code
            @Line(@Store(place, code))
            return
        }
        string op = node.Name[0 .. len(node.Name) - 1]
        string target = @PlaceCode(place)
        Ex value = @Expression(node.Children[1], type)
        if (op != ".:") {
            @CheckOperand(place, op, type)
            @CheckOperand(place, op, value.Type)
        }
        if (op == ".:") {
            Ex text = @TextOf(value, true)
            if (type == "string") {
                @Line(target .: " ..= " .: text.Code)
                return
            }
        }
        if (Types.IsSized(type)) {
            Ex before = Ex { Code = target, Prec = P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
            @Line(target .: " = " .: @Convert(@Operate(op, before, value, @IsPositiveLiteral(node.Children[1])), type).Code)
            return
        }
        if (op == "+" or op == "-" or op == "*" or (op == "/" and not (Types.IsInt(type) and Types.IsInt(value.Type)))) {
            @Line(target .: " " .: op .: "= " .: value.Code)
            return
        }
        Ex current = Ex { Code = target, Prec = P_PREFIX, Type = type, Positive = Types.IsUnsigned(type) }
        @Line(target .: " = " .: @Operate(op, current, value, @IsPositiveLiteral(node.Children[1])).Code)
    }

    << `nodes[a] = nodes[b]`, de registro para registro: copia os bytes, sem
    << montar o value def no caminho.
    bool CopyRecord(Ast.Node place, Ast.Node value) {
        string type = Types.Strip(@TypeOf(place.Children[0]))
        if (@Settings.IsChecked or @PackKind(type) != "record" or value.Kind != Ast.NodeKind::MemberExpression or value.Name != "[]") {
            return false
        }
        if (Types.Strip(@TypeOf(value.Children[0])) != type or @TypeOf(value) != Types.Arg(type, 0)) {
            return false
        }
        number size = @RecordSize(Types.Arg(type, 0))
        array<string> sides = {}
        for (Ast.Node side in array<Ast.Node>(place, value)) {
            push(sides, @Wrap(@Expression(side.Children[0], ""), P_PREFIX) .: ".data, " .: @Offset(side.Children[1], size, 0))
        }
        @Line("buffer.copy(" .: Text.join(sides, ", ") .: ", " .: size .: ")")
        return true
    }

    << `a = b = 1` ou `f(x = 2)`: a atribuição como valor.
    Ex AssignedValue(Ast.Node node) {
        array<string> saved = @Lines
        @Lines = {}
        @Indent += 1
        @Assign(node)
        Ex place = @Expression(node.Children[0], "")
        string body = Text.join(@Lines, "\n") .: "\n" .: @Tabs() .: "return " .: place.Code .: "\n"
        @Indent -= 1
        @Lines = saved
        return @Make("(function()\n" .: body .: @Tabs() .: "end)()", P_PREFIX, place.Type)
    }

    << ------------------------------------------------------------ saltos

    void Return(Ast.Node node) {
        string code = ""
        if (len(node.Children) > 0) {
            number hoist = @Hoist
            string hoisted = @Hoisted
            @Hoist = @TreeIn(node.Children[0])
            @Hoisted = ""
            Ex value = @Fit(node.Children[0], @ReturnType)
            @Hoist = hoist
            @Hoisted = hoisted
            @CheckAssigned(node, "a resposta", @ReturnType, value.Type)
            code = value.Code
            @SeenReturn = value.Type
        } else if (@ReturnType != "" and not Types.IsOptional(@ReturnType) and find(array<string>("void", "any", "auto", "null"), @ReturnType) < 0) {
            @Error(node, "return precisa de um valor: a função devolve " .: @Shown(@ReturnType))
        }
        if (len(@Protections) > 0) {
            @Protections[len(@Protections) - 1].UsesReturn = true
            if (code == "") {
                @Line("return \"return\"")
            } else {
                @Line("return \"return\", " .: code)
            }
            return
        }
        if (code == "") {
            @Line("return")
        } else {
            @Line("return " .: code)
        }
    }

    void Jump(Ast.Node node) {
        string word = "break"
        if (node.Kind == Ast.NodeKind::ContinueStatement) {
            word = "continue"
        }
        if (len(@Protections) > 0 and @Protections[len(@Protections) - 1].Loops == 0) {
            Protection last = @Protections[len(@Protections) - 1]
            if (word == "break") {
                last.UsesBreak = true
            } else {
                last.UsesContinue = true
            }
            @Line("return \"" .: word .: "\"")
            return
        }
        @Line(word)
    }

    << `local _ok, _result = pcall(function() ... end)`; devolve os saltos que
    << o trecho usou.
    Protection Protect(array<Ast.Node> nodes) {
        Protection protection = Protection {}
        @Attempts += 1
        if (@Attempts > 1) {
            protection.Suffix = "" .: @Attempts
        }
        string mark = protection.Suffix
        push(@Protections, protection)
        array<string> saved = @Lines
        @Lines = {}
        @Indent += 1
        @Statements(nodes)
        bool jumps = protection.UsesReturn or protection.UsesBreak or protection.UsesContinue
        Ast.Node block = Ast.Node { Kind = Ast.NodeKind::Block, Children = nodes }
        if (jumps and not @Ends(block)) {
            @Line("return nil")
        }
        @Indent -= 1
        array<string> body = @Lines
        @Lines = saved
        pop(@Protections)
        string names = "_ok" .: mark .: ", _result" .: mark
        string head = "function()"
        if (protection.UsesReturn and @ReturnType != "void") {
            names = names .: ", _value" .: mark
        }
        if (jumps) {
            head = "function(): ...any"
        }
        @Line("const " .: names .: " = pcall(" .: head)
        for (string line in body) {
            push(@Lines, line)
        }
        @Line("end)")
        return protection
    }

    << Depois do pcall: repete o return, break ou continue do trecho.
    void Replay(Protection protection, bool open) {
        bool started = open
        for (string word in { "return", "break", "continue" }) {
            bool used = protection.UsesReturn
            if (word == "break") {
                used = protection.UsesBreak
            } else if (word == "continue") {
                used = protection.UsesContinue
            }
            if (not used) {
                continue
            }
            if (started) {
                @Line("elseif _result" .: protection.Suffix .: " == \"" .: word .: "\" then")
            } else {
                @Line("if _result" .: protection.Suffix .: " == \"" .: word .: "\" then")
            }
            started = true
            @Indent += 1
            @ReplayWord(word, "_value" .: protection.Suffix)
            @Indent -= 1
        }
        if (started) {
            @Line("end")
        }
    }

    void ReplayWord(string word, string value) {
        if (len(@Protections) > 0) {
            Protection outer = @Protections[len(@Protections) - 1]
            if (word == "return") {
                outer.UsesReturn = true
                if (@ReturnType == "void") {
                    @Line("return \"return\"")
                } else {
                    @Line("return \"return\", " .: value)
                }
                return
            }
            if (outer.Loops == 0) {
                if (word == "break") {
                    outer.UsesBreak = true
                } else {
                    outer.UsesContinue = true
                }
                @Line("return \"" .: word .: "\"")
                return
            }
        }
        if (word == "return" and @ReturnType != "void") {
            @Line("return " .: value)
        } else {
            @Line(word)
        }
    }

    void Defer(Ast.Node node, array<Ast.Node> rest) {
        Protection protection = @Protect(rest)
        Ast.Node body = node.Children[0]
        if (body.Kind == Ast.NodeKind::Block) {
            @Line("do")
            @Block(body)
            @Line("end")
        } else {
            @Statement(body)
        }
        if (@Ends(body)) {
            return
        }
        @Line("if not _ok" .: protection.Suffix .: " then")
        @Indent += 1
        @Line("error(_result" .: protection.Suffix .: ", 0)")
        @Indent -= 1
        @Replay(protection, true)
    }

    void Try(Ast.Node node) {
        << Em um bloco próprio: dois try seguidos não repetem `local _ok`.
        @Line("do")
        @Indent += 1
        Protection protection = @Protect(node.Children[0].Children)
        string caughtValue = "_result" .: protection.Suffix
        @Line("if not _ok" .: protection.Suffix .: " then")
        @Indent += 1
        bool typed = false
        bool caught = false
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node clause = node.Children[i]
            @Open()
            if (clause.TypeName != "" and clause.TypeName != "any") {
                string type = @Qualify(clause.TypeName, @Unit)
                string word = "if "
                if (typed) {
                    word = "elseif "
                }
                @Line(word .: @Runtime("isDef") .: "(" .: caughtValue .: ", " .: @Reference(type) .: ") then")
                @Indent += 1
                if (clause.Name != "") {
                    @Declare(clause.Name, type)
                    @Line("local " .: Names.Local(clause.Name) .: ": " .: @TypeText(type) .: " = " .: caughtValue)
                }
                @Statements(clause.Children[0].Children)
                @Indent -= 1
                typed = true
            } else {
                caught = true
                if (typed) {
                    @Line("else")
                    @Indent += 1
                }
                if (clause.Name != "" and clause.TypeName == "any") {
                    << O erro como ele é: um def continua um def.
                    @Declare(clause.Name, "any")
                    @Line("local " .: Names.Local(clause.Name) .: ": any = " .: caughtValue)
                } else if (clause.Name != "") {
                    @Declare(clause.Name, "string")
                    @Line("local " .: Names.Local(clause.Name) .: " = " .: @Runtime("message") .: "(" .: caughtValue .: ")")
                }
                @Statements(clause.Children[0].Children)
                if (typed) {
                    @Indent -= 1
                }
            }
            @Close()
            i += 1
        }
        if (typed) {
            if (not caught) {
                @Line("else")
                @Indent += 1
                @Line("error(" .: caughtValue .: ", 0)")
                @Indent -= 1
            }
            @Line("end")
        }
        @Indent -= 1
        @Replay(protection, true)
        @Indent -= 1
        @Line("end")
    }

    << ------------------------------------------------------------ match

    array<Field> VariantFields(string type, string name) {
        array<Field> fields = {}
        optional<Ast.Node> node = @EnumOf(type)
        optional<Frontend.Unit> unit = @UnitOf(type)
        if (node != null and unit != null) {
            for (Ast.Node member in node.Children) {
                if (member.Name == name) {
                    for (Ast.Node field in member.Children) {
                        push(fields, Field { Name = field.Name, Type = @Qualify(field.TypeName, unit), Unit = unit.Id, Node = field })
                    }
                }
            }
        }
        return fields
    }

    << Cobre todos os casos: tem `_`, ou todas as variantes do enum.
    bool IsTotal(Ast.Node node) {
        dictionary<string, bool> seen = {}
        string type = ""
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node arm = node.Children[i]
            number p = 0
            while (p < len(arm.Children) - 1) {
                Ast.Node pattern = arm.Children[p]
                if (pattern.Kind == Ast.NodeKind::CallExpression) {
                    pattern = pattern.Children[0]
                }
                if (pattern.Value == "wildcard") {
                    return true
                }
                if (pattern.Kind == Ast.NodeKind::ScopeExpression) {
                    type = @ScopeType(pattern.Children[0])
                    seen[pattern.Name] = true
                }
                p += 1
            }
            i += 1
        }
        optional<Ast.Node> known = @EnumOf(type)
        if (known == null) {
            return false
        }
        for (Ast.Node member in known.Children) {
            if (not find(seen, member.Name)) {
                return false
            }
        }
        return true
    }

    void Match(Ast.Node node) {
        Ex subject = @Expression(node.Children[0], "")
        bool simple = node.Children[0].Kind == Ast.NodeKind::IdentifierExpression or node.Children[0].Kind == Ast.NodeKind::ThisExpression
        << No fim de um bloco, o `_subject` não atrapalha ninguém: sem `do`.
        bool wrapped = not simple and not @IsTail
        if (not simple) {
            if (wrapped) {
                @Line("do")
                @Indent += 1
            }
            string name = @FreeName("_subject", dictionary<string, bool>())
            @Line("const " .: name .: " = " .: subject.Code)
            subject = @Make(name, P_PREFIX, subject.Type)
        }
        bool total = @IsTotal(node)
        bool started = false
        number i = 1
        while (i < len(node.Children)) {
            Ast.Node arm = node.Children[i]
            @AtNode(arm)
            array<string> tests = {}
            bool wildcard = false
            array<string> binds = {}
            @Open()
            if (not simple) {
                << Para um match de dentro escolher outro nome.
                @Declare(subject.Code, subject.Type)
            }
            number p = 0
            while (p < len(arm.Children) - 1) {
                Ast.Node pattern = arm.Children[p]
                Ast.Node scope = pattern
                if (pattern.Kind == Ast.NodeKind::CallExpression) {
                    scope = pattern.Children[0]
                }
                if (pattern.Value == "wildcard") {
                    wildcard = true
                } else if (scope.Kind == Ast.NodeKind::ScopeExpression) {
                    string type = @ScopeType(scope.Children[0])
                    string given = Types.Strip(subject.Type)
                    if (given != "" and given != type and (Text.contains(given, "$") or (Types.IsBuiltIn(given) and given != "any"))) {
                        @Error(scope, "o match é sobre " .: @Shown(given) .: ", não " .: @Shown(type))
                    } else if (@EnumOf(type) != null) {
                        @CheckVariant(scope, type)
                    }
                    if (Text.startsWith(type, "rbx$")) {
                        push(tests, subject.Code .: " == " .: @Variant(scope).Code)
                    } else if (Types.IsOptional(subject.Type)) {
                        push(tests, subject.Code .: " and " .: subject.Code .: ".kind == \"" .: scope.Name .: "\"")
                    } else {
                        push(tests, subject.Code .: ".kind == \"" .: scope.Name .: "\"")
                    }
                    if (pattern.Kind == Ast.NodeKind::CallExpression) {
                        array<Field> fields = @VariantFields(type, scope.Name)
                        number f = 0
                        while (f < len(fields) and f + 1 < len(pattern.Children)) {
                            Ast.Node bound = pattern.Children[f + 1]
                            if (bound.Kind == Ast.NodeKind::IdentifierExpression and bound.Name != "_") {
                                @Declare(bound.Name, fields[f].Type)
                                push(binds, "local " .: Names.Local(bound.Name) .: " = " .: subject.Code .: "." .: Names.Member(fields[f].Name))
                            }
                            f += 1
                        }
                    }
                } else {
                    push(tests, subject.Code .: " == " .: @Wrap(@Expression(pattern, subject.Type), P_COMPARE + 1))
                }
                p += 1
            }
            bool last = wildcard or (total and i == len(node.Children) - 1)
            Ast.Node result = arm.Children[len(arm.Children) - 1]
            if (last and started and result.Kind == Ast.NodeKind::Block and len(result.Children) == 0) {
                << `_ => {}` só diz que o resto não faz nada.
                @Close()
                break
            }
            if (last and started) {
                @Line("else")
            } else if (last) {
                @Line("do")
            } else if (started) {
                @Line("elseif " .: Text.join(tests, " or ") .: " then")
            } else {
                @Line("if " .: Text.join(tests, " or ") .: " then")
            }
            started = true
            @Indent += 1
            for (string bind in binds) {
                @Line(bind)
            }
            @Indent -= 1
            @Block(arm.Children[len(arm.Children) - 1])
            @Close()
            if (last) {
                break
            }
            i += 1
        }
        if (started) {
            @Line("end")
        }
        if (wrapped) {
            @Indent -= 1
            @Line("end")
        }
    }

    << ------------------------------------------------------------ declarações

    void Doc(Ast.Node node) {
        for (Ast.DocTag tag in node.Docs) {
            if (tag.Name == "desc") {
                @Line("-- " .: tag.Value)
            }
        }
        if (node.Attributes != "" and Text.contains(node.Attributes, "deprecated")) {
            @Line("@deprecated")
        }
    }

    string Generics(string params) {
        if (params == "") {
            return ""
        }
        array<string> parts = {}
        for (string part in Text.split(params, ",")) {
            push(parts, Text.trim(part))
        }
        return "<" .: Text.join(parts, ", ") .: ">"
    }

    string Exported(Ast.Node node) {
        if (node.IsExported) {
            return "export type "
        }
        return "type "
    }

    void DefType(Ast.Node node) {
        string type = @Unit.Id .: "$" .: node.Name
        if (node.TypeName != "") {
            type = type .: "<" .: node.TypeName .: ">"
        }
        array<string> operators = @OperatorTypes(type)
        bool typed = len(operators) > 0 and node.TypeName == ""
        if (typed) {
            @Line(@Exported(node) .: Names.Local(node.Name) .: " = typeof(setmetatable(")
            @Indent += 1
            @Line("{} :: {")
        } else {
            @Line(@Exported(node) .: Names.Local(node.Name) .: @Generics(node.TypeName) .: " = {")
        }
        @Indent += 1
        for (Field field in @Fields(type)) {
            string written = @TypeText(field.Type)
            << Um def ou func começa em null até receber um valor.
            if (len(field.Node.Children) == 0 and @ZeroValue(field.Type) == "nil" and not Text.endsWith(written, "?") and written != "any") {
                written = written
            }
            @Line(Names.Member(field.Name) .: ": " .: written .: ",")
        }
        dictionary<string, bool> seen = {}
        string owner = type
        while (owner != "") {
            optional<Ast.Node> definition = @DefOf(owner)
            optional<Frontend.Unit> unit = @UnitOf(owner)
            if (definition == null or unit == null) {
                break
            }
            for (Ast.Node child in definition.Children) {
                if (child.Kind != Ast.NodeKind::FunctionDeclaration or Text.startsWith(child.Name, "__") or find(seen, child.Name)) {
                    continue
                }
                seen[child.Name] = true
                Found found = @Member(owner, child.Name)
                array<string> params = { "self: any" }
                number p = 0
                for (Ast.Node param in child.Children) {
                    if (param.Kind == Ast.NodeKind::Parameter) {
                        push(params, Names.Local(param.Name) .: ": " .: @TypeText(found.Params[p]))
                        p += 1
                    }
                }
                @Line(Names.Member(child.Name) .: ": (" .: Text.join(params, ", ") .: ") -> " .: @TypeText(found.Type) .: ",")
            }
            owner = @BaseDef(owner)
        }
        @Indent -= 1
        if (not typed) {
            @Line("}")
            return
        }
        @Line("},")
        @Line("{} :: {")
        @Indent += 1
        for (string entry in operators) {
            @Line(entry .: ",")
        }
        @Indent -= 1
        @Line("}")
        @Indent -= 1
        @Line("))")
    }

    << `__add: (a: Vec2, b: Vec2) -> Vec2` de cada operador, os da base também.
    array<string> OperatorTypes(string type) {
        array<string> entries = {}
        dictionary<string, bool> seen = {}
        string self = @TypeText(type)
        string owner = type
        while (owner != "") {
            optional<Ast.Node> definition = @DefOf(owner)
            if (definition == null) {
                break
            }
            for (Ast.Node child in definition.Children) {
                if (child.Kind != Ast.NodeKind::FunctionDeclaration or not Text.startsWith(child.Name, "__") or find(seen, child.Name)) {
                    continue
                }
                seen[child.Name] = true
                Found found = @Member(owner, child.Name)
                string params = "a: " .: self
                for (string param in found.Params) {
                    string other = @TypeText(param)
                    if (child.Name == "__lt" or child.Name == "__eq") {
                        << O Luau só compara dois valores do mesmo tipo.
                        other = self
                    }
                    params = params .: ", b: " .: other
                }
                push(entries, @MethodName(child.Name) .: ": (" .: params .: ") -> " .: @TypeText(found.Type))
                if (child.Name == "__lt") {
                    push(entries, "__le: (" .: params .: ") -> boolean")
                }
            }
            owner = @BaseDef(owner)
        }
        return entries
    }

    void EnumType(Ast.Node node) {
        array<string> parts = {}
        string type = @Unit.Id .: "$" .: node.Name
        for (Ast.Node member in node.Children) {
            string part = "{ kind: \"" .: member.Name .: "\""
            for (Field field in @VariantFields(type, member.Name)) {
                part = part .: ", " .: Names.Member(field.Name) .: ": " .: @TypeText(field.Type)
            }
            push(parts, part .: " }")
        }
        if (len(parts) == 1) {
            @Line(@Exported(node) .: Names.Local(node.Name) .: " = " .: parts[0])
            return
        }
        @Line(@Exported(node) .: Names.Local(node.Name) .: " =")
        @Indent += 1
        number i = 0
        for (string part in parts) {
            if (i == 0) {
                @Line(part)
            } else {
                @Line("| " .: part)
            }
            i += 1
        }
        @Indent -= 1
    }

    << O tipo de `def X = ...` (a árvore de tipos escrita em Luau).
    string ShapeText(Ast.Node node) {
        match (node.Kind) {
            Ast.NodeKind::TypeReference => return @TypeText(@Qualify(Types.FromNode(node), @Unit))
            Ast.NodeKind::TypeIntersection => {
                array<string> parts = {}
                for (Ast.Node child in node.Children) {
                    push(parts, @ShapeText(child))
                }
                return Text.join(parts, " & ")
            }
            Ast.NodeKind::ObjectType => {
                array<string> parts = {}
                for (Ast.Node field in node.Children) {
                    if (field.Value == "method") {
                        array<string> params = { "self: any" }
                        number i = 0
                        for (Ast.Node param in field.Children) {
                            if (param.Kind == Ast.NodeKind::Parameter) {
                                push(params, Names.Local(param.Name) .: ": " .: @TypeText(@Qualify(param.TypeName, @Unit)))
                            } else {
                                push(params, @ShapeText(param))
                            }
                            i += 1
                        }
                        if (i == 0) {
                            push(params, "...any")
                        }
                        push(parts, Names.Member(field.Name) .: ": (" .: Text.join(params, ", ") .: ") -> " .: @TypeText(@Qualify(field.TypeName, @Unit)))
                    } else {
                        string written = @TypeText(@Qualify(field.TypeName, @Unit))
                        if (len(field.Children) > 0) {
                            written = @ShapeText(field.Children[0])
                        }
                        push(parts, Names.Member(field.Name) .: ": " .: written)
                    }
                }
                return @Table(parts)
            }
            _ => {}
        }
        return "any"
    }

    << A tabela do enum: uma função por variante com campos, um valor congelado
    << por variante sem campos.
    void Enum(Ast.Node node) {
        string name = Names.Local(node.Name)
        string type = @Unit.Id .: "$" .: node.Name
        @Line("const " .: name .: " = {}")
        @Line(name .: ".__enum = {")
        @Indent += 1
        @Line("name = " .: Names.Quote(node.Name) .: ",")
        for (Ast.Node member in node.Children) {
            array<string> fields = {}
            for (Field field in @VariantFields(type, member.Name)) {
                string shape = @Shape(field.Type)
                string entry = "{ name = " .: Names.Quote(Names.Member(field.Name))
                if (shape != "" and @IsEnumReady(field.Type)) {
                    entry = entry .: ", shape = " .: shape
                } else if (shape != "") {
                    << O próprio enum, ou um mais abaixo, ainda não tem a tabela pronta.
                    push(@LateShapes, name .: ".__enum." .: Names.Member(member.Name) .: "[" .: (len(fields) + 1) .: "].shape = " .: shape)
                }
                push(fields, entry .: " }")
            }
            if (len(fields) == 0) {
                @Line(Names.Member(member.Name) .: " = {} :: { any },")
            } else {
                @Line(Names.Member(member.Name) .: " = { " .: Text.join(fields, ", ") .: " } :: { any },")
            }
        }
        @Indent -= 1
        @Line("}")
        for (Ast.Node member in node.Children) {
            array<Field> fields = @VariantFields(type, member.Name)
            if (len(fields) == 0) {
                @Line(name .: "." .: Names.Member(member.Name) .: " = table.freeze({ kind = " .: Names.Quote(member.Name) .: " } :: any) :: " .: name)
                continue
            }
            array<string> params = {}
            array<string> parts = { "kind = " .: Names.Quote(member.Name) }
            for (Field field in fields) {
                push(params, Names.Local(field.Name) .: ": " .: @TypeText(field.Type))
                push(parts, Names.Member(field.Name) .: " = " .: Names.Local(field.Name))
            }
            @Line("")
            @Line("function " .: name .: "." .: Names.Member(member.Name) .: "(" .: Text.join(params, ", ") .: "): " .: name)
            @Indent += 1
            @Line("return { " .: Text.join(parts, ", ") .: " }")
            @Indent -= 1
            @Line("end")
        }
        push(@ReadyEnums, node.Name)
        @Line("")
    }

    << A tabela do enum que está neste tipo já foi escrita?
    bool IsEnumReady(string type) {
        string plain = Types.Strip(type)
        match (Types.Base(plain)) {
            "array" => return @IsEnumReady(Types.Arg(plain, 0))
            "dictionary" => return @IsEnumReady(Types.Arg(plain, 1))
            _ => {}
        }
        return not Text.startsWith(plain, @Unit.Id .: "$") or @EnumOf(plain) == null or find(@ReadyEnums, @NameOf(plain)) >= 0
    }

    void DefHeader(Ast.Node node) {
        string name = Names.Local(node.Name)
        string base = @BaseDef(@Unit.Id .: "$" .: node.Name)
        @Line("const " .: name .: " = {}")
        @Line(name .: ".__index = " .: name)
        @Line(name .: ".__name = " .: Names.Quote(node.Name))
        if (base != "") {
            string parent = @Reference(base)
            @Line("setmetatable(" .: name .: " :: any, { __index = " .: parent .: " })")
        }
        if (@RecordSize(@Unit.Id .: "$" .: node.Name) > 0) {
            array<string> parts = {}
            for (Field field in @Fields(@Unit.Id .: "$" .: node.Name)) {
                push(parts, "{ " .: Names.Quote(Names.Member(field.Name)) .: ", " .: Names.Quote(@LayoutName(field.Type)) .: " }")
            }
            << Um array deste def mora num buffer, com os campos nesta ordem.
            @Line(name .: ".__layout = " .: @Runtime("layout") .: "(" .: name .: ", " .: @Table(parts) .: ")")
        }
        @Line("")
    }

    string LayoutName(string type) {
        if (Types.IsCompact(type) or type == "bool") {
            return type
        }
        return "f64"
    }

    << O Luau não herda metamétodos: os operadores da base são copiados, depois
    << que ela está pronta.
    void DefOperators(Ast.Node node) {
        string name = Names.Local(node.Name)
        string base = @BaseDef(@Unit.Id .: "$" .: node.Name)
        if (base != "") {
            string parent = @Reference(base)
            array<string> copied = {}
            string owner = base
            while (owner != "") {
                optional<Ast.Node> definition = @DefOf(owner)
                if (definition == null) {
                    break
                }
                for (Ast.Node child in definition.Children) {
                    if (child.Kind == Ast.NodeKind::FunctionDeclaration and Text.startsWith(child.Name, "__") and @OwnMethod(node, child.Name) == false and find(copied, child.Name) < 0) {
                        push(copied, child.Name)
                        string method = @MethodName(child.Name)
                        @Line(name .: "." .: method .: " = (" .: parent .: " :: any)." .: method)
                        if (child.Name == "__lt") {
                            @Line(name .: ".__le = (" .: parent .: " :: any).__le")
                        }
                    }
                }
                owner = @BaseDef(owner)
            }
            if (len(copied) > 0) {
                @Line("")
            }
        }
    }

    << O menos unário tem outro nome no Luau.
    string MethodName(string name) {
        if (name == "__neg") {
            return "__unm"
        }
        return Names.Member(name)
    }

    bool OwnMethod(Ast.Node node, string name) {
        for (Ast.Node child in node.Children) {
            if (child.Name == name and child.Kind == Ast.NodeKind::FunctionDeclaration) {
                return true
            }
        }
        return false
    }

    void DefBody(Ast.Node node) {
        string name = Names.Local(node.Name)
        string type = @Unit.Id .: "$" .: node.Name
        string generics = @Generics(node.TypeName)
        if (node.TypeName != "") {
            type = type .: "<" .: Text.replace(node.TypeName, " ", "") .: ">"
        }
        @ThisType = type
        for (Ast.Node child in node.Children) {
            if (child.Kind == Ast.NodeKind::FieldDeclaration) {
                << Um padrão que só este arquivo sabe calcular.
                string written = @Qualify(child.TypeName, @Unit)
                bool simple = len(child.Children) == 0
                if (not simple) {
                    simple = @IsPortable(child.Children[0], written)
                }
                if (node.IsExported and not simple) {
                    @Line("function " .: name .: ".default_" .: child.Name .: "(): any")
                    @Indent += 1
                    @Line("return " .: @Fit(child.Children[0], written).Code)
                    @Indent -= 1
                    @Line("end")
                    @Line("")
                }
                continue
            }
            if (child.Kind != Ast.NodeKind::FunctionDeclaration) {
                continue
            }
            @AtNode(child)
            @Doc(child)
            @Mutated = dictionary<string, bool>()
            @CollectMutated(child, @Mutated)
            @Open()
            string self = "self: " .: @TypeText(type)
            if (@UsesThis(child)) {
                @Line("function " .: name .: "." .: @MethodName(child.Name) .: generics .: @Signature(child, self))
            } else {
                @Line("function " .: name .: "." .: @MethodName(child.Name) .: generics .: @Signature(child, "_self: " .: @TypeText(type)))
            }
            @Body(child.Children[len(child.Children) - 1], @Qualify(child.TypeName, @Unit))
            @Close()
            @Line("end")
            @Line("")
            if (child.Name == "__lt") {
                @Line("function " .: name .: ".__le" .: generics .: "(a: any, b: any): boolean")
                @Indent += 1
                @Line("return not (b < a)")
                @Indent -= 1
                @Line("end")
                @Line("")
            }
        }
        if (node.IsValue and not @OwnMethod(node, "__eq")) {
            array<string> tests = {}
            for (Field field in @Fields(type)) {
                push(tests, "a." .: Names.Member(field.Name) .: " == b." .: Names.Member(field.Name))
            }
            if (len(tests) == 0) {
                push(tests, "true")
            }
            @Line("function " .: name .: ".__eq(a: any, b: any): boolean")
            @Indent += 1
            @Line("return " .: Text.join(tests, " and "))
            @Indent -= 1
            @Line("end")
            @Line("")
        }
        @ThisType = ""
    }

    bool UsesThis(Ast.Node node) {
        if (node.Kind == Ast.NodeKind::ThisExpression) {
            return true
        }
        for (Ast.Node child in node.Children) {
            if (@UsesThis(child)) {
                return true
            }
        }
        return false
    }

    void Function(Ast.Node node, bool forward) {
        if (node.Extern != "") {
            @Error(node, "funções extern não existem no Roblox")
            return
        }
        @AtNode(node)
        @Doc(node)
        @Mutated = dictionary<string, bool>()
        @CollectMutated(node, @Mutated)
        @Open()
        string word = "const function "
        if (forward) {
            word = "function "
        }
        @Line(word .: @GlobalName(node.Name) .: @Generics(node.Value) .: @Signature(node, ""))
        @Body(node.Children[len(node.Children) - 1], @Qualify(node.TypeName, @Unit))
        @Close()
        @Line("end")
        @Line("")
    }

    void Section(string title, array<string> lines) {
        while (len(lines) > 0 and lines[len(lines) - 1] == "") {
            pop(lines)
        }
        if (len(lines) == 0) {
            return
        }
        push(@Lines, "----- " .: title .: " -----")
        for (string line in lines) {
            push(@Lines, line)
        }
        push(@Lines, "")
    }

    array<string> Take() {
        array<string> taken = @Lines
        @Lines = {}
        return taken
    }

    << ------------------------------------------------------------ arquivo

    string File() {
        array<Ast.Node> main = {}
        dictionary<string, bool> usedByFunctions = {}
        dictionary<string, bool> mutated = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            match (node.Kind) {
                Ast.NodeKind::FunctionDeclaration, Ast.NodeKind::DefDeclaration => @CollectNames(node, usedByFunctions)
                Ast.NodeKind::LinkDeclaration, Ast.NodeKind::TypeDeclaration, Ast.NodeKind::EnumDeclaration => {}
                _ => {
                    push(main, node)
                    @CollectMutated(node, mutated)
                }
            }
            if (node.Kind == Ast.NodeKind::VariableDeclaration and node.IsExported and not node.IsConst) {
                @Live[node.Name] = true
            }
        }

        << Constantes
        for (Ast.Node node in main) {
            if (node.Kind == Ast.NodeKind::VariableDeclaration and @IsConstant(node)) {
                @AtNode(node)
                @Doc(node)
                string type = @Qualify(node.TypeName, @Unit)
                Ex value = @Expression(node.Children[0], type)
                if (Types.Base(type) == "array" or Types.Base(type) == "dictionary") {
                    string made = value.Code
                    if (not @IsChangedList(node)) {
                        made = "table.freeze(" .: made .: ")"
                    }
                    @Line("const " .: @GlobalName(node.Name) .: ": " .: @TypeText(type) .: " = " .: made)
                } else {
                    @Line("const " .: @GlobalName(node.Name) .: " = " .: value.Code)
                }
            }
        }
        array<string> constants = @Take()

        << Tipos
        for (Ast.Node node in @Unit.Module.Declarations) {
            @AtNode(node)
            match (node.Kind) {
                Ast.NodeKind::DefDeclaration => {
                    @DefType(node)
                    @Line("")
                }
                Ast.NodeKind::EnumDeclaration => {
                    @EnumType(node)
                    @Line("")
                }
                Ast.NodeKind::TypeDeclaration => {
                    @Line(@Exported(node) .: Names.Local(node.Name) .: @Generics(node.TypeName) .: " = " .: @ShapeText(node.Children[0]))
                    @Line("")
                }
                _ => {}
            }
        }
        array<string> types = @Take()

        << Variáveis que as funções usam: precisam existir antes delas.
        dictionary<string, bool> declared = {}
        dictionary<string, bool> ready = {}
        for (Ast.Node node in main) {
            if (node.Kind == Ast.NodeKind::VariableDeclaration and not @IsConstant(node) and not find(@Live, node.Name) and find(usedByFunctions, node.Name)) {
                @AtNode(node)
                declared[node.Name] = true
                string type = @GlobalType(@Unit, node.Name)
                string line = "local " .: Names.Local(node.Name) .: ": " .: @TypeText(type)
                << Um valor que não depende de nada já entra aqui.
                string value = ""
                if (len(node.Children) == 0) {
                    value = @ZeroValue(type)
                    if (value == "nil" or Text.contains(value, "(")) {
                        value = ""
                    }
                } else if (@IsPure(node.Children[0]) and not @NeedsDef(node.Children[0], type)) {
                    value = @Convert(@Expression(node.Children[0], type), type).Code
                }
                if (value != "") {
                    ready[node.Name] = true
                    line = line .: " = " .: value
                }
                @Line(line)
            }
        }
        array<string> state = @Take()

        << Definições: enums e defs primeiro, funções na ordem do arquivo.
        if (len(@Live) > 0) {
            @Line("const Module = {}")
            @Line("")
        }
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.Kind == Ast.NodeKind::EnumDeclaration) {
                @AtNode(node)
                @Enum(node)
            }
        }
        if (len(@LateShapes) > 0) {
            for (string line in @LateShapes) {
                @Line(line)
            }
            @Line("")
        }
        array<string> placed = {}
        number missing = 1
        number rounds = 0
        while (missing > 0 and rounds < 64) {
            << A base antes de quem herda, não importa a ordem no arquivo.
            missing = 0
            rounds += 1
            for (Ast.Node node in @Unit.Module.Declarations) {
                if (node.Kind != Ast.NodeKind::DefDeclaration or find(placed, node.Name) >= 0) {
                    continue
                }
                string base = @BaseDef(@Unit.Id .: "$" .: node.Name)
                if (Text.startsWith(base, @Unit.Id .: "$") and find(placed, @NameOf(base)) < 0) {
                    missing += 1
                    continue
                }
                @AtNode(node)
                @DefHeader(node)
                push(placed, node.Name)
            }
        }
        array<string> headers = @Take()
        << Uma função usada antes de aparecer é declarada no começo.
        dictionary<string, bool> forward = {}
        dictionary<string, bool> seen = {}
        dictionary<string, bool> needed = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.Kind != Ast.NodeKind::FunctionDeclaration and node.Kind != Ast.NodeKind::DefDeclaration) {
                continue
            }
            if (node.Kind == Ast.NodeKind::FunctionDeclaration) {
                if (find(needed, node.Name)) {
                    forward[node.Name] = true
                    @Line("local " .: Names.Local(node.Name) .: ": " .: @Generics(node.Value) .: @TypeText(@FunctionType(@Unit, node)))
                }
                seen[node.Name] = true
            }
            dictionary<string, bool> used = {}
            @CollectNames(node, used)
            for (string name in used) {
                if (not find(seen, name)) {
                    needed[name] = true
                }
            }
        }
        if (len(forward) > 0) {
            @Line("")
        }
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.Kind == Ast.NodeKind::DefDeclaration) {
                @DefBody(node)
            } else if (node.Kind == Ast.NodeKind::FunctionDeclaration) {
                @Function(node, find(forward, node.Name))
            }
        }
        for (string name in placed) {
            @DefOperators(@Unit.Defs[name])
        }
        array<string> functions = @Take()

        array<string> contract = @Contract()

        << O código solto.
        @Mutated = mutated
        @ReturnType = "any"
        @InModuleBody = true
        optional<string> result = null
        number returned = 0
        for (Ast.Node node in main) {
            @AtNode(node)
            if (node.Kind == Ast.NodeKind::VariableDeclaration) {
                if (@IsConstant(node) or find(ready, node.Name)) {
                    continue
                }
                string type = @GlobalType(@Unit, node.Name)
                if (@IsNewInstance(node) and not find(@Live, node.Name)) {
                    string made = @ScopeType(node.Children[0].Children[0])
                    if (not find(declared, node.Name)) {
                        @NewInstance(node.Children[0], @Word(node), Names.Local(node.Name), made)
                    } else if (@CheckCreatable(node, made)) {
                        @Line(Names.Local(node.Name) .: " = Instance.new(" .: Names.Quote(@RobloxName(made)) .: ")")
                        @Properties(node.Children[0], Names.Local(node.Name), made)
                    }
                    continue
                }
                if (len(node.Children) > 0 and @IsTree(node.Children[0])) {
                    << Uma variável com export: a árvore fica pronta antes.
                    @Line("do")
                    @Indent += 1
                    string root = @BuildTree(node.Children[0], @ScopeType(node.Children[0].Children[0]))
                    @Line("")
                    @Line(@GlobalName(node.Name) .: " = " .: root)
                    @Indent -= 1
                    @Line("end")
                    continue
                }
                string code = @ZeroValue(type)
                if (len(node.Children) > 0) {
                    Ex value = @Expression(node.Children[0], type)
                    @CheckAssigned(node, "'" .: node.Name .: "'", type, value.Type)
                    code = @Convert(value, type).Code
                }
                string name = @GlobalName(node.Name)
                if (find(declared, node.Name) or find(@Live, node.Name)) {
                    if (code != "nil" or find(@Live, node.Name)) {
                        if (find(@Live, node.Name)) {
                            @Line(name .: " = (" .: code .: ") :: " .: @TypeText(type))
                        } else {
                            @Line(name .: " = " .: code)
                        }
                    }
                } else if (node.IsAuto) {
                    @Line(@Word(node) .: name .: " = " .: code)
                } else if (code == "nil" and not Types.IsOptional(type) and not node.IsConst) {
                    @Line("local " .: name .: ": " .: @TypeText(type))
                } else {
                    @Line(@Word(node) .: name .: ": " .: @TypeText(type) .: " = " .: code)
                }
                continue
            }
            if (node.Kind == Ast.NodeKind::ReturnStatement and len(node.Children) > 0) {
                result = @Returned(node.Children[0])
                returned = @At
                break
            }
            @IsTail = false
            @Statement(node)
        }
        array<string> body = @ComptimeLines
        for (string line in @Take()) {
            push(body, line)
        }
        for (string line in @ComptimeNames) {
            push(state, line)
        }

        array<string> definitions = headers
        for (array<string> part in array<array<string>>(@SchemaLines, functions)) {
            for (string line in part) {
                push(definitions, line)
            }
        }

        << Dependências
        for (string alias in @Unit.Links) {
            string target = "script.Parent." .: alias
            if (find(@Settings.Requires, alias)) {
                target = @Settings.Requires[alias]
            }
            @At = @Unit.LinkLines[alias]
            @Line("const " .: Names.Local(alias) .: " = require(" .: target .: ")")
        }
        << TypeOf também avalia: só conta o que foi mesmo escrito.
        bool used = false
        for (array<string> part in array<array<string>>(constants, types, state, definitions, contract, body)) {
            for (string line in part) {
                if (Text.contains(line, "Clpp.")) {
                    used = true
                }
            }
        }
        optional<string> last = result
        if (last != null and Text.contains(last, "Clpp.")) {
            used = true
        }
        if (used) {
            @At = 0
            @Line("const Clpp = require(" .: @Settings.RuntimePath .: ")")
        }
        string kind = ".clp"
        if (@Unit.Contract != null) {
            kind = ".flare"
            @At = 0
            number last = Text.lastIndexOf(@Settings.RuntimePath, "Clpp")
            @Line("const Flare = require(" .: @Settings.RuntimePath[0 .. last] .: "Flare" .: @Settings.RuntimePath[last + 4 .. len(@Settings.RuntimePath)] .: ")")
        }
        array<string> dependencies = @Take()
        for (string alias in @Unit.Roblox) {
            optional<Api.Class> known = @Api.Get(@Unit.Roblox[alias])
            if (known == null) {
                push(@Errors, @Unit.Path .: ": @roblox." .: @Unit.Roblox[alias] .: " não existe (rode 'cluaupp api' se ainda não rodou)")
            } else if (known.Kind == "lib") {
                push(@Errors, @Unit.Path .: ": @roblox." .: known.Name .: " não é um serviço: " .: Text.upper(known.Name[0 .. 1]) .: known.Name[1 .. len(known.Name)] .: " já pode ser usado sem link")
            } else if (known.Kind == "class") {
                if (not known.IsService) {
                    push(@Errors, @Unit.Path .: ": @roblox." .: known.Name .: " não é um serviço: " .: known.Name .: " já pode ser usado sem link")
                }
                @At = @Unit.LinkLines[alias]
                @Line("const " .: Names.Local(alias) .: " = game:GetService(" .: Names.Quote(known.Name) .: ")")
            }
        }
        if (@JsonService != "" and @UsesJson(array<array<string>>(definitions, body), result)) {
            @At = 0
            @Line("const " .: @JsonService .: " = game:GetService(\"HttpService\")")
        }
        array<string> services = @Take()

        push(@Lines, "--!strict")
        if (@Unit.IsNative) {
            push(@Lines, "--!native")
        }
        string source = @Settings.Source
        if (source == "") {
            source = @Unit.Path
        }
        push(@Lines, "-- Gerado pelo Cluaupp a partir de " .: source .: ". Não edite: edite o " .: kind .: ".")
        push(@Lines, "")
        @Section("Services", services)
        @Section("Dependencies", dependencies)
        @Section("Constants", constants)
        @Section("Types", types)
        @Section("State", state)
        @Section("Definitions", definitions)
        @Section("Contract", contract)
        @Section("Main", body)
        if (not @Unit.IsScript) {
            if (result != null) {
                @At = returned
                @Line("return " .: result)
            } else {
                @Exports()
            }
        }
        while (len(@Lines) > 0 and @Lines[len(@Lines) - 1] == "") {
            pop(@Lines)
        }
        return @Unmark(Text.join(@Lines, "\n")) .: "\n"
    }

    << TypeOf também avalia: só conta o que foi mesmo escrito.
    bool UsesJson(array<array<string>> parts, optional<string> result) {
        string call = @JsonService .: ":JSON"
        for (array<string> part in parts) {
            for (string line in part) {
                if (Text.contains(line, call)) {
                    return true
                }
            }
        }
        return result != null and Text.contains(result, call)
    }

    << A parte de rede de um .flare; vazia nos outros arquivos.
    array<string> Contract() {
        optional<Flare.Contract> contract = @Unit.Contract
        if (contract == null) {
            return array<string>()
        }
        dictionary<string, string> returns = {}
        for (Flare.Message message in contract.Messages) {
            optional<Flare.Shape> shape = message.Returns
            if (shape != null) {
                returns[message.Name] = @TypeText(@Qualify(Text.replace(Flare.TypeText(shape), ", ", ","), @Unit))
            }
        }
        FlareEmit.Output written = FlareEmit.Write(contract, @Api, returns)
        for (string error in written.Errors) {
            push(@Errors, @Unit.Path .: ":" .: error)
        }
        for (FlareEmit.Row row in written.Rows) {
            @At = row.Line
            @Line(row.Text)
        }
        return @Take()
    }

    << Tira as marcas e guarda o mapa. Uma linha sem marca é da de cima.
    string Unmark(string text) {
        array<string> clean = {}
        number at = 0
        for (string line in Text.split(text, "\n")) {
            number mark = Text.indexOf(line, MARK)
            if (mark >= 0) {
                << Com duas marcas, a primeira é do trecho mais de dentro.
                at = Text.toNumber(Text.split(line, MARK)[1])
                push(clean, line[0 .. mark])
            } else {
                if (line == "" or Text.startsWith(line, "--")) {
                    at = 0
                }
                push(clean, line)
            }
            push(@Map, at)
        }
        return Text.join(clean, "\n")
    }

    << `return { ... }` no fim do arquivo, junto com o que tem `export`.
    string Returned(Ast.Node node) {
        @Hoist = @TreeIn(node)
        @Hoisted = ""
        string code = @Expression(node, "").Code
        array<string> names = {}
        for (Ast.Node other in @Unit.Module.Declarations) {
            if (other.IsExported and other.Kind != Ast.NodeKind::TypeDeclaration) {
                push(names, "\t" .: Names.Member(other.Name) .: " = " .: @GlobalName(other.Name) .: ",")
            }
        }
        if (len(names) == 0) {
            return code
        }
        if (node.Kind != Ast.NodeKind::DictionaryLiteral) {
            @Error(node, "um arquivo com export só pode devolver uma tabela { ... }")
            return code
        }
        for (Ast.Node entry in node.Children) {
            push(names, "\t" .: @KeyText(entry.Children[0].Name) .: " = " .: @Expression(entry.Children[1], "").Code .: ",")
        }
        return "{\n" .: Text.join(names, "\n") .: "\n}"
    }

    void Exports() {
        array<string> names = {}
        for (Ast.Node node in @Unit.Module.Declarations) {
            if (node.IsExported and node.Kind != Ast.NodeKind::TypeDeclaration and not find(@Live, node.Name)) {
                push(names, node.Name)
            }
        }
        sort(names)
        if (len(@Live) > 0) {
            for (string name in names) {
                @Line("Module." .: Names.Member(name) .: " = " .: Names.Local(name))
            }
            @Line("return Module")
            return
        }
        if (len(names) == 0) {
            @Line("return {}")
            return
        }
        @Line("return {")
        for (string name in names) {
            push(@Lines, "\t" .: Names.Member(name) .: " = " .: Names.Local(name) .: ",")
        }
        @Line("}")
    }
}

export Output Emit(Frontend.Program program, number id, Api.Model api, Options settings) {
    Emitter emitter = Emitter { Program = program, Api = api, Unit = program.Units[id], Settings = settings }
    emitter.Errors = Declared.Check(program, program.Units[id], api)
    string code = emitter.File()
    return Output { Code = code, Map = emitter.Map, Errors = emitter.Errors }
}
