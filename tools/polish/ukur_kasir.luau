--!strict
-- Jalankan saat kamera berhenti di setiap fase (Play Client).
local player=game.Players.LocalPlayer
local gui=player.PlayerGui
local cam=workspace.CurrentCamera :: Camera
local report={}
local function visible(v: Instance?, surface: SurfaceGui)
	while v and v~=surface do
		if v:IsA("GuiObject") and (not v.Visible or not v.Interactable) then return false end
		v=v.Parent
	end
	return true
end
for _,g in gui:GetDescendants() do
	if not g:IsA("GuiButton") then continue end
	local s=g:FindFirstAncestorOfClass("SurfaceGui")
	if not s or not s.Enabled or not visible(g,s) then continue end
	local a=s.Adornee
	if not a or not a:IsA("BasePart") or s.Face~=Enum.NormalId.Back then continue end
	local function project(pos:Vector2)
		local x,y=pos.X/s.CanvasSize.X-.5,.5-pos.Y/s.CanvasSize.Y
		local world=a.CFrame:PointToWorldSpace(Vector3.new(x*a.Size.X,y*a.Size.Y,a.Size.Z*.5))
		return cam:WorldToViewportPoint(world)
	end
	local at,onScreen=project(g.AbsolutePosition+g.AbsoluteSize*.5)
	if onScreen then
		local lo=project(g.AbsolutePosition)
		local hi=project(g.AbsolutePosition+g.AbsoluteSize)
		report[g.Name]={x=math.round(at.X),y=math.round(at.Y),width=math.round(math.abs(hi.X-lo.X)),height=math.round(math.abs(hi.Y-lo.Y))}
	end
end
local char=player.Character :: Model
local h=char:FindFirstChildOfClass("Humanoid")
return game.HttpService:JSONEncode({phase=player:GetAttribute("KasirTahap"),sit=h and h.Sit,
	camera=cam.CameraType.Name,viewport=tostring(cam.ViewportSize),buttons=report})
