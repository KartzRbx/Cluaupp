<< Arquivos do projeto: a CL++ só lê e escreve, então listar, criar pastas e
<< apagar usam o sistema.
!as Files

link @clpp.env as Env
link @clpp.fs as Fs
link @clpp.process as Process
link @clpp.text as Text

bool IsWindows() {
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
string FromHere(string path) {
    string here = Text.replace(Process.cwd(), "\\", "/") .: "/"
    if (Text.startsWith(Text.lower(path), Text.lower(here))) {
        return path[len(here) .. len(path)]
    }
    return path
}

<< Os `.clp` e `.flare` de uma pasta e das pastas dentro dela, em ordem.
export array<string> Sources(string folder) {
    string listing = ""
    if (IsWindows()) {
        listing = Process.run("cmd", array<string>("/d", "/c", "dir", "/b", "/s", "/a-d", ForCmd(folder) .: "\\*.clp", ForCmd(folder) .: "\\*.flare"))
    } else {
        listing = Process.run("find", array<string>(folder, "-type", "f", "(", "-name", "*.clp", "-o", "-name", "*.flare", ")"))
    }
    array<string> files = {}
    for (string line in Text.split(Text.replace(listing, "\r", ""), "\n")) {
        string file = FromHere(Text.replace(Text.trim(line), "\\", "/"))
        if (file != "" and not Text.contains(file, "/clpp_packages/")) {
            push(files, file)
        }
    }
    sort(files)
    return files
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
