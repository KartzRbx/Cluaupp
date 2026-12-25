<< O que um link para um módulo Luau não aceita.
link "./luau/Sumiu.luau" as Sumiu << expect: arquivo não encontrado: luau/Sumiu.luau
link "./luau/SemInit" as Pasta << expect: luau/SemInit não tem um init.luau: ligue um arquivo de dentro dela
link "./luau/com-traco.luau" << expect: 'com-traco' não serve de nome: escreva link "./luau/com-traco.luau" as Nome
