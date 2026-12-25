!server
link @roblox.Players as Players
link @clpp.fs as Fs
link @clpp.time as Time

post(Fs.read("a"))                                      << expect: @clpp.fs não existe no Roblox
Time.sleep(1)                                           << expect: use wait()
waitt(1)                                                << expect: 'waitt' não é uma função
Part part = Part { Name = "A", Colour = 1 }             << expect: Part não tem 'Colour'
part.Mass = 2.0                                         << expect: Part.Mass não pode ser mudado
part.Explode()                                          << expect: Part não tem 'Explode'
Instance door = Workspace.Door                          << expect: use FindFirstChild ou WaitForChild
Part handle = part.FindFirstChild("Handle")             << expect: pode ser null
part.Material = Enum.Material::Lava                     << expect: Enum.Material não tem 'Lava'
Player fake = Player { Name = "x" }                     << expect: Player não pode ser criado
post(Vector3.up)                                        << expect: Vector3 não tem 'up'
return                                                  << expect: só um módulo devolve um valor
break                                                   << expect: break
