!server
link @clpp.json as Json

def Settings {
    number Volume = 7
    string Language = "pt"

    string Save() {
        return Json.stringify({ Volume = @Volume, Language = @Language })
    }
}

export Settings Load(string text) {
    dictionary<string, any> saved = Json.parse(text)
    return Settings { Volume = saved["Volume"], Language = saved["Language"] }
}

Settings settings = Load("{\"Volume\": 3, \"Language\": \"en\"}")
post(settings.Save())
array<i16> scores = Json.parse("[1, 2, 3]")
post(Json.stringify(scores))
auto config = Json.parse("{\"tags\": [\"fast\", \"brave\"]}")
post(config["tags"][1])
post(Json.pretty({ Name = "Rui", Levels = { 1, 2 } }))
try {
    Json.parse("{ broken")
} catch (e) {
    post("json ruim: " .: e)
}
