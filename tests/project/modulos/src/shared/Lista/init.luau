--!strict
-- Uma pasta com init.luau é um módulo só; os arquivos de dentro são filhos dele.
local Juntar = require(script.Juntar)

return {
	Texto = {
		juntar = Juntar,
	},
	tamanho = function(lista: { any }): number
		return #lista
	end,
}
