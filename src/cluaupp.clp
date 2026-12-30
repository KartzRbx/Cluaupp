<<[ Cluaupp: jogos de Roblox em CL++. O ponto de entrada da linha de comando.

    CLUAUPP_HOME diz onde está o Cluaupp (padrão: a pasta atual) e CLPP_STD
    onde está a biblioteca padrão da CL++.
]>>

link @clpp.env as Env
link @clpp.fs as Fs
link @clpp.https as Https
link @clpp.io as Io
link @clpp.process as Process
link @clpp.sys as Sys
link @clpp.text as Text
link @clpp.time as Time
link "./api/generate.clp" as Generate
link "./api/model.clp" as Api
link "./cli/files.clp" as Files
link "./clpp/frontend.clp" as Frontend
link "./emit/emitter.clp" as Emitter
link "./emit/writer.clp" as Writer
link "./target/captures.clp" as Captures
link "./target/rules.clp" as Rules
link "./target/trace.clp" as Trace
link "./target/uses.clp" as Uses
link "./cli/init.clp" as Init
link "./utils/project.clp" as Project

const string VERSION = "2.0.0-dev"
const string DUMP_URL = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Mini-API-Dump.json"

void Usage() {
    post("cluaupp " .: VERSION)
    post("")
    post("  init <nome>                         cria um jogo numa pasta nova")
    post("  build [pasta] [--checked]           gera o Luau do jogo, para o Rojo")
    post("  serve [pasta]                       build, rojo serve, e de novo a cada arquivo salvo")
    post("  trace <erro | arquivo | -> [pasta]  troca as linhas do Luau pelas do .clp")
    post("  check [arquivo ou pasta]            confere o código com as regras do Roblox")
    post("  emit <arquivo> [-o saida.luau]      mostra o Luau de um arquivo")
    post("       [--checked]                    com índices e chaves conferidos")
    post("  api [dump.json]                     baixa a lista de classes da Roblox")
    post("")
}

string Home() {
    if (Env.has("CLUAUPP_HOME")) {
        return Text.replace(Env.get("CLUAUPP_HOME"), "\\", "/") .: "/"
    }
    return ""
}

const array<string> API_FILES = { "api/dump/roblox.api", "api/overrides/types.api" }

<< A lista de classes dentro do jogo: o editor da CL++ lê daqui, porque ele não
<< sabe onde o Cluaupp está instalado.
void ShareApi(string folder) {
    array<string> parts = {}
    for (string file in API_FILES) {
        if (not Fs.exists(Home() .: file)) {
            return
        }
        push(parts, Fs.read(Home() .: file))
    }
    Files.Write(folder .: "/.cluaupp/roblox.api", Text.join(parts, "\n"))
}

const array<string> LIBS = { "DataServiceV2.clp", "Janitor.clp", "Promise.clp", "Schema.clp", "Signal.clp" }

<< As libs entram no jogo como o pacote `cluaupp`: o editor e o build leem as
<< duas da mesma pasta. O clpp.toml é o que diz à CL++ onde os pacotes ficam.
void ShareLibs(string folder) {
    for (string file in LIBS) {
        Files.Write(folder .: "/clpp_packages/cluaupp/" .: file, Text.replace(Fs.read(Home() .: "libs/" .: file), "\r", ""))
    }
    if (not Fs.exists(folder .: "/clpp.toml")) {
        Files.Write(folder .: "/clpp.toml", "[package]\nname = \"jogo\"\n")
        post("criado " .: folder .: "/clpp.toml: é por ele que o jogo acha as libs")
    }
}

<< O índice da Roblox, que `cluaupp api` grava.
Api.Model LoadApi() {
    Api.Model api = Api.Model {}
    if (not Fs.exists(Home() .: "api/dump/roblox.api")) {
        post("cluaupp: falta a lista de classes da Roblox: rode 'cluaupp api' uma vez")
        Process.exit(1)
    }
    for (string file in API_FILES) {
        api.Read(Fs.read(Home() .: file))
    }
    return api
}

<< Os erros de um arquivo e dos que ele liga; os avisos vão para `warnings`.
array<string> Problems(Frontend.Program program, Api.Model api, array<string> warnings) {
    array<string> errors = program.Errors
    if (len(errors) > 0) {
        return errors
    }
    for (Frontend.Unit unit in program.Units) {
        if (unit.IsLuau) {
            continue
        }
        for (string warning in Captures.Check(unit)) {
            push(warnings, warning)
        }
        for (string warning in Uses.Check(unit, api)) {
            push(warnings, warning)
        }
        for (string error in Rules.Check(unit, api)) {
            push(errors, error)
        }
        for (string error in Rules.CheckLinks(program, unit)) {
            push(errors, error)
        }
        Emitter.Output output = Emitter.Emit(program, unit.Id, api, Writer.Options { RuntimePath = "script.Parent.Clpp" })
        for (string error in Rules.Fresh(errors, output.Errors)) {
            push(errors, error)
        }
        for (string warning in output.Warnings) {
            push(warnings, warning)
        }
    }
    return errors
}

<< Não param nada: o jogo roda, mas provavelmente não como quem escreveu queria.
void Warn(array<string> warnings) {
    for (string warning in warnings) {
        post("warning: " .: warning)
    }
}

void Fail(array<string> errors) {
    for (string error in errors) {
        post("error: " .: error)
    }
    post("")
    post(len(errors) .: " erro(s)")
    Process.exit(1)
}

void Build(array<string> given) {
    string folder = "."
    bool isChecked = false
    for (number i in 1 .. len(given)) {
        if (given[i] == "--checked") {
            isChecked = true
        } else if (Text.startsWith(given[i], "-")) {
            post("cluaupp build: opção desconhecida: " .: given[i])
            Process.exit(1)
        } else {
            folder = given[i]
        }
    }
    if (not Project.IsProject(folder)) {
        post("cluaupp build: não há cluaupp.toml em " .: folder .: " (crie um jogo com 'cluaupp init <nome>')")
        Process.exit(1)
    }
    ShareApi(folder)
    ShareLibs(folder)
    Project.Result result = Project.Build(folder, Home() .: "runtime", LoadApi(), isChecked)
    Warn(result.Warnings)
    if (len(result.Errors) > 0) {
        Fail(result.Errors)
    }
    post(result.Total .: " arquivo(s): " .: result.Written .: " gravado(s), " .: result.Removed .: " apagado(s)")
}

<< Um build enquanto o `serve` roda: o erro aparece e ele continua.
void Rebuild(string folder, Api.Model api) {
    try {
        Project.Result result = Project.Build(folder, Home() .: "runtime", api, false)
        Warn(result.Warnings)
        for (string error in result.Errors) {
            post("error: " .: error)
        }
        if (len(result.Errors) > 0) {
            post(len(result.Errors) .: " erro(s): o jogo continua com a versão de antes")
        } else {
            post("pronto: " .: result.Written .: " gravado(s), " .: result.Removed .: " apagado(s)")
        }
    } catch (problem) {
        post("error: " .: problem)
    }
}

<< O Rojo roda ao lado: numa janela própria no Windows, e nos outros sistemas
<< junto deste processo, terminando com ele.
void StartRojo(string folder) {
    if (Sys.os() == "windows") {
        Process.status("cmd", array<string>("/d", "/c", "start", "Rojo serve", "/min", "/d", Files.ForCmd(folder), "cmd", "/k", "rojo", "serve"))
        return
    }
    string script = "cd \"$1\" && { rojo serve & r=$!; while kill -0 \"$2\" 2>/dev/null; do sleep 1; done; kill $r; } >/dev/null 2>&1 &"
    Process.status("sh", array<string>("-c", script, "cluaupp", folder, "" .: Process.pid()))
}

void Serve(array<string> given) {
    string folder = "."
    bool hasRojo = true
    bool once = false
    for (number i in 1 .. len(given)) {
        if (given[i] == "--no-rojo") {
            hasRojo = false
        } else if (given[i] == "--once") {
            << Para os testes: termina depois da primeira mudança.
            once = true
        } else {
            folder = given[i]
        }
    }
    if (not Project.IsProject(folder)) {
        post("cluaupp serve: não há cluaupp.toml em " .: folder)
        Process.exit(1)
    }
    Api.Model api = LoadApi()
    ShareApi(folder)
    ShareLibs(folder)
    string before = Project.Snapshot(folder)
    Rebuild(folder, api)
    if (hasRojo) {
        StartRojo(folder)
    }
    post("olhando os arquivos (Ctrl+C para parar)")
    while (true) {
        Time.sleep(500)
        string now = before
        try {
            now = Project.Snapshot(folder)
        } catch {
            << Um arquivo no meio de ser salvo: fica para a próxima volta.
            continue
        }
        if (now != before) {
            before = now
            Rebuild(folder, api)
            if (once) {
                return
            }
        }
    }
}

void ShowTrace(array<string> given) {
    string folder = "."
    if (len(given) > 2) {
        folder = given[2]
    }
    array<Trace.File> maps = Project.Maps(folder)
    if (len(maps) == 0) {
        post("cluaupp trace: não há build em " .: folder .: " (rode 'cluaupp build' antes)")
        Process.exit(1)
    }
    string text = given[1]
    if (text == "-") {
        text = Io.readAll()
    } else if (not Text.contains(text, "\n") and Fs.exists(text)) {
        text = Fs.read(text)
    }
    for (string line in Text.split(Text.trimEnd(Text.replace(text, "\r", "")), "\n")) {
        Trace.Found found = Trace.Translate(maps, line)
        post(found.Text)
        string file = folder .: "/" .: found.Source
        if (found.Line > 0 and Fs.exists(file)) {
            array<string> code = Text.split(Text.replace(Fs.read(file), "\r", ""), "\n")
            if (found.Line <= len(code)) {
                post("    " .: found.Line .: " | " .: Text.trim(code[found.Line - 1]))
            }
        }
    }
}

void Check(string path) {
    << Num projeto, a pasta de cada arquivo também é conferida.
    if (Project.IsProject(path)) {
        ShareApi(path)
        ShareLibs(path)
        Project.Game game = Project.Open(path, LoadApi(), false)
        Warn(game.Warnings)
        if (len(game.Errors) > 0) {
            Fail(game.Errors)
        }
        post(game.Count .: " arquivo(s) sem erros")
        return
    }
    array<string> files = { path }
    if (not Text.endsWith(path, ".clp") and not Text.endsWith(path, ".flare")) {
        files = Files.Sources(path)
    }
    if (len(files) == 0) {
        post("cluaupp: nenhum .clp em " .: path)
        Process.exit(1)
    }
    Api.Model api = LoadApi()
    dictionary<string, bool> seen = {}
    number total = 0
    for (string file in files) {
        Frontend.Program program = Frontend.Load(file)
        array<string> warnings = {}
        array<string> errors = Problems(program, api, warnings)
        for (string warning in warnings) {
            if (not find(seen, warning)) {
                seen[warning] = true
                post("warning: " .: warning)
            }
        }
        for (string error in errors) {
            << O mesmo arquivo pode ser ligado por vários.
            if (not find(seen, error)) {
                seen[error] = true
                post("error: " .: error)
                total += 1
            }
        }
    }
    if (total > 0) {
        post("")
        post(total .: " erro(s)")
        Process.exit(1)
    }
    post(len(files) .: " arquivo(s) sem erros")
}

void EmitFile(array<string> given) {
    string output = ""
    bool isChecked = false
    number i = 2
    while (i < len(given)) {
        if (given[i] == "-o" and i + 1 < len(given)) {
            output = given[i + 1]
            i += 1
        } else if (given[i] == "--checked") {
            isChecked = true
        } else {
            post("cluaupp emit: opção desconhecida: " .: given[i])
            Process.exit(1)
        }
        i += 1
    }
    Api.Model api = LoadApi()
    Frontend.Program program = Frontend.Load(given[1])
    array<string> errors = Problems(program, api, array<string>())
    if (len(errors) > 0) {
        for (string error in errors) {
            post("error: " .: error)
        }
        Process.exit(1)
    }
    string runtime = "game:GetService(\"ReplicatedStorage\").Clpp"
    string code = Emitter.Emit(program, 0, api, Writer.Options { IsChecked = isChecked, RuntimePath = runtime }).Code
    if (output == "") {
        post(Text.trimEnd(code))
    } else {
        Fs.write(output, code)
        post("gerado " .: output)
    }
}

void UpdateApi(array<string> given) {
    string text = ""
    if (len(given) > 1) {
        text = Fs.read(given[1])
    } else {
        post("baixando a API da Roblox...")
        text = Https.get(DUMP_URL)
    }
    string index = Generate.FromDump(text)
    string file = Home() .: "api/dump/roblox.api"
    Files.Write(file, index)
    post("gerado " .: file .: " (" .: Text.count(index, "class ") .: " classes)")
}

array<string> given = args()
string command = ""
if (len(given) > 0) {
    command = given[0]
}
<< No `trace`, o primeiro pode ser o texto do erro.
for (number i in (command == "trace" ? 2 : 1) .. len(given)) {
    given[i] = Files.Given(given[i])
}
if ((command == "emit" or command == "init" or command == "trace") and len(given) < 2) {
    post("cluaupp " .: command .: ": falta dizer o quê")
    Process.exit(1)
}
match (command) {
    "init" => {
        Init.Create(given[1], Home())
        ShareApi(given[1])
        ShareLibs(given[1])
    }
    "build" => Build(given)
    "serve" => Serve(given)
    "trace" => ShowTrace(given)
    "check" => Check(len(given) > 1 ? given[1] : ".")
    "emit" => EmitFile(given)
    "api" => UpdateApi(given)
    "", "help", "--help" => Usage()
    "version", "--version" => post("cluaupp " .: VERSION)
    _ => {
        post("cluaupp: comando desconhecido '" .: command .: "'")
        Usage()
        Process.exit(1)
    }
}
