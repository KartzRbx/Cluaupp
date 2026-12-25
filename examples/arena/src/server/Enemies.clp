<< Os inimigos: uma máquina de estados simples sobre um Humanoid.
!server
link @clpp.math as Math
link @clpp.random as Random
link "../shared/Combat.clp" as Combat
link "../shared/Lists.clp" as Lists
link "./Sessions.clp" as Sessions

const float SIGHT = 80.0
const float GIVE_UP = 110.0
const float ARENA_RADIUS = 60.0

enum class Brain {
    Idle,
    Chase(Sessions.Session target),
    Windup(Sessions.Session target, float hitsAt),
    Dead
}

export abstract def Enemy:Combat.Fighter {
    Model Body
    Humanoid Mover
    BasePart Root
    Brain State = Brain::Idle
    Combat.Cooldowns Cooldowns = {}
    float Reach = 6.0
    float Windup = 0.4
    float Pause = 1.5
    number Speed = 12

    void Think(float now) {
        @Mover.WalkSpeed = @Speed * @SpeedFactor()
        match (@State) {
            Brain::Idle => {
                optional<Sessions.Session> target = @Nearest()
                if (target != null) {
                    @State = Brain::Chase(target)
                }
            }
            Brain::Chase(target) => @Chase(target, now)
            Brain::Windup(target, hitsAt) => {
                if (now >= hitsAt) {
                    if (@DistanceTo(target) <= @Reach * 1.25) {
                        @Strike(target, now)
                    }
                    @State = Brain::Chase(target)
                }
            }
            Brain::Dead => return
        }
    }

    void Chase(Sessions.Session target, float now) {
        float distance = @DistanceTo(target)
        optional<BasePart> root = target.Root()
        if (root == null or not target.IsAlive() or distance > GIVE_UP) {
            @State = Brain::Idle
            @Mover.MoveTo(@Root.Position)
            return
        }
        if (distance <= @Reach and @CanSee(root)) {
            @Mover.MoveTo(@Root.Position)
            if (@Cooldowns.Use("attack", now, @Pause)) {
                @State = Brain::Windup(target, now + @Windup)
            }
        } else {
            @Mover.MoveTo(root.Position)
        }
    }

    << O golpe; quem herda muda o efeito.
    void Strike(Sessions.Session target, float now) {
        target.TakeDamage(Combat.Hit { Source = @Name, Damage = 10 })
    }

    float DistanceTo(Sessions.Session target) {
        optional<BasePart> root = target.Root()
        guard (root) else {
            return Math.huge
        }
        return (root.Position - @Root.Position).Magnitude
    }

    << Um raio até o alvo: uma parede no meio esconde.
    bool CanSee(BasePart root) {
        RaycastParams params = RaycastParams()
        params.FilterType = Enum.RaycastFilterType::Exclude
        params.FilterDescendantsInstances = { @Body }
        Vector3 origin = @Root.Position
        optional<RaycastResult> hit = Workspace.Raycast(origin, root.Position - origin, params)
        return hit == null or hit.Instance.IsDescendantOf(root.Parent)
    }

    optional<Sessions.Session> Nearest() {
        array<Sessions.Session> visible = Lists.Where(Sessions.All(), func(Sessions.Session session) -> bool {
            return session.IsAlive() and @DistanceTo(session) <= SIGHT
        })
        return Lists.Best(visible, func(Sessions.Session session) -> float {
            return -@DistanceTo(session)
        })
    }

    void OnHurt(number damage) {
        @Mover.Health = @Health
    }

    void OnDeath(Combat.Death death) {
        @State = Brain::Dead
        Sessions.Credit(death)
        delay(2.0, func() {
            @Body.Destroy()
        })
    }
}

def Grunt:Enemy {
}

<< Bate de longe e deixa queimando.
def Archer:Enemy {
    float Reach = 35.0
    float Windup = 0.8
    float Pause = 2.5
    number Speed = 9

    void Strike(Sessions.Session target, float now) {
        target.TakeDamage(Combat.Hit { Source = @Name, Damage = 6 })
        target.Apply(Combat.Effect::Burn(2), @Name, now, 3.0)
    }
}

array<Enemy> enemies = {}

export array<Enemy> Living() {
    return Lists.Where(enemies, func(Enemy enemy) -> bool {
        return enemy.IsAlive()
    })
}

<< Um boneco simples: raiz, cabeça e Humanoid.
Model BuildBody(string name, Color3 color, Vector3 at, number health) {
    Model body = Model { Name = name }
    Part root = Part {
        Name = "HumanoidRootPart",
        Size = Vector3(2, 2, 1),
        Position = at,
        Color = color,
        Parent = body
    }
    Part head = Part {
        Name = "Head",
        Size = Vector3(1, 1, 1),
        Position = at + Vector3(0, 1.5, 0),
        Color = color,
        Parent = body
    }
    WeldConstraint neck = WeldConstraint { Part0 = root, Part1 = head, Parent = root }
    Humanoid mover = Humanoid { MaxHealth = health, Health = health, HipHeight = 1, Parent = body }
    body.PrimaryPart = root
    body.Parent = Workspace
    return body
}

void Spawn(number index, number wave) {
    float angle = Random.float() * 2.0 * Math.pi
    Vector3 at = Vector3(Math.cos(angle), 0, Math.sin(angle)) * ARENA_RADIUS + Vector3(0, 4, 0)
    bool archer = index % 3 == 2
    string name = archer ? `Arqueiro ${index + 1}` : `Bruto ${index + 1}`
    number health = 40 + 15 * wave
    Color3 color = archer ? Color3.fromRGB(90, 140, 70) : Color3.fromRGB(150, 60, 50)
    Model body = BuildBody(name, color, at, health)
    Humanoid mover = body.WaitForChild("Humanoid")
    BasePart root = body.WaitForChild("HumanoidRootPart")
    if (archer) {
        push(enemies, Archer { Name = name, Health = health, MaxHealth = health, Body = body, Mover = mover, Root = root })
    } else {
        push(enemies, Grunt { Name = name, Health = health, MaxHealth = health, Armor = wave, Body = body, Mover = mover, Root = root })
    }
}

export void SpawnWave(number count, number wave) {
    for (number i in 0 .. count) {
        Spawn(i, wave)
    }
}

export void Clear() {
    for (Enemy enemy in enemies) {
        enemy.Body.Destroy()
    }
    enemies = {}
}

export void Step(float now) {
    for (Enemy enemy in Living()) {
        enemy.Step(now)
        enemy.Think(now)
    }
    enemies = Living()
}
