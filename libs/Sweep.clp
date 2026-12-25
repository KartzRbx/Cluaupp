<<[ Limpeza: guarda o que precisa ser desfeito e desfaz tudo de uma vez.

    Aceita instâncias, conexões da Roblox, funções, tarefas do Task e qualquer
    def com um `void Destroy()` (os do Spark e outro Sweep, por exemplo).
]>>
!as Sweep

link @roblox.task as Task

<< Qualquer def que se desfaz sozinho.
export def Destroyable = {
    void Destroy()
}

export def Sweep {
    array<any> Items
    dictionary<string, any> Named
    bool IsDestroyed

    << Depois do Destroy, o que chega é desfeito na hora em vez de vazar.
    void Add(any item) {
        if (@IsDestroyed) {
            Undo(item)
            return
        }
        push(@Items, item)
    }

    << Guarda com um nome; o que estava nesse nome é desfeito antes.
    void Set(string name, any item) {
        @Remove(name)
        if (@IsDestroyed) {
            Undo(item)
            return
        }
        @Named[name] = item
    }

    << Desfaz só o que está nesse nome.
    void Remove(string name) {
        if (find(@Named, name)) {
            any item = @Named[name]
            remove(@Named, name)
            Undo(item)
        }
    }

    << Desfaz tudo, do último para o primeiro. Pode ser usado de novo depois.
    void Clean() {
        dictionary<string, any> named = @Named
        @Named = {}
        for (string name in named) {
            Undo(named[name])
        }
        << O que for guardado durante a limpeza também sai.
        while (len(@Items) > 0) {
            Undo(pop(@Items))
        }
    }

    << Limpa e não guarda mais nada.
    void Destroy() {
        @IsDestroyed = true
        @Clean()
    }

    << Destrói este Sweep quando a instância for destruída.
    void LinkTo(Instance owner) {
        @Add(owner.Destroying.Once(func() {
            @Destroy()
        }))
    }
}

<< Um item com defeito não impede os outros de serem desfeitos.
void Undo(any item) {
    try {
        if (item:is<Instance>) {
            item.Destroy()
        } else if (item:is<RBXScriptConnection>) {
            item.Disconnect()
        } else if (item:is<func>) {
            item()
        } else if (item:is<thread>) {
            Task.cancel(item)
        } else {
            Destroyable thing = item
            thing.Destroy()
        }
    } catch (problem) {
        warn("Sweep: " .: problem)
    }
}
