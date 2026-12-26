<< Monta o Cluaupp que roda sem a CL++ instalada:
<<
<<     clpp-boot --no-check tools/pacote.clp <clpp-boot> <pasta std da CL++> <saída>
<<
<< Na saída: `cluaupp` (o que se chama), `bin/` com o executável e, ao lado,
<< os arquivos que ele lê. O `cluaupp` diz ao executável onde eles estão.
link @clpp.fs as Fs
link @clpp.process as Process
link @clpp.text as Text
link "../src/cli/files.clp" as Files

const array<string> ENDINGS = { ".clp", ".luau", ".toml", ".json", ".api", ".txt", "gitignore" }

<< O que o `cluaupp` da pasta faz, linha a linha.
const array<string> FOR_WINDOWS = {
    "@echo off",
    "setlocal",
    "set \"CLUAUPP_HOME=%~dp0.\"",
    "set \"CLPP_STD=%~dp0std\"",
    "\"%~dp0bin\\cluaupp.exe\" %*",
    ""
}
const array<string> FOR_UNIX = {
    "#!/bin/sh",
    "here=$(cd \"$(dirname \"$0\")\" && pwd)",
    "CLUAUPP_HOME=\"$here\" CLPP_STD=\"$here/std\" exec \"$here/bin/cluaupp\" \"$@\"",
    ""
}

<< Copia os arquivos de uma pasta e devolve quantos foram.
number Copy(string from, string to) {
    number count = 0
    << A listagem encurta o que está na pasta atual: o começo tem que ser igual.
    string full = Files.FromHere(Text.replace(from, "\\", "/"))
    for (string file in Files.Listing(full, ENDINGS)) {
        Files.Write(to .: file[len(full) .. len(file)], Fs.read(file))
        count += 1
    }
    return count
}

array<string> given = args()
if (len(given) != 3) {
    post("uso: tools/pacote.clp <clpp-boot> <pasta std da CL++> <saída>")
    Process.exit(1)
}
string output = Text.replace(given[2], "\\", "/")
if (Fs.exists(output)) {
    post("'" .: output .: "' já existe: escolha uma pasta nova")
    Process.exit(1)
}

number files = 0
for (string folder in array<string>("runtime", "libs", "templates", "api/overrides")) {
    files += Copy(folder, output .: "/" .: folder)
}
files += Copy(given[1], output .: "/std")
Files.Write(output .: "/LICENSE", Fs.read("LICENSE"))

string code = output .: "/bin/cluaupp.clpb"
Files.Write(code, "")
post("compilando...")
post(Text.trim(Process.run(given[0], array<string>("build", "src/cluaupp.clp", "--exe", "--force", "-o", code))))
Files.Remove(code)
if (Files.IsWindows()) {
    Files.Write(output .: "/cluaupp.cmd", Text.join(FOR_WINDOWS, "\r\n"))
} else {
    Files.Write(output .: "/cluaupp", Text.join(FOR_UNIX, "\n"))
    Process.run("chmod", array<string>("+x", output .: "/cluaupp"))
}
post("pronto em " .: output .: " (" .: files .: " arquivos e o executável)")
