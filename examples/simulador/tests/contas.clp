<< As contas do jogo, sem o Roblox: clpp-boot tests/contas.clp
<< A suíte roda este arquivo na CL++ e no Luau e compara.
link "../src/shared/Board.clp" as Board
link "../src/shared/Config.clp" as Config
link "../src/shared/Numbers.clp" as Numbers
link "../src/shared/Progress.clp" as Progress

for (float value in { 0.0, 7.9, 999.0, 1000.0, 1250.0, 1500.0, 12_345.0, 999_999.0, 3.4e6, 1.0e9, 7.77e35, 1.0e40, -2500.0 }) {
    post(Numbers.Short(value))
}
for (number value in { 0, 12, 1234, 1234567, -98765, 100 }) {
    post(Numbers.Grouped(value))
}
post(Numbers.Clock(95) .: " " .: Numbers.Clock(600) .: " " .: Numbers.Clock(9))

Progress.Progress progress = {}
void Show(Progress.Purchase result) {
    match (result) {
        Progress.Purchase::Bought(level, paid) => post(`nível ${level} por ${paid}`)
        Progress.Purchase::TooExpensive(missing) => post(`faltam ${missing}`)
        Progress.Purchase::MaxLevel => post("no máximo")
    }
}
Show(progress.Buy(Config.UpgradeKind::Power))
for (number i in 0 .. 400) {
    progress.Click((i % 10) / 10.0)
    if (i % 25 == 0) {
        for (Config.UpgradeKind kind in Config.UPGRADES) {
            Show(progress.Buy(kind))
        }
    }
}
post(progress.Coins)
post(progress.Buy(Config.UpgradeKind::PetSlots))
post(progress.PetSlots() .: " " .: progress.CoinsPerClick() .: " " .: progress.LuckChance())
post(progress.Rebirth())
progress.Coins = progress.RebirthCost()
post(progress.Rebirth() .: " " .: progress.Coins .: " " .: progress.Multiplier() .: " " .: progress.RebirthCost())
progress.Coins = 1.0e30
while (progress.Level(Config.UpgradeKind::PetSlots) < 9) {
    progress.Buy(Config.UpgradeKind::PetSlots)
}
Show(progress.Buy(Config.UpgradeKind::PetSlots))

for (number seed in { 1, 77, 4242 }) {
    Board.Board board = Board.Generate(seed)
    array<i16> distance = board.Flood(Board.Cell {})
    number reached = 0
    number farthest = 0
    for (number i in 0 .. len(distance)) {
        if (distance[i] >= 0) {
            reached++
            if (distance[i] > distance[farthest]) {
                farthest = i
            }
        }
    }
    Board.Cell goal = board.At(farthest)
    array<Board.Cell> path = board.Path(Board.Cell {}, goal)
    post(`mapa ${seed}: ${reached} livres, o mais longe a ${distance[farthest]} em ${goal.X},${goal.Y}, caminho de ${len(path)}`)
    string steps = ""
    for (Board.Cell cell in path) {
        steps = steps .: cell.X .: "," .: cell.Y .: " "
    }
    post(steps)
    post(len(board.Path(Board.Cell {}, Board.Cell { X = -1, Y = 3 })))
}
