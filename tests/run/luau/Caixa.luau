--!strict
-- Um módulo Luau que já existia: `Caixa.nova` é função, `caixa:Por` é método.
local Caixa = {}
Caixa.__index = Caixa

function Caixa.nova(nome: string)
	return setmetatable({ nome = nome, itens = {} :: { string }, dono = { nome = "Ana" } }, Caixa)
end

function Caixa.Por(self: any, item: string): any
	table.insert(self.itens, item)
	return self
end

function Caixa.Texto(self: any): string
	return self.nome .. "(" .. table.concat(self.itens, " ") .. ")"
end

return Caixa
