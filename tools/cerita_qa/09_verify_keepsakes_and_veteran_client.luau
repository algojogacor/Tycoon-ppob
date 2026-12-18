-- tools/cerita_qa/09_verify_keepsakes_and_veteran_client.luau (Client)
-- Verifikasi seluruh 7 kenang-kenangan 3D Musim 1 (Bab 1 + Bab 2 + Bab 3) beserta SurfaceGui-nya terpasang rapi
-- di Plot_1.KenangKenanganCerita, lalu arahkan kamera dari DALAM loket menghadap meja Counter_1 + dinding belakang
-- agar seluruh kenang-kenangan terlihat tajam dalam satu foto bukti (cerita_09_kenangan_loket_penuh.jpg).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local pl = Players.LocalPlayer
local pg = pl:WaitForChild("PlayerGui")
local storyBridge = pg:WaitForChild("_StudioStoryClientBridge", 10) :: BindableFunction

-- Tutup dialog cliffhanger kalau masih terbuka
storyBridge:Invoke("advanceDialogue")
task.wait(0.45)

local plots = Workspace:FindFirstChild("Plots")
local plot1 = if plots then plots:FindFirstChild("Plot_1") else nil
local kk = if plot1 then plot1:FindFirstChild("KenangKenanganCerita") else nil

local cangkir = if kk then kk:FindFirstChild("CangkirKopi") :: BasePart? else nil
local buku = if kk then kk:FindFirstChild("BukuPaman") :: BasePart? else nil
local stiker = if kk then kk:FindFirstChild("StikerAntiKasbon") :: BasePart? else nil
local stikerGui = if stiker then stiker:FindFirstChild("StikerGui") else nil
local piagam = if kk then kk:FindFirstChild("BingkaiPiagamRW02") :: BasePart? else nil
local isiPiagam = if kk then kk:FindFirstChild("IsiPiagamRW02") :: BasePart? else nil
local piagamGui = if isiPiagam then isiPiagam:FindFirstChild("PiagamGui") else nil
local mapArsip = if kk then kk:FindFirstChild("MapArsipBank") :: BasePart? else nil
local lampu = if kk then kk:FindFirstChild("KapLampuKuningan") :: BasePart? else nil
local plakatPaman = if kk then kk:FindFirstChild("PlakatNamaBaikPaman") :: BasePart? else nil
local isiPlakat = if kk then kk:FindFirstChild("IsiPlakatPaman") :: BasePart? else nil
local plakatGui = if isiPlakat then isiPlakat:FindFirstChild("PlakatPamanGui") else nil
local kotakRK02 = if kk then kk:FindFirstChild("KotakKunciRK02") :: BasePart? else nil
local kunciRK02 = if kk then kk:FindFirstChild("KunciKuninganRK02") :: BasePart? else nil
local amplopRK02 = if kk then kk:FindFirstChild("AmplopTanpaPerangko") :: BasePart? else nil

local inViewReport: { [string]: any } = {}
if plot1 and pl.Character then
	local c1 = (plot1 :: any).Counters.Counter_1
	local emp = c1.EmployeeSpot :: BasePart
	local cust = c1.CustomerSpot :: BasePart
	local interact = c1.InteractPart :: BasePart
	local front = ((cust.Position - emp.Position) * Vector3.new(1, 0, 1)).Unit
	-- Berdiri di dalam ruangan loket di depan Counter_1 menghadap meja + dinding belakang
	local standPos = interact.Position + front * 6.4 + Vector3.new(0, 3.0, 0)
	local lookTarget = interact.Position - front * 2.4 + Vector3.new(0, 1.75, 0)
	pl.Character:PivotTo(CFrame.lookAt(standPos, Vector3.new(lookTarget.X, standPos.Y, lookTarget.Z)))
	pl.CameraMinZoomDistance = 4.5
	pl.CameraMaxZoomDistance = 6.5
	task.wait(0.35)
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CFrame = CFrame.lookAt(standPos + front * 3.1 + Vector3.new(0, 1.45, 0), lookTarget)
		task.wait(0.2)
		for key, part in pairs({
			cangkir = cangkir,
			buku = buku,
			stiker = stiker,
			piagam = piagam,
			mapArsip = mapArsip,
			lampu = lampu,
			plakatPaman = plakatPaman,
			kotakRK02 = kotakRK02,
			kunciRK02 = kunciRK02,
		}) do
			if part then
				local vp, onScreen = cam:WorldToViewportPoint(part.Position)
				inViewReport[key] = {
					onScreen = onScreen,
					x = math.round(vp.X),
					y = math.round(vp.Y),
					dist = math.round(vp.Z * 10) / 10,
				}
			end
		end
	end
	pl.CameraMaxZoomDistance = 32
end
task.wait(0.25)

local st = storyBridge:Invoke("getState")
return HttpService:JSONEncode({
	bab1Complete = st.storyState.bab1Complete,
	bab2Complete = st.storyState.bab2Complete,
	bab3Complete = st.storyState.bab3Complete,
	season1Complete = st.storyState.season1Complete,
	keepsakes = {
		cangkir = cangkir ~= nil,
		buku = buku ~= nil,
		stiker = stiker ~= nil,
		stikerGui = stikerGui ~= nil,
		piagam = piagam ~= nil,
		piagamGui = piagamGui ~= nil,
		mapArsip = mapArsip ~= nil,
		lampu = lampu ~= nil,
		plakatPaman = plakatPaman ~= nil,
		plakatGui = plakatGui ~= nil,
		kotakRK02 = kotakRK02 ~= nil,
		kunciRK02 = kunciRK02 ~= nil,
		amplopRK02 = amplopRK02 ~= nil,
	},
	inView = inViewReport,
	cameraType = if Workspace.CurrentCamera then Workspace.CurrentCamera.CameraType.Name else "nil",
})
