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

-- out/shared/Linhas.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/shared/Linhas.clp. Não edite: edite o .clp.

----- Dependencies -----
const Preco = require(script.Parent.Preco)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Types -----
type Pedido =
	{ kind: "Compra", valor: number }
	| { kind: "Troca", nome: string }
	| { kind: "Nada" }

export type Conta = {
	Saldo: number,
	Mostra: (self: any) -> (),
}

----- Definitions -----
const Pedido = {}
Pedido.__enum = {
	name = "Pedido",
	Compra = { { name = "valor" } } :: { any },
	Troca = { { name = "nome" } } :: { any },
	Nada = {} :: { any },
}

function Pedido.Compra(valor: number): Pedido
	return { kind = "Compra", valor = valor }
end

function Pedido.Troca(nome: string): Pedido
	return { kind = "Troca", nome = nome }
end
Pedido.Nada = table.freeze({ kind = "Nada" } :: any) :: Pedido

const Conta = {}
Conta.__index = Conta
Conta.__name = "Conta"

const function Tipo(n: number): string
	if n > 10 then
		return "#grande"
	elseif n > 5 then
		return "#medio"
	else
		return "#pequeno"
	end
end

const function Atende(n: number)
	local pedido: Pedido = Pedido.Compra(n)
	if pedido.kind == "Compra" then
		local valor = pedido.valor
		print(`{Preco.Total(valor)}#compra`)
	elseif pedido.kind == "Troca" then
		local nome = pedido.nome
		print(`{nome}#troca`)
	else
		print("#nada")
	end
	local avisa = function(texto: string)
		print(`{texto}#dentro`)
	end
	avisa("#chama")
	do
		const _ok, _result = pcall(function()
			error("#falha", 0)
		end)
		if not _ok then
			local problema = Clpp.message(_result)
			print(`{problema}#pegou`)
		end
	end
	local lista: { string } = {
		"um texto comprido para a tabela quebrar em varias linhas no Luau",
		"outro texto comprido para a tabela quebrar em varias linhas",
	}
	for _, item in lista do
		print(`{item}#item`)
	end
	print(
		`{Tipo(n)}{Tipo(n + 1000)}{Tipo(n + 2000)}{Tipo(n + 3000)}{Tipo(n + 4000)}`
			.. `{Tipo(n + 5000)}{Tipo(n + 6000)}#longa`
	)
	local soma: (string, number) -> () = function(primeiroTexto: string, quantidadeDeItens: number)
		print(`{primeiroTexto}{quantidadeDeItens}#soma`)
	end
	if
		Tipo(n) == "um texto comprido que nunca aparece" and Tipo(n + 1) == "outro texto que nunca aparece" and n > 100
	then
		soma("#nunca", n)
	end
	while n > 0 do
		n -= 1
		print("#volta")
	end
end

function Conta.Mostra(self: Conta)
	print(`{self.Saldo}#saldo`)
end

const function Mostra(onde: Instance)
	const screenGui = Instance.new("ScreenGui")
	screenGui.Name = "#tela"

	const textButton = Instance.new("TextButton")
	textButton.Text = "#botao"
	textButton.Activated:Connect(function()
		print("#clique")
	end)
	textButton.Parent = screenGui

	const textLabel = Instance.new("TextLabel")
	textLabel.Text = "#texto"
	textLabel.Parent = screenGui

	screenGui.Parent = onde
end

return {
	Atende = Atende,
	Conta = Conta,
	Mostra = Mostra,
	Tipo = Tipo,
}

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

