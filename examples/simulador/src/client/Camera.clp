<< A câmera alta do simulador: gira com o botão direito, aproxima com a roda.
!client
link @clpp.math as Math
link @roblox.Players as Players
link @roblox.RunService as RunService
link @roblox.UserInputService as UserInputService
link "./Spring.clp" as Spring

const float NEAR = 15.0
const float FAR = 70.0

float yaw = 0.0
float pitch = 0.9
float distance = 40.0
Spring.Spring focus = { Speed = 1.5 }

void Turn(Vector3 delta) {
    yaw -= delta.X * 0.006
    pitch = Math.clamp(pitch + delta.Y * 0.006, 0.3, 1.4)
}

void OnInput(InputObject input, bool isHandled) {
    guard (not isHandled) else {
        return
    }
    match (input.UserInputType) {
        Enum.UserInputType::MouseWheel => distance = Math.clamp(distance - input.Position.Z * 4.0, NEAR, FAR)
        Enum.UserInputType::MouseMovement => {
            if (UserInputService.IsMouseButtonPressed(Enum.UserInputType::MouseButton2)) {
                Turn(input.Delta)
            }
        }
        Enum.UserInputType::Touch => Turn(input.Delta)
        _ => {}
    }
}

export void Shake(float power) {
    focus.Impulse(Vector3(0, power, 0))
}

export void Start() {
    optional<Camera> camera = Workspace.CurrentCamera
    guard (camera) else {
        return
    }
    camera.CameraType = Enum.CameraType::Scriptable
    UserInputService.InputChanged.Connect(OnInput)
    RunService.BindToRenderStep("CameraDoSimulador", Enum.RenderPriority::Camera.Value, func(float step) {
        optional<Model> character = Players.LocalPlayer.Character
        guard (character) else {
            return
        }
        focus.Target = character.GetPivot().Position
        CFrame turn = CFrame(focus.Update(step)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0)
        camera.CFrame = turn * CFrame(0, 0, distance)
    })
}
