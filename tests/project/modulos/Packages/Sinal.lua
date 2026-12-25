--!strict
-- Faz o papel de um pacote do Wally: o Cluaupp liga, mas não copia.
local Sinal = {}
Sinal.__index = Sinal

function Sinal.novo()
	return setmetatable({ ouvintes = {} :: { (string) -> () } }, Sinal)
end

function Sinal:Ligar(ouvinte: (string) -> ())
	table.insert(self.ouvintes, ouvinte)
end

function Sinal:Avisar(texto: string)
	for _, ouvinte in self.ouvintes do
		ouvinte(texto)
	end
end

return Sinal
