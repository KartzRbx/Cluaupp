<< As moedas, as melhorias e os renascimentos de um jogador. Só contas: o
<< servidor manda, e o cliente usa as mesmas para mostrar os preços.
link @clpp.math as Math
link "./Config.clp" as Config

export enum class Purchase {
    Bought(number level, float paid),
    TooExpensive(float missing),
    MaxLevel
}

export def Progress {
    float Coins
    number Rebirths
    dictionary<Config.UpgradeKind, number> Levels = {}

    number Level(Config.UpgradeKind kind) {
        return find(@Levels, kind) ? @Levels[kind] : 0
    }

    float Cost(Config.UpgradeKind kind) {
        Config.UpgradeInfo info = Config.INFO[kind]
        return Math.floor(info.BaseCost * Math.pow(info.Growth, @Level(kind)))
    }

    float Bonus(Config.UpgradeKind kind) {
        return Config.INFO[kind].Step * @Level(kind)
    }

    float Multiplier() {
        return 1.0 + @Rebirths * Config.REBIRTH_BONUS
    }

    float CoinsPerClick() {
        return (1.0 + @Bonus(Config.UpgradeKind::Power)) * @Multiplier()
    }

    float LuckChance() {
        return Math.min(@Bonus(Config.UpgradeKind::Luck), 0.8)
    }

    number PetSlots() {
        return Config.FIRST_PETS + @Level(Config.UpgradeKind::PetSlots)
    }

    float RebirthCost() {
        return Config.REBIRTH_COST * Math.pow(Config.REBIRTH_GROWTH, @Rebirths)
    }

    << `roll` vem de fora (0 a 1): a conta fica igual nos testes.
    float Click(float roll) {
        float gain = @CoinsPerClick()
        if (roll < @LuckChance()) {
            gain *= 5.0
        }
        @Coins += gain
        return gain
    }

    Purchase Buy(Config.UpgradeKind kind) {
        number level = @Level(kind)
        if (level >= Config.INFO[kind].MaxLevel) {
            return Purchase::MaxLevel
        }
        float cost = @Cost(kind)
        if (@Coins < cost) {
            return Purchase::TooExpensive(cost - @Coins)
        }
        @Coins -= cost
        @Levels[kind] = level + 1
        return Purchase::Bought(level + 1, cost)
    }

    bool Rebirth() {
        guard (@Coins >= @RebirthCost()) else {
            return false
        }
        @Coins = 0.0
        << `{}` aqui viraria um array no interpretador da CL++.
        @Levels = dictionary<Config.UpgradeKind, number>()
        @Rebirths++
        return true
    }
}
