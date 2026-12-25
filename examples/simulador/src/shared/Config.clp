<< O equilíbrio do jogo: o que o servidor cobra e o que o cliente mostra.

export enum class UpgradeKind { Power, Luck, PetSlots }

export def UpgradeInfo {
    string Title
    string Icon
    float BaseCost
    << Quanto o preço cresce por nível: 1.15 é 15%.
    float Growth
    number MaxLevel
    float Step
}

export const array<UpgradeKind> UPGRADES = { UpgradeKind::Power, UpgradeKind::Luck, UpgradeKind::PetSlots }

export const dictionary<UpgradeKind, UpgradeInfo> INFO = {
    [UpgradeKind::Power] = UpgradeInfo { Title = "Força", Icon = "💪", BaseCost = 10.0, Growth = 1.15, MaxLevel = 200, Step = 1.0 },
    [UpgradeKind::Luck] = UpgradeInfo { Title = "Sorte", Icon = "🍀", BaseCost = 50.0, Growth = 1.35, MaxLevel = 40, Step = 0.02 },
    [UpgradeKind::PetSlots] = UpgradeInfo { Title = "Mascotes", Icon = "🐾", BaseCost = 250.0, Growth = 4.0, MaxLevel = 9, Step = 1.0 }
}

export const float REBIRTH_COST = 10_000.0
export const float REBIRTH_GROWTH = 8.0
export const float REBIRTH_BONUS = 0.5

export const float CLICKS_PER_SECOND = 12.0
export const number FIRST_PETS = 3
