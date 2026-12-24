<<[ `cluaupp trace`: o erro do Roblox fala da linha do Luau; aqui ela vira a
    linha do .clp.

    O build grava um mapa por arquivo, uma linha cada, separado por tabs:
    lugar no jogo, .clp, e pares "luau:clp" só onde a conta muda.
]>>
!as Trace

link @clpp.text as Text

export def File {
    array<string> Place
    string Source
    << A linha do .clp de cada linha do Luau (0: nenhuma).
    array<number> Lines
}

export def Found {
    string Text
    << O .clp e a linha, quando a mensagem tinha um.
    string Source
    number Line
}

export string Write(array<File> files) {
    array<string> out = {}
    for (File file in files) {
        array<string> pairs = {}
        number last = -1
        number i = 0
        for (number line in file.Lines) {
            i += 1
            if (line != last) {
                push(pairs, i .: ":" .: line)
                last = line
            }
        }
        push(out, Text.join(file.Place, "/") .: "\t" .: file.Source .: "\t" .: Text.join(pairs, ","))
    }
    return Text.join(out, "\n") .: "\n"
}

export array<File> Read(string text) {
    array<File> files = {}
    for (string row in Text.split(text, "\n")) {
        array<string> parts = Text.split(row, "\t")
        if (len(parts) < 3) {
            continue
        }
        File file = File { Place = Text.split(parts[0], "/"), Source = parts[1] }
        number last = 0
        for (string pair in Text.split(parts[2], ",")) {
            array<string> ends = Text.split(pair, ":")
            if (len(ends) < 2) {
                continue
            }
            number start = Text.toNumber(ends[0])
            while (len(file.Lines) < start - 1) {
                push(file.Lines, last)
            }
            last = Text.toNumber(ends[1])
        }
        << A última linha também vale para as seguintes.
        push(file.Lines, last)
        push(files, file)
    }
    return files
}

<< Como o Roblox chama o arquivo num erro. O que é copiado para o jogador
<< aparece no lugar da cópia: `Players.Ana.PlayerScripts.Client.Main`.
def Name {
    << O que vem antes, numa cópia: ".PlayerScripts." ou "Workspace.".
    string Copy
    string Rest
}

Name NameOf(File file) {
    string copy = ""
    number skip = 0
    match (file.Place[0]) {
        "StarterPlayer" => {
            skip = 2
            copy = ".PlayerScripts."
            if (len(file.Place) > 1 and file.Place[1] == "StarterCharacterScripts") {
                copy = "Workspace."
            }
        }
        "StarterGui" => {
            skip = 1
            copy = ".PlayerGui."
        }
        "StarterPack" => {
            skip = 1
            copy = ".Backpack."
        }
        _ => {}
    }
    array<string> rest = {}
    for (number i in skip .. len(file.Place)) {
        push(rest, file.Place[i])
    }
    return Name { Copy = copy, Rest = Text.join(rest, ".") }
}

<< Os dígitos a partir de `from`.
string Digits(string text, number from) {
    number end = from
    while (end < len(text) and Text.contains("0123456789", text[end .. end + 1])) {
        end += 1
    }
    return text[from .. end]
}

<< Onde o nome começa: depois do último espaço ou aspa antes dele.
number StartOf(string text, number at) {
    number start = at
    while (start > 0 and not Text.contains(" '\"\t", text[start - 1 .. start])) {
        start -= 1
    }
    return start
}

<< Uma linha do Output: `Lugar.Main:12: mensagem` ou `Script 'Lugar.Main', Line 12`.
export Found Translate(array<File> files, string text) {
    for (File file in files) {
        Name name = NameOf(file)
        for (string after in array<string>(":", "', Line ")) {
            number at = Text.indexOf(text, name.Rest .: after)
            if (at < 0) {
                continue
            }
            string digits = Digits(text, at + len(name.Rest) + len(after))
            if (digits == "") {
                continue
            }
            number start = StartOf(text, at)
            string prefix = text[start .. at]
            if (name.Copy == "" and prefix != "") {
                continue
            }
            if (name.Copy == "Workspace." and not Text.startsWith(prefix, name.Copy)) {
                continue
            }
            if (name.Copy != "" and name.Copy != "Workspace." and not Text.endsWith("." .: prefix, name.Copy)) {
                continue
            }
            number line = Text.toNumber(digits)
            if (line < 1) {
                continue
            }
            if (line > len(file.Lines)) {
                line = len(file.Lines)
            }
            number source = file.Lines[line - 1]
            if (source == 0) {
                continue
            }
            number rest = at + len(name.Rest) + len(after) + len(digits)
            return Found {
                Text = text[0 .. start] .: file.Source .: after .: source .: text[rest .. len(text)],
                Source = file.Source, Line = source
            }
        }
    }
    return Found { Text = text }
}
