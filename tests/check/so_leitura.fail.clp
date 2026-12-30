<< Propriedades que um script do jogo não muda.
!server
Part part = Part {
    Mass = 2.0                                          << expect: Part.Mass não pode ser mudado
}
part.Mass = 2.0                                         << expect: Part.Mass não pode ser mudado
part.Mass += 1.0                                        << expect: Part.Mass não pode ser mudado
part.Mass++                                             << expect: Part.Mass não pode ser mudado
part.ClassName = "Bola"                                 << expect: Part.ClassName não pode ser mudado
part.Position.X = 3.0                                   << expect: Vector3.X não pode ser mudado
part.Touched = null                                     << expect: Part.Touched não pode ser mudado
part.RobloxOnly = true                                  << expect: Part não tem 'RobloxOnly'
<< O dump diz Security None, mas pede uma capacidade que só um plugin tem.
Workspace.StreamingEnabled = true                       << expect: Workspace.StreamingEnabled não pode ser mudado
post(Workspace.LuauTypeCheckMode)                       << expect: Workspace não tem 'LuauTypeCheckMode'

<< Ler pode, e as outras capacidades um script tem.
post(Workspace.StreamingEnabled)
Workspace.Gravity = 50.0
Workspace.Gravity++
part.Position = Vector3(1, 2, 3)
