<< Luau escrito por engano que o parser entende: nomes e tipos.
!client
link @roblox.Players as Players

local count = 1                                         << expect: uma variável começa pelo tipo
boolean ready = true                                    << expect: use bool
Part part = Part {}
part.Parent = nil                                       << expect: o nada da CL++ é null
string name = "a" .. "b"                                << expect: para juntar textos, use .:
post("a" .. name)                                       << expect: para juntar textos, use .:
