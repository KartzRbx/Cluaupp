--!strict
-- Gerado pelo Cluaupp a partir de roblox_attributes.clp. Não edite: edite o .clp.

----- Dependencies -----
const Clpp = require("./Clpp")

----- Definitions -----
const function Show(name: string?)
	print(Clpp.text(name))
end

----- Main -----
local part = Instance.new("Part")
part.Name = "A"
local maybe: number? = Clpp.attribute(part:GetAttribute("Level"), "number") :: number?
local small: number? = Clpp.attribute(part:GetAttribute("Small"), "number", 0, 255) :: number?
local speed: number? = Clpp.attribute(part:GetAttribute("Speed"), "float") :: number?
local tint: Color3? = Clpp.attribute(part:GetAttribute("Tint"), "Color3") :: Color3?
local look: Enum.Material? = Clpp.attribute(part:GetAttribute("Look"), Enum.Material) :: Enum.Material?
local level: number = if maybe ~= nil then maybe else 1
local x = part:GetAttribute("Level")
if level == part:GetAttribute("Level") then
	print("igual")
end
Show(Clpp.attribute(part:GetAttribute("Name"), "string") :: string?)
part:GetAttributeChangedSignal("Level"):Connect(function()
	print("mudou")
end)
part:SetAttribute("Level", level + 1)
print(Clpp.text(x))
print(Clpp.text(small))
print(Clpp.text(speed, "f32"))
print(Clpp.text(tint))
print(Clpp.text(look))
