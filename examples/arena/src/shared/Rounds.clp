<< A máquina da partida: esperando, contagem, jogando e fim.
!as Rounds
link @clpp.math as Math

export const number MIN_PLAYERS = 2
const float COUNTDOWN = 5.0
const float ROUND_TIME = 90.0
const float ENDING_TIME = 6.0

<< Quantos inimigos cada onda tem; a última se repete.
export const array<u8> WAVES = { 3, 5, 8, 12 }

export enum class Outcome {
    Victory(string winner),
    Defeat,
    TimeUp
}

export enum class Phase {
    Waiting,
    Countdown(float endsAt),
    Playing(float endsAt, number wave),
    Ending(Outcome outcome, float endsAt)
}

export def RoundMachine {
    Phase Current = Phase::Waiting
    number RoundsPlayed
    array<func<Phase, void>> Listeners

    void OnChange(func<Phase, void> listener) {
        push(@Listeners, listener)
    }

    void Enter(Phase phase) {
        @Current = phase
        for (func<Phase, void> listener in @Listeners) {
            listener(phase)
        }
    }

    << Um passo: chamado algumas vezes por segundo.
    void Step(float now, number players, number alive, number enemies) {
        match (@Current) {
            Phase::Waiting => {
                if (players >= MIN_PLAYERS) {
                    @Enter(Phase::Countdown(now + COUNTDOWN))
                }
            }
            Phase::Countdown(endsAt) => {
                if (players < MIN_PLAYERS) {
                    @Enter(Phase::Waiting)
                } else if (now >= endsAt) {
                    @RoundsPlayed++
                    @Enter(Phase::Playing(now + ROUND_TIME, 0))
                }
            }
            Phase::Playing(endsAt, wave) => {
                if (alive == 0) {
                    @Finish(Outcome::Defeat, now)
                } else if (now >= endsAt) {
                    @Finish(Outcome::TimeUp, now)
                } else if (enemies == 0) {
                    @Enter(Phase::Playing(endsAt, wave + 1))
                }
            }
            Phase::Ending(_, endsAt) => {
                if (now >= endsAt) {
                    @Enter(Phase::Waiting)
                }
            }
        }
    }

    void Finish(Outcome outcome, float now) {
        @Enter(Phase::Ending(outcome, now + ENDING_TIME))
    }
}

export number WaveSize(number wave) {
    return WAVES[Math.min(wave, len(WAVES) - 1)]
}

export string Label(Phase phase, float now) {
    match (phase) {
        Phase::Waiting => return "Esperando jogadores"
        Phase::Countdown(endsAt) => return `Começa em ${Math.ceil(endsAt - now)}`
        Phase::Playing(endsAt, wave) => return `Onda ${wave + 1}: ${Clock(endsAt - now)}`
        Phase::Ending(outcome, _) => {
            match (outcome) {
                Outcome::Victory(winner) => return `${winner} venceu!`
                Outcome::Defeat => return "Todos caíram"
                Outcome::TimeUp => return "O tempo acabou"
            }
        }
    }
    return ""
}

<< 65.2 vira 1:06.
string Clock(float seconds) {
    number whole = Math.max(0, Math.ceil(seconds))
    number rest = whole % 60
    return `${whole / 60}:${rest < 10 ? "0" : ""}${rest}`
}
