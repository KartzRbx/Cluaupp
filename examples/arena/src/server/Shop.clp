<< A loja: o servidor confere preço, moedas e espaço antes de entregar.
!server
link "../shared/Items.clp" as Items
link "../shared/Inventory.clp" as Inventory
link "./Sessions.clp" as Sessions

enum class Sale {
    Done(string name, number total),
    NoItem,
    NotForSale(string name),
    TooPoor(number missing),
    NoRoom(number missing)
}

Sale TrySell(Sessions.Session session, string id, number amount) {
    optional<Items.ItemInfo> info = Items.Find(id)
    guard (info) else {
        return Sale::NoItem
    }
    if (info.Price == 0) {
        return Sale::NotForSale(info.Name)
    }
    number total = info.Price * amount
    if (session.Coins() < total) {
        return Sale::TooPoor(total - session.Coins())
    }
    try {
        session.Bag.Add(id, amount)
    } catch (Inventory.InventoryFull full) {
        return Sale::NoRoom(full.Missing)
    }
    session.Charge(total)
    return Sale::Done(info.Name, total)
}

<< A resposta que o cliente mostra.
export string Buy(Sessions.Session session, string id, number amount) {
    match (TrySell(session, id, amount)) {
        Sale::Done(name, total) => return `Comprou ${amount}x ${name} por ${total}`
        Sale::NoItem => return "Esse item não existe"
        Sale::NotForSale(name) => return `${name} não está à venda`
        Sale::TooPoor(missing) => return `Faltam ${missing} moedas`
        Sale::NoRoom(missing) => return `Não cabe: faltou espaço para ${missing}`
    }
    return ""
}
