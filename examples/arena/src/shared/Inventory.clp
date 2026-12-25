<< O inventário: espaços que empilham, com limite.
!as Inventory
link "./Items.clp" as Items
link @clpp.math as Math

export def Stack {
    string Item
    number Count
}

<< Lançado quando não cabe; nada entra no inventário.
export def InventoryFull {
    string Item
    number Missing
}

export def Inventory {
    number MaxSlots = 6
    array<Stack> Slots
    optional<func<string, number, void>> OnChange = null

    number Count(string item) {
        number total = 0
        for (Stack stack in @Slots) {
            if (stack.Item == item) {
                total += stack.Count
            }
        }
        return total
    }

    bool Has(string item, number amount) {
        return @Count(item) >= amount
    }

    << Quantos ainda cabem, contando os espaços vazios.
    number Room(string item) {
        number max = Items.Get(item).MaxStack
        number room = (@MaxSlots - len(@Slots)) * max
        for (Stack stack in @Slots) {
            if (stack.Item == item) {
                room += max - stack.Count
            }
        }
        return room
    }

    void Add(string item, number amount) {
        number room = @Room(item)
        if (room < amount) {
            report(InventoryFull { Item = item, Missing = amount - room })
        }
        number max = Items.Get(item).MaxStack
        number left = amount
        for (Stack stack in @Slots) {
            if (stack.Item == item and left > 0) {
                number moved = Math.min(left, max - stack.Count)
                stack.Count += moved
                left -= moved
            }
        }
        while (left > 0) {
            number moved = Math.min(left, max)
            push(@Slots, Stack { Item = item, Count = moved })
            left -= moved
        }
        @Changed(item)
    }

    << Tira tudo ou nada.
    bool Take(string item, number amount) {
        guard (@Has(item, amount)) else {
            return false
        }
        number left = amount
        number i = len(@Slots) - 1
        while (i >= 0 and left > 0) {
            Stack stack = @Slots[i]
            if (stack.Item == item) {
                number moved = Math.min(left, stack.Count)
                stack.Count -= moved
                left -= moved
                if (stack.Count == 0) {
                    remove(@Slots, i)
                }
            }
            i--
        }
        @Changed(item)
        return true
    }

    << Troca dois espaços de lugar, ou junta quando são do mesmo item.
    bool Move(number from, number to) {
        if (from == to or from < 0 or to < 0 or from >= len(@Slots) or to >= len(@Slots)) {
            return false
        }
        Stack source = @Slots[from]
        Stack target = @Slots[to]
        if (source.Item == target.Item) {
            number moved = Math.min(source.Count, Items.Get(source.Item).MaxStack - target.Count)
            target.Count += moved
            source.Count -= moved
            if (source.Count == 0) {
                remove(@Slots, from)
            }
        } else {
            @Slots[from] = target
            @Slots[to] = source
        }
        return true
    }

    string Describe() {
        string text = ""
        for (Stack stack in @Slots) {
            text = text .: `[${stack.Item} x${stack.Count}]`
        }
        return text == "" ? "vazio" : text
    }

    !private void Changed(string item) {
        if (@OnChange != null) {
            @OnChange(item, @Count(item))
        }
    }
}
