<<[ Cluaupp: jogos de Roblox em CL++. O ponto de entrada da linha de comando.

    CLUAUPP_HOME diz onde está o Cluaupp (padrão: a pasta atual) e CLPP_STD
    onde está a biblioteca padrão da CL++.
]>>

link @clpp.env as Env
link @clpp.fs as Fs
link @clpp.https as Https
link @clpp.process as Process
link @clpp.text as Text
link "./api/generate.clp" as Generate
link "./api/model.clp" as Api
link "./cli/files.clp" as Files
link "./clpp/frontend.clp" as Frontend
link "./emit/emitter.clp" as Emitter
link "./target/rules.clp" as Rules

const string VERSION = "2.0.0-dev"
const string DUMP_URL = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Mini-API-Dump.json"

void Usage() {
    post("cluaupp " .: VERSION)
    post("")
    post("  check <arquivo ou pasta>            confere o código com as regras do Roblox")
    post("  emit <arquivo> [-o saida.luau]      mostra o Luau de um arquivo")
    post("       [--checked]                    com índices e chaves conferidos")
    post("  api [dump.json]                     baixa a lista de classes da Roblox")
    post("")
    post("em breve: init, build e serve (docs/fatias.md)")
}

string Home() {
    if (Env.has("CLUAUPP_HOME")) {
        return Text.replace(Env.get("CLUAUPP_HOME"), "\\", "/") .: "/"
    }
    return ""
}

<< O índice da Roblox, que `cluaupp api` grava.
Api.Model LoadApi() {
    Api.Model api = Api.Model {}
    if (not Fs.exists(Home() .: "api/dump/roblox.api")) {
        post("cluaupp: falta a lista de classes da Roblox: rode 'cluaupp api' uma vez")
        Process.exit(1)
    }
    for (string file in array<string>("api/dump/roblox.api", "api/overrides/types.api")) {
        api.Read(Fs.read(Home() .: file))
    }
    return api
}

<< Os erros de um arquivo e dos que ele liga.
array<string> Problems(Frontend.Program program, Api.Model api) {
    array<string> errors = program.Errors
    if (len(errors) > 0) {
        return errors
    }
    for (Frontend.Unit unit in program.Units) {
        for (string error in Rules.Check(unit)) {
            push(errors, error)
        }
        Emitter.Output output = Emitter.Emit(program, unit.Id, api, Emitter.Options { RuntimePath = "script.Parent.Clpp" })
        for (string error in output.Errors) {
            push(errors, error)
        }
    }
    return errors
}

void Check(string path) {
    array<string> files = { path }
    if (not Text.endsWith(path, ".clp")) {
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
        for (string error in Problems(Frontend.Load(file), api)) {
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
    array<string> errors = Problems(program, api)
    if (len(errors) > 0) {
        for (string error in errors) {
            post("error: " .: error)
        }
        Process.exit(1)
    }
    string runtime = "game:GetService(\"ReplicatedStorage\").Clpp"
    string code = Emitter.Emit(program, 0, api, Emitter.Options { IsChecked = isChecked, RuntimePath = runtime }).Code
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
    Fs.write(file, index)
    post("gerado " .: file .: " (" .: Text.count(index, "class ") .: " classes)")
}

array<string> given = args()
string command = ""
if (len(given) > 0) {
    command = given[0]
}
if ((command == "check" or command == "emit") and len(given) < 2) {
    post("cluaupp " .: command .: ": falta o caminho")
    Process.exit(1)
}
match (command) {
    "check" => Check(given[1])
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
