-- Jalankan pada client Play setelah kamera diam selama setidaknya satu detik.
-- Jumlah partikel adalah estimasi dari properti emitter, bukan pengukuran GPU.
local camera = assert(workspace.CurrentCamera, "Membutuhkan kamera client")
local player = assert(game:GetService("Players").LocalPlayer, "Pilih client Play")
local clock = workspace:GetAttribute("KampungClockTime")
local counts = {}
local function record(key, n)
	counts[key] = (counts[key] or 0) + (n or 1)
end

local sounds = {}
local folder = game:GetService("SoundService"):FindFirstChild("SuasanaKampung")
if folder then
	for _, item in folder:GetChildren() do
		if item:IsA("AudioPlayer") then
			sounds[item.Name] = { ready = item.IsReady, playing = item.IsPlaying, volume = item.Volume }
		end
	end
end

for _, item in workspace:GetDescendants() do
	local name = item.Name
	if item:IsA("ParticleEmitter") and item.Enabled then
		if name == "Rintik" then
			record("petakAktif")
			record("estimasiTetes", math.ceil(item.Rate * item.Lifetime.Max))
		elseif name == "PercikKolam" then
			record("pancuran")
		elseif item.Parent and item.Parent.Name == "UapHangat" then
			record("uap")
		end
	elseif name == "SorotJalan" and item:IsA("SpotLight") then
		record("sorotDimuat")
		if item.Enabled then record("sorotAktif") end
	elseif name == "KilauGenangan" and item:IsA("BasePart") then
		record("kilau")
		local _, onScreen = camera:WorldToViewportPoint(item.Position)
		if onScreen then record("kilauDalamBidangKamera") end
	elseif name:match("^JalanRaya_") and item:IsA("BasePart") and item.Reflectance > 0.1 then
		record("jalanBasah")
	elseif name:find("Jendela") and item:IsA("BasePart") and item.Material == Enum.Material.Neon then
		record("jendelaNyala")
	elseif name == "PayungGang" or name == "OyenKalungHijau" or name == "DaunGugur" then
		record(name)
	end
end

return game:GetService("HttpService"):JSONEncode({
	jam = clock,
	hujan = workspace:GetAttribute("KampungHujan"),
	kamera = tostring(camera.CFrame.Position),
	efekMati = player:GetAttribute("KampungEffectsOff") == true,
	suaraMati = player:GetAttribute("KampungAmbienceMuted") == true,
	audio = sounds,
	objek = counts,
})
