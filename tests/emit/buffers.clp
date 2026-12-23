<< Números com tamanho dentro de arrays e de value defs moram em buffers.

value def Voxel {
    u8 Block
    i16 Height
}

def Chunk {
    array<u8> Blocks = {}
    array<Voxel> Voxels = {}

    number Total() {
        array<Voxel> voxels = @Voxels
        number total = 0
        for (number i in 0 .. len(voxels)) {
            total += voxels[i].Height
        }
        for (u8 block in @Blocks) {
            total += block
        }
        return total
    }
}

void Raise(array<i16> heights, number by) {
    for (number i in 0 .. len(heights)) {
        heights[i] += by
    }
}

number Sum(array<i16> heights) {
    number sum = 0
    for (i16 height in heights) {
        sum += height
    }
    return sum
}

array<i16> heights = { 10, 20, 30 }
Raise(heights, 5)
post("sum " .: Sum(heights))

Chunk chunk = {}
push(chunk.Voxels, Voxel { Block = 1, Height = -4 })
post(chunk.Total())
