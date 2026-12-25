!server
link @roblox.Players as Players
link @roblox.TweenService as TweenService

<< Os argumentos do que é da Roblox: quantos são e de que tipo.
def Coin {
    number Value = 1
}

void OnTouched(BasePart hit, number times) {
    post(hit.Name .: times)
}

Part part = Part { Name = "A" }
RemoteEvent remote = RemoteEvent { Name = "R" }
Coin coin = Coin {}

part.SetAttribute("Coins")                              << expect: Part.SetAttribute recebe 2 valor(es), veio 1: use Part.SetAttribute(string, any)
part.SetAttribute("Coins", 1, 2)                        << expect: recebe 2 valor(es), veio 3
part.SetAttribute(5, 1)                                 << expect: Part.SetAttribute espera string no valor 1, veio number
part.Destroy(true)                                      << expect: recebe 0 valor(es), veio 1
part.FindFirstChildOfClass()                            << expect: recebe 1 valor(es), veio 0
part.WaitForChild("A", "5")                             << expect: espera float no valor 2, veio string
remote.FireClient()                                     << expect: recebe 1 ou mais valor(es), veio 0
remote.FireClient(part, 1)                              << expect: espera Player no valor 1, veio Part
TweenService.Create(coin, TweenInfo(1), {})             << expect: espera Instance no valor 1, veio Coin
TweenService.Create(
    part,
    2,                                                  << expect: espera TweenInfo no valor 2, veio number
    {}
)
Vector3 a = Vector3(1, 2, 3, 4)                         << expect: Vector3 recebe de 0 a 3 valor(es), veio 4
Vector3 b = Vector3("1", 2, 3)                          << expect: Vector3 espera float no valor 1, veio string
CFrame c = CFrame(1, 2)                                 << expect: CFrame espera Vector3 no valor 1, veio number
CFrame d = CFrame(1, 2, 3, 4)                           << expect: recebe 0, 1, 2, 3, 7 ou 12 valor(es), veio 4
UDim2 e = UDim2(UDim(0, 1), 5)                          << expect: UDim2 espera UDim no valor 2, veio number
NumberSequence f = NumberSequence("1")                  << expect: espera float ou array<NumberSequenceKeypoint> no valor 1
CFrame g = CFrame.Angles(1, 2)                          << expect: CFrame.Angles recebe 3 valor(es), veio 2
CFrame h = CFrame.Angles(1, true, 2)                    << expect: CFrame.Angles espera float no valor 2, veio bool
CFrame i = CFrame.Angles(1, null, 2)                    << expect: espera float no valor 2, veio null
float j = a.Dot(5)                                      << expect: Vector3.Dot espera Vector3 no valor 1, veio number
wait("1")                                               << expect: wait espera float no valor 1, veio string
wait(1, 2)                                              << expect: wait recebe de 0 a 1 valor(es), veio 2
spawn(5)                                                << expect: spawn espera func ou thread no valor 1, veio number
delay(1)                                                << expect: delay recebe 2 ou mais valor(es), veio 1
Task.defer("x")                                         << expect: Task.defer espera func ou thread no valor 1, veio string
part.Touched.Connect(OnTouched)                         << expect: Touched entrega 1 valor(es), mas a função recebe 2
part.Touched.Once(func(Player who) { post(who.Name) })  << expect: Touched: o valor 1 é BasePart, mas a função recebe Player
part.Touched.Connect(5)                                 << expect: Connect espera func no valor 1, veio number
part.Touched.Connect()                                  << expect: Connect recebe 1 valor(es), veio 0
Players.PlayerAdded.Wait(1)                             << expect: Wait recebe 0 valor(es), veio 1

<< Estes passam: uma classe filha de quem chega, e uma lista de filhos.
part.Touched.Connect(func(Part hit) { post(hit.Name) })
RaycastParams params = RaycastParams()
params.AddToFilter({ part })
