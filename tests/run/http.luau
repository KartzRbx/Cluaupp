-- O HttpService de mentira dos testes: JSON de verdade, sem o Roblox.
local game = {}
do
	local HttpService = {}

	local function encode(value: any): string
		local kind = type(value)
		if value == nil then
			return "null"
		elseif kind == "string" then
			return '"' .. string.gsub(string.gsub(value, '[\\"]', "\\%0"), "\n", "\\n") .. '"'
		elseif kind ~= "table" then
			return tostring(value)
		elseif #value > 0 or next(value) == nil then
			local items = {}
			for _, item in value do
				table.insert(items, encode(item))
			end
			return "[" .. table.concat(items, ",") .. "]"
		end
		local items = {}
		for key, item in value do
			table.insert(items, encode(key) .. ":" .. encode(item))
		end
		-- O Roblox não promete uma ordem; aqui, a alfabética.
		table.sort(items)
		return "{" .. table.concat(items, ",") .. "}"
	end

	function HttpService:JSONEncode(value: any): string
		return encode(value)
	end

	function HttpService:JSONDecode(text: string): any
		local at = 1
		local decode

		local function skip()
			at = string.find(text, "[^%s]", at) or #text + 1
		end

		local function take(char: string): boolean
			skip()
			if string.sub(text, at, at) ~= char then
				return false
			end
			at += 1
			return true
		end

		local function expect(found: any)
			if not found then
				error("Can't parse JSON", 0)
			end
		end

		function decode(): any
			skip()
			if take("{") then
				local map = {}
				while not take("}") do
					local key = decode()
					expect(type(key) == "string" and take(":"))
					map[key] = decode()
					take(",")
				end
				return map
			elseif take("[") then
				local list = {}
				while not take("]") do
					table.insert(list, decode())
					take(",")
				end
				return list
			elseif take('"') then
				local from = at
				while string.sub(text, at, at) ~= '"' do
					expect(at <= #text)
					at += if string.sub(text, at, at) == "\\" then 2 else 1
				end
				at += 1
				return (string.gsub(string.gsub(string.sub(text, from, at - 2), "\\n", "\n"), '\\(["\\])', "%1"))
			end
			local word = string.match(text, "^[%w%.%+%-]+", at)
			expect(word)
			at += #(word :: string)
			if word == "true" then
				return true
			elseif word == "false" then
				return false
			elseif word == "null" then
				return nil
			end
			expect(tonumber(word))
			return tonumber(word)
		end

		return decode()
	end

	function game:GetService(name: string): any
		return assert(if name == "HttpService" then HttpService else nil, name)
	end
end

