-- out/client/Main.client.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/client/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Tela = require(script.Parent.Tela)
const Sinal = require(game:GetService("ReplicatedStorage").Packages.Sinal)
const Placar = require(game:GetService("ReplicatedStorage").Shared.Placar)

----- Main -----
local sinal = Sinal.novo()
sinal:Ligar(Tela.mostrar)
sinal:Avisar(Placar.Resumo({ "Ana", "Bia" }))

-- out/server/Main.server.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Banco = require(script.Parent.Banco)
const Contador = require(game:GetService("ReplicatedStorage").Shared.Contador)
const Placar = require(game:GetService("ReplicatedStorage").Shared.Placar)

----- Main -----
local pontos = Contador.novo(1)
pontos["aoMudar"] = function(valor: number)
	print(`mudou {valor}`)
end
pontos:somar(2)
pontos["aoMudar"](7)
local saldo: number = Banco:Guardar(5 * Banco.taxa())
local placar: Placar.Placar = setmetatable({
	Nome = "Ana",
	Pontos = Placar.Placar.default_Pontos(),
	Mudou = Placar.Placar.default_Mudou(),
}, Placar.Placar) :: any
placar.Mudou:Ligar(function(texto: string)
	print(texto)
end)
placar:Marcar(saldo)

-- out/shared/Placar.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/shared/Placar.clp. Não edite: edite o .clp.

----- Dependencies -----
const Contador = require(script.Parent.Contador)
const Lista = require(script.Parent.Lista)
const Sinal = require(game:GetService("ReplicatedStorage").Packages.Sinal)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Types -----
export type Placar = {
	Nome: string,
	Pontos: any,
	Mudou: any,
	Marcar: (self: any, quanto: number) -> (),
}

----- Definitions -----
const Placar = {}
Placar.__index = Placar
Placar.__name = "Placar"

function Placar.default_Pontos(): any
	return Contador.novo(0)
end

function Placar.default_Mudou(): any
	return Sinal.novo()
end

function Placar.Marcar(self: Placar, quanto: number)
	local total: number = self.Pontos:somar(quanto)
	self.Mudou:Avisar(`{self.Nome}: {total}`)
end

const function Resumo(nomes: { string }): string
	local quantos: number = Lista.tamanho(nomes)
	local juntos: string = Lista.Texto.juntar(nomes, ", ")
	return `{quantos} de {Clpp.text(Contador.LIMITE)}: {juntos}`
end

return {
	Placar = Placar,
	Resumo = Resumo,
}

