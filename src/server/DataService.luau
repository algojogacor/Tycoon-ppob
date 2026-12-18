--!strict
-- DataService.luau
-- Persistensi PlayerData server-authoritative untuk Tycoon Loket PPOB (Milestone 3):
-- 1. Session locking via DataStoreService:UpdateAsync memakai game.JobId & lockTimestamp (timeout 180 detik).
-- 2. Studio Store Guard: memakai DataStore terisolasi (`PPOB_StudioSandbox_v2`) di Studio, dan fallback mulus
--    ke in-memory JSON mock table tanpa error merah (`warn` ringan maksimal 1x `[DEV] DataStore mock aktif`).
-- 3. Auto-save setiap 75 detik, savePlayer, releasePlayer saat PlayerRemoving, dan BindToClose paralel (timeout 25 dtk).
-- 4. Helper QA deterministik: simulateRoundTripForTest(player) & getInMemorySnapshot(userId).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local DataTemplate = require(script.Parent.DataTemplate)

local DataService = {}

local LIVE_STORE_NAME = "PlayerData_SoftLaunch_v1"
local STUDIO_SANDBOX_STORE_NAME = "PPOB_StudioSandbox_v2"
local LOCK_TIMEOUT_SEC = 180
local AUTO_SAVE_INTERVAL_SEC = 75
local BIND_TO_CLOSE_TIMEOUT_SEC = 25
local MAX_LOCK_RETRIES = 2
local LOCK_RETRY_WAIT_SEC = 1.2

local IS_STUDIO = RunService:IsStudio()
local ACTIVE_STORE_NAME = if IS_STUDIO then STUDIO_SANDBOX_STORE_NAME else LIVE_STORE_NAME
local SERVER_JOB_ID = if game.JobId ~= "" then game.JobId else ("StudioJob_" .. HttpService:GenerateGUID(false))

type SessionRecord = {
	userId: number,
	player: Player,
	data: Types.PlayerData,
	ownsLock: boolean,
	loadedAt: number,
	lastSavedAt: number,
	saving: boolean,
	released: boolean,
}

type PersistedEnvelope = {
	_lockJobId: string?,
	_lockTimestamp: number?,
	data: { [string]: any },
}

local initialized = false
local closeBound = false
local isShuttingDown = false
-- Play solo tidak perlu mencoba API yang dimatikan. Pengujian persistensi
-- sandbox tetap tersedia dengan atribut StudioUseSandbox pada modul ini.
local useMockStore = IS_STUDIO and script:GetAttribute("StudioUseSandbox") ~= true
local mockWarnEmitted = false
local activeDataStore: GlobalDataStore? = nil

local sessionsByPlayer: { [Player]: SessionRecord } = {}
local sessionsByUserId: { [number]: SessionRecord } = {}
local mockJsonStore: { [string]: string } = {}
local inMemorySnapshots: { [number]: { [string]: any } } = {}

local function getPlayerKey(userId: number): string
	-- Format `player_{UserId}` sesuai pedoman Right-To-Be-Forgotten (RTBF) Roblox
	return string.format("player_%d", userId)
end

local function activateStudioMockOnce()
	useMockStore = true
	if not mockWarnEmitted then
		mockWarnEmitted = true
		warn("[DEV] DataStore mock aktif")
	end
end

local function getOrInitDataStore(): GlobalDataStore?
	if useMockStore then
		return nil
	end
	if activeDataStore then
		return activeDataStore
	end

	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore(ACTIVE_STORE_NAME)
	end)
	if ok and storeOrErr then
		activeDataStore = storeOrErr
		return activeDataStore
	end

	if IS_STUDIO then
		activateStudioMockOnce()
		return nil
	end

	warn("[DATASTORE] Gagal mengakses DataStore live")
	return nil
end

local function recordSnapshot(userId: number, rawData: any)
	if typeof(userId) ~= "number" or userId ~= userId then
		return
	end
	inMemorySnapshots[userId] = DataTemplate.cloneForSave(rawData)
end

local function extractEnvelope(oldRaw: any): (string?, number, { [string]: any }?)
	if typeof(oldRaw) ~= "table" then
		return nil, 0, nil
	end
	local lockJob = if typeof(oldRaw._lockJobId) == "string" and oldRaw._lockJobId ~= ""
		then oldRaw._lockJobId
		else nil
	local lockTs = if typeof(oldRaw._lockTimestamp) == "number" and oldRaw._lockTimestamp == oldRaw._lockTimestamp
		then math.max(0, math.floor(oldRaw._lockTimestamp))
		else 0
	local payload = if typeof(oldRaw.data) == "table" then oldRaw.data else oldRaw
	return lockJob, lockTs, payload
end

-- Menjalankan UpdateAsync pada DataStore (atau mock JSON store di Studio) dengan transform murni bebas yield.
local function runUpdateAsync(key: string, transformFn: (any) -> any): (boolean, any)
	local function executeOnMock(): (boolean, any)
		local oldDecoded: any = nil
		local existingJson = mockJsonStore[key]
		if typeof(existingJson) == "string" and existingJson ~= "" then
			local decOk, decVal = pcall(function()
				return HttpService:JSONDecode(existingJson)
			end)
			if decOk then
				oldDecoded = decVal
			end
		end

		local nextVal = transformFn(oldDecoded)
		if nextVal == nil then
			-- Sesuai kontrak Roblox UpdateAsync: return nil membatalkan penulisan
			return true, nil
		end

		local encOk, encodedOrErr = pcall(function()
			return HttpService:JSONEncode(nextVal)
		end)
		if not encOk or typeof(encodedOrErr) ~= "string" then
			return false, encodedOrErr
		end
		mockJsonStore[key] = encodedOrErr

		local roundOk, roundVal = pcall(function()
			return HttpService:JSONDecode(encodedOrErr)
		end)
		return roundOk, roundVal
	end

	if useMockStore then
		return executeOnMock()
	end

	local store = getOrInitDataStore()
	if not store then
		if IS_STUDIO then
			activateStudioMockOnce()
			return executeOnMock()
		end
		return false, "DataStore unavailable"
	end

	-- Cek budget UpdateAsync pada server live sebelum memanggil backend
	if not IS_STUDIO then
		local budgetOk, budget = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
		end)
		if budgetOk and typeof(budget) == "number" and budget < 1 then
			task.wait(0.5)
		end
	end

	local ok, resultOrErr = pcall(function()
		return store:UpdateAsync(key, function(oldVal: any)
			return transformFn(oldVal)
		end)
	end)

	if ok then
		return true, resultOrErr
	end

	if IS_STUDIO then
		activateStudioMockOnce()
		return executeOnMock()
	end

	warn("[DATASTORE] UpdateAsync gagal pada profil pemain")
	return false, resultOrErr
end

function DataService.isUsingMock(): boolean
	return useMockStore
end

function DataService.getStoreName(): string
	return if useMockStore then "InMemoryMock_v2" else ACTIVE_STORE_NAME
end

function DataService.getServerJobId(): string
	return SERVER_JOB_ID
end

-- Mengikat referensi tabel PlayerData aktif milik pemain agar auto-save selalu menyimpan mutasi terbaru.
function DataService.bindPlayerData(player: Player, data: Types.PlayerData)
	local session = sessionsByPlayer[player]
	if session then
		session.data = data
		recordSnapshot(session.userId, data)
	end
end

function DataService.getLoadedData(player: Player): Types.PlayerData?
	local session = sessionsByPlayer[player]
	if session and not session.released then
		return session.data
	end
	return nil
end

-- Memuat PlayerData pemain dengan session lock (timeout 180 dtk). Idempoten bila sudah dimuat.
function DataService.loadPlayer(player: Player): (Types.PlayerData, boolean)
	DataService.init()

	local existingSession = sessionsByPlayer[player]
	if existingSession and not existingSession.released then
		return existingSession.data, false
	end

	local userId = player.UserId
	local key = getPlayerKey(userId)
	local loadedPayload: { [string]: any }? = nil
	local acquiredLock = false

	for attempt = 1, (MAX_LOCK_RETRIES + 1) do
		if not player.Parent and not IS_STUDIO then
			break
		end

		local lockBlocked = false
		local candidateFromStore: { [string]: any }? = nil
		local now = os.time()

		local ok, updatedVal = runUpdateAsync(key, function(oldRaw: any): any
			local oldJobId, oldLockTs, oldPayload = extractEnvelope(oldRaw)
			if oldJobId ~= nil and oldJobId ~= SERVER_JOB_ID and (now - oldLockTs) < LOCK_TIMEOUT_SEC then
				lockBlocked = true
				candidateFromStore = oldPayload
				return nil
			end

			local cleanData = DataTemplate.cloneForSave(oldPayload)
			local envelope: PersistedEnvelope = {
				_lockJobId = SERVER_JOB_ID,
				_lockTimestamp = now,
				data = cleanData,
			}
			return envelope
		end)

		if ok and not lockBlocked and typeof(updatedVal) == "table" then
			local _, _, payload = extractEnvelope(updatedVal)
			loadedPayload = DataTemplate.cloneForSave(payload)
			acquiredLock = true
			break
		end

		if lockBlocked then
			if candidateFromStore then
				loadedPayload = DataTemplate.cloneForSave(candidateFromStore)
			end
			if attempt <= MAX_LOCK_RETRIES then
				task.wait(LOCK_RETRY_WAIT_SEC)
			end
		else
			break
		end
	end

	local finalData = (if loadedPayload then DataTemplate.reconcile(loadedPayload) else DataTemplate.createDefault()) :: Types.PlayerData
	local session: SessionRecord = {
		userId = userId,
		player = player,
		data = finalData,
		ownsLock = acquiredLock,
		loadedAt = os.time(),
		lastSavedAt = os.time(),
		saving = false,
		released = false,
	}

	sessionsByPlayer[player] = session
	sessionsByUserId[userId] = session
	recordSnapshot(userId, finalData)

	return finalData, true
end

-- Menyimpan PlayerData pemain saat ini (mempertahankan atau melepas session lock).
function DataService.savePlayer(player: Player, releaseLock: boolean?): boolean
	local session = sessionsByPlayer[player]
	if not session or session.released then
		return false
	end

	-- Tunggu apabila ada penyimpanan sebelumnya yang sedang in-flight untuk pemain ini (maks 5 detik)
	local waitTicks = 0
	while session.saving and waitTicks < 100 do
		waitTicks += 1
		task.wait(0.05)
	end
	if session.saving and releaseLock ~= true then
		return false
	end

	if session.released and releaseLock ~= true then
		return false
	end

	session.saving = true
	local now = os.time()
	session.data.lastLogoutAt = now
	local cleanToSave = DataTemplate.cloneForSave(session.data)
	recordSnapshot(session.userId, cleanToSave)

	-- Jika sesi ini gagal memperoleh lock dari server lain, jangan timpa penyimpanan live milik server tersebut
	if not session.ownsLock and not useMockStore then
		session.saving = false
		return false
	end

	local key = getPlayerKey(session.userId)
	local shouldRelease = (releaseLock == true)
	local lockAborted = false

	local ok, _ = runUpdateAsync(key, function(oldRaw: any): any
		local oldJobId, oldLockTs, _ = extractEnvelope(oldRaw)
		if oldJobId ~= nil and oldJobId ~= SERVER_JOB_ID and (now - oldLockTs) < LOCK_TIMEOUT_SEC then
			lockAborted = true
			return nil
		end

		local envelope: PersistedEnvelope = {
			_lockJobId = if shouldRelease then nil else SERVER_JOB_ID,
			_lockTimestamp = if shouldRelease then 0 else now,
			data = cleanToSave,
		}
		return envelope
	end)

	session.saving = false
	if ok and not lockAborted then
		session.lastSavedAt = now
		return true
	end
	return false
end

-- Menyimpan & melepas session lock saat PlayerRemoving / server shutdown (idempoten).
function DataService.releasePlayer(player: Player): boolean
	local session = sessionsByPlayer[player]
	if not session or session.released then
		return true
	end

	local savedOk = DataService.savePlayer(player, true)
	session.released = true
	sessionsByPlayer[player] = nil
	if sessionsByUserId[session.userId] == session then
		sessionsByUserId[session.userId] = nil
	end
	if not IS_STUDIO then
		inMemorySnapshots[session.userId] = nil
	end
	return savedOk
end

-- QA Helper: Menguji round-trip deterministik (reconcile -> JSONEncode -> JSONDecode -> reconcile) tanpa keluar Studio!
function DataService.simulateRoundTripForTest(player: Player): (boolean, Types.PlayerData?, string?)
	local session = sessionsByPlayer[player]
	local sourceData: any = if session then session.data else nil
	if not sourceData then
		local snap = inMemorySnapshots[player.UserId]
		if not snap then
			return false, nil, "Sesi PlayerData belum dimuat untuk pemain ini."
		end
		sourceData = snap
	end

	local prepared = DataTemplate.cloneForSave(sourceData)
	local encOk, jsonOrErr = pcall(function()
		return HttpService:JSONEncode(prepared)
	end)
	if not encOk or typeof(jsonOrErr) ~= "string" then
		return false, nil, "JSONEncode gagal: " .. tostring(jsonOrErr)
	end

	-- Simpan ke mock store & snapshot memori agar getInMemorySnapshot langsung tercermin
	local key = getPlayerKey(player.UserId)
	if useMockStore or IS_STUDIO then
		local envOk, envJson = pcall(function()
			return HttpService:JSONEncode({
				_lockJobId = SERVER_JOB_ID,
				_lockTimestamp = os.time(),
				data = prepared,
			})
		end)
		if envOk and typeof(envJson) == "string" then
			mockJsonStore[key] = envJson
		end
	end

	local decOk, decodedOrErr = pcall(function()
		return HttpService:JSONDecode(jsonOrErr)
	end)
	if not decOk or typeof(decodedOrErr) ~= "table" then
		return false, nil, "JSONDecode gagal: " .. tostring(decodedOrErr)
	end

	local roundTripped = DataTemplate.reconcile(decodedOrErr) :: Types.PlayerData
	recordSnapshot(player.UserId, roundTripped)
	return true, roundTripped, nil
end

-- QA Helper: Mengambil snapshot PlayerData terakhir di memori untuk userId tertentu.
function DataService.getInMemorySnapshot(userId: number): { [string]: any }?
	if typeof(userId) ~= "number" or userId ~= userId then
		return nil
	end

	local activeSession = sessionsByUserId[userId]
	if activeSession and not activeSession.released then
		recordSnapshot(userId, activeSession.data)
	end

	local cached = inMemorySnapshots[userId]
	if cached then
		return DataTemplate.cloneForSave(cached)
	end

	local rawJson = mockJsonStore[getPlayerKey(userId)]
	if typeof(rawJson) == "string" and rawJson ~= "" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(rawJson)
		end)
		if ok and typeof(decoded) == "table" then
			local _, _, payload = extractEnvelope(decoded)
			if payload then
				return DataTemplate.cloneForSave(payload)
			end
		end
	end

	return nil
end

-- Mendaftarkan handler BindToClose paralel dengan batas timeout aman 25 detik (idempoten).
function DataService.bindToClose()
	if closeBound then
		return
	end
	closeBound = true

	game:BindToClose(function()
		isShuttingDown = true
		local activePlayers: { Player } = {}
		for pl, session in pairs(sessionsByPlayer) do
			if not session.released then
				table.insert(activePlayers, pl)
			end
		end

		if #activePlayers == 0 then
			return
		end

		local remaining = #activePlayers
		local deadline = os.clock() + BIND_TO_CLOSE_TIMEOUT_SEC

		for _, pl in ipairs(activePlayers) do
			task.spawn(function()
				local okRel = pcall(DataService.releasePlayer, pl)
				if not okRel then
					warn("[DATASTORE] BindToClose releasePlayer gagal")
				end
				remaining -= 1
			end)
		end

		while remaining > 0 and os.clock() < deadline do
			task.wait(0.05)
		end
		if remaining > 0 then
			warn("[DATASTORE] BindToClose timeout sebelum semua profil tersimpan")
		end
	end)
end

function DataService.init()
	if initialized then
		return
	end
	initialized = true

	-- Pre-check akses DataStore secara aman (memicu fallback mock sekali di Studio bila API tidak aktif)
	getOrInitDataStore()
	DataService.bindToClose()

	-- Loop auto-save periodik setiap 75 detik
	task.spawn(function()
		while not isShuttingDown do
			task.wait(AUTO_SAVE_INTERVAL_SEC)
			if isShuttingDown then
				break
			end
			for _, pl in ipairs(Players:GetPlayers()) do
				if isShuttingDown then
					break
				end
				local session = sessionsByPlayer[pl]
				if session and not session.released and not session.saving then
					task.spawn(function()
						local okSave = pcall(DataService.savePlayer, pl, false)
						if not okSave then
							warn("[DATASTORE] AutoSave savePlayer gagal")
						end
					end)
					task.wait(0.2)
				end
			end
		end
	end)
end

return DataService
