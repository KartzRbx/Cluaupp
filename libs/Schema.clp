<<[ Transforma um def em tabelas simples, que um DataStore guarda, e de volta.

    Quem preenche é o Cluaupp: `Schema.Schema<PlayerData> s = {}` já sabe os
    campos de PlayerData. No build ele recusa um campo que não dá para salvar
    (uma Part, uma função).
]>>
!as Schema

export def Schema<T> {
    << Um T novo, só com os valores padrão.
    func<T> New
    << Tabelas, textos, números e booleanos. Dá erro com NaN ou infinito.
    func<T, any> Save
    << O T de volta: um campo que faltar fica com o padrão, e um valor de
    << outro tipo dá erro.
    func<any, T> Load
}
