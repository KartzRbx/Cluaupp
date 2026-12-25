<< O arquivo ligado por enganos.fail.clp.
export def Item {
    string Name = "x"
}
export enum class Rank { Novice, Hero(string title) }
export number Count(array<Item> list) { return len(list) }
export const number MAX = 3
