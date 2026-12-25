!client
link "../server/Segredo.luau" as Segredo
link "../../Fora.luau" as Fora
export void Usar() {
    Fora.Abrir(Segredo.valor)
}
