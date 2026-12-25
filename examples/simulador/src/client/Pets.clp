<< Os mascotes: seguem cada jogador em fileiras, pulando quando ele anda.
!client
link @clpp.math as Math
link @roblox.Players as Players
link @roblox.RunService as RunService
link "../shared/Remotes.flare" as Remotes
link "./Spring.clp" as Spring

const number PER_ROW = 3
const float SPACING = 3.5
const float HOP = 1.2

def Pet {
    Part Body
    Spring.Spring Spring
    << Cada um pula no próprio tempo.
    float Phase

    void Destroy() {
        @Body.Destroy()
    }
}

<< O lugar do mascote `index` atrás do dono: fileiras de três, centradas.
<< Com u16 (nunca negativo) a divisão sai direta no Luau.
Vector3 Slot(u16 index, u16 count) {
    number row = index / PER_ROW
    number inRow = Math.min(count - row * PER_ROW, PER_ROW)
    float side = index % PER_ROW - (inRow - 1) / 2.0
    return Vector3(side * SPACING, 0, (row + 1.5) * SPACING)
}

export def Flock {
    Player Owner
    array<Pet> Pets = {}
    float Clock
    float Speed

    void Resize(number count) {
        while (len(@Pets) > count) {
            pop(@Pets).Destroy()
        }
        while (len(@Pets) < count) {
            number index = len(@Pets)
            Part body = Part {
                Name = `Mascote${index}`,
                Size = Vector3.one * 1.8,
                Color = Color3.fromHSV(index * 0.13 % 1.0, 0.55, 1.0),
                Material = Enum.Material::SmoothPlastic,
                Anchored = true,
                CanCollide = false,
                CanQuery = false,
                CastShadow = false,
                Parent = Workspace
            }
            push(@Pets, Pet { Body = body, Spring = Spring.Spring {}, Phase = index * 0.7 })
        }
    }

    void Update(float step) {
        optional<Model> character = @Owner.Character
        guard (character) else {
            return
        }
        CFrame root = character.GetPivot()
        @Clock += step
        number count = len(@Pets)
        float hop = Math.clamp(@Speed / 16.0, 0.0, 1.0) * HOP
        for (number i in 0 .. count) {
            Pet pet = @Pets[i]
            pet.Spring.Target = root * Slot(i, count)
            Vector3 position = pet.Spring.Update(step)
            float height = Math.abs(Math.sin(@Clock * 9.0 + pet.Phase)) * hop
            Vector3 look = root.Position - position
            Vector3 flat = Vector3(look.X, 0, look.Z)
            if (flat.Magnitude > 0.1) {
                pet.Body.CFrame = CFrame.lookAlong(position + Vector3(0, height, 0), flat)
            } else {
                pet.Body.CFrame = CFrame(position)
            }
        }
    }

    void Destroy() {
        @Resize(0)
    }
}

dictionary<Player, Flock> flocks = {}

export Flock Of(Player player) {
    if (not find(flocks, player)) {
        flocks[player] = Flock { Owner = player }
        flocks[player].Resize(1)
    }
    return flocks[player]
}

export void Start() {
    Remotes.PetsMoved.Connect(func(Remotes.PetsMoved moved) {
        Of(moved.owner).Speed = moved.speed
    })
    Players.PlayerRemoving.Connect(func(Player player) {
        if (find(flocks, player)) {
            flocks[player].Destroy()
            remove(flocks, player)
        }
    })
    RunService.PreRender.Connect(func(float step) {
        optional<Model> character = Players.LocalPlayer.Character
        if (character != null) {
            optional<Humanoid> humanoid = character.FindFirstChildOfClass("Humanoid")
            if (humanoid != null) {
                Of(Players.LocalPlayer).Speed = humanoid.MoveDirection.Magnitude * humanoid.WalkSpeed
            }
        }
        for (Player player in flocks) {
            flocks[player].Update(step)
        }
    })
}
