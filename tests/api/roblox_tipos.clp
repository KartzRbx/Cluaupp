<< Tipos de dados que não são classes: os pontos de um caminho, um Content.
Vector3 Above(PathWaypoint point) {
    return point.Position + Vector3(0, 3, 0)
}

number Doors(array<PathWaypoint> points) {
    number count = 0
    for (PathWaypoint point in points) {
        if (point.Label == "porta") {
            count++
        }
    }
    return count
}

Content picture = Content.fromAssetId(123)
post(picture.Uri != null)
Vector3int16 corner = Vector3int16(1, 2, 3) + Vector3int16(1, 0, 0)
post(corner.X)
