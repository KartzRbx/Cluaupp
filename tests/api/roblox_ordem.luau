--!strict
-- Gerado pelo Cluaupp a partir de roblox_ordem.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Dependencies -----
const Clpp = require("./Clpp")

----- Types -----
type Linha = {
	Nome: string,
	Pontos: number,
}

----- Definitions -----
const Linha = {}
Linha.__index = Linha
Linha.__name = "Linha"

const function Placar(pontos: { [string]: number }): { Linha }
	local linhas: { Linha } = {}
	for _, player in Players:GetPlayers() do
		table.insert(linhas, setmetatable({ Nome = player.Name, Pontos = pontos[player.Name] }, Linha) :: any)
	end
	Clpp.sortBy(linhas, function(a: Linha, b: Linha): boolean
		return a.Pontos > b.Pontos
	end)
	return linhas
end

const function Maiores(alturas: Clpp.Packed<number>): Clpp.Packed<number>
	Clpp.sortBy(alturas, function(a: number, b: number): boolean
		return a > b
	end)
	return alturas
end

return {
	Maiores = Maiores,
	Placar = Placar,
}
