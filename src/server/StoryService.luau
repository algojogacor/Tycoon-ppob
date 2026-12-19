--!strict
-- StoryService.luau
-- Layanan cerita utama model GTA yang 100% server-authoritative untuk Tycoon Loket PPOB.
-- Menjamin:
-- 1. Validasi server ketat (tipe, panjang, UTF-8, allowlist ID, rate limit, jarak NPC <= 16 stud).
-- 2. TIDAK ADA sumber uang atau reputasi baru (hadiah murni naratif & kosmetik lokal).
-- 3. Pelanggan khusus cerita Misi 1.3 ("Bang Modusan") MENGGANTIKAN satu kedatangan reguler via CustomerService
--    dengan cooldown anti-farming (tidak menambah jumlah kedatangan / reputasi ekstra).
-- 4. Pemain lama (save lama tanpa field storyProgress) otomatis prologueDone = true, tidak dipaksa prolog.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local StoryConfig = require(ReplicatedStorage.Shared.Config.StoryConfig)

local DataTemplate = require(script.Parent.DataTemplate)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local PlotService = require(script.Parent.PlotService)
local OpeningService = require(script.Parent.OpeningService)
local QuestService = require(script.Parent.QuestService)
local CustomerService = require(script.Parent.CustomerService)
local AnalyticsService = require(script.Parent.AnalyticsService)

local StoryService = {}

local initialized = false
local remotesFolder: Folder? = nil
local lastActionAt: { [Player]: number } = {}
local lastRecoverAt: { [Player]: number } = {}
local lastStoryCustomerQueuedAt: { [Player]: number } = {}

local function isSafeShortString(v: any, maxLen: number): boolean
	return typeof(v) == "string" and #v <= maxLen and utf8.len(v) ~= nil
end

local function checkRateLimit(player: Player, cooldownSec: number): boolean
	local now = os.clock()
	local prev = lastActionAt[player] or -10
	if now - prev < cooldownSec then
		return false
	end
	lastActionAt[player] = now
	return true
end

local function ensureStoryProgress(data: Types.PlayerData): Types.StoryProgressData
	local dataAny: any = data
	local sp = dataAny.storyProgress
	local isVeteran = (data.totalCustomersServed or 0) > 0
		or (data.rebirthCount or 0) > 0
		or (data.tutorialsCompleted or 0) > 0
	if typeof(sp) ~= "table" then
		sp = {
			introSeen = isVeteran,
			prologueDone = isVeteran,
			chapter = 1,
			activeMissionId = "",
			activeStepIndex = 0,
			stepProgress = 0,
			completedMissions = {},
			unlockedTitles = {},
			unlockedCosmetics = {},
			trackedMissionId = "",
		}
		dataAny.storyProgress = sp
	end
	if typeof(sp.completedMissions) ~= "table" then
		sp.completedMissions = {}
	end
	if typeof(sp.unlockedTitles) ~= "table" then
		sp.unlockedTitles = {}
	end
	if typeof(sp.unlockedCosmetics) ~= "table" then
		sp.unlockedCosmetics = {}
	end
	-- Catatan penting: JANGAN mengeset sp.prologueDone = true di sini berdasarkan
	-- totalCustomersServed > 0 karena saat transaksi pertama (Bu Sari) tuntas,
	-- TransactionService menaikkan totalCustomersServed = 1 tepat sebelum
	-- OpeningService.complete -> StoryService.onOpeningCompleted dipanggil!
	-- Deteksi pemain lama hanya dilakukan saat tabel baru dibuat (baris 57-71) & initPlayer.
	-- Pastikan activeMissionId valid sesuai config saat ini
	if sp.activeMissionId ~= "" then
		local m = StoryConfig.getMission(sp.activeMissionId)
		if not m or sp.completedMissions[sp.activeMissionId] == true then
			sp.activeMissionId = ""
			sp.activeStepIndex = 0
			sp.stepProgress = 0
		else
			sp.activeStepIndex = math.clamp(math.floor(sp.activeStepIndex or 1), 1, #m.steps)
			sp.stepProgress = math.max(0, math.floor(sp.stepProgress or 0))
		end
	end
	-- Sinkronkan nomor bab secara deterministik dari misi yang selesai/aktif tanpa pernah mereset progres lama
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)
	return sp :: Types.StoryProgressData
end

local function copyBoolMap(src: { [string]: boolean }?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if typeof(src) == "table" then
		for k, v in pairs(src) do
			if typeof(k) == "string" and v == true then
				out[k] = true
			end
		end
	end
	return out
end

local function countMapKeys(src: { [string]: boolean }?): number
	local n = 0
	if typeof(src) == "table" then
		for _, v in pairs(src) do
			if v == true then
				n += 1
			end
		end
	end
	return n
end

local function resolveNpcWorldPos(npcId: string): Vector3?
	local spec = StoryConfig.getNpc(npcId)
	if not spec then
		return nil
	end
	local mapFolder = Workspace:FindFirstChild("Map")
	local questFolder = if mapFolder then mapFolder:FindFirstChild("QuestNPCs") else nil
	local npcModel = if questFolder then questFolder:FindFirstChild(npcId) else nil
	if npcModel and npcModel:IsA("Model") then
		local promptPart = npcModel:FindFirstChild("PromptPart")
		if promptPart and promptPart:IsA("BasePart") then
			return promptPart.Position
		end
		return npcModel:GetPivot().Position
	end
	return spec.worldPos
end

local function isPlayerAliveNear(player: Player, targetPos: Vector3, maxDist: number): boolean
	local char = player.Character
	if not char then
		return false
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not hrp:IsA("BasePart") or not hum or hum.Health <= 0 then
		return false
	end
	local delta = hrp.Position - targetPos
	local planar = Vector3.new(delta.X, 0, delta.Z).Magnitude
	return planar <= maxDist and math.abs(delta.Y) <= 10.0
end

local function syncPlayerAttributes(player: Player, sp: Types.StoryProgressData)
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)
	player:SetAttribute("StoryIntroSeen", sp.introSeen == true)
	player:SetAttribute("StoryPrologueDone", sp.prologueDone == true)
	player:SetAttribute("StoryChapter", sp.chapter)
	player:SetAttribute("StoryActiveMission", sp.activeMissionId)
	player:SetAttribute("StoryStepIndex", sp.activeStepIndex)
	player:SetAttribute("StoryStepProgress", sp.stepProgress)
	player:SetAttribute("StoryCompletedCount", countMapKeys(sp.completedMissions))
	player:SetAttribute("StoryBab1Complete", StoryConfig.isChapterComplete(1, sp.completedMissions))
	player:SetAttribute("StoryBab2Complete", StoryConfig.isChapterComplete(2, sp.completedMissions))
	player:SetAttribute("StoryBab3Complete", StoryConfig.isChapterComplete(3, sp.completedMissions))
	player:SetAttribute("StorySeason1Complete", StoryConfig.isSeason1Complete(sp.completedMissions))
end

local function buildSyncPayload(
	player: Player,
	sp: Types.StoryProgressData,
	eventKind: string?,
	eventData: { [string]: any }?
): { [string]: any }
	local available = StoryConfig.getAvailableMissionIds(sp.prologueDone, sp.activeMissionId, sp.completedMissions)
	local tracked = sp.trackedMissionId
	if sp.activeMissionId ~= "" then
		tracked = sp.activeMissionId
	elseif tracked ~= "" then
		local stillAvail = false
		for _, id in ipairs(available) do
			if id == tracked then
				stillAvail = true
				break
			end
		end
		if not stillAvail then
			tracked = available[1] or ""
		end
	elseif #available > 0 then
		tracked = available[1]
	end

	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)
	return {
		introSeen = sp.introSeen == true,
		prologueDone = sp.prologueDone == true,
		chapter = sp.chapter,
		activeMissionId = sp.activeMissionId,
		activeStepIndex = sp.activeStepIndex,
		stepProgress = sp.stepProgress,
		completedMissions = copyBoolMap(sp.completedMissions),
		unlockedTitles = copyBoolMap(sp.unlockedTitles),
		unlockedCosmetics = copyBoolMap(sp.unlockedCosmetics),
		trackedMissionId = tracked,
		availableMissionIds = available,
		bab1Complete = StoryConfig.isChapterComplete(1, sp.completedMissions),
		bab2Complete = StoryConfig.isChapterComplete(2, sp.completedMissions),
		bab3Complete = StoryConfig.isChapterComplete(3, sp.completedMissions),
		season1Complete = StoryConfig.isSeason1Complete(sp.completedMissions),
		event = if eventKind then { kind = eventKind, data = eventData or {} } else nil,
	}
end

local function pushStorySync(
	player: Player,
	sp: Types.StoryProgressData,
	eventKind: string?,
	eventData: { [string]: any }?
)
	syncPlayerAttributes(player, sp)
	if not remotesFolder or not player.Parent then
		return
	end
	local remoteName = (RemotesContract.ServerToClient :: any).StorySync or "StorySync"
	local remote = remotesFolder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, buildSyncPayload(player, sp, eventKind, eventData))
	end
end

local function savePlayerAsync(player: Player)
	task.spawn(function()
		if player.Parent then
			pcall(DataService.savePlayer, player, false)
		end
	end)
end

-- Antrekan pelanggan khusus cerita (mis. Bang Modusan Misi 1.3) MENGGANTIKAN satu kedatangan reguler.
-- Memakai cooldown anti-farming sehingga abandon/restart tidak bisa memproduksi pelanggan penipu ekstra.
local function hasActiveStoryCustomerAtPlot(plotIndex: number?): boolean
	if not plotIndex then
		return false
	end
	local csAny: any = CustomerService
	if typeof(csAny.getCounterCustomer) ~= "function" then
		return false
	end
	for cIdx = 1, 3 do
		local ok, rec, rt = pcall(csAny.getCounterCustomer, plotIndex, cIdx)
		if ok and rec then
			local st = rec.state
			if st ~= "LEAVING_HAPPY" and st ~= "LEAVING_ANGRY" then
				local isStoryFraud = (rt and rt.isFraud == true)
					or (rec.order and rec.order.isFraud == true)
					or rec.archetypeId == "penipu_kasbon"
					or (rt and typeof(rt.missionId) == "string" and rt.missionId ~= "")
				if isStoryFraud then
					return true
				end
			end
		end
	end
	return false
end

local function tryQueueStoryCustomerForStep(player: Player, mission: StoryConfig.MissionDef, step: StoryConfig.MissionStep)
	if step.kind ~= "reject_fraud" or not step.storyCustomer then
		return
	end
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	if not plotIndex then
		return
	end
	local now = os.clock()
	local lastQueued = lastStoryCustomerQueuedAt[player] or -1000
	if now - lastQueued < StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC then
		return
	end
	local csAny: any = CustomerService
	if typeof(csAny.queueStoryCustomer) == "function" then
		local ok, queued = pcall(csAny.queueStoryCustomer, plotIndex, {
			archetypeId = step.storyCustomer.archetypeId,
			displayName = step.storyCustomer.displayName,
			greeting = step.storyCustomer.greeting,
			missionId = mission.id,
		})
		if ok and queued == true then
			lastStoryCustomerQueuedAt[player] = now
		end
	end
end

local function completeMission(
	player: Player,
	sp: Types.StoryProgressData,
	mission: StoryConfig.MissionDef,
	overrideDialogue: { StoryConfig.DialogueLine }?
)
	local prevChapter = sp.chapter
	sp.completedMissions[mission.id] = true
	sp.activeMissionId = ""
	sp.activeStepIndex = 0
	sp.stepProgress = 0
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, "")

	if mission.reward.titleId and mission.reward.titleId ~= "" then
		sp.unlockedTitles[mission.reward.titleId] = true
	end
	if mission.reward.cosmeticId and mission.reward.cosmeticId ~= "" then
		sp.unlockedCosmetics[mission.reward.cosmeticId] = true
	end

	local nextAvail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
	sp.trackedMissionId = nextAvail[1] or ""

	AnalyticsService.logCustom(player, "story_mission_completed", mission.order, {
		missionId = mission.id,
		chapter = mission.chapter,
		nextChapter = sp.chapter,
		isFinale = mission.isChapterFinale == true,
		isCliffhanger = mission.isSeasonCliffhanger == true,
	})
	if sp.chapter > prevChapter then
		AnalyticsService.logCustom(player, "story_chapter_advanced", sp.chapter, {
			fromChapter = prevChapter,
			toChapter = sp.chapter,
		})
	end

	local eventKind = if mission.isChapterFinale then "chapter_completed" else "mission_completed"
	pushStorySync(player, sp, eventKind, {
		missionId = mission.id,
		chapter = mission.chapter,
		nextChapter = sp.chapter,
		isSeasonCliffhanger = mission.isSeasonCliffhanger == true,
		code = mission.code,
		title = mission.title,
		bannerTitle = mission.completeBannerTitle,
		bannerSub = mission.completeBannerSub,
		cosmeticId = mission.reward.cosmeticId,
		cosmeticLabel = mission.reward.cosmeticLabel,
		titleLabel = mission.reward.titleLabel,
		milestoneHintText = mission.reward.milestoneHintText,
		dialogue = overrideDialogue or mission.completeDialogue,
		npcId = mission.giverNpcId,
	})
	savePlayerAsync(player)
end

local function advanceMissionStep(
	player: Player,
	sp: Types.StoryProgressData,
	mission: StoryConfig.MissionDef,
	stepDialogue: { StoryConfig.DialogueLine }?,
	npcIdForCamera: string?
)
	local nextIndex = sp.activeStepIndex + 1
	if nextIndex > #mission.steps then
		completeMission(player, sp, mission, stepDialogue)
		return
	end

	sp.activeStepIndex = nextIndex
	sp.stepProgress = 0
	local nextStep = mission.steps[nextIndex]
	if nextStep then
		tryQueueStoryCustomerForStep(player, mission, nextStep)
	end

	pushStorySync(player, sp, "step_updated", {
		missionId = mission.id,
		stepIndex = nextIndex,
		dialogue = stepDialogue,
		npcId = npcIdForCamera,
		objectiveText = if nextStep then nextStep.objectiveText else "",
	})
	savePlayerAsync(player)
end

local function handleInteractNpc(player: Player, rawNpcId: any)
	if not isSafeShortString(rawNpcId, 64) then
		return
	end
	local npcId = rawNpcId :: string
	local npcSpec = StoryConfig.getNpc(npcId)
	if not npcSpec then
		return
	end

	local npcPos = resolveNpcWorldPos(npcId)
	if not npcPos or not isPlayerAliveNear(player, npcPos, StoryConfig.MAX_INTERACT_DISTANCE) then
		EconomyService.sendToast(player, "info", "Dekati " .. npcSpec.displayName .. " dulu buat ngobrol, ya.")
		return
	end

	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)

	-- 1. Jika pemain masih di tengah Prolog (Opening belum beres), beri dialog hangat tanpa kunci
	if not sp.prologueDone then
		pushStorySync(player, sp, "dialogue", {
			npcId = npcId,
			allowQuestModal = true,
			lines = {
				{
					speaker = npcSpec.displayName,
					role = npcSpec.roleTitle,
					text = npcSpec.idleBeforeBab1,
				},
			},
		})
		return
	end

	-- 2. Jika ada misi aktif
	if sp.activeMissionId ~= "" then
		local activeMission = StoryConfig.getMission(sp.activeMissionId)
		local activeStep = if activeMission then activeMission.steps[sp.activeStepIndex] else nil

		if activeMission and activeStep then
			-- Cocok dengan langkah talk_npc aktif -> majukan langkah / selesaikan misi!
			if activeStep.kind == "talk_npc" and activeStep.targetNpcId == npcId then
				advanceMissionStep(player, sp, activeMission, activeStep.dialogue, npcId)
				return
			end

			-- Jika pemain sedang di langkah reject_fraud dan balik ngobrol dengan pemberi misi / kontak langkah sebelumnya,
			-- bantu antrekan ulang pelanggan cerita secara aman (hanya jika cooldown terpenuhi) + beri pengingat kontekstual.
			local prevStep = if sp.activeStepIndex > 1 then activeMission.steps[sp.activeStepIndex - 1] else nil
			local prevNpcId = if prevStep then prevStep.targetNpcId else nil
			if activeStep.kind == "reject_fraud" and (npcId == activeMission.giverNpcId or (prevNpcId ~= nil and npcId == prevNpcId)) then
				tryQueueStoryCustomerForStep(player, activeMission, activeStep)
				local fraudName = if activeStep.storyCustomer and activeStep.storyCustomer.displayName ~= ""
					then activeStep.storyCustomer.displayName
					else "oknum penipu"
				pushStorySync(player, sp, "dialogue", {
					npcId = npcId,
					allowQuestModal = true,
					lines = {
						{
							speaker = npcSpec.displayName,
							role = npcSpec.roleTitle,
							text = "Balik ke loketmu dan pastikan papannya BUKA ya! Begitu " .. fraudName .. " mampir beraksi, langsung tolak tegas di meja kasir!",
						},
					},
				})
				return
			end

			-- Jika bicara dengan NPC pemberi misi aktif sambil langkah belum selesai -> pengingat ramah
			if npcId == activeMission.giverNpcId then
				pushStorySync(player, sp, "dialogue", {
					npcId = npcId,
					allowQuestModal = true,
					lines = {
						{
							speaker = npcSpec.displayName,
							role = npcSpec.roleTitle,
							text = "Masih jalan misi '" .. activeMission.title .. "' nih! Tujuan sekarang: " .. activeStep.objectiveText .. ".",
						},
					},
				})
				return
			end
		end
	end

	-- 3. Jika tidak ada misi aktif, cek apakah NPC ini menawarkan misi cerita yang siap dimulai!
	if sp.activeMissionId == "" then
		local availIds = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
		for _, mId in ipairs(availIds) do
			local m = StoryConfig.getMission(mId)
			if m and m.giverNpcId == npcId then
				sp.activeMissionId = m.id
				sp.activeStepIndex = 1
				sp.stepProgress = 0
				sp.trackedMissionId = m.id
				sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, m.id)
				local firstStep = m.steps[1]
				if firstStep then
					tryQueueStoryCustomerForStep(player, m, firstStep)
				end
				AnalyticsService.logCustom(player, "story_mission_started", m.order, {
					missionId = m.id,
					chapter = m.chapter,
				})
				pushStorySync(player, sp, "mission_started", {
					missionId = m.id,
					chapter = m.chapter,
					code = m.code,
					title = m.title,
					subtitle = m.subtitle,
					npcId = npcId,
					dialogue = m.introDialogue,
					objectiveText = if firstStep then firstStep.objectiveText else "",
				})
				savePlayerAsync(player)
				return
			end
		end
	end

	-- 4. Tidak ada langkah cerita di NPC ini -> sapaan kontekstual per bab + tombol opsional buka Misi Harian
	local idleText = StoryConfig.getNpcIdleText(npcId, sp.completedMissions)

	pushStorySync(player, sp, "dialogue", {
		npcId = npcId,
		allowQuestModal = true,
		lines = {
			{
				speaker = npcSpec.displayName,
				role = npcSpec.roleTitle,
				text = idleText,
			},
		},
	})
end

local function handleStoryRemote(player: Player, rawAction: any, rawArg: any)
	if not isSafeShortString(rawAction, 32) then
		return
	end
	local action = rawAction :: string
	local cooldown = if action == "request_sync" then 0.45 else StoryConfig.ACTION_RATE_LIMIT_SEC
	if not checkRateLimit(player, cooldown) then
		return
	end

	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)

	if action == "request_sync" then
		pushStorySync(player, sp, nil, nil)
		return
	elseif action == "finish_intro" then
		if not sp.introSeen then
			sp.introSeen = true
			AnalyticsService.logCustom(player, "story_intro_seen", 1)
			pushStorySync(player, sp, nil, nil)
			savePlayerAsync(player)
		end
		return
	elseif action == "interact_npc" then
		handleInteractNpc(player, rawArg)
		return
	elseif action == "abandon_mission" then
		if sp.activeMissionId == "" then
			return
		end
		local prevId = sp.activeMissionId
		local prevMission = StoryConfig.getMission(prevId)
		sp.activeMissionId = ""
		sp.activeStepIndex = 0
		sp.stepProgress = 0
		local avail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
		sp.trackedMissionId = avail[1] or ""
		-- Anti-farming: tahan antrean pelanggan cerita bila pemain membatalkan misi aktif
		lastStoryCustomerQueuedAt[player] = math.max(
			lastStoryCustomerQueuedAt[player] or 0,
			os.clock() + (StoryConfig.STORY_CUSTOMER_ABANDON_COOLDOWN_SEC - StoryConfig.STORY_CUSTOMER_REQUEUE_COOLDOWN_SEC)
		)
		local csAny: any = CustomerService
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		if plotIndex and typeof(csAny.clearStoryCustomerQueue) == "function" then
			pcall(csAny.clearStoryCustomerQueue, plotIndex)
		end
		pushStorySync(player, sp, "mission_abandoned", {
			missionId = prevId,
			title = if prevMission then prevMission.title else prevId,
		})
		EconomyService.sendToast(player, "info", "Misi dijeda. Kamu bebas jualan atau mulai lagi nanti lewat warga bertanda!")
		savePlayerAsync(player)
		return
	elseif action == "track_mission" then
		if rawArg ~= nil and not isSafeShortString(rawArg, 64) then
			return
		end
		local wanted = if typeof(rawArg) == "string" then rawArg else ""
		if wanted == "" then
			sp.trackedMissionId = ""
			pushStorySync(player, sp, nil, nil)
			return
		end
		if StoryConfig.getMission(wanted) ~= nil then
			sp.trackedMissionId = wanted
			pushStorySync(player, sp, nil, nil)
		end
		return
	elseif action == "recover_stuck_step" then
		local now = os.clock()
		local prevRec = lastRecoverAt[player] or -10
		if now - prevRec < 5.0 then
			EconomyService.sendToast(player, "warn", "Tunggu sebentar sebelum mengulang langkah misi lagi.")
			return
		end
		lastRecoverAt[player] = now

		-- Tidak pernah menghapus completedMissions, unlockedTitles, unlockedCosmetics, atau progres bab sebelumnya!
		local plotIndex = PlotService.getPlayerPlotIndex(player)
		local openingStep: number? = if plotIndex then OpeningService.step(plotIndex) else nil
		local recoveredMsg = ""

		if (not sp.prologueDone) and ((openingStep ~= nil and openingStep == 0) or (data.totalCustomersServed or 0) >= 1) then
			sp.prologueDone = true
			sp.introSeen = true
			recoveredMsg = "Status prolog sudah dipulihkan! Misi warga siap dilanjutkan."
		end

		if sp.activeMissionId ~= "" then
			local m = StoryConfig.getMission(sp.activeMissionId)
			if not m or sp.completedMissions[sp.activeMissionId] == true then
				sp.activeMissionId = ""
				sp.activeStepIndex = 0
				sp.stepProgress = 0
				local avail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
				sp.trackedMissionId = avail[1] or ""
				recoveredMsg = "Penanda misi lama yang tidak sinkron sudah dibersihkan. Silakan lanjut dari misi tersedia."
			else
				sp.activeStepIndex = math.clamp(math.floor(sp.activeStepIndex or 1), 1, #m.steps)
				sp.stepProgress = 0
				local st = m.steps[sp.activeStepIndex]
				if st and st.kind == "reject_fraud" then
					if plotIndex and not hasActiveStoryCustomerAtPlot(plotIndex) then
						-- Bersihkan antrean pelanggan cerita lama & antrekan ulang dengan aman
						lastStoryCustomerQueuedAt[player] = nil
						local csAny: any = CustomerService
						if typeof(csAny.clearStoryCustomerQueue) == "function" then
							pcall(csAny.clearStoryCustomerQueue, plotIndex)
						end
						tryQueueStoryCustomerForStep(player, m, st)
					end
				end
				recoveredMsg = string.format(
					"Langkah '%s' pada misi %s sudah diulang dengan aman. Progres bab sebelumnya tetap utuh!",
					if st then st.shortObjective else "aktif",
					m.code
				)
			end
		elseif recoveredMsg == "" then
			local avail = StoryConfig.getAvailableMissionIds(sp.prologueDone, "", sp.completedMissions)
			sp.trackedMissionId = avail[1] or ""
			recoveredMsg = if #avail > 0
				then "Penanda misi aktif disegarkan. Ikuti penanda warga yang menyala!"
				else "Tidak ada misi nyangkut saat ini. Semua progres ceritamu tersimpan aman."
		end

		AnalyticsService.logCustom(player, "story_step_recovered", sp.chapter, {
			missionId = sp.activeMissionId,
			stepIndex = sp.activeStepIndex,
		})
		pushStorySync(player, sp, "step_recovered", {
			missionId = sp.activeMissionId,
			stepIndex = sp.activeStepIndex,
			message = recoveredMsg,
		})
		EconomyService.sendToast(player, "info", recoveredMsg)
		savePlayerAsync(player)
		return
	end
end

local function onGameplayEvent(player: Player, eventName: string, payload: { [string]: any }?)
	if not player or not player.Parent then
		return
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)
	if sp.activeMissionId == "" then
		return
	end

	local mission = StoryConfig.getMission(sp.activeMissionId)
	local step = if mission then mission.steps[sp.activeStepIndex] else nil
	if not mission or not step then
		return
	end

	if eventName == "transaction_completed" and step.kind == "serve_customers" then
		local targetCount = math.max(1, step.targetCount or 1)
		sp.stepProgress = math.min(targetCount, sp.stepProgress + 1)
		if sp.stepProgress >= targetCount then
			advanceMissionStep(player, sp, mission, nil, nil)
			EconomyService.sendToast(player, "success", "Target layani warga beres! Lanjut langkah berikutnya di penanda misi.")
		else
			pushStorySync(player, sp, "step_progress", {
				missionId = mission.id,
				stepIndex = sp.activeStepIndex,
				stepProgress = sp.stepProgress,
				targetCount = targetCount,
			})
			EconomyService.sendToast(
				player,
				"info",
				string.format("Misi '%s': %d/%d warga terlayani!", mission.title, sp.stepProgress, targetCount)
			)
			savePlayerAsync(player)
		end
	elseif eventName == "transaction_completed" and step.kind == "reject_fraud" then
		-- Jika pelanggan biasa terlayani saat menunggu Bang Modusan, pastikan antrean Bang Modusan tetap dijadwalkan bila belum aktif
		tryQueueStoryCustomerForStep(player, mission, step)
	elseif eventName == "fraud_rejected" and step.kind == "reject_fraud" then
		local targetCount = math.max(1, step.targetCount or 1)
		sp.stepProgress = math.min(targetCount, sp.stepProgress + 1)
		if sp.stepProgress >= targetCount then
			advanceMissionStep(player, sp, mission, nil, nil)
		else
			pushStorySync(player, sp, "step_progress", {
				missionId = mission.id,
				stepIndex = sp.activeStepIndex,
				stepProgress = sp.stepProgress,
				targetCount = targetCount,
			})
			savePlayerAsync(player)
		end
	end
end

function StoryService.onOpeningCompleted(player: Player, _plotIndex: number)
	if not player or not player.Parent then
		return
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)
	if sp.prologueDone then
		return
	end
	sp.introSeen = true
	sp.prologueDone = true
	local avail = StoryConfig.getAvailableMissionIds(true, "", sp.completedMissions)
	sp.trackedMissionId = avail[1] or ""
	AnalyticsService.logCustom(player, "story_prologue_completed", 1)
	pushStorySync(player, sp, "prologue_completed", {
		message = StoryConfig.Prolog.afterPrologueToast,
	})
	EconomyService.sendToast(player, "info", StoryConfig.Prolog.afterPrologueToast)
	savePlayerAsync(player)
end

function StoryService.initPlayer(player: Player)
	if not player or not player.Parent then
		return
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return
	end
	local sp = ensureStoryProgress(data)
	local plotIndex = PlotService.getPlayerPlotIndex(player)
	local openingStep = if plotIndex then OpeningService.step(plotIndex) else 0

	-- Jika Opening sudah 0 atau save lama (veteran) saat masuk sesi, pastikan prologueDone = true
	local isVeteranOnJoin = (data.totalCustomersServed or 0) > 0
		or (data.rebirthCount or 0) > 0
		or (data.tutorialsCompleted or 0) > 0
	if (openingStep == 0 or isVeteranOnJoin) and not sp.prologueDone then
		sp.prologueDone = true
		sp.introSeen = true
	end
	sp.chapter = StoryConfig.computeCurrentChapter(sp.completedMissions, sp.activeMissionId)

	-- Jika pemain masuk kembali saat Misi 1.3 Step 2 aktif, antrekan Bang Modusan menggantikan kedatangan reguler berikutnya
	if sp.activeMissionId ~= "" then
		local m = StoryConfig.getMission(sp.activeMissionId)
		local st = if m then m.steps[sp.activeStepIndex] else nil
		if m and st then
			tryQueueStoryCustomerForStep(player, m, st)
		end
	end

	local shouldPlayIntro = (openingStep == 1) and (not sp.introSeen) and (not sp.prologueDone)
	task.defer(function()
		if not player.Parent then
			return
		end
		pushStorySync(player, sp, if shouldPlayIntro then "play_intro" else nil, nil)
	end)
end

function StoryService.getDebugSnapshot(player: Player): { [string]: any }
	local data = EconomyService.getPlayerData(player)
	if not data then
		return {
			chapter = 1,
			prologueDone = false,
			activeMissionId = "",
			activeMissionTitle = "-",
			activeStepIndex = 0,
			activeStepId = "-",
			activeStepKind = "-",
			objectiveText = "-",
			targetNpcId = "-",
			stepProgress = 0,
			targetCount = 0,
			completedCount = 0,
		}
	end
	local sp = ensureStoryProgress(data)
	local m = if sp.activeMissionId ~= "" then StoryConfig.getMission(sp.activeMissionId) else nil
	local st = if m then m.steps[sp.activeStepIndex] else nil
	return {
		chapter = sp.chapter,
		prologueDone = sp.prologueDone == true,
		activeMissionId = sp.activeMissionId,
		activeMissionTitle = if m then m.title else "-",
		activeStepIndex = sp.activeStepIndex,
		activeStepId = if st then st.id else "-",
		activeStepKind = if st then st.kind else "-",
		objectiveText = if st then st.objectiveText else "-",
		targetNpcId = if st and st.targetNpcId then st.targetNpcId else "-",
		stepProgress = sp.stepProgress,
		targetCount = if st then (st.targetCount or 1) else 0,
		completedCount = countMapKeys(sp.completedMissions),
	}
end

function StoryService.cleanupPlayer(player: Player)
	lastActionAt[player] = nil
	lastRecoverAt[player] = nil
	lastStoryCustomerQueuedAt[player] = nil
end

-- Studio-only QA helpers (tidak pernah aktif di server live/produksi)
function StoryService.getStateForTest(player: Player): { [string]: any }?
	if not RunService:IsStudio() then
		return nil
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return nil
	end
	local sp = ensureStoryProgress(data)
	return buildSyncPayload(player, sp, nil, nil)
end

function StoryService.resetForTest(player: Player, asVeteran: boolean?): (boolean, { [string]: any }?)
	if not RunService:IsStudio() then
		return false, nil
	end
	local data = EconomyService.getPlayerData(player)
	if not data then
		return false, nil
	end
	local vet = asVeteran == true
	local dataAny: any = data
	dataAny.storyProgress = {
		introSeen = vet,
		prologueDone = vet,
		chapter = 1,
		activeMissionId = "",
		activeStepIndex = 0,
		stepProgress = 0,
		completedMissions = {},
		unlockedTitles = {},
		unlockedCosmetics = {},
		trackedMissionId = if vet then "b1_m1_kopi_bu_tini" else "",
	}
	lastActionAt[player] = nil
	lastStoryCustomerQueuedAt[player] = nil
	local sp = ensureStoryProgress(data)
	pushStorySync(player, sp, if not vet then "play_intro" else nil, nil)
	return true, buildSyncPayload(player, sp, nil, nil)
end

function StoryService.dispatchForTest(player: Player, resetRateLimit: boolean?, ...: any): (boolean, string?)
	if not RunService:IsStudio() then
		return false, "studio only"
	end
	if resetRateLimit == true then
		lastActionAt[player] = nil
	end
	local packed = table.pack(...)
	local ok, err = pcall(function()
		handleStoryRemote(player, packed[1], packed[2])
	end)
	if not ok then
		return false, tostring(err)
	end
	return true, nil
end

local function installStudioBridge()
	if not RunService:IsStudio() then
		return
	end
	local old = ServerScriptService:FindFirstChild("_StudioStoryServerBridge")
	if old then
		old:Destroy()
	end
	local bf = Instance.new("BindableFunction")
	bf.Name = "_StudioStoryServerBridge"
	bf.OnInvoke = function(action: string, arg1: any): (any, any)
		local pl = Players:GetPlayers()[1]
		if action == "validateGraph" then
			local okGraph, errs, summary = StoryConfig.validateGraph()
			return okGraph, {
				ok = okGraph,
				errors = errs,
				summary = summary,
			}
		elseif action == "testVeteranMigration" then
			-- Uji migrasi save v1/v2 lama tanpa storyProgress + save lama di tengah Bab 1 + save lama pasca Bab 1 + pemain baru
			local oldSave = {
				schemaVersion = 2,
				loketName = "Loket Lama Jaya",
				cash = 125000,
				reputation = 34,
				rebirthCount = 0,
				tutorialsCompleted = 5,
				totalCustomersServed = 12,
				upgrades = { sign_level = 2, pc_level = 2, printer_level = 1, drawer_level = 1, counter_unlock = 1 },
			}
			local migrated = DataTemplate.reconcile(oldSave)
			local sp = ensureStoryProgress(migrated)

			local freshDefault = DataTemplate.reconcile({})
			local freshSp = ensureStoryProgress(freshDefault)

			local midBab1Save = DataTemplate.reconcile({
				totalCustomersServed = 4,
				storyProgress = {
					introSeen = true,
					prologueDone = true,
					chapter = 1,
					activeMissionId = "b1_m2_kabar_dermaga",
					activeStepIndex = 1,
					stepProgress = 1,
					completedMissions = { b1_m1_kopi_bu_tini = true },
					unlockedTitles = {},
					unlockedCosmetics = { cangkir_bu_tini = true },
				},
			})
			local midBab1Sp = ensureStoryProgress(midBab1Save)

			local finishedBab1Legacy = DataTemplate.reconcile({
				totalCustomersServed = 10,
				storyProgress = {
					introSeen = true,
					prologueDone = true,
					chapter = 1,
					activeMissionId = "",
					activeStepIndex = 0,
					stepProgress = 0,
					completedMissions = {
						b1_m1_kopi_bu_tini = true,
						b1_m2_kabar_dermaga = true,
						b1_m3_jejak_kasbon = true,
						b1_m4_rapat_balai_rt = true,
					},
					unlockedTitles = { penerus_kios_paman = true, loket_andalan_rw02 = true },
					unlockedCosmetics = { cangkir_bu_tini = true, stiker_anti_kasbon = true, piagam_rw02 = true },
				},
			})
			local finishedBab1Sp = ensureStoryProgress(finishedBab1Legacy)
			local nextAfterBab1 = StoryConfig.getAvailableMissionIds(true, "", finishedBab1Sp.completedMissions)

			local ok = typeof(sp) == "table"
				and sp.introSeen == true
				and sp.prologueDone == true
				and sp.activeMissionId == ""
				and migrated.cash == 125000
				and migrated.reputation == 34
				and migrated.loketName == "Loket Lama Jaya"
				and freshSp.prologueDone == false
				and freshSp.introSeen == false
				and freshSp.chapter == 1
				and midBab1Sp.chapter == 1
				and midBab1Sp.activeMissionId == "b1_m2_kabar_dermaga"
				and midBab1Sp.activeStepIndex == 1
				and midBab1Sp.stepProgress == 1
				and finishedBab1Sp.chapter == 2
				and nextAfterBab1[1] == "b2_m1_arsip_bank"
			return ok, {
				cash = migrated.cash,
				reputation = migrated.reputation,
				storyProgress = sp,
				freshStartsAtArrival = (freshSp.prologueDone == false and freshSp.introSeen == false),
				midBab1Preserved = (midBab1Sp.activeMissionId == "b1_m2_kabar_dermaga" and midBab1Sp.stepProgress == 1),
				bab1LegacyPromotedToBab2 = (finishedBab1Sp.chapter == 2 and nextAfterBab1[1] == "b2_m1_arsip_bank"),
			}
		end
		if not pl then
			return false, "tidak ada pemain"
		end
		if action == "getState" then
			return true, StoryService.getStateForTest(pl)
		elseif action == "testLeaveRejoinRoundTrip" then
			local liveData = EconomyService.getPlayerData(pl)
			if not liveData then
				return false, "PlayerData belum siap"
			end
			local beforeSp = ensureStoryProgress(liveData)
			local beforeChapter = beforeSp.chapter
			local beforeActive = beforeSp.activeMissionId
			local beforeStep = beforeSp.activeStepIndex
			local beforeProg = beforeSp.stepProgress
			local beforeCompleted = countMapKeys(beforeSp.completedMissions)
			local beforeTitles = countMapKeys(beforeSp.unlockedTitles)
			local beforeCosmetics = countMapKeys(beforeSp.unlockedCosmetics)
			local beforePrologue = beforeSp.prologueDone == true

			local savedOk = DataService.savePlayer(pl, false)
			local rtOk, rtData, rtErr = DataService.simulateRoundTripForTest(pl)
			if not rtOk or not rtData then
				return false, "simulateRoundTripForTest gagal: " .. tostring(rtErr)
			end
			-- Terapkan hasil deserialisasi + DataTemplate.reconcile kembali ke sesi & panggil initPlayer (simulasi keluar-masuk server)
			local liveAny: any = liveData
			local rtAny: any = rtData
			liveAny.storyProgress = rtAny.storyProgress
			StoryService.initPlayer(pl)
			local afterState = StoryService.getStateForTest(pl)
			local afterSp = ensureStoryProgress(liveData)
			local match = rtOk
				and afterSp.prologueDone == beforePrologue
				and afterSp.chapter == beforeChapter
				and afterSp.activeMissionId == beforeActive
				and afterSp.activeStepIndex == beforeStep
				and afterSp.stepProgress == beforeProg
				and countMapKeys(afterSp.completedMissions) == beforeCompleted
				and countMapKeys(afterSp.unlockedTitles) == beforeTitles
				and countMapKeys(afterSp.unlockedCosmetics) == beforeCosmetics
			return match, {
				savedOk = savedOk,
				roundTripOk = rtOk,
				match = match,
				chapter = afterSp.chapter,
				activeMissionId = afterSp.activeMissionId,
				activeStepIndex = afterSp.activeStepIndex,
				stepProgress = afterSp.stepProgress,
				completedCount = countMapKeys(afterSp.completedMissions),
				titlesCount = countMapKeys(afterSp.unlockedTitles),
				cosmeticsCount = countMapKeys(afterSp.unlockedCosmetics),
				season1Complete = if afterState then afterState.season1Complete else false,
				availableMissionIds = if afterState then afterState.availableMissionIds else {},
			}
		elseif action == "resetForTest" then
			return StoryService.resetForTest(pl, arg1 == true)
		elseif action == "completeSeason1ForTest" then
			local liveData = EconomyService.getPlayerData(pl)
			if not liveData then
				return false, "PlayerData belum siap"
			end
			local completedMap: { [string]: boolean } = {}
			local titlesMap: { [string]: boolean } = {}
			local cosmeticsMap: { [string]: boolean } = {}
			for _, m in ipairs(StoryConfig.Missions) do
				completedMap[m.id] = true
				if m.reward.titleId and m.reward.titleId ~= "" then
					titlesMap[m.reward.titleId] = true
				end
				if m.reward.cosmeticId and m.reward.cosmeticId ~= "" then
					cosmeticsMap[m.reward.cosmeticId] = true
				end
			end
			local liveAny: any = liveData
			liveAny.storyProgress = {
				introSeen = true,
				prologueDone = true,
				chapter = #StoryConfig.Chapters,
				activeMissionId = "",
				activeStepIndex = 0,
				stepProgress = 0,
				completedMissions = completedMap,
				unlockedTitles = titlesMap,
				unlockedCosmetics = cosmeticsMap,
				trackedMissionId = "",
			}
			local sp = ensureStoryProgress(liveData)
			pushStorySync(pl, sp, nil, nil)
			return true, StoryService.getStateForTest(pl)
		elseif action == "clearStoryCustomerCooldown" then
			lastStoryCustomerQueuedAt[pl] = nil
			return true, nil
		elseif action == "triggerStoryAction" then
			if typeof(arg1) == "table" then
				lastActionAt[pl] = nil
				handleStoryRemote(pl, arg1.action, arg1.arg)
				return true, StoryService.getStateForTest(pl)
			end
			return false, "arg1 harus tabel"
		end
		return false, "unknown action: " .. tostring(action)
	end
	bf.Parent = ServerScriptService
end

function StoryService.init(remotes: Folder)
	remotesFolder = remotes
	if initialized then
		return
	end
	initialized = true

	local okGraph, graphErrs = StoryConfig.validateGraph()
	if not okGraph then
		warn("[StoryService] Peringatan validateGraph: " .. table.concat(graphErrs, " | "))
	end

	OpeningService.onCompleted(function(player: Player, plotIndex: number)
		StoryService.onOpeningCompleted(player, plotIndex)
	end)

	QuestService.onStoryHook(function(player: Player, eventName: string, payload: { [string]: any }?)
		onGameplayEvent(player, eventName, payload)
	end)

	local remoteName = (RemotesContract.ClientToServer :: any).RequestStoryAction or "RequestStoryAction"
	local actionRemote = remotes:FindFirstChild(remoteName)
	if actionRemote and actionRemote:IsA("RemoteEvent") then
		actionRemote.OnServerEvent:Connect(handleStoryRemote)
	end

	installStudioBridge()
end

return StoryService
