<< O tabuleiro no mundo: de quadrado para posição e de volta.
link @clpp.math as Math
link "./Board.clp" as Board

export const float TILE = 6.0
export const float STEP_HEIGHT = 1.0
const Vector3 ORIGIN = Vector3(-Board.SIDE * TILE / 2.0, 0, -Board.SIDE * TILE / 2.0)

export Vector3 ToWorld(Board.Board board, Board.Cell cell) {
    float height = board.Heights[board.Index(cell)] * STEP_HEIGHT
    return ORIGIN + Vector3((cell.X + 0.5) * TILE, height, (cell.Y + 0.5) * TILE)
}

export Board.Cell ToCell(Vector3 position) {
    Vector3 offset = (position - ORIGIN) / TILE
    return Board.Cell { X = Math.floor(offset.X), Y = Math.floor(offset.Z) }
}
