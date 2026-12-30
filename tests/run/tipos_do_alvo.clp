<< `{ }` cria o def que a variável pede, e uma base com argumentos de tipo. É o
<< target_typing da CL++, com o Badge que alguns não recebem como optional.

def Mark {
    string Name = "shape"
    number Size = 100

    string Describe() {
        return @Name .: " " .: @Size
    }
}

def Box<T> {
    T Value
    array<T> History

    void Set(T value) {
        push(@History, @Value)
        @Value = value
    }
}

def Pair<K, V> {
    K Key
    V Value

    V Get() {
        return @Value
    }
}

def Inventory {
    array<string> Items
    number Gold = 5
}

def Player:Pair<number, string> {
    string Name
    number Health = 100
    Inventory Bag = { Gold = 10 }
    optional<Mark> Badge
    optional<Inventory> Spare


}


def Hero:Player {
    number Level = 1
}

Box<number> count = {}
count.Set(7)
count.Set(9)
post(count.Value .: " " .: len(count.History))

Box<string> label = { Value = "a" }
label.Set("b")
post(label.Value .: " " .: label.History)

Player ada = { Name = "Ada", Key = 1, Value = "first", Badge = { Name = "star", Size = 2 } }
post(ada.Name .: " " .: ada.Health .: " " .: ada.Key .: " " .: ada.Get())
post(ada.Bag.Gold .: " " .: (ada.Spare == null))
optional<Mark> badge = ada.Badge
if (badge != null) {
    post(badge.Describe())
}

Player bo = Player { Name = "Bo", Bag = { Items = { "sword" } } }
post(bo.Bag.Gold .: " " .: bo.Bag.Items)

Mark plain = {}
post(plain.Describe())

Hero zed = { Name = "Zed", Level = 3, Key = 9 }
post(zed.Name .: " " .: zed.Level .: " " .: zed.Key .: " " .: zed.Health)

optional<Player> maybe = { Name = "Cy" }
if (maybe != null) {
    post(maybe.Name)
}

dictionary<string, number> empty = {}
array<number> none = {}
post(len(empty) .: " " .: len(none))

void Local() {
    Inventory bag = { Items = { "a", "b" } }
    post(len(bag.Items) .: " " .: bag.Gold)
}
Local()
