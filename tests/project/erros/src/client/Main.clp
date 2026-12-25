!client
link "../server/Cofre.clp" as Cofre
link "../corpo/Pulo.clp" as Pulo
link "../shared/Itens.clp" as Itens
post(Itens.Secreto() + Itens.Nada)
auto item = Itens.Item(1)
post(Cofre.Segredo() + Pulo.Altura())
optional<Itens.Oculto> oculto = null
