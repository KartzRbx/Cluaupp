<<[ Limpeza: guarda o que precisa ser desfeito e desfaz tudo de uma vez.

    A API é a do Janitor, de howmanysmall
    (https://github.com/howmanysmall/Janitor). O código é do Cluaupp. O que
    muda está em docs/libs.md.
]>>
!as Janitor

<< Um item e como ele é desfeito.
def Entry {
    any Object
    any MethodName
}

const string LINK = "LinkToInstance"

export def Janitor {
    << Se está limpando agora.
    bool CurrentlyCleaning
    << Daqui para baixo é interno.
    array<Entry> Items
    dictionary<any, Entry> Named = {}
    bool IsDestroyed

    << Guarda um item e devolve ele. `methodName` é o método que desfaz o item,
    << ou true para chamar a função ou cancelar a tarefa; null descobre pelo
    << tipo. Com um `index`, o que estava nele é desfeito antes.
    any Add(any object, any methodName, any index) {
        any chosen = methodName
        if (chosen == null) {
            chosen = DefaultMethod(object)
        }
        if (index != null) {
            @Remove(index)
        }
        << Depois do Destroy, o que chega é desfeito na hora em vez de vazar.
        if (@IsDestroyed) {
            Undo(Entry { Object = object, MethodName = chosen })
        } else if (index != null) {
            @Named[index] = Entry { Object = object, MethodName = chosen }
        } else {
            push(@Items, Entry { Object = object, MethodName = chosen })
        }
        return object
    }

    << O item desse índice, ou null.
    any Get(any index) {
        if (find(@Named, index)) {
            return @Named[index].Object
        }
        return null
    }

    << Desfaz só o item desse índice.
    Janitor Remove(any index) {
        if (find(@Named, index)) {
            Entry entry = @Named[index]
            remove(@Named, index)
            Undo(entry)
        }
        return @this
    }

    << Esquece o item desse índice sem desfazer.
    Janitor RemoveNoClean(any index) {
        if (find(@Named, index)) {
            remove(@Named, index)
        }
        return @this
    }

    Janitor RemoveList(array<any> indices) {
        for (any index in indices) {
            @Remove(index)
        }
        return @this
    }

    Janitor RemoveListNoClean(array<any> indices) {
        for (any index in indices) {
            @RemoveNoClean(index)
        }
        return @this
    }

    << Uma cópia congelada dos itens que têm índice.
    dictionary<any, any> GetAll() {
        dictionary<any, any> all = {}
        for (any index in @Named) {
            all[index] = @Named[index].Object
        }
        return freeze(all)
    }

    << Desfaz tudo, do último para o primeiro. Pode ser usado de novo depois.
    void Cleanup() {
        if (@CurrentlyCleaning) {
            return
        }
        @CurrentlyCleaning = true
        dictionary<any, Entry> named = @Named
        @Named = {}
        for (any index in named) {
            Undo(named[index])
        }
        << O que for guardado durante a limpeza também sai.
        while (len(@Items) > 0) {
            Undo(pop(@Items))
        }
        @CurrentlyCleaning = false
    }

    << Limpa e não guarda mais nada.
    void Destroy() {
        @IsDestroyed = true
        @Cleanup()
    }

    << Limpa quando a instância for destruída. Uma ligação nova troca a
    << anterior, a não ser com `allowMultiple`.
    RBXScriptConnection LinkToInstance(Instance object, bool allowMultiple) {
        RBXScriptConnection connection = object.Destroying.Connect(func() {
            @Cleanup()
        })
        if (allowMultiple) {
            @Add(connection, "Disconnect", null)
        } else {
            @Add(connection, "Disconnect", LINK)
        }
        return connection
    }

    << Liga várias; o Janitor devolvido desfaz as ligações.
    Janitor LinkToInstances(array<Instance> objects) {
        Janitor links = Janitor {}
        for (Instance object in objects) {
            links.Add(@LinkToInstance(object, true), "Disconnect", null)
        }
        return links
    }
}

<< Se o valor é um Janitor.
export bool Is(any object) {
    return object:is<Janitor>
}

any DefaultMethod(any object) {
    if (object:is<func> or object:is<thread>) {
        return true
    }
    if (object:is<RBXScriptConnection>) {
        return "Disconnect"
    }
    return "Destroy"
}

<< Um item com defeito não impede os outros de serem desfeitos.
void Undo(Entry entry) {
    any object = entry.Object
    any methodName = entry.MethodName
    try {
        if (methodName:is<string>) {
            string name = methodName
            func method = object[name]
            method(object)
        } else if (object:is<thread>) {
            cancel(object)
        } else {
            object()
        }
    } catch (problem) {
        warn("Janitor: " .: problem)
    }
}
