--!strict
-- Gerado pelo Cluaupp a partir de catch_any.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Types -----
type NotFound = {
	Message: string,
}

type Other = {
	Message: string,
}

----- Definitions -----
const NotFound = {}
NotFound.__index = NotFound
NotFound.__name = "NotFound"

const Other = {}
Other.__index = Other
Other.__name = "Other"

const function Try(n: number)
	do
		const _ok, _result = pcall(function()
			if n == 0 then
				error(setmetatable({ Message = "x" }, NotFound) :: any, 0)
			end
			if n == 1 then
				error("texto", 0)
			end
			error(setmetatable({ Message = "y" }, Other) :: any, 0)
		end)
		if not _ok then
			if Clpp.isDef(_result, Other) then
				local e: Other = _result
				print(`outro {e.Message}`)
			else
				local e: any = _result
				print(Clpp.isDef(e, NotFound))
			end
		end
	end
end

----- Main -----
Try(0)
Try(1)
Try(2)

return {}
