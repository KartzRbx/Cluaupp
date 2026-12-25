<< As regras de combate, sem nada do Roblox: dano, recarga, efeitos com tempo e
<< quem leva o crédito de uma derrota.
!as Combat
link @clpp.math as Math

<< A parte da vida que alguém precisa ter tirado para contar como assistência.
export const float ASSIST_SHARE = 0.3
const float TICK = 0.5

export enum class Effect {
    Burn(number damage),
    Slow(float factor),
    Shield(number amount),
    Stun
}

export def ActiveEffect {
    Effect What
    string Source
    float EndsAt
    float NextTick
}

export def Hit {
    string Source
    number Damage
    float Critical = 1.0
}

export def Death {
    string Victim
    string Killer
    array<string> Assists
}

<< O que qualquer alvo tem.
export def Damageable = {
    string Name
    bool IsAlive()
    number TakeDamage(Hit hit)
}

<< Quando cada ação pode ser usada de novo.
export def Cooldowns {
    dictionary<string, float> ReadyAt

    bool Use(string action, float now, float seconds) {
        if (find(@ReadyAt, action) and now < @ReadyAt[action]) {
            return false
        }
        @ReadyAt[action] = now + seconds
        return true
    }

    float Left(string action, float now) {
        return find(@ReadyAt, action) ? Math.max(0.0, @ReadyAt[action] - now) : 0.0
    }
}

export abstract def Fighter {
    string Name
    number MaxHealth = 100
    number Health = 100
    number Armor
    array<ActiveEffect> Effects
    << Dano que cada um causou desde a última vida.
    dictionary<string, number> DamageBy
    << Os últimos golpes, para a tela de derrota.
    array<i16> LastHits

    bool IsAlive() {
        return @Health > 0
    }

    << Devolve o dano que passou da armadura e do escudo.
    number TakeDamage(Hit hit) {
        guard (@IsAlive()) else {
            return 0
        }
        number damage = Math.max(1, Math.floor(hit.Damage * hit.Critical) - @Armor)
        damage = @Absorb(damage)
        damage = Math.min(damage, @Health)
        if (damage <= 0) {
            return 0
        }
        @Health -= damage
        @DamageBy[hit.Source] = (find(@DamageBy, hit.Source) ? @DamageBy[hit.Source] : 0) + damage
        push(@LastHits, damage)
        @OnHurt(damage)
        if (@Health == 0) {
            @OnDeath(@Settle(hit.Source))
        }
        return damage
    }

    void Heal(number amount) {
        if (@IsAlive()) {
            @Health = Math.min(@MaxHealth, @Health + amount)
        }
    }

    void Apply(Effect effect, string source, float now, float seconds) {
        for (ActiveEffect active in @Effects) {
            if (active.What == effect and active.Source == source) {
                active.EndsAt = now + seconds
                return
            }
        }
        push(@Effects, ActiveEffect { What = effect, Source = source, EndsAt = now + seconds, NextTick = now + TICK })
    }

    << Roda os efeitos e tira os que acabaram.
    void Step(float now) {
        for (ActiveEffect active in Copy(@Effects)) {
            match (active.What) {
                Effect::Burn(damage) => {
                    while (active.NextTick <= now and active.NextTick <= active.EndsAt) {
                        active.NextTick += TICK
                        @TakeDamage(Hit { Source = active.Source, Damage = damage + @Armor })
                    }
                }
                _ => {}
            }
        }
        array<ActiveEffect> kept = {}
        for (ActiveEffect active in @Effects) {
            if (active.EndsAt > now) {
                push(kept, active)
            }
        }
        @Effects = kept
    }

    float SpeedFactor() {
        float factor = 1.0
        for (ActiveEffect active in @Effects) {
            match (active.What) {
                Effect::Slow(slow) => factor = Math.min(factor, slow)
                Effect::Stun => return 0.0
                _ => continue
            }
        }
        return factor
    }

    void Revive() {
        @Health = @MaxHealth
        @Effects = {}
        << Só `{}` viraria um array no clpp-boot 0.1.2.
        @DamageBy = dictionary<string, number>()
        @LastHits = {}
    }

    << Para quem herda.
    void OnHurt(number damage) {
    }

    void OnDeath(Death death) {
    }

    !private number Absorb(number damage) {
        number left = damage
        for (ActiveEffect active in @Effects) {
            match (active.What) {
                Effect::Shield(amount) => {
                    number blocked = Math.min(amount, left)
                    left -= blocked
                    active.What = Effect::Shield(amount - blocked)
                }
                _ => {}
            }
        }
        return left
    }

    << Quem deu o último golpe leva a derrota; quem ajudou bastante, a assistência.
    !private Death Settle(string killer) {
        array<string> assists = {}
        for (string name in @DamageBy) {
            if (name != killer and (float @DamageBy[name]) / @MaxHealth >= ASSIST_SHARE) {
                push(assists, name)
            }
        }
        sort(assists)
        return Death { Victim = @Name, Killer = killer, Assists = assists }
    }
}

array<ActiveEffect> Copy(array<ActiveEffect> effects) {
    array<ActiveEffect> copy = {}
    for (ActiveEffect active in effects) {
        push(copy, active)
    }
    return copy
}

<< O dano cai com a distância, até um quarto na borda.
export number Falloff(number damage, float distance, float radius) {
    if (distance >= radius) {
        return 0
    }
    return Math.round(damage * (1.0 - 0.75 * distance / radius))
}

<< Acerta todos os alvos vivos; devolve o dano somado.
export number HitAll(array<Damageable> targets, Hit hit) {
    number total = 0
    for (Damageable target in targets) {
        if (target.IsAlive()) {
            total += target.TakeDamage(hit)
        }
    }
    return total
}
