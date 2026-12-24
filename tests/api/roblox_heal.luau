--!strict
-- Gerado pelo Cluaupp a partir de roblox_heal.clp. Não edite: edite o .clp.

----- Services -----
const Players = game:GetService("Players")

----- Constants -----
const HEAL = 20

----- Definitions -----
-- Cura o personagem quando ele aparece.
const function OnCharacter(character: Model)
	local hum: Humanoid? = character:FindFirstChildOfClass("Humanoid") :: Humanoid?
	if not hum then
		return
	end
	hum.Health = math.min(hum.MaxHealth, hum.Health + HEAL)
end

----- Main -----
Players.PlayerAdded:Connect(function(player: Player)
	print(`entrou: {player.Name}`)
	player.CharacterAdded:Connect(OnCharacter)
end)
