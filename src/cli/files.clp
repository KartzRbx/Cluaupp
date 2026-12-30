<< Arquivos do projeto: a CL++ só lê e escreve, então listar, criar pastas e
<< apagar usam o sistema.
!as Files

link @clpp.env as Env
link @clpp.fs as Fs
link @clpp.path as Path
link @clpp.process as Process
link @clpp.text as Text

export bool IsWindows() {
    return Env.has("SystemRoot") or Env.has("SYSTEMROOT")
}

<< O caminho como o `cmd` espera. Os caracteres que ele interpreta mudariam o
<< comando.
export string ForCmd(string path) {
    for (string c in Text.chars("&|<>^%\"")) {
        if (Text.contains(path, c)) {
            report("o caminho tem o caractere " .: c .: ", que o Windows não aceita aqui: " .: path)
        }
    }
    return Text.replace(path, "/", "\\")
}

<< `C:/projeto/src/A.clp` -> `src/A.clp`, quando está na pasta atual.
export string FromHere(string path) {
    string here = Text.replace(Process.cwd(), "\\", "/") .: "/"
    if (Text.startsWith(Text.lower(path), Text.lower(here))) {
        return path[len(here) .. len(path)]
    }
    return path
}

<< Um caminho escrito no terminal. O Fs da CL++ não aceita `..`, então
<< `../jogo` vira o caminho inteiro.
export string Given(string path) {
    string clean = Text.replace(path, "\\", "/")
    if (find(Text.split(clean, "/"), "..") < 0) {
        return path
    }
    if (not Path.isAbsolute(clean)) {
        clean = Process.cwd() .: "/" .: clean
    }
    return FromHere(Path.normalize(clean))
}

<< A pasta de um projeto, com a barra no fim, como a Listing escreve os arquivos
<< dela: "" é a pasta atual, e o que está fora dela fica com o caminho inteiro.
export string Root(string folder) {
    string path = Text.replace(folder, "\\", "/")
    if (not Path.isAbsolute(path)) {
        path = Process.cwd() .: "/" .: path
    }
    return FromHere(Path.normalize(path) .: "/")
}

<< Os arquivos de uma pasta e das pastas dentro dela com um desses finais, em ordem.
export array<string> Listing(string folder, array<string> endings) {
    array<string> command = { "/d", "/c", "dir", "/b", "/s", "/a-d" }
    if (not IsWindows()) {
        command = { folder, "-type", "f", "(" }
    }
    for (string ending in endings) {
        if (IsWindows()) {
            push(command, ForCmd(folder) .: "\\*" .: ending)
        } else {
            if (ending != endings[0]) {
                push(command, "-o")
            }
            push(command, "-name")
            push(command, "*" .: ending)
        }
    }
    string listing = ""
    if (IsWindows()) {
        listing = Process.run("cmd", command)
    } else {
        push(command, ")")
        listing = Process.run("find", command)
    }
    array<string> files = {}
    dictionary<string, bool> seen = {}
    for (string line in Text.split(Text.replace(listing, "\r", ""), "\n")) {
        string file = FromHere(Text.replace(Text.trim(line), "\\", "/"))
        << No Windows, `*.lua` também acha os .luau.
        if (file != "" and not Text.contains(file, "/clpp_packages/") and not find(seen, file)) {
            seen[file] = true
            push(files, file)
        }
    }
    sort(files)
    return files
}

<< Os `.clp` e `.flare` de uma pasta.
export array<string> Sources(string folder) {
    return Listing(folder, array<string>(".clp", ".flare"))
}

<< Tudo que entra no jogo: também os módulos Luau que já existiam.
export array<string> GameSources(string folder) {
    return Listing(folder, array<string>(".clp", ".flare", ".luau", ".lua"))
}

<< Escreve criando as pastas que faltam. Um arquivo igual não é tocado, para o
<< Rojo não recarregar à toa. Devolve se escreveu.
export bool Write(string path, string text) {
    if (Fs.exists(path)) {
        if (Fs.read(path) == text) {
            return false
        }
    } else {
        number slash = Text.lastIndexOf(path, "/")
        if (slash > 0 and not Fs.exists(path[0 .. slash])) {
            string folder = path[0 .. slash]
            if (IsWindows()) {
                Process.run("cmd", array<string>("/d", "/c", "mkdir", ForCmd(folder)))
            } else {
                Process.run("mkdir", array<string>("-p", folder))
            }
        }
    }
    Fs.write(path, text)
    return true
}

export void Remove(string path) {
    if (IsWindows()) {
        Process.run("cmd", array<string>("/d", "/c", "del", "/q", ForCmd(path)))
    } else {
        Process.run("rm", array<string>("-f", path))
    }
}
