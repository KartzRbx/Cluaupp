<<[ Um jogo: o cluaupp.toml, os .clp e o lugar de cada um no Roblox.

    `Open` lê e confere tudo; `Build` grava o Luau em `output`.
]>>
!as Project

link @clpp.crypto as Crypto
link @clpp.encoding as Encoding
link @clpp.fs as Fs
link @clpp.text as Text
link "../api/model.clp" as Api
link "../cli/files.clp" as Files
link "../clpp/frontend.clp" as Frontend
link "../emit/emitter.clp" as Emitter
link "../emit/writer.clp" as Writer
link "../target/captures.clp" as Captures
link "../target/rules.clp" as Rules
link "../target/uses.clp" as Uses
link "./rojo.clp" as Rojo
link "../target/trace.clp" as Trace

const string CONFIG = "cluaupp.toml"
const string ROJO = "default.project.json"
<< O módulo Clpp e o que vem de fora do projeto (pacotes, biblioteca padrão).
const string INCLUDE = "include"
<< A lista do que o último build gravou, para apagar o que sobrar.
const string LIST = ".cluaupp"
const string MAP = ".trace"

export def Game {
    << "" ou "pasta/".
    string Root
    string Source
    string Output
    Frontend.Program Program
    << Id do arquivo -> arquivo gerado e lugar no jogo.
    dictionary<number, string> Outputs
    dictionary<number, Rojo.Spot> Spots
    << Id do arquivo -> o Luau.
    dictionary<number, string> Code
    array<string> Errors
    array<string> Warnings
    << O mapa de cada arquivo, para o `cluaupp trace`.
    array<Trace.File> Maps
    number Count
}

export def Result {
    array<string> Errors
    array<string> Warnings
    number Written
    number Removed
    number Total
}

export bool IsProject(string folder) {
    return Fs.exists(folder .: "/" .: CONFIG)
}

string Setting(dictionary<string, any> config, string name, string fallback) {
    if (find(config, name)) {
        any value = config[name]
        if (value:is<string>) {
            return Frontend.Normalize(value)
        }
        report(CONFIG .: ": " .: name .: " precisa ser um texto")
    }
    return fallback
}

bool IsInSource(Game game, Frontend.Unit unit) {
    return Text.startsWith(unit.Path, game.Root .: game.Source .: "/")
}

<< O arquivo gerado de um .clp, a partir da raiz do projeto.
string OutputOf(Game game, Frontend.Unit unit) {
    if (unit.IsLuau) {
        return game.Output .: unit.Path[len(game.Root .: game.Source) .. len(unit.Path)]
    }
    string ending = ".luau"
    if (unit.IsScript) {
        ending = "." .: unit.Mode .: ".luau"
    }
    string base = game.Root .: game.Source .: "/"
    if (not Text.startsWith(unit.Path, base)) {
        return game.Output .: "/" .: INCLUDE .: "/" .: unit.Name .: ending
    }
    string folder = Frontend.Folder(unit.Path[len(base) .. len(unit.Path)])
    if (folder != "") {
        folder = folder .: "/"
    }
    return game.Output .: "/" .: folder .: unit.Name .: ending
}

<< Um módulo Luau de fora da pasta source (os Packages do Wally) não é copiado:
<< o próprio default.project.json diz onde ele está no jogo.
void PlacePackage(Game game, Frontend.Unit unit, array<Rojo.Mount> mounts) {
    string file = unit.Path
    if (game.Root != "" and Text.startsWith(file, game.Root)) {
        file = file[len(game.Root) .. len(file)]
    }
    optional<Rojo.Spot> spot = Rojo.Locate(mounts, file)
    if (spot != null) {
        game.Spots[unit.Id] = spot
        if (not unit.IsScript) {
            unit.Side = Rojo.SideOf(spot)
        }
    }
}

<< Põe cada arquivo no lugar e confere se ele pode estar ali.
void Arrange(Game game, array<Rojo.Mount> mounts) {
    dictionary<string, string> taken = { [Text.lower(game.Output .: "/" .: INCLUDE .: "/Clpp.luau")] = "o módulo Clpp",
        [Text.lower(game.Output .: "/" .: INCLUDE .: "/Flare.luau")] = "o módulo Flare" }
    for (Frontend.Unit unit in game.Program.Units) {
        if (unit.IsLuau and not IsInSource(game, unit)) {
            PlacePackage(game, unit, mounts)
            continue
        }
        string file = OutputOf(game, unit)
        game.Outputs[unit.Id] = file
        << `Main.server.luau` e `Main.luau` teriam o mesmo nome no jogo.
        string key = Text.lower(Frontend.Folder(file) .: "/" .: unit.Name .: ".luau")
        if (unit.IsLuau and Rojo.InstanceName(file[Text.lastIndexOf(file, "/") + 1 .. len(file)]) == "init") {
            key = Text.lower(Frontend.Folder(file) .: ".luau")
        }
        if (find(taken, key)) {
            push(game.Errors, unit.Path .: ": o nome '" .: unit.Name .: "' já é de " .: taken[key] .: " na mesma pasta")
        }
        taken[key] = unit.Path
        if (Text.lower(unit.Name) == "init" and not unit.IsLuau) {
            push(game.Errors, unit.Path .: ": 'init' vira a própria pasta no Rojo: use outro nome")
        }
        optional<Rojo.Spot> spot = Rojo.Locate(mounts, file)
        if (spot == null) {
            push(game.Errors, unit.Path .: ": " .: Frontend.Folder(file) .: " não está em nenhum $path do " .: ROJO)
            continue
        }
        game.Spots[unit.Id] = spot
        if (not Text.startsWith(unit.Path, game.Root .: game.Source .: "/")) {
            << Um pacote fica com os outros em include; se ele é !server, só o
            << servidor pode ligar, e o cliente nunca chega a rodar.
            continue
        }
        string side = Rojo.SideOf(spot)
        if (unit.IsLuau) {
            << Um script de outra pessoa fica onde ela pôs.
            if (not unit.IsScript) {
                unit.Side = side
            }
            continue
        }
        string service = spot.Place[0]
        if (unit.Contract != null and side != "shared") {
            push(game.Errors, unit.Path .: ": um contrato precisa ficar onde os dois lados veem (ReplicatedStorage), não em " .: service)
        }
        if (unit.Side != "shared" and side != "shared" and unit.Side != side) {
            push(game.Errors, unit.Path .: ": um !" .: unit.Mode .: " não pode ficar em " .: service)
        } else if (unit.Side == "server" and side == "shared" and not (unit.IsScript and service == "Workspace")) {
            push(game.Errors, unit.Path .: ": um !server não pode ficar em " .: service .: ": o cliente recebe uma cópia")
        } else if (unit.IsScript and not Rojo.Runs(spot, unit.Mode)) {
            push(game.Errors, unit.Path .: ": um !" .: unit.Mode .: " sem export não roda em " .: service)
        }
        if (unit.Side == "shared") {
            unit.Side = side
        }
    }
}

<< O Roblox recusa módulos que se ligam em círculo.
void Circles(Game game, Frontend.Unit unit, dictionary<number, number> state, array<string> trail) {
    state[unit.Id] = 1
    push(trail, unit.Path)
    for (string alias in unit.Links) {
        Frontend.Unit target = game.Program.Units[unit.Links[alias]]
        if (not find(state, target.Id)) {
            Circles(game, target, state, trail)
        } else if (state[target.Id] == 1) {
            array<string> circle = {}
            for (number i in find(trail, target.Path) .. len(trail)) {
                push(circle, trail[i])
            }
            push(circle, target.Path)
            push(game.Errors, unit.Path .: ": os arquivos se ligam em círculo: " .: Text.join(circle, " -> "))
        }
    }
    pop(trail)
    state[unit.Id] = 2
}

void Translate(Game game, Rojo.Spot runtime, Api.Model api, bool isChecked) {
    for (Frontend.Unit unit in game.Program.Units) {
        for (string warning in Captures.Check(unit)) {
            push(game.Warnings, warning)
        }
        for (string warning in Uses.Check(unit, api)) {
            push(game.Warnings, warning)
        }
        for (string error in Rules.Check(unit, api)) {
            push(game.Errors, error)
        }
        for (string error in Rules.CheckLinks(game.Program, unit)) {
            push(game.Errors, error)
        }
        if (not find(game.Spots, unit.Id)) {
            continue
        }
        if (unit.IsLuau) {
            game.Code[unit.Id] = unit.Source
            continue
        }
        string shown = unit.Path
        if (game.Root != "" and Text.startsWith(shown, game.Root)) {
            shown = shown[len(game.Root) .. len(shown)]
        } else if (Text.contains(shown, ":") or Text.startsWith(shown, "/")) {
            << O caminho desta máquina não vai para o jogo.
            shown = shown[Text.lastIndexOf(shown, "/") + 1 .. len(shown)]
        }
        Writer.Options settings = Writer.Options {
            IsChecked = isChecked, RuntimePath = Rojo.PathTo(game.Spots[unit.Id], runtime), Source = shown
        }
        for (string alias in unit.Links) {
            number id = unit.Links[alias]
            if (not find(game.Spots, id)) {
                Frontend.Unit target = game.Program.Units[id]
                if (target.IsLuau and not IsInSource(game, target)) {
                    push(game.Errors, unit.Path .: ":" .: unit.LinkLines[alias] .: ": " .: target.Path .: " não está em nenhum $path do " .: ROJO)
                }
                continue
            }
            string path = Rojo.PathTo(game.Spots[unit.Id], game.Spots[id])
            if (path == "") {
                push(game.Errors, unit.Path .: ":" .: unit.LinkLines[alias] .: ": não dá para chegar a " .: game.Program.Units[id].Path .: " daqui: o jogo copia os dois para lugares diferentes")
            }
            settings.Requires[alias] = path
        }
        Emitter.Output output = Emitter.Emit(game.Program, unit.Id, api, settings)
        for (string error in Rules.Fresh(game.Errors, output.Errors)) {
            push(game.Errors, error)
        }
        for (string warning in output.Warnings) {
            push(game.Warnings, warning)
        }
        game.Code[unit.Id] = output.Code
        push(game.Maps, Trace.File { Place = game.Spots[unit.Id].Place, Source = shown, Lines = output.Map })
    }
}

export Game Open(string folder, Api.Model api, bool isChecked) {
    string root = Frontend.Normalize(folder)
    if (root != "") {
        root = root .: "/"
    }
    Game game = Game { Root = root, Program = Frontend.Program {} }
    dictionary<string, any> config = Encoding.toml(Fs.read(root .: CONFIG))
    game.Source = Setting(config, "source", "src")
    game.Output = Setting(config, "output", "out")
    if (game.Output == "" or Text.startsWith(game.Output, "..") or Text.startsWith(game.Output, "/") or Text.contains(game.Output, ":")) {
        push(game.Errors, CONFIG .: ": output precisa ser uma pasta dentro do projeto")
        return game
    }
    if (not Fs.exists(root .: ROJO)) {
        push(game.Errors, root .: ROJO .: ": não encontrado: é ele que diz onde cada pasta fica no jogo")
        return game
    }
    if (not Fs.exists(root .: game.Source)) {
        push(game.Errors, CONFIG .: ": a pasta source '" .: game.Source .: "' não existe")
        return game
    }
    array<string> files = {}
    for (string file in Files.GameSources(root .: game.Source)) {
        << Com a saída dentro da source, as cópias não são código do jogo.
        if (not Text.startsWith(file, root .: game.Output .: "/")) {
            push(files, file)
        }
    }
    game.Count = len(files)
    game.Program = Frontend.LoadAll(files)
    if (len(game.Program.Errors) > 0) {
        game.Errors = game.Program.Errors
        return game
    }
    array<Rojo.Mount> mounts = Rojo.Read(Fs.read(root .: ROJO))
    optional<Rojo.Spot> runtime = Rojo.Locate(mounts, game.Output .: "/" .: INCLUDE .: "/Clpp.luau")
    if (runtime == null or Rojo.SideOf(runtime) != "shared") {
        push(game.Errors, ROJO .: ": falta \"$path\": \"" .: game.Output .: "/" .: INCLUDE .: "\" dentro do ReplicatedStorage")
        return game
    }
    Arrange(game, mounts)
    dictionary<number, number> state = {}
    for (Frontend.Unit unit in game.Program.Units) {
        if (not find(state, unit.Id)) {
            Circles(game, unit, state, array<string>())
        }
    }
    Translate(game, runtime, api, isChecked)
    return game
}

<< Os mapas do último build; vazio se ainda não houve um.
export array<Trace.File> Maps(string folder) {
    string output = "out"
    if (IsProject(folder)) {
        output = Setting(Encoding.toml(Fs.read(folder .: "/" .: CONFIG)), "output", "out")
    }
    string file = folder .: "/" .: output .: "/" .: MAP
    if (not Fs.exists(file)) {
        return array<Trace.File>()
    }
    return Trace.Read(Fs.read(file))
}

<< Tudo que muda o resultado do build, num texto só, para o `serve` comparar.
export string Snapshot(string folder) {
    array<string> parts = {}
    string source = "src"
    for (string file in array<string>(CONFIG, ROJO)) {
        if (Fs.exists(folder .: "/" .: file)) {
            push(parts, Fs.read(folder .: "/" .: file))
        }
    }
    if (IsProject(folder)) {
        source = Setting(Encoding.toml(Fs.read(folder .: "/" .: CONFIG)), "source", "src")
    }
    for (string file in Files.GameSources(Frontend.Normalize(folder .: "/" .: source))) {
        push(parts, file)
        push(parts, Fs.read(file))
    }
    return Text.join(parts, "\0")
}

<< Só apaga o que o próprio Cluaupp gravou. `mark` é o resumo de um .luau
<< copiado, que não tem o aviso no topo: mudado à mão, ele fica.
bool IsOurs(Game game, string file, string mark) {
    if (not Text.startsWith(file, game.Output .: "/") or Text.contains(file, "..") or not Frontend.IsLuauFile(file) or not Fs.exists(game.Root .: file)) {
        return false
    }
    if (mark != "") {
        return Crypto.sha256(Fs.read(game.Root .: file)) == mark
    }
    return Text.contains(Fs.read(game.Root .: file), "-- Gerado pelo Cluaupp")
}

<< Grava o jogo. Com erro, não toca em nada.
export Result Build(string folder, string runtimes, Api.Model api, bool isChecked) {
    Game game = Open(folder, api, isChecked)
    Result result = Result { Errors = game.Errors, Warnings = game.Warnings, Total = game.Count }
    if (len(game.Errors) > 0) {
        return result
    }
    string list = game.Root .: game.Output .: "/" .: LIST
    array<string> before = {}
    if (Fs.exists(list)) {
        before = Text.split(Fs.read(list), "\n")
    }
    array<string> files = {}
    << O que vai para a lista: `arquivo`, ou `arquivo|resumo` numa cópia.
    array<string> entries = {}
    for (Frontend.Unit unit in game.Program.Units) {
        if (not find(game.Outputs, unit.Id)) {
            << Um pacote: o Rojo lê do lugar dele.
            continue
        }
        string file = game.Outputs[unit.Id]
        push(files, file)
        if (unit.IsLuau) {
            push(entries, file .: "|" .: Crypto.sha256(unit.Source))
        } else {
            push(entries, file)
        }
        if (Files.Write(game.Root .: file, game.Code[unit.Id])) {
            result.Written += 1
        }
    }
    string include = game.Root .: game.Output .: "/" .: INCLUDE .: "/"
    Files.Write(include .: "Clpp.luau", Fs.read(runtimes .: "/Clpp.luau"))
    << O dos remotes só entra no jogo que tem um contrato.
    bool hasContract = false
    for (Frontend.Unit unit in game.Program.Units) {
        if (unit.Contract != null) {
            hasContract = true
        }
    }
    if (hasContract) {
        Files.Write(include .: "Flare.luau", Fs.read(runtimes .: "/Flare.luau"))
    } else if (Fs.exists(include .: "Flare.luau")) {
        Files.Remove(include .: "Flare.luau")
    }
    for (string entry in before) {
        array<string> parts = Text.split(entry .: "|", "|")
        string file = parts[0]
        if (file != "" and find(files, file) < 0 and IsOurs(game, file, parts[1])) {
            Files.Remove(game.Root .: file)
            result.Removed += 1
        }
    }
    Files.Write(list, Text.join(entries, "\n"))
    Files.Write(game.Root .: game.Output .: "/" .: MAP, Trace.Write(game.Maps))
    return result
}
