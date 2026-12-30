<< O que todas as camadas do emissor usam: escrever linhas, os escopos e o Ex.
!as Writer

link @clpp.text as Text
link "pkg:clpp/ast/ast.clp" as Ast
link "../clpp/frontend.clp" as Frontend
link "../api/model.clp" as Api
link "./types.clp" as Types
link "./layout.clp" as Layout

<< Precedência no Luau, da mais fraca para a mais forte.
export const number P_IF = 0
export const number P_OR = 1
export const number P_AND = 2
export const number P_COMPARE = 3
export const number P_CONCAT = 4
export const number P_ADD = 5
export const number P_MUL = 6
export const number P_UNARY = 7
export const number P_CAST = 8
<< Literais: valem em qualquer conta, mas pedem parênteses antes de `.` ou `(`.
export const number P_LITERAL = 9
export const number P_PREFIX = 10

export def Ex {
    string Code
    number Prec
    string Type
    << Um texto escrito no código: o valor, para juntar com os vizinhos.
    bool IsText
    string Value
    << Nunca negativo: pode usar `//` e `%` do Luau direto.
    bool Positive
    << O maior tamanho possível, com ou sem sinal: `x % 48` nunca passa de 47.
    << 0: não se sabe.
    number Limit
    << Uma propriedade da Roblox que pode ser nil (Parent), sem um teste antes.
    bool MayBeNull
    << Uma conta de inteiros que no Luau pode dar -0 (`-x`, `a * b`): o texto dela
    << soma 0.
    bool HasZeroSign
    << O texto do valor, quando o tipo não basta: em `Math.min(1, x)` a CL++
    << escreve 1 ou 2.5, conforme quem ganhou.
    string Text
}

export def Field {
    string Name
    string Type
    << O arquivo onde o def do campo foi declarado.
    number Unit
    string Owner
    Ast.Node Node
}

export def Found {
    << O que o método devolve como foi escrito: `array<T>`, sem trocar o T.
    string Written
    << "field", "method" ou "".
    string Kind
    string Type
    array<string> Params
    << Cada jeito de chamar um método da Roblox, como o índice escreve.
    array<string> Forms
}

<< Um trecho dentro de um pcall: `return`, `break` e `continue` saem por sinais.
export def Protection {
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
export const array<string> TASKS = { "cancel", "delay", "spawn", "wait" }

<< As funções da CL++ que não precisam de link.
export const array<string> BUILT_INS = {
    "assert", "assertEqual", "find", "freeze", "insert", "isfreeze", "len", "pop", "post", "push", "remove", "report", "sort",
    "unfreeze", "warn"
}

<< Os tipos de dado da Roblox que um atributo guarda.
export const array<string> ATTRIBUTES = {
    "BrickColor", "CFrame", "Color3", "ColorSequence", "Font", "NumberRange", "NumberSequence", "Rect", "UDim", "UDim2",
    "Vector2", "Vector3"
}

<< O que separa uma linha gerada do número da linha do .clp de onde ela veio.
<< Só existe durante a geração: um texto com \0 sai escrito como \000.
export const string MARK = "\0"

<< Até quantas instâncias uma árvore fica num bloco só.
export const number MAX_FLAT = 100


<< Um valor que a CL++ não conhece: o que se lê dele também não.
export bool IsAny(string type) {
    return Types.Strip(type) == "any"
}

<< Quantas vezes um nome é usado dentro de um trecho.
export number CountName(Ast.Node node, string name) {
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
export bool ChangesList(Ast.Node node, string name) {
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
export bool SamePlace(Ast.Node a, Ast.Node b) {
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

export abstract def Writer {
    Frontend.Program Program
    Frontend.Unit Unit
    Options Settings
    Api.Model Api
    array<string> Errors
    array<string> Warnings
    array<string> Lines
    number Indent
    << Variáveis locais e seus tipos, a mais interna por último.
    array<dictionary<string, string>> Scopes
    << Variáveis reatribuídas na função atual: uma lambda leva uma cópia.
    dictionary<string, bool> Mutated
    << Os match já escritos, pelo começo: true quando cobre todos os casos.
    dictionary<number, bool> Totals
    << `arquivo:token` de cada `Hero ada = { ... }`, e os campos que o resto do
    << bloco preenche.
    dictionary<string, dictionary<string, bool>> Filled
    << `nome:token` das lambdas que são as únicas a usar a variável: sem cópia.
    dictionary<string, bool> Owned
    << Nomes criados para instâncias soltas no código do arquivo.
    dictionary<string, bool> Loose
    << Os nomes que a função atual declara (e quantas vezes) e usa, e quantas
    << variáveis ainda cabem nela.
    dictionary<string, number> Declared
    dictionary<string, string> DeclaredTypes
    dictionary<string, bool> Mentioned
    number Room
    << Os campos (`cellX`) que a última análise de splits.clp viu.
    dictionary<string, bool> Touched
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

    void Warn(Ast.Node node, string message) {
        string entry = @Unit.Path .: ":" .: Frontend.LineOf(@Unit, node) .: ": " .: message
        if (find(@Warnings, entry) < 0) {
            push(@Warnings, entry)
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
        scope["zero:" .: name] = ""
        scope["split:" .: name] = ""
        scope["code:" .: name] = ""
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
}
