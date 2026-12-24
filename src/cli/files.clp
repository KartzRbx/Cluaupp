<< Arquivos do projeto: a CL++ só lê e escreve, então listar usa o sistema.
!as Files

link @clpp.env as Env
link @clpp.process as Process
link @clpp.text as Text

<< Os `.clp` de uma pasta e das pastas dentro dela, em ordem.
export array<string> Sources(string folder) {
    string listing = ""
    if (Env.has("SystemRoot") or Env.has("SYSTEMROOT")) {
        listing = Process.run("cmd", array<string>("/d", "/c", "dir", "/b", "/s", "/a-d", Text.replace(folder, "/", "\\") .: "\\*.clp"))
    } else {
        listing = Process.run("find", array<string>(folder, "-type", "f", "-name", "*.clp"))
    }
    array<string> files = {}
    for (string line in Text.split(Text.replace(listing, "\r", ""), "\n")) {
        string file = Text.replace(Text.trim(line), "\\", "/")
        if (file != "" and not Text.contains(file, "/clpp_packages/")) {
            push(files, file)
        }
    }
    sort(files)
    return files
}
