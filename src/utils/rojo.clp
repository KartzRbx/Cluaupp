<<[ Lê o default.project.json do Rojo para saber onde cada pasta mora no jogo.

    O arquivo é do usuário: o Cluaupp só lê. Assim o lugar das coisas está
    escrito uma vez só.
]>>
!as Rojo

link @clpp.json as Json
link @clpp.text as Text
link "../clpp/frontend.clp" as Frontend
link "../emit/names.clp" as Names

<< Uma pasta (ou arquivo) do disco e o lugar dela: `{ "ReplicatedStorage", "Shared" }`.
export def Mount {
    string Path
    array<string> Place
}

export def Spot {
    << O caminho no jogo, do serviço até o próprio script.
    array<string> Place
    << O começo do caminho que veio do mesmo $path.
    string Mount
}

<< Serviços que o servidor não manda para o cliente, e os que só o cliente roda.
const array<string> SERVER = array<string>("ServerScriptService", "ServerStorage")
const array<string> CLIENT = array<string>("StarterPlayer", "StarterGui", "StarterPack", "ReplicatedFirst")
<< O jogo copia o que está aqui para cada jogador: só o caminho relativo serve.
const array<string> COPIED = array<string>("StarterPlayer", "StarterGui", "StarterPack")

void Walk(dictionary<string, any> node, array<string> place, array<Mount> mounts) {
    for (string key in node) {
        any value = node[key]
        if (key == "$path") {
            string path = ""
            if (value:is<string>) {
                path = value
            } else if (value:is<dictionary>) {
                path = value["optional"]
            }
            push(mounts, Mount { Path = Frontend.Normalize(path), Place = place })
        } else if (not Text.startsWith(key, "$") and value:is<dictionary>) {
            array<string> below = {}
            for (string part in place) {
                push(below, part)
            }
            push(below, key)
            Walk(value, below, mounts)
        }
    }
}

export array<Mount> Read(string text) {
    dictionary<string, any> project = Json.parse(text)
    array<Mount> mounts = {}
    if (find(project, "tree")) {
        Walk(project["tree"], array<string>(), mounts)
    }
    return mounts
}

<< `Main.server.luau` -> `Main`.
export string InstanceName(string file) {
    for (string ending in array<string>(".server.luau", ".client.luau", ".luau", ".server.lua", ".client.lua", ".lua")) {
        if (Text.endsWith(file, ending)) {
            return file[0 .. len(file) - len(ending)]
        }
    }
    return file
}

<< Onde um arquivo gerado aparece no jogo; null se nenhum $path o alcança.
export optional<Spot> Locate(array<Mount> mounts, string file) {
    optional<Mount> best = null
    number size = -1
    for (Mount mount in mounts) {
        if ((file == mount.Path or Text.startsWith(file, mount.Path .: "/")) and len(mount.Path) > size) {
            best = mount
            size = len(mount.Path)
        }
    }
    if (best == null) {
        return null
    }
    array<string> place = {}
    for (string part in best.Place) {
        push(place, part)
    }
    if (file != best.Path) {
        for (string part in Text.split(file[size + 1 .. len(file)], "/")) {
            push(place, InstanceName(part))
        }
        << `Fusion/init.luau` é a própria pasta Fusion.
        if (len(place) > 0 and place[len(place) - 1] == "init") {
            pop(place)
        }
    }
    return Spot { Place = place, Mount = best.Path }
}

export string SideOf(Spot spot) {
    if (find(SERVER, spot.Place[0]) >= 0) {
        return "server"
    }
    if (find(CLIENT, spot.Place[0]) >= 0) {
        return "client"
    }
    return "shared"
}

<< Se um Script (ou LocalScript) roda sozinho nesse lugar.
export bool Runs(Spot spot, string mode) {
    if (mode == "server") {
        return spot.Place[0] == "ServerScriptService" or spot.Place[0] == "Workspace"
    }
    return find(CLIENT, spot.Place[0]) >= 0
}

string Step(string name) {
    if (Names.IsIdentifier(name)) {
        return "." .: name
    }
    return "[" .: Names.Quote(name) .: "]"
}

<< O que vai dentro do require. Vazio: de um não dá para chegar ao outro.
export string PathTo(Spot from, Spot target) {
    number common = 0
    while (common < len(from.Place) and common < len(target.Place) and from.Place[common] == target.Place[common]) {
        common += 1
    }
    bool isCopied = find(COPIED, target.Place[0]) >= 0
    if (from.Mount != target.Mount and not isCopied) {
        string absolute = "game:GetService(" .: Names.Quote(target.Place[0]) .: ")"
        for (number i in 1 .. len(target.Place)) {
            absolute = absolute .: Step(target.Place[i])
        }
        return absolute
    }
    << StarterPlayerScripts e StarterCharacterScripts vão para lugares diferentes.
    if (isCopied and (common == 0 or (target.Place[0] == "StarterPlayer" and common < 2))) {
        return ""
    }
    string path = "script"
    for (number i in common .. len(from.Place)) {
        path = path .: ".Parent"
    }
    for (number i in common .. len(target.Place)) {
        path = path .: Step(target.Place[i])
    }
    return path
}
