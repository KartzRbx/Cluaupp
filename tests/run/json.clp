<< O @clpp.json, com o HttpService de mentira de http.luau.
link @clpp.json as Json

dictionary<string, any> hero = Json.parse("{\"name\": \"Ada\", \"speed\": 1.5, \"tags\": [\"fast\", \"brave\"], \"on\": true}")
post(hero["name"])
post(hero["speed"])
post(hero["tags"][1])
array<any> mixed = { 1, 2.5, "a \"b\"" }
post(Json.stringify(mixed))
array<i16> scores = Json.parse("[3, 1, 2]")
sort(scores)
post(Json.stringify(scores))
post(Json.pretty({ Levels = { 1, 2 }, Name = "R: {u}, [i]" }))
post(Json.pretty({ "a" }))
try {
    Json.parse("{ broken")
} catch {
    post("json ruim")
}
