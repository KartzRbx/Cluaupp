<< O que é salvo de cada jogador, e as contas sobre isso. Nada aqui fala com o
<< Roblox: o servidor chama, e só ele muda.
!as Progress
link @clpp.math as Math
link "./Catalog.clp" as Catalog
link "./Remotes.flare" as Remotes

<< Como uma compra acabou.
export enum class Purchase {
    Done(string name, number paid),
    TooPoor(number missing),
    AlreadyOwned(string name),
    Full(string name),
    NotFound
}

export def Pet {
    string Id
    u8 Level = 1
    bool IsEquipped
}

export def PlayerData {
    number Coins = 25
    << Tudo que já ganhou: é o que vale no placar.
    number Earned
    string Pickaxe = Catalog.FIRST_PICKAXE
    << Quantos de cada item; as picaretas valem 1.
    dictionary<string, u16> Items = { [Catalog.FIRST_PICKAXE] = 1 }
    array<Pet> Pets
    dictionary<Remotes.Upgrade, u8> Levels = {}

    number Level(Remotes.Upgrade upgrade) {
        return find(@Levels, upgrade) ? @Levels[upgrade] : 0
    }

    number Count(string id) {
        return find(@Items, id) ? @Items[id] : 0
    }

    number PetSlots() {
        return Catalog.FIRST_PET_SLOTS + @Level(Remotes.Upgrade::Kennel)
    }

    number EquippedPets() {
        number count = 0
        for (Pet pet in @Pets) {
            if (pet.IsEquipped) {
                count++
            }
        }
        return count
    }

    << A força de um golpe e quanto esperar até o próximo.
    number Power() {
        number extra = @Level(Remotes.Upgrade::Power)
        match (@Tool()) {
            Catalog.ItemKind::Pickaxe(power, _) => return power + extra
            _ => return 1 + extra
        }
    }

    float Cooldown() {
        match (@Tool()) {
            Catalog.ItemKind::Pickaxe(_, cooldown) => return cooldown
            _ => return 1.0
        }
    }

    Catalog.ItemKind Tool() {
        optional<Catalog.ItemInfo> item = Catalog.Find(@Pickaxe)
        return item != null ? item.Kind : Catalog.ItemKind::Pickaxe(1, 1.0)
    }

    float CriticalChance() {
        return @Level(Remotes.Upgrade::Luck) * 0.03
    }

    << 1.0 sem mascote nenhum.
    float PetBonus() {
        float bonus = 1.0
        for (Pet pet in @Pets) {
            optional<Catalog.ItemInfo> item = Catalog.Find(pet.Id)
            if (pet.IsEquipped and item != null) {
                match (item.Kind) {
                    Catalog.ItemKind::Pet(extra, _) => bonus += extra * pet.Level
                    _ => {}
                }
            }
        }
        return bonus
    }

    << `roll` vem de fora (0 a 1), para a conta ser a mesma nos testes.
    Catalog.Gain Reward(number coins, float multiplier, float roll) {
        bool isCritical = roll < @CriticalChance()
        float total = coins * @PetBonus() * multiplier * (isCritical ? 3.0 : 1.0)
        return Catalog.Gain { Coins = Math.floor(total), IsCritical = isCritical }
    }

    void Earn(number coins) {
        @Coins += coins
        @Earned += coins
    }

    Purchase BuyItem(string id) {
        optional<Catalog.ItemInfo> item = Catalog.Find(id)
        guard (item) else {
            return Purchase::NotFound
        }
        match (item.Kind) {
            Catalog.ItemKind::Pickaxe => {
                if (@Count(id) > 0) {
                    return Purchase::AlreadyOwned(item.Name)
                }
            }
            Catalog.ItemKind::Pet => {
                if (len(@Pets) >= Catalog.MAX_PETS) {
                    return Purchase::Full(item.Name)
                }
            }
            _ => {}
        }
        if (@Coins < item.Price) {
            return Purchase::TooPoor(item.Price - @Coins)
        }
        @Coins -= item.Price
        @Receive(item)
        return Purchase::Done(item.Name, item.Price)
    }

    void Receive(Catalog.ItemInfo item) {
        match (item.Kind) {
            Catalog.ItemKind::Pickaxe => {
                @Items[item.Id] = 1
                @Pickaxe = item.Id
            }
            Catalog.ItemKind::Pet => push(@Pets, Pet { Id = item.Id, IsEquipped = @EquippedPets() < @PetSlots() })
            Catalog.ItemKind::Potion => @Items[item.Id] = @Count(item.Id) + 1
        }
    }

    Purchase BuyUpgrade(Remotes.Upgrade upgrade) {
        Catalog.UpgradeInfo info = Catalog.UPGRADES[upgrade]
        number level = @Level(upgrade)
        if (level >= info.MaxLevel) {
            return Purchase::Full(info.Name)
        }
        number price = Catalog.UpgradePrice(upgrade, level)
        if (@Coins < price) {
            return Purchase::TooPoor(price - @Coins)
        }
        @Coins -= price
        @Levels[upgrade] = level + 1
        return Purchase::Done(info.Name, price)
    }

    << Só uma picareta que ele já tem.
    bool Equip(string id) {
        optional<Catalog.ItemInfo> item = Catalog.Find(id)
        guard (item != null and @Count(id) > 0 and Catalog.IsPickaxe(item)) else {
            return false
        }
        @Pickaxe = id
        return true
    }

    bool TogglePet(number index) {
        guard (index >= 0 and index < len(@Pets)) else {
            return false
        }
        Pet pet = @Pets[index]
        guard (pet.IsEquipped or @EquippedPets() < @PetSlots()) else {
            return false
        }
        pet.IsEquipped = not pet.IsEquipped
        return true
    }

    << Gasta uma poção e devolve o efeito dela; null se não tem.
    optional<Catalog.ItemKind> Drink(string id) {
        optional<Catalog.ItemInfo> item = Catalog.Find(id)
        guard (item != null and @Count(id) > 0) else {
            return null
        }
        match (item.Kind) {
            Catalog.ItemKind::Potion => {
                @Items[id] -= 1
                return item.Kind
            }
            _ => return null
        }
    }
}
