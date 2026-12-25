<< Mola amortecida: chega no alvo sem depender do FPS (a conta exata, não a
<< aproximada por passos).
!client
link @clpp.math as Math

export def Spring {
    Vector3 Position = Vector3.zero
    Vector3 Velocity = Vector3.zero
    Vector3 Target = Vector3.zero
    << Voltas por segundo.
    float Speed = 3.0

    << Amortecimento crítico: o mais rápido que não passa do alvo.
    Vector3 Update(float step) {
        float omega = @Speed * Math.tau
        float decay = Math.exp(-omega * step)
        Vector3 offset = @Position - @Target
        Vector3 pull = @Velocity + offset * omega
        @Position = @Target + (offset + pull * step) * decay
        @Velocity = (@Velocity - pull * omega * step) * decay
        return @Position
    }

    void Impulse(Vector3 push) {
        @Velocity += push
    }
}
