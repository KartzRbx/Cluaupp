<< A máquina da corrida do ouro: esperando, contagem, corrida e resultado.
!as Rounds
link "pkg:cluaupp/Signal.clp" as Signal
link "./Ranking.clp" as Ranking

export const float COUNTDOWN = 10.0
export const float RUSH_TIME = 60.0
export const float RESULTS_TIME = 8.0
export const float RUSH_MULTIPLIER = 2.0

export enum class Phase {
    Waiting,
    Countdown(float endsAt),
    Rush(float endsAt),
    << Sem ninguém quando ninguém minerou; mais de um num empate.
    Results(array<Ranking.Score> winners, float endsAt)
}

export def RoundMachine {
    Phase Current = Phase::Waiting
    Signal.Signal<Phase> Changed = {}

    void Enter(Phase phase) {
        @Current = phase
        @Changed.Fire(phase)
    }

    << Um passo. Quem chama diz a hora, quantos jogam e quem está ganhando.
    void Step(float now, number players, func<array<Ranking.Score>> winners) {
        if (players == 0) {
            if (@Current != Phase::Waiting) {
                @Enter(Phase::Waiting)
            }
            return
        }
        match (@Current) {
            Phase::Waiting => @Enter(Phase::Countdown(now + COUNTDOWN))
            Phase::Countdown(endsAt) => {
                if (now >= endsAt) {
                    @Enter(Phase::Rush(now + RUSH_TIME))
                }
            }
            Phase::Rush(endsAt) => {
                if (now >= endsAt) {
                    @Enter(Phase::Results(winners(), now + RESULTS_TIME))
                }
            }
            Phase::Results(_, endsAt) => {
                if (now >= endsAt) {
                    @Enter(Phase::Countdown(now + COUNTDOWN))
                }
            }
        }
    }

    bool IsRush() {
        match (@Current) {
            Phase::Rush => return true
            _ => return false
        }
    }

    << Quanto falta para a próxima fase; 0 esperando.
    float Remaining(float now) {
        match (@Current) {
            Phase::Waiting => return 0.0
            Phase::Countdown(endsAt) => return endsAt - now
            Phase::Rush(endsAt) => return endsAt - now
            Phase::Results(_, endsAt) => return endsAt - now
        }
    }
}
