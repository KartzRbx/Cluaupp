--!strict
-- Gerado pelo Cluaupp a partir de roblox_json.clp. Não edite: edite o .clp.

----- Services -----
const HttpService = game:GetService("HttpService")

----- Dependencies -----
const Clpp = require("./Clpp")

----- Types -----
type Settings = {
	Volume: number,
	Language: string,
	Save: (self: any) -> string,
}

----- Definitions -----
const Settings = {}
Settings.__index = Settings
Settings.__name = "Settings"

function Settings.Save(self: Settings): string
	return HttpService:JSONEncode({ Volume = self.Volume, Language = self.Language })
end

const function Load(text: string): Settings
	local saved: { [string]: any } = HttpService:JSONDecode(text)
	return setmetatable({ Volume = saved["Volume"], Language = saved["Language"] }, Settings) :: any
end

----- Main -----
local settings: Settings = Load("{\"Volume\": 3, \"Language\": \"en\"}")
print(settings:Save())
local scores: Clpp.Packed<number> = Clpp.packed("i16", HttpService:JSONDecode("[1, 2, 3]"))
print(HttpService:JSONEncode(scores:toTable()))
local config = HttpService:JSONDecode("{\"tags\": [\"fast\", \"brave\"]}")
print(Clpp.text(config["tags"][2]))
print(Clpp.prettyJson(HttpService:JSONEncode({ Name = "Rui", Levels = { 1, 2 } })))
do
	const _ok, _result = pcall(function()
		HttpService:JSONDecode("{ broken")
	end)
	if not _ok then
		local e = Clpp.message(_result)
		print(`json ruim: {e}`)
	end
end

return {
	Load = Load,
}
