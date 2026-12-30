number level = 2
string name = match (level) { 1 => "um"  _ => "muitos" }  << expect: um match não é um valor: escreva o return, ou mude a variável, dentro de cada caso
post(name)
