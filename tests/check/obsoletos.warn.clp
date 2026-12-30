<< O que a Roblox marca como obsoleto: um aviso, com o substituto quando se sabe.
link @roblox.Players as Players
link @roblox.PhysicsService as Physics
link @roblox.PointsService as Points                    << warn: PointsService está obsoleto na Roblox

<< Um nome do jogo igual ao de uma classe obsoleta é do jogo.
def FloorWire {
    string Name
}

void Empurra(BasePart part, Vector3 speed) {
    BodyVelocity force = BodyVelocity { Parent = part } << warn: BodyVelocity está obsoleto na Roblox: use LinearVelocity
    part.Velocity = speed                               << warn: BasePart.Velocity está obsoleto na Roblox: use AssemblyLinearVelocity
    post(force.Name)
}

void Anda(Humanoid humanoid, Model model) {
    humanoid.LoadAnimation(Animation {})                << warn: Humanoid.LoadAnimation está obsoleto na Roblox: use Animator.LoadAnimation
    << GetPrimaryPartCFrame, que o dump indica, também está obsoleto.
    post(model.GetModelCFrame())                        << warn: Model.GetModelCFrame está obsoleto na Roblox: use GetPivot
    model.BreakJoints()                                 << warn: Model.BreakJoints está obsoleto na Roblox
}

Part floor = Part {
    Velocity = Vector3.zero,                            << warn: Part.Velocity
    StoppedTouching = func(BasePart other) {            << warn: Part.StoppedTouching está obsoleto na Roblox: use TouchEnded
        post(other.Name)
    }
}
Physics.SetPartCollisionGroup(floor, "Chao")            << warn: use BasePart.CollisionGroup
FloorWire wire = FloorWire { Name = "fio" }
post(wire.Name)

<< Um módulo dos dois lados: quem o liga escolhe, e nada disso é um erro.
export void Avisa(RemoteEvent remote, Player player) {
    if (Players.LocalPlayer == player) {
        remote.FireServer("oi")
    } else {
        remote.FireClient(player, "oi")
    }
}
