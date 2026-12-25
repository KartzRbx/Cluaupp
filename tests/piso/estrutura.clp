<< Etapa 0: o piso existe. Confere as pastas e os documentos que as outras
<< etapas vão preencher. Rode a partir da raiz do repositório.

link @clpp.fs as Fs
link @clpp.text as Text

const array<string> FOLDERS = {
    "src/cli", "src/clpp", "src/target", "src/emit", "src/api", "src/utils", "src/flare",
    "api/dump", "api/overrides", "api/fixtures", "libs", "runtime",
    "templates/game", "examples",
    "tests/check", "tests/flare", "tests/libs", "tests/emit", "tests/run", "tests/api", "tests/project"
}

const array<string> DOCUMENTS = {
    "README.md", "docs/plano.md", "docs/arquitetura.md", "docs/decisoes.md",
    "docs/sintaxe.md", "docs/saida-luau.md",
    "docs/libs.md", "docs/flare.md", "src/README.md", "src/cluaupp.clp"
}

void TestFoldersExist() {
    for (string folder in FOLDERS) {
        assert(Fs.exists(folder), "falta a pasta " .: folder)
    }
}

void TestDocumentsExist() {
    for (string file in DOCUMENTS) {
        assert(Fs.exists(file), "falta o arquivo " .: file)
    }
}

void TestEveryStageIsInThePlan() {
    string plan = Fs.read("docs/plano.md")
    for (number stage in 0 .. 9) {
        assert(Text.contains(plan, "## Etapa " .: stage), "o plano não tem a etapa " .: stage)
    }
}
