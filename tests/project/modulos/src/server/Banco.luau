--!strict
-- O próprio módulo é o objeto: as funções dele são declaradas com `:`.
local Banco = {
	saldo = 0,
}

function Banco:Guardar(valor: number): number
	Banco.saldo += valor
	return self.saldo
end

function Banco.taxa(): number
	return 2
end

return Banco
