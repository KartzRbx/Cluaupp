<< O caminho até a moeda mais perto, desenhado no chão.
!client
link "../shared/Board.clp" as Board
link "../shared/Map.clp" as Map

const Color3 GLOW = Color3.fromRGB(120, 230, 255)

export def Trail {
    Board.Board Board
    array<Part> Dots = {}

    Part Dot(number index) {
        while (len(@Dots) <= index) {
            push(@Dots, Part {
                Name = "Rastro",
                Size = Vector3(1.2, 0.2, 1.2),
                Color = GLOW,
                Material = Enum.Material::Neon,
                Anchored = true,
                CanCollide = false,
                CanQuery = false,
                Parent = Workspace
            })
        }
        return @Dots[index]
    }

    void Show(Vector3 from, Board.Cell goal) {
        array<Board.Cell> path = @Board.Path(Map.ToCell(from), goal)
        number used = 0
        for (Board.Cell cell in path) {
            Part dot = @Dot(used)
            dot.Position = Map.ToWorld(@Board, cell) + Vector3(0, 0.2, 0)
            dot.Transparency = 0.2 + used * 0.02
            used++
        }
        for (number i in used .. len(@Dots)) {
            @Dots[i].Transparency = 1
        }
    }
}
