--!strict
-- Gerado pelo Cluaupp a partir de roblox_json_link.clp. Não edite: edite o .clp.

----- Services -----
const Http = game:GetService("HttpService")

----- Main -----
print(Http:JSONEncode({ Id = Http:GenerateGUID(false) }))
