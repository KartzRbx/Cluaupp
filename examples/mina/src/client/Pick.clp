<< A picareta: enquanto o jogador segura o botão, bate na pedra que ele mira.
!client
!as Pick
link @roblox.TweenService as TweenService
link @roblox.UserInputService as UserInputService
link "../shared/Catalog.clp" as Catalog
link "../shared/Remotes.flare" as Remotes
link "./Kit.clp" as Kit
link "./State.clp" as State

const float REACH = 200.0
const TweenInfo SHAKE = TweenInfo(0.06, Enum.EasingStyle::Sine, Enum.EasingDirection::InOut, 1, true)
const TweenInfo RISE = TweenInfo(0.8, Enum.EasingStyle::Quad)

bool isHeld = false

bool IsPress(InputObject input) {
    return input.UserInputType == Enum.UserInputType::MouseButton1 or input.UserInputType == Enum.UserInputType::Touch
}

<< A pedra debaixo do dedo ou do mouse; null se não é uma pedra da mina.
optional<BasePart> Target() {
    optional<Camera> camera = Workspace.CurrentCamera
    guard (camera) else {
        return null
    }
    Vector2 mouse = UserInputService.GetMouseLocation()
    Ray ray = camera.ViewportPointToRay(mouse.X, mouse.Y)
    optional<RaycastResult> hit = Workspace.Raycast(ray.Origin, ray.Direction * REACH)
    guard (hit) else {
        return null
    }
    return hit.Instance.GetAttribute("Rock") != null ? hit.Instance : null
}

float Cooldown() {
    optional<Catalog.ItemInfo> item = Catalog.Find(State.Current().Pickaxe)
    guard (item) else {
        return 1.0
    }
    match (item.Kind) {
        Catalog.ItemKind::Pickaxe(_, cooldown) => return cooldown
        _ => return 1.0
    }
}

void Swing() {
    optional<BasePart> rock = Target()
    guard (rock) else {
        return
    }
    optional<number> index = rock.GetAttribute("Rock")
    guard (index != null) else {
        return
    }
    Remotes.Mine.Fire({ rock = index })
    TweenService.Create(rock, SHAKE, { Size = rock.Size * 0.94 }).Play()
}

optional<BasePart> RockAt(number index) {
    for (Instance rock in Workspace.WaitForChild("Mina").GetChildren()) {
        if (rock:is<BasePart>) {
            if (rock.GetAttribute("Rock") == index) {
                return rock
            }
        }
    }
    return null
}

<< O "+12" que sobe da pedra.
void ShowGain(Remotes.Mined gain) {
    optional<BasePart> rock = RockAt(gain.rock)
    guard (rock) else {
        return
    }
    BillboardGui board = BillboardGui {
        Name = "Ganho",
        Size = UDim2.fromOffset(120, 40),
        StudsOffset = Vector3(0, 4, 0),
        AlwaysOnTop = true,
        Parent = rock,
        Children = TextLabel {
            Text = `+${gain.coins}`,
            Size = UDim2.fromScale(1, 1),
            BackgroundTransparency = 1,
            TextColor3 = gain.critical ? Kit.RED : Kit.GOLD,
            TextSize = gain.critical ? 30 : 22,
            FontFace = Font.fromEnum(Enum.Font::GothamBlack)
        }
    }
    Tween rise = TweenService.Create(board, RISE, { StudsOffset = Vector3(0, 8, 0) })
    rise.Completed.Once(func() {
        board.Destroy()
    })
    rise.Play()
}

export void Start() {
    Remotes.Mined.Connect(ShowGain)
    UserInputService.InputBegan.Connect(func(InputObject input, bool processed) {
        if (not processed and IsPress(input)) {
            isHeld = true
        }
    })
    UserInputService.InputEnded.Connect(func(InputObject input) {
        if (IsPress(input)) {
            isHeld = false
        }
    })
    spawn(func() {
        while (true) {
            if (isHeld) {
                Swing()
                wait(Cooldown())
            } else {
                wait(0.0)
            }
        }
    })
}
