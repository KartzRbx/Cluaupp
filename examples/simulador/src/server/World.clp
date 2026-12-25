<< Constrói o tabuleiro. Uma peça por quadrado, todas ancoradas.
!server
link @clpp.math as Math
link "../shared/Board.clp" as Board
link "../shared/Map.clp" as Map

Color3 ColorOf(u8 tile, number height) {
    match (tile) {
        Board.WALL => return Color3.fromRGB(98, 88, 120)
        Board.WATER => return Color3.fromRGB(70, 150, 220)
        _ => return Color3.fromRGB(110 + height * 12, 190, 120)
    }
}

export Folder Build(Board.Board board) {
    Folder folder = Folder { Name = "Tabuleiro" }
    for (number i in 0 .. len(board.Tiles)) {
        u8 tile = board.Tiles[i]
        Vector3 top = Map.ToWorld(board, board.At(i))
        float extra = tile == Board.WALL ? 6.0 : 0.0
        Part {
            Name = `Quadrado${i}`,
            Anchored = true,
            Size = Vector3(Map.TILE, 4.0 + extra, Map.TILE),
            Position = top - Vector3(0, 2.0 - extra / 2.0, 0),
            Color = ColorOf(tile, board.Heights[i]),
            Material = tile == Board.WATER ? Enum.Material::Glass : Enum.Material::SmoothPlastic,
            CanCollide = tile != Board.WATER,
            TopSurface = Enum.SurfaceType::Smooth,
            Parent = folder
        }
    }
    folder.Parent = Workspace
    return folder
}

export void PlaceSpawn(Board.Board board) {
    SpawnLocation {
        Name = "Inicio",
        Anchored = true,
        Neutral = true,
        Size = Vector3(Map.TILE, 1, Map.TILE),
        Position = Map.ToWorld(board, Board.Cell { X = 1, Y = 1 }) + Vector3(0, 0.5, 0),
        Parent = Workspace
    }
}
