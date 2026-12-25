<< `cluaupp init <nome>`: copia templates/game para uma pasta nova.
!as Init

link @clpp.fs as Fs
link @clpp.process as Process
link @clpp.text as Text
link "./files.clp" as Files

<< Arquivo do modelo -> nome no jogo.
const dictionary<string, string> FILES = {
    ["cluaupp.toml"] = "cluaupp.toml",
    ["clpp.toml"] = "clpp.toml",
    ["default.project.json"] = "default.project.json",
    ["rokit.toml"] = "rokit.toml",
    ["gitignore"] = ".gitignore",
    ["src/server/Main.clp"] = "src/server/Main.clp",
    ["src/server/Coins.clp"] = "src/server/Coins.clp",
    ["src/client/Main.clp"] = "src/client/Main.clp",
    ["src/shared/Config.clp"] = "src/shared/Config.clp"
}

const string ALLOWED = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_"

export void Create(string name, string home) {
    for (string c in Text.chars(name)) {
        if (not Text.contains(ALLOWED, c)) {
            post("cluaupp init: o nome só pode ter letras sem acento, números, - e _")
            Process.exit(1)
        }
    }
    if (Fs.exists(name)) {
        post("cluaupp init: já existe '" .: name .: "' aqui")
        Process.exit(1)
    }
    for (string file in FILES) {
        string text = Text.replace(Fs.read(home .: "templates/game/" .: file), "\r", "")
        Files.Write(name .: "/" .: FILES[file], Text.replace(text, "{{name}}", name))
    }
    post("jogo criado em " .: name .: "/")
    post("")
    post("  cluaupp build " .: name)
    post("  rojo serve " .: name)
}
