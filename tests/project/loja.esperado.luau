-- out/client/Main.client.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/client/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Tela = require(script.Parent.Tela)

----- Main -----
Tela.Mostrar()

-- out/client/Tela.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/client/Tela.clp. Não edite: edite o .clp.

----- Dependencies -----
const Preco = require(game:GetService("ReplicatedStorage").Shared.Preco)

----- Definitions -----
const function Mostrar()
	print(Preco.MOEDAS[1])
end

return {
	Mostrar = Mostrar,
}

-- out/server/Estoque.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Estoque.clp. Não edite: edite o .clp.

----- Dependencies -----
const Espada = require(script.Parent.Itens.Espada)

----- State -----
local vendidas: number = 0

----- Definitions -----
const function Vender(): number
	vendidas += 1
	return Espada.Custo() * vendidas
end

return {
	Vender = Vender,
}

-- out/server/Itens/Espada.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Itens/Espada.clp. Não edite: edite o .clp.

----- Dependencies -----
const Preco = require(game:GetService("ReplicatedStorage").Shared.Preco)

----- Definitions -----
const function Custo(): number
	return Preco.Total(10)
end

return {
	Custo = Custo,
}

-- out/server/Main.server.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Main.clp. Não edite: edite o .clp.

----- Dependencies -----
const Estoque = require(script.Parent.Estoque)

----- Main -----
const primeira: number = Estoque.Vender()
print(`total: {primeira + Estoque.Vender()}`)

-- out/shared/Preco.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/shared/Preco.clp. Não edite: edite o .clp.

----- Dependencies -----
const Vec = require(game:GetService("ReplicatedStorage").Cluaupp.vec)

----- Constants -----
const IMPOSTO = 2
const MOEDAS: { string } = table.freeze({ "ouro", "prata" })

----- Definitions -----
const function Total(valor: number): number
	const taxa: number = valor * IMPOSTO
	return valor + taxa
end

const function Longe(): number
	return (table.freeze(setmetatable({ X = 3.0, Y = 4.0 }, Vec.Vec2)) :: any):Length()
end

return {
	IMPOSTO = IMPOSTO,
	Longe = Longe,
	MOEDAS = MOEDAS,
	Total = Total,
}

