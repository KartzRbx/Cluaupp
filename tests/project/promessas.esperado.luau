-- out/server/Testes.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/server/Testes.clp. Não edite: edite o .clp.

----- Dependencies -----
const Promise = require(game:GetService("ReplicatedStorage").Cluaupp.Promise)
const Tipos = require(game:GetService("ReplicatedStorage").Shared.Tipos)
const Clpp = require(game:GetService("ReplicatedStorage").Cluaupp.Clpp)

----- Types -----
type Counter = {
	Calls: number,
}

----- Definitions -----
const Counter = {}
Counter.__index = Counter
Counter.__name = "Counter"

const function Show(value: any): string
	if Clpp.isDef(value, Promise.Error) then
		local problem: Promise.Error = (value :: Promise.Error)
		local text: string = `{problem.kind} {problem.error}`
		if problem.context ~= "" then
			text = `{text} ({problem.context})`
		end
		return text
	end
	return Clpp.text(value)
end

const function Later(name: string, seconds: number): Promise.Promise<string>
	return Promise.new(function(resolve: (string) -> (), reject: (any) -> (), onCancel: (() -> ()) -> boolean)
		onCancel(function()
			print(`{name} cancelada`)
		end)
		task.wait(seconds)
		resolve(name)
	end)
end

const function Fails(reason: string, seconds: number): Promise.Promise<string>
	return Promise.new(function(resolve: any, reject: any, onCancel: any)
		task.wait(seconds)
		reject(reason)
	end)
end

const function Resolucao()
	local now: Promise.Promise<number> = Promise.new(
		function(resolve: (number) -> (), reject: (any) -> (), onCancel: (() -> ()) -> boolean)
			print("a função roda na hora")
			resolve(7)
			resolve(8)
			reject("tarde demais")
		end
	)
	print(now:getStatus())
	now:andThen(function(n: number)
		print(`valor {n}`)
	end)
	print(now:getStatus() == Promise.Status.Resolved)
	local later: Promise.Promise<string> = Later("a", 1.0)
	print(later:getStatus())
	print(later:expect())
	print(later:getStatus())
	local save: Promise.Promise<Tipos.Save> = Promise.resolve(
		setmetatable({ Name = "Ana", Coins = 5 }, Tipos.Save) :: any
	)
	print(save:expect().Name)
	local inner: Promise.Promise<any> = Promise.resolve(Later("de dentro", 0.5))
	print(`resolver com promise: {inner:getStatus()} {Clpp.text(inner:expect())}`)
	print(Promise.is(save))
	print(Promise.is(3))
	local waited: Promise.Promise<number> = Promise.delay(2.0)
	print(`esperou {Clpp.float(waited:expect())}`)
end

const function Rejeicao()
	local settled = Fails("sem sinal", 0.5):await()
	print(settled.Success)
	print(settled.Status)
	print(Clpp.text(settled.Error))
	Promise.new(function(resolve: any, reject: any, onCancel: any)
		error("quebrou", 0)
	end):catch_(function(reason: any)
		print(Show(reason))
	end)
	Promise.reject("x"):catch_(function(reason: any): string
		return `tratou {Clpp.text(reason)}`
	end):andThen(function(value: any)
		print(Clpp.text(value))
	end)
	do
		const _ok, _result = pcall(function()
			Fails("do expect", 0.1):expect()
		end)
		if not _ok then
			local reason = Clpp.message(_result)
			print(`erro: {reason}`)
		end
	end
	print(Promise.try_(function(): number
		return 4
	end):expect())
	Promise.try_(function(): number
		error("no try_", 0)
	end):catch_(function(reason: any)
		print(Show(reason))
	end)
	local typed: Promise.Promise<any> = Promise.resolve(1):andThen(function(_: number)
		error(setmetatable({ Name = "Bia", Coins = 3 }, Tipos.Save) :: any, 0)
	end):finally(function(_: string)
		print("limpou")
	end)
	do
		const _ok2, _result2 = pcall(function()
			typed:expect()
		end)
		if not _ok2 then
			if Clpp.isDef(_result2, Tipos.Save) then
				local save: Tipos.Save = _result2
				print(`def: {save.Name} {save.Coins}`)
			else
				error(_result2, 0)
			end
		end
	end
	Promise.resolve(1):finally(function(_: string)
		error(setmetatable({ Name = "Caio", Coins = 4 }, Tipos.Save) :: any, 0)
	end):catch_(function(reason: any)
		print(Clpp.isDef(reason, Tipos.Save))
	end)
end

const function Encadeamento()
	local start: Promise.Promise<number> = Promise.delay(0.5):andThenReturn(10)
	local text: Promise.Promise<string> = start:andThen(function(n: number): number
		return n * 2
	end):andThen(function(n: number): any
		task.wait(0.5)
		return Later(`n={n}`, 1.0)
	end)
	print(text:expect())
	Promise.resolve(1):andThen(function(n: number)
		error("no meio", 0)
	end):andThen(function(_: any)
		print("nunca")
	end):catch_(function(reason: any): string
		print(Show(reason))
		return "recuperou"
	end):andThen(function(value: any)
		print(Clpp.text(value))
	end)
	Promise.andThen(Promise.resolve(2), function(n: number)
		error("em success", 0)
	end, function(reason: any)
		print("nunca: failure não pega o erro de success")
	end):catch_(function(reason: any)
		print(Show(reason))
	end)
	Promise.andThen(Promise.reject("y"), function(n: any)
		print("nunca")
	end, function(reason: any)
		print(`failure {Clpp.text(reason)}`)
	end)
	print(Promise.resolve(3):tap(function(n: number): Promise.Promise<string>
		print(`tap {n}`)
		return Later("ignorado", 0.2)
	end):expect())
end

const function Finalmente()
	Promise.resolve(1):finally(function(status: string)
		print(status)
	end):andThen(function(n: number)
		print(`segue com {n}`)
	end)
	Promise.reject("ruim"):finally(function(status: string)
		print(status)
	end):catch_(function(reason: any)
		print(`segue com {Clpp.text(reason)}`)
	end)
	local stopped: Promise.Promise<string> = Later("b", 5.0)
	local after: Promise.Promise<string> = stopped:finally(function(status: string)
		print(status)
	end)
	stopped:cancel()
	print(after:getStatus())
	local slow: Promise.Promise<number> = Promise.resolve(2):finally(function(status: string): Promise.Promise<string>
		return Later("limpeza", 1.0)
	end)
	print(slow:getStatus())
	print(slow:expect())
	local broken = Promise.resolve(2):finally(function(status: string): Promise.Promise<string>
		return Fails("a limpeza falhou", 0.1)
	end):await()
	print(Clpp.text(broken.Error))
	local held: Promise.Promise<string> = Later("c", 5.0)
	held:finally(function(status: string)
		print("finally do c")
	end)
	held:andThen(function(_: string)
		print("nunca")
	end):cancel()
	print(held:getStatus())
end

const function Cancelamento()
	local source: Promise.Promise<string> = Later("fonte", 1.0)
	local first: Promise.Promise<any> = source:andThen(function(_: string)
		print("nunca")
	end)
	local second: Promise.Promise<any> = source:andThen(function(_: string)
		print("nunca")
	end)
	first:cancel()
	print(source:getStatus())
	second:cancel()
	print(source:getStatus())
	local up: Promise.Promise<string> = Later("cima", 1.0)
	local down: Promise.Promise<any> = up:andThen(function(_: string)
		print("nunca")
	end)
	up:cancel()
	up:cancel()
	print(down:getStatus())
	print(Clpp.text(up:andThen(function(_: string)
		print("nunca")
	end):getStatus()))
	local waiting: Promise.Promise<string> = Later("esperada", 1.0)
	task.delay(0.2, function()
		waiting:cancel()
	end)
	local settled = waiting:await()
	print(`{tostring(settled.Success)} {settled.Status}`)
	do
		const _ok, _result = pcall(function()
			waiting:expect()
		end)
		if not _ok then
			if Clpp.isDef(_result, Promise.Error) then
				local problem: Promise.Error = _result
				print(Show(problem))
			else
				error(_result, 0)
			end
		end
	end
	local working: Promise.Promise<any> = Promise.resolve(1):andThen(function(_: number)
		print("começou")
		task.wait(1.0)
		print("nunca")
	end)
	working:cancel()
	local outer: Promise.Promise<any> = Promise.resolve(1):andThen(function(_: number): any
		return Later("a devolvida", 1.0)
	end)
	outer:cancel()
	local itself: { Promise.Promise<any> } = {}
	table.insert(itself, Promise.new(function(resolve: any, reject: any, onCancel: (() -> ()) -> boolean)
		task.wait(0.1)
		itself[1]:cancel()
		local isCancelled: boolean = onCancel(function()
			print("o hook tardio roda na hora")
		end)
		print(`já cancelada: {tostring(isCancelled)}`)
		resolve(1)
	end))
	task.wait(2.0)
	print(itself[1]:getStatus())
	local alone: Promise.Promise<string> = Later("sozinha", 0.5)
	local waiter: thread = task.spawn(function()
		alone:await()
		print("nunca")
	end)
	task.cancel(waiter)
	task.wait(1.0)
	print(alone:getStatus())
end

const function Tempo()
	local slow: Promise.Promise<string> = Later("lenta", 5.0)
	slow:timeout(1.0):catch_(function(reason: any)
		print(Show(reason))
	end)
	task.wait(2.0)
	print(slow:getStatus())
	print(Later("rápida", 0.5):timeout(1.0):expect())
	Promise.timeout(Later("outra", 5.0), 1.0, "cansei"):catch_(function(reason: any)
		print(Clpp.text(reason))
	end)
	task.wait(2.0)
	local stopped: Promise.Promise<string> = Later("parada", 5.0)
	local limited: Promise.Promise<string> = stopped:timeout(3.0)
	stopped:cancel()
	print(Show(limited:await().Error))
	local timer: Promise.Promise<number> = Promise.delay(1.0)
	timer:cancel()
	task.wait(2.0)
	print(timer:getStatus())
	print(Promise.resolve(9):now():expect())
	print(Show(Promise.delay(1.0):now():await().Error))
	print(Clpp.text(Promise.now(Promise.delay(1.0), "ainda não"):await().Error))
end

const function Varias()
	print(Clpp.text(Promise.all({ Later("x", 1.0), Later("y", 0.2), Promise.resolve("z") }):expect()))
	local none: { Promise.Promise<string> } = {}
	print(#Promise.all(none):expect())
	print(Clpp.text(Promise.all({ Later("perdedora", 5.0), Fails("uma falhou", 0.5) }):await().Error))
	local shared: Promise.Promise<string> = Later("dividida", 1.0)
	local other: Promise.Promise<any> = shared:andThen(function(name: string)
		print(`ainda chega: {name}`)
	end)
	print(Clpp.text(Promise.race({ shared, Later("primeira", 0.3) }):expect()))
	other:expect()
	print(Clpp.text(Promise.race({ Later("tarde", 1.0), Fails("rejeitou antes", 0.3) }):await().Error))
	print(Clpp.text(Promise.any({ Fails("e1", 0.1), Later("salvou", 0.5), Later("sobra", 3.0) }):expect()))
	print(Clpp.text(Promise.any({ Fails("e2", 0.5), Fails("e1", 0.1) }):await().Error))
	print(Clpp.text(Promise.some({ Later("s1", 1.0), Later("s2", 0.1), Later("s3", 0.5) }, 2):expect()))
	local dead: Promise.Promise<string> = Later("morta", 5.0)
	dead:cancel()
	print(Clpp.text(Promise.allSettled({ Later("ok", 0.5), Fails("não", 0.1), dead }):expect()))
	print(Show(Promise.all({ Later("espera", 1.0), dead }):await().Error))
	Promise.all({ Later("p", 5.0), Later("q", 5.0) }):cancel()
	Promise.allSettled({ Later("r", 5.0) }):cancel()
end

const function Tentativas()
	local counter: Counter = setmetatable({ Calls = 0 }, Counter) :: any
	print(Promise.retry(function(): Promise.Promise<string>
		counter.Calls += 1
		if counter.Calls < 3 then
			return Fails(`tentativa {counter.Calls}`, 0.1)
		end
		return Promise.resolve(`na {counter.Calls}a vez`)
	end, 5):expect())
	counter.Calls = 0
	local failed = Promise.retryWithDelay(function(): Promise.Promise<string>
		counter.Calls += 1
		return Fails(`tentativa {counter.Calls}`, 0.1)
	end, 3, 1.0):await()
	print(`{Clpp.text(failed.Error)} em {counter.Calls} chamadas`)
	counter.Calls = 0
	local always: () -> Promise.Promise<string> = function(): Promise.Promise<string>
		counter.Calls += 1
		return Fails("sempre", 0.1)
	end
	print(`{Clpp.text(Promise.retry(always, 3):await().Error)} em {counter.Calls} chamadas`)
	counter.Calls = 0
	print(`{Clpp.text(Promise.retry(always, 0):await().Error)} em {counter.Calls} chamada`)
	local stopped: Promise.Promise<string> = Promise.retry(function(): Promise.Promise<string>
		return Later("tentativa", 5.0)
	end, 3)
	stopped:cancel()
end

const function Evento(event: any)
	local next_: Promise.Promise<number> = Promise.fromEvent(event, nil)
	local big: Promise.Promise<number> = Promise.fromEvent(event, function(n: number): boolean
		return n > 5
	end)
	local never: Promise.Promise<number> = Promise.fromEvent(event, nil)
	never:cancel()
	print(`primeiro {next_:expect()}`)
	print(`maior que 5: {big:expect()}`)
end

const function SemTratar()
	local stop: () -> () = Promise.onUnhandledRejection(function(promise: Promise.Promise<any>, reason: any)
		print(`avisado: {promise:getStatus()} {Show(reason)}`)
	end)
	Promise.reject("ninguém viu")
	Promise.resolve(1):andThen(function(_: number)
		error("nem este", 0)
	end)
	Promise.reject("visto"):catch_(function(_: any)
		print("tratado")
	end)
	local late: Promise.Promise<any> = Promise.reject("tratado no mesmo quadro")
	late:catch_(function(_: any)
		print("tratado depois")
	end)
	Promise.reject("passou pelo finally"):finally(function(_: string)
		print("finally")
	end)
	task.wait(0.5)
	stop()
	Promise.reject("só o aviso")
end

return {
	Cancelamento = Cancelamento,
	Encadeamento = Encadeamento,
	Evento = Evento,
	Finalmente = Finalmente,
	Rejeicao = Rejeicao,
	Resolucao = Resolucao,
	SemTratar = SemTratar,
	Tempo = Tempo,
	Tentativas = Tentativas,
	Varias = Varias,
}

-- out/shared/Tipos.luau
--!strict
-- Gerado pelo Cluaupp a partir de src/shared/Tipos.clp. Não edite: edite o .clp.

----- Types -----
export type Save = {
	Name: string,
	Coins: number,
}

----- Definitions -----
const Save = {}
Save.__index = Save
Save.__name = "Save"

return {
	Save = Save,
}

