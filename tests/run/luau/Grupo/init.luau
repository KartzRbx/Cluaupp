--!nonstrict
-- O módulo é o objeto (`function Grupo:Somar`), e ainda tem funções soltas.
local Grupo = { total = 0, Texto = {} }

function Grupo:Somar(valor: number): number
	self.total += valor
	return self.total
end

function Grupo.dobro(valor: number): number
	return valor * 2
end

function Grupo.Texto.repetir(texto: string, vezes: number): string
	return string.rep(texto, vezes)
end

return Grupo
