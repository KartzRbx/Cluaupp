<< Cluaupp: jogos de Roblox em CL++.
<< Ponto de entrada da linha de comando. Os comandos chegam etapa por
<< etapa (docs/plano.md); por enquanto ele só diz o que vem e quando.

link @clpp.process as Process

const string VERSION = "2.0.0-dev"

<< Cada comando planejado e a etapa em que ele passa a existir.
const dictionary<string, string> PLANNED = {
    ["check"] = "1",
    ["build"] = "4",
    ["init"] = "4",
    ["serve"] = "4"
}

void Usage() {
    post("cluaupp " .: VERSION .: " (refatoração total, etapa 0)")
    post("")
    post("comandos planejados:")
    post("  check <caminho>   confere o código com as regras do Roblox   (etapa 1)")
    post("  init <nome>       cria um projeto novo                        (etapa 4)")
    post("  build             gera o Luau e o projeto do Rojo             (etapa 4)")
    post("  serve             build + rojo serve, recompilando ao salvar  (etapa 4)")
}

array<string> given = args()
if (len(given) == 0) {
    Usage()
} else {
    string command = given[0]
    optional<string> stage = PLANNED[command]
    if (stage) {
        post("cluaupp: '" .: command .: "' chega na etapa " .: stage)
    } else {
        post("cluaupp: comando desconhecido '" .: command .: "'")
        Usage()
    }
    Process.exit(1)
}
