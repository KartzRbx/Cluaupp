-- Um agendador de mentira para testar a Promise. O tempo só anda no `advance`.
-- tests/run/equivalence.py põe os módulos gerados em MODULES e roda no `luau`.
local MODULES = {}
--MODULES--

----- Agendador -----
local queue, clock, count = {}, 0, 0
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		print("ERRO: " .. string.gsub(tostring(err), "^.-:%d+: ", ""))
	end
end
local function threadOf(fn)
	return if type(fn) == "thread" then fn else coroutine.create(fn)
end
local function later(delay, thread, ...)
	count += 1
	-- Como no Roblox, o que não espera nada ainda fica para o próximo quadro.
	table.insert(queue, { at = clock + math.max(delay, 1 / 60), order = count, thread = thread, args = table.pack(...) })
	return thread
end
local task = {
	spawn = function(fn, ...)
		local thread = threadOf(fn)
		resume(thread, ...)
		return thread
	end,
	delay = function(seconds, fn, ...)
		return later(seconds, threadOf(fn), ...)
	end,
	wait = function(seconds)
		later(seconds or 0, coroutine.running())
		return coroutine.yield()
	end,
	-- Fechar uma tarefa que está rodando é erro, aqui e no Roblox.
	cancel = function(thread)
		assert(coroutine.close(thread))
		for at = #queue, 1, -1 do
			if queue[at].thread == thread then
				table.remove(queue, at)
			end
		end
	end,
}
local function advance(seconds)
	local limit = clock + seconds
	while true do
		local best
		for at, item in queue do
			if item.at <= limit and (not best or item.at < queue[best].at or (item.at == queue[best].at and item.order < queue[best].order)) then
				best = at
			end
		end
		if not best then
			break
		end
		local item = table.remove(queue, best)
		clock = math.max(clock, item.at)
		resume(item.thread, table.unpack(item.args, 1, item.args.n))
	end
	clock = limit
end
local os = {
	clock = function()
		return clock
	end,
}

----- Evento -----
local event = { handlers = {} }
function event:Connect(fn)
	table.insert(self.handlers, fn)
	return {
		Disconnect = function()
			local at = table.find(self.handlers, fn)
			if at then
				table.remove(self.handlers, at)
			end
		end,
	}
end
function event:Fire(...)
	for _, fn in table.clone(self.handlers) do
		task.spawn(fn, ...)
	end
end

----- Módulos -----
local function node(path)
	return setmetatable({}, {
		__index = function(_, key)
			if key == "Parent" then
				return node(string.match(path, "^(.*)/[^/]*$") or "")
			end
			local place = if path == "" then key else `{path}/{key}`
			return node(if place == "Shared" then "shared" elseif place == "Cluaupp" then "include" else place)
		end,
		__call = function()
			return path
		end,
	})
end
local game = {
	GetService = function()
		return node("")
	end,
}
local start = 0
local function say(...)
	print(string.format("[%.1fs]", clock - start), ...)
end
local function shout(...)
	say("AVISO", ...)
end
local loaded = {}
local function require(target)
	local path = target()
	if loaded[path] == nil then
		loaded[path] = assert(MODULES[path], path)(game, node(path), require, task, os, say, shout) or true
	end
	return loaded[path]
end
local tests = require(node("server/Testes"))

----- As situações -----
local function run(name, ...)
	print("\n== " .. name)
	start = clock
	local isDone = false
	local args = table.pack(...)
	task.spawn(function()
		tests[name](table.unpack(args, 1, args.n))
		isDone = true
	end)
	advance(60)
	if not isDone then
		print("NÃO TERMINOU")
	end
	if #queue > 0 then
		print("SOBROU no agendador: " .. #queue)
	end
end

run("Resolucao")
run("Rejeicao")
run("Encadeamento")
run("Finalmente")
run("Cancelamento")
run("Tempo")
run("Varias")
run("Tentativas")
task.delay(1, function()
	event:Fire(3)
	event:Fire(9)
	event:Fire(10)
end)
run("Evento", event)
print("conexões que sobraram: " .. #event.handlers)
run("SemTratar")
