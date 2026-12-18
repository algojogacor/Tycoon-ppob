--!strict
-- tools/beban/s3_video2_deposit_setup.luau
-- Setup Server untuk Video 2 studio-3 (Deposit menipis -> ATM_BankKampung -> ATM ERROR E-91 merah ->
-- berjalan masuk ke Teller Bank Kampung -> antre teller -> setor berhasil menambah Saldo Deposit).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local player = assert(Players:GetPlayers()[1], "[s3_video2_deposit_setup] Tidak ada Player aktif!")
local bridge = ServerScriptService:WaitForChild("_StudioTestBridge", 8) :: BindableFunction
local ppobBridge = ServerScriptService:WaitForChild("_StudioPPOBServerBridge", 8) :: BindableFunction

bridge:Invoke("setClockTime", player, 10.2, 2)
ppobBridge:Invoke("resetAtm")
ppobBridge:Invoke("setDeposit", 15000) -- Saldo deposit menipis!
ppobBridge:Invoke("setKasSetor", 150000)
bridge:Invoke("setCash", player, 120000)
ppobBridge:Invoke("setOverrides", {
	atmErrorRoll = 0.05,       -- Pasti kena ATM ERROR E-91 (peluang < 0.35)
	tellerQueueRoll = 0.1,     -- Pasti antre di Teller (peluang < 0.65)
	tellerQueueAhead = 2,      -- 2 nasabah di depan
	depositDurationSec = 3.2,  -- Cukup panjang untuk terlihat nyata di video, cepat selesai
})

-- Temukan posisi ATM_BankKampung dan pos_bank_lokal (Teller Mbak Rani)
local atmModel = Workspace:FindFirstChild("ATM_BankKampung", true)
local tellerModel = Workspace:FindFirstChild("pos_bank_lokal", true)
local atmPos = if atmModel and atmModel:IsA("Model") then atmModel:GetPivot().Position else Vector3.new(64.2, 0.65, 78.6)
local tellerPos = Vector3.new(52, 0.65, 76)
if tellerModel then
	local pp = tellerModel:FindFirstChild("PromptPart")
	if pp and pp:IsA("BasePart") then
		tellerPos = pp.Position
	elseif tellerModel:IsA("Model") then
		tellerPos = tellerModel:GetPivot().Position
	end
end

-- Tempatkan pemain tepat di depan ATM_BankKampung menghadap layar LayarStatusATM (Face=Front -> +LookVector)
local atmScreen = if atmModel then atmModel:FindFirstChild("LayarStatusATM", true) else nil
local standNearAtm = atmPos + Vector3.new(0, 3.0, -5.5)
if atmScreen and atmScreen:IsA("BasePart") then
	local frontPos = atmScreen.CFrame.Position + atmScreen.CFrame.LookVector * 6.0
	standNearAtm = Vector3.new(frontPos.X, atmPos.Y + 3.0, frontPos.Z)
	if player.Character then
		player.Character:PivotTo(CFrame.lookAt(standNearAtm, Vector3.new(atmScreen.Position.X, standNearAtm.Y, atmScreen.Position.Z)))
	end
elseif atmModel and atmModel:IsA("Model") then
	local piv = atmModel:GetPivot()
	standNearAtm = piv.Position + piv.LookVector * 5.8 + Vector3.new(0, 2.8, 0)
	if player.Character then
		player.Character:PivotTo(CFrame.lookAt(standNearAtm, Vector3.new(piv.Position.X, standNearAtm.Y, piv.Position.Z)))
	end
elseif player.Character then
	player.Character:PivotTo(CFrame.lookAt(standNearAtm, Vector3.new(atmPos.X, standNearAtm.Y, atmPos.Z)))
end
pcall(function()
	player:RequestStreamAroundAsync(atmPos)
	player:RequestStreamAroundAsync(tellerPos)
end)
task.wait(0.4)

local _, ppobSt = ppobBridge:Invoke("getState", 1)
return HttpService:JSONEncode({
	ok = true,
	atmFound = atmModel ~= nil,
	tellerFound = tellerModel ~= nil,
	atmPos = { x = math.round(atmPos.X * 10) / 10, y = math.round(atmPos.Y * 10) / 10, z = math.round(atmPos.Z * 10) / 10 },
	tellerPos = { x = math.round(tellerPos.X * 10) / 10, y = math.round(tellerPos.Y * 10) / 10, z = math.round(tellerPos.Z * 10) / 10 },
	depositBalance = if typeof(ppobSt) == "table" then ppobSt.depositBalance else 0,
	kasSetor = if typeof(ppobSt) == "table" then ppobSt.kasSetor else 0,
	atmErrorRemainingSec = if typeof(ppobSt) == "table" then ppobSt.atmErrorRemainingSec else 0,
})
