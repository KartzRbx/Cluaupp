!server
<< Com o HttpService já ligado, o @clpp.json usa o mesmo.
link @roblox.HttpService as Http
link @clpp.json as Json

post(Json.stringify({ Id = Http.GenerateGUID(false) }))
