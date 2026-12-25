<<[ cluaupp emit <arquivo.clp> <saida.luau> <caminho do Clpp> [--checked]
    Um arquivo só (e os que ele liga), sem projeto: usado pelos testes.
]>>
link @clpp.env as Env
link @clpp.fs as Fs
link @clpp.process as Process
link @clpp.text as Text
link "./clpp/frontend.clp" as Frontend
link "./api/model.clp" as Api
link "./emit/emitter.clp" as Emitter
link "./emit/writer.clp" as Writer

array<string> given = args()
Frontend.Program program = Frontend.Load(given[0])
array<string> errors = program.Errors
string folder = given[1]
Api.Model api = Api.Model {}
if (Env.has("CLUAUPP_API")) {
    for (string file in Text.split(Env.get("CLUAUPP_API"), ";")) {
        api.Read(Fs.read(file))
    }
}
if (len(errors) == 0) {
    for (Frontend.Unit unit in program.Units) {
        if (unit.IsLuau) {
            Fs.write(folder .: "/u" .: unit.Id .: ".luau", unit.Source)
            continue
        }
        Writer.Options settings = Writer.Options { IsChecked = len(given) > 2, RuntimePath = "\"./Clpp\"" }
        for (string alias in unit.Links) {
            settings.Requires[alias] = "\"./u" .: unit.Links[alias] .: "\""
        }
        Emitter.Output output = Emitter.Emit(program, unit.Id, api, settings)
        for (string error in output.Errors) {
            push(errors, error)
        }
        Fs.write(folder .: "/u" .: unit.Id .: ".luau", output.Code)
    }
}
for (string error in errors) {
    post("error: " .: error)
}
if (len(errors) > 0) {
    Process.exit(1)
}
