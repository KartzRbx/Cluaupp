<< O const prende o nome, não o conteúdo: a lista que o código muda continua
<< mudando no Luau; a que ninguém muda sai congelada.
const array<number> LIST = { 1, 2 }
const dictionary<string, number> MAP = { a = 1 }
const array<string> FIXED = { "um", "dois" }

void Change() {
    push(LIST, 3)
    MAP["b"] = 2
    LIST[0] = 9
    MAP["a"]++
}
Change()
post(LIST)
post(MAP["a"] + MAP["b"])
post(FIXED)

array<string> names = { "ana", "bia", "caio" }
remove(names, find(names, "bia"))
post(names)
