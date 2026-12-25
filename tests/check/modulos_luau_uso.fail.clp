<< O checker não lê o módulo Luau, mas continua conferindo o resto do arquivo.
link "./luau/Sozinho.server.luau" as Sozinho << expect: é um script, não um módulo: só um .luau sem .server no nome pode ser ligado
link "./luau/Modulo.luau"

auto objeto = Modulo.novo()
objeto.Qualquer(1, "dois").Coisa = Modulo.Grupo.nada
Modulo.Tipo tipado = objeto
tipado.Outro()
number n = "texto" << expect: number
post(Sozinho)
