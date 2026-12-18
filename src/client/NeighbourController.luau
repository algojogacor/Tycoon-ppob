--!strict
-- Hanya satu prompt aktif untuk warga terdekat. Ikut streaming lewat tag
-- dan perubahan parent, tanpa memindai Workspace setiap frame.
-- Melewati QuestNPCs agar prompt F (Sapa) tidak berbenturan dengan E (Ngobrol/Misi).
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Shared = Storage.Shared
local Config = require(Shared.Config.Neighbourhood)
local ClientState = require(script.Parent.ClientState)
local HUD = require(script.Parent.UI.HUDController)
local Talk = require(script.Parent.UI.SapaWarga)
local Controller = {}
local player = Players.LocalPlayer

local function line(model: Model): (string, string, boolean)
	if model.Name == "Tetangga_ibu_token" then
		return "Bu Sari", "Saya tunggu spanduknya terpasang, ya. Nanti kita ketemu di loket.", false
	elseif model.Name:match("^KasirNPC_") then
		return "Pegawai loket", "Saya jaga kasir dulu. Kalau mau ngobrol sama warga, coba ke pasar.", false
	elseif model.Name:match("^NPC_") then
		local record = ClientState.getCustomerById(model.Name:sub(5))
		if record then
			local recAny: any = record
			if record.state == "LEAVING_HAPPY" then
				local happy = if typeof(recAny.happyLine) == "string" and recAny.happyLine ~= ""
					then recAny.happyLine
					else "Terima kasih. Struknya sudah saya simpan!"
				return record.displayName, happy, false
			end
			if record.state == "LEAVING_ANGRY" then
				local angry = if typeof(recAny.angryLine) == "string" and recAny.angryLine ~= ""
					then recAny.angryLine
					else "Maaf, saya sudah ditunggu. Lain kali saja, ya."
				return record.displayName, angry, false
			end
			return record.displayName, record.greeting or "Saya sudah ambil antrean, kok.", false
		end
		return "Pelanggan", "Sudah mampir, kok. Saya lanjut dulu, ya.", false
	end
	local name, words = Config.describe(
		model,
		workspace:GetAttribute("KampungClockTime") or 9,
		workspace:GetAttribute("KampungHujan") == true
	)
	return name, words, true
end

function Controller.init()
	local request = Storage.Remotes:WaitForChild("RequestInvite") :: RemoteEvent
	local answer = Storage.Remotes:WaitForChild("InvitationAnswer") :: RemoteEvent
	local residents: { [Model]: boolean } = {}
	local active: Model? = nil
	local selection: Model? = nil
	local waiting: string? = nil

	local function check(obj: Instance)
		if not obj:IsA("Humanoid") then
			return
		end
		local m = obj.Parent
		if not m or not m:IsA("Model") then
			return
		end
		if m:FindFirstAncestor("QuestNPCs") then
			return
		end
		if m:FindFirstAncestor("Map") or m:FindFirstAncestor("ClientCustomerPool") or m.Name:find("^Tetangga_") then
			residents[m] = true
		end
	end

	for _, obj in workspace:GetDescendants() do
		check(obj)
	end
	workspace.DescendantAdded:Connect(check)
	workspace.DescendantRemoving:Connect(function(item)
		if item:IsA("Model") and residents[item] then
			residents[item] = nil
			if item == active then
				Talk.close()
			end
		end
	end)

	-- Prompt hidup di luar rig. Pool, Destroy dan stream-out tak boleh
	-- ikut menghapus tombol yang akan dipakai warga berikutnya.
	local anchor = Instance.new("Attachment")
	anchor.Name = "SapaTerdekat"
	anchor.Parent = workspace.Terrain
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Ngobrol"
	prompt.ActionText = "Sapa"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 8
	prompt.UIOffset = Vector2.new(0, 58)
	prompt.Enabled = false
	prompt.Parent = anchor

	prompt.Triggered:Connect(function()
		local m = selection
		if not m or not m.Parent or active or HUD.isAnyModalOpen() then
			return
		end
		active = m
		m:SetAttribute("SedangDisapa", true)
		local name, words, offer = line(m)
		local source = if m.Name == "Tetangga_warga_ronda" then m.Name else m:GetFullName()
		Talk.open(name, words, offer, function()
			waiting = source
			local originPos = m:GetPivot().Position
			request:FireServer(if source == m.Name then source else m, originPos)
			task.delay(4, function()
				if active == m and waiting == source then
					waiting = nil
					Talk.reply("Coba dekati saya sebentar, ya.")
				end
			end)
		end, function()
			active, waiting = nil, nil
			if m.Parent then
				m:SetAttribute("SedangDisapa", nil)
			end
		end)
	end)

	answer.OnClientEvent:Connect(function(source: string, reply: string)
		if source == waiting and active then
			waiting = nil
			Talk.reply(reply)
		end
	end)

	task.spawn(function()
		while player.Parent do
			task.wait(0.22)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local closest: Model? = nil
			local best = 8
			if root and root:IsA("BasePart") then
				if active and (active:GetPivot().Position - root.Position).Magnitude > 13 then
					Talk.close()
				end
				if not active and not HUD.isAnyModalOpen() then
					local step = player:GetAttribute("OpeningStep") or 0
					for model in residents do
						if model:FindFirstAncestor("QuestNPCs") then
							continue
						end
						if not model.PrimaryPart and not model:FindFirstChild("Head") then
							continue
						end
						if
							model:GetAttribute("SedangMampir")
							or (step == 1 and model.Name == "Tetangga_ibu_token")
							or (step == 3 and model.Name == "Tetangga_warga_ronda")
						then
							continue
						end
						local dist = (model:GetPivot().Position - root.Position).Magnitude
						if dist < best then
							closest, best = model, dist
						end
					end
				end
			elseif active then
				Talk.close()
			end
			if closest ~= selection then
				selection = closest
				if closest then
					prompt.ObjectText = line(closest)
				end
				prompt.Enabled = closest ~= nil
			end
			if closest then
				anchor.WorldPosition = closest:GetPivot().Position
			end
		end
	end)
end

return Controller
