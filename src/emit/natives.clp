<<[ A biblioteca padrão da CL++ em Luau: "módulo.função" -> "molde|tipo".
    No molde, $1, $2... são os argumentos. No tipo: T1 é o tipo do argumento
    1; E1 o do elemento do array 1; K1 e V1, chave e valor do dicionário 1.
    O `+ 0` troca o -0 do Luau por 0: o jogador leria "-0".
]>>
!as Natives

const dictionary<string, string> TABLE = {
    ["math.pi"] = "math.pi|float",
    ["math.tau"] = "2 * math.pi|float",
    ["math.e"] = "math.exp(1)|float",
    ["math.huge"] = "math.huge|float",
    ["math.nan"] = "0 / 0|float",
    ["math.epsilon"] = "2 ^ -52|float",
    ["math.maxInt"] = "9007199254740991|number",
    ["math.minInt"] = "-9007199254740991|number",
    ["math.abs"] = "math.abs($1)|T1",
    ["math.sign"] = "math.sign($1)|number",
    ["math.floor"] = "math.floor($1)|number",
    ["math.ceil"] = "math.ceil($1) + 0|number",
    ["math.round"] = "math.round($1) + 0|number",
    ["math.trunc"] = "Clpp.trunc($1)|number",
    ["math.fract"] = "math.fmod($1, 1) + 0|float",
    ["math.sqrt"] = "math.sqrt($1)|float",
    ["math.cbrt"] = "Clpp.cbrt($1)|float",
    ["math.pow"] = "math.pow($1, $2)|float",
    ["math.exp"] = "math.exp($1)|float",
    ["math.log"] = "math.log($1)|float",
    ["math.log2"] = "math.log($1, 2)|float",
    ["math.log10"] = "math.log10($1)|float",
    ["math.sin"] = "math.sin($1)|float",
    ["math.cos"] = "math.cos($1)|float",
    ["math.tan"] = "math.tan($1)|float",
    ["math.asin"] = "math.asin($1)|float",
    ["math.acos"] = "math.acos($1)|float",
    ["math.atan"] = "math.atan($1)|float",
    ["math.atan2"] = "math.atan2($1, $2)|float",
    ["math.sinh"] = "math.sinh($1)|float",
    ["math.cosh"] = "math.cosh($1)|float",
    ["math.tanh"] = "math.tanh($1)|float",
    ["math.hypot"] = "math.sqrt(($1) ^ 2 + ($2) ^ 2)|float",
    ["math.min"] = "math.min($1, $2)|T1",
    ["math.max"] = "math.max($1, $2)|T1",
    ["math.clamp"] = "math.clamp($1, $2, $3)|T1",
    ["math.lerp"] = "math.lerp($1, $2, $3)|float",
    ["math.deg"] = "math.deg($1)|float",
    ["math.rad"] = "math.rad($1)|float",
    ["math.isNan"] = "math.isnan($1)|bool",
    ["math.isInf"] = "math.isinf($1)|bool",
    ["math.random"] = "math.random()|float",
    ["math.randomInt"] = "math.random($1, $2)|number",
    ["math.seed"] = "math.randomseed($1)|void",

    ["text.trim"] = "Clpp.trim($1)|string",
    ["text.trimStart"] = "Clpp.trimStart($1)|string",
    ["text.trimEnd"] = "Clpp.trimEnd($1)|string",
    ["text.lower"] = "Clpp.lower($1)|string",
    ["text.upper"] = "Clpp.upper($1)|string",
    ["text.contains"] = "string.find($1, $2, 1, true) ~= nil|bool",
    ["text.startsWith"] = "Clpp.startsWith($1, $2)|bool",
    ["text.endsWith"] = "Clpp.endsWith($1, $2)|bool",
    ["text.indexOf"] = "Clpp.indexOf($1, $2)|number",
    ["text.lastIndexOf"] = "Clpp.lastIndexOf($1, $2)|number",
    ["text.count"] = "Clpp.countText($1, $2)|number",
    ["text.replace"] = "Clpp.replace($1, $2, $3)|string",
    ["text.split"] = "string.split($1, $2)|array<string>",
    ["text.join"] = "table.concat($1, $2)|string",
    ["text.repeat"] = "string.rep($1, $2)|string",
    ["text.reverse"] = "Clpp.reverseText($1)|string",
    ["text.chars"] = "Clpp.chars($1)|array<string>",
    ["text.code"] = "utf8.codepoint($1)|number",
    ["text.fromCode"] = "utf8.char($1)|string",
    ["text.padLeft"] = "Clpp.pad($1, $2, $3, true)|string",
    ["text.padRight"] = "Clpp.pad($1, $2, $3, false)|string",
    ["text.toNumber"] = "Clpp.toNumber($1)|number",
    ["text.isNumber"] = "tonumber($1) ~= nil|bool",

    ["table.keys"] = "Clpp.keys($1)|array<K1>",
    ["table.values"] = "Clpp.values($1)|array<V1>",
    ["table.has"] = "$1[$2] ~= nil|bool",
    ["table.get"] = "Clpp.getOr($1, $2, $3)|T3",
    ["table.merge"] = "Clpp.merge($1, $2)|T1",
    ["table.copy"] = "table.clone($1)|T1",
    ["table.reverse"] = "Clpp.reverse($1)|T1",
    ["table.sorted"] = "Clpp.sorted($1)|T1",
    ["table.contains"] = "table.find($1, $2) ~= nil|bool",
    ["table.indexOf"] = "(table.find($1, $2) or 0) - 1|number",
    ["table.count"] = "Clpp.count($1, $2)|number",
    ["table.slice"] = "Clpp.slice($1, $2, $3)|T1",
    ["table.concat"] = "Clpp.concat($1, $2)|T1",
    ["table.unique"] = "Clpp.unique($1)|T1",
    ["table.range"] = "Clpp.range($1, $2)|array<number>",
    ["table.fill"] = "table.create($1, $2)|array<T2>",
    ["table.sum"] = "Clpp.sum($1)|E1",
    ["table.min"] = "math.min(table.unpack($1))|E1",
    ["table.max"] = "math.max(table.unpack($1))|E1",
    ["table.isEmpty"] = "next($1) == nil|bool",

    ["time.now"] = "os.time()|float",
    ["time.millis"] = "math.floor(os.clock() * 1000)|number",
    ["time.date"] = "Clpp.date($1)|dictionary<string,number>",
    ["time.format"] = "os.date(\"!%Y-%m-%d %H:%M:%S\", $1) :: string|string",
    ["time.clock"] = "os.clock()|float",

    ["random.seed"] = "math.randomseed($1)|void",
    ["random.int"] = "math.random($1, $2)|number",
    ["random.float"] = "math.random()|float",
    ["random.chance"] = "math.random() < $1|bool",
    ["random.choice"] = "Clpp.choice($1)|E1",
    ["random.shuffle"] = "Clpp.shuffle($1)|T1",

    ["json.parse"] = "HttpService:JSONDecode($1)|any",
    ["json.stringify"] = "HttpService:JSONEncode($1)|string",
    ["json.pretty"] = "Clpp.prettyJson(HttpService:JSONEncode($1))|string"
}

<< O que usar no lugar de um módulo que não existe no Roblox.
const dictionary<string, string> REFUSED = {
    ["fs"] = "o Roblox não tem arquivos: use DataStoreService",
    ["path"] = "o Roblox não tem arquivos",
    ["io"] = "o Roblox não tem terminal: use post e warn",
    ["env"] = "o Roblox não tem variáveis de ambiente",
    ["process"] = "o Roblox não abre programas",
    ["sys"] = "o Roblox não mostra a máquina: use Stats ou RunService",
    ["notify"] = "use StarterGui.SetCore(\"SendNotification\", ...)",
    ["net"] = "use HttpService ou RemoteEvent",
    ["https"] = "use HttpService",
    ["crypto"] = "não existe no Roblox",
    ["regex"] = "não existe no Roblox: use as funções de @clpp.text",
    ["tasks"] = "use wait(), spawn() e delay(), que já existem sem link"
}

<< "molde|tipo", ou "" quando a função não existe no Roblox.
export string Lookup(string module, string name) {
    string key = module .: "." .: name
    if (find(TABLE, key)) {
        return TABLE[key]
    }
    return ""
}

<< Por que o módulo é recusado, ou "" quando ele pode ser usado.
export string Refusal(string module) {
    if (find(REFUSED, module)) {
        return REFUSED[module]
    }
    return ""
}
