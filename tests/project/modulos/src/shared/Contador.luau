--!strict
-- Um módulo Luau que já existia: funções com `.` e objetos com `:`.
local Contador = {}
Contador.__index = Contador

export type Contador = typeof(setmetatable({} :: { valor: number, aoMudar: (number) -> () }, Contador))

Contador.LIMITE = 10

local function calado(_: number) end

function Contador.novo(inicio: number): Contador
	return setmetatable({ valor = inicio, aoMudar = calado }, Contador)
end

function Contador.somar(self: Contador, quanto: number): number
	self.valor = math.min(self.valor + quanto, Contador.LIMITE)
	self.aoMudar(self.valor)
	return self.valor
end

return Contador
