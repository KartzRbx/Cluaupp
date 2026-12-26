<< Um match sobre um valor que pode ser null: sem `_`, o null não entra em
<< nenhum caso, mesmo quando o match tem todas as variantes.
enum class Phase { Wait, Play(number round) }

void Show(optional<Phase> phase) {
    match (phase) {
        Phase::Wait => post("wait")
        Phase::Play(round) => post(`round ${round}`)
    }
}

string Name(optional<Phase> phase) {
    match (phase) {
        Phase::Wait => return "espera"
        Phase::Play(round) => return `jogo ${round}`
    }
    return "fora"
}

string Proved(optional<Phase> phase) {
    guard (phase != null) else {
        return "nada"
    }
    match (phase) {
        Phase::Wait => return "espera"
        Phase::Play(round) => return `jogo ${round}`
    }
    return ""
}

string WithNull(optional<Phase> phase) {
    match (phase) {
        null => return "nada"
        Phase::Wait => return "espera"
        Phase::Play(round) => return `jogo ${round}`
    }
    return ""
}

def Match {
    optional<Phase> Now = null

    void Tell() {
        match (@Now) {
            Phase::Wait => post("def wait")
            Phase::Play(round) => post(`def ${round}`)
        }
    }
}

for (optional<Phase> phase in array<optional<Phase>>(Phase::Wait, null, Phase::Play(2))) {
    Show(phase)
    post(`${Name(phase)}, ${Proved(phase)}, ${WithNull(phase)}`)
}
Match game = {}
game.Tell()
game.Now = Phase::Play(7)
game.Tell()
