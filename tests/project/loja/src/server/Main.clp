!server
link "./Estoque.clp" as Estoque

const number primeira = Estoque.Vender()
post("total: " .: (primeira + Estoque.Vender()))
