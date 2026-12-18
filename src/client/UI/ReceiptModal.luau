--!strict
-- Satu printer per kursi (Fase 3).
-- Sinkron saklar Power Printer (ON/OFF) dengan PPOBStateSync, validasi nyala printer
-- sebelum cetak, serta mendukung cetak REKAP HARIAN / KOLEKTIF, CETAK ULANG,
-- dan cetak + foto struk pesanan WargaChat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientState = require(script.Parent.Parent.ClientState)
local Audio = require(script.Parent.Parent.AudioController)
local Remotes = require(ReplicatedStorage.Shared.RemotesContract)
local Tangan = require(script.Parent.Parent.TanganKasir)
local MejaPC = require(script.Parent.MejaPC)
local Printer = require(script.Parent.PrinterLoket)

local ReceiptModal = {}
type SpecialMode = Printer.SpecialMode

local device: Printer.Device? = nil
local activeCustomer: string? = nil
local counter = 1
local stage = ""
local nextPress = 0
local nextPowerToggle = 0
local initialized = false
local revision = 0
local onClose: (() -> ())? = nil
local onToast: ((string, string) -> ())? = nil

-- Status daya printer per counter (default false sesuai kontrak ppob #83: mati awal sesi/tidur/MCB)
local printerPowerByCounter: { [number]: boolean } = { [1] = false, [2] = false, [3] = false }
local lastDailyRecap: { [string]: any }? = nil

-- State cetak khusus (REKAP HARIAN, KOLEKTIF, CETAK ULANG, atau order WargaChat)
local specialActive = false
local specialMode: SpecialMode? = nil
local specialStage = ""
local specialData: { [string]: any } = {}
local specialOnDone: (() -> ())? = nil
local specialReturnPhase: string? = nil
local specialToken = 0
local powerInteractive = false

type ViewBridge = {
	isSeated: () -> boolean,
	getCurrentPhase: () -> string,
	phase: (string) -> (),
}
local viewBridge: ViewBridge? = nil

function ReceiptModal.setViewBridge(bridge: ViewBridge?)
	viewBridge = bridge
end

local function getPhoneOrderController(): any?
	local mod = script.Parent.Parent:FindFirstChild("PhoneOrderController")
	if mod and mod:IsA("ModuleScript") then
		local ok, res = pcall(require, mod)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function emitToast(level: string, text: string)
	if onToast then
		onToast(level, text)
		return
	end
	local hudMod = script.Parent:FindFirstChild("HUDController")
	if hudMod and hudMod:IsA("ModuleScript") then
		local ok, hud = pcall(require, hudMod)
		if ok and type(hud) == "table" and type((hud :: any).showToast) == "function" then
			(hud :: any).showToast(level, text)
		end
	end
end

local function isPowerOn(cIdx: number?): boolean
	local idx = cIdx or counter
	return printerPowerByCounter[idx] == true
end

local function syncDevicePower()
	if device then
		device.setPowerOn(isPowerOn(counter))
	end
end

local function firePPOBAction(payload: { [string]: any })
	local remoteName = (Remotes.ClientToServer :: any).RequestPPOBAction or "RequestPPOBAction"
	ClientState.fireServer(remoteName, payload)
end

local function finishSpecialPrint(returnToCaller: boolean)
	if not specialActive then
		return
	end
	specialToken += 1
	specialActive = false
	local cb = specialOnDone
	local retPhase = specialReturnPhase
	specialMode = nil
	specialStage = ""
	specialData = {}
	specialOnDone = nil
	specialReturnPhase = nil
	Audio.stop("sfx_dotmatrix_print")
	if device and not activeCustomer then
		device.hide()
	end
	if returnToCaller then
		local view = viewBridge
		if view and view.isSeated() then
			if retPhase and retPhase ~= "" and retPhase ~= "struk" then
				view.phase(retPhase)
			elseif activeCustomer then
				-- Tetap pada pelanggan aktif
			else
				view.phase("pc")
			end
		end
	end
	if cb then
		task.defer(cb)
	end
end

local function update(c: ClientState.ClientCustomer, seconds: number?)
	if specialActive then
		finishSpecialPrint(false)
	end
	local jammed = c.state == "PRINTER_JAMMED" or ClientState.hasActiveDisruption("PRINTER_JAMMED", counter)
	local state = if jammed then "PRINTER_JAMMED" else c.state
	if stage ~= state then
		stage = state
		nextPress = 0
	end
	local taps = ""
	if jammed then
		for _, item in ClientState.getActiveDisruptions() do
			if item.kind == "PRINTER_JAMMED" and item.counterIndex == counter and (item.tapsRequired or 1) > 1 then
				taps = string.format(" %d/%d", item.tapsDone or 0, item.tapsRequired or 1)
				break
			end
		end
	end
	syncDevicePower()
	if device then
		device.show(c, state, seconds, taps)
	end
end

local function onPowerSwitchClicked()
	if os.clock() < nextPowerToggle then
		return
	end
	nextPowerToggle = os.clock() + 0.24
	Audio.play("sfx_ui_click")
	firePPOBAction({
		action = "toggle_printer",
		counterIndex = counter,
	})
end

local function triggerPhonePhotoSend(orderId: string?)
	local ctrl = getPhoneOrderController()
	if ctrl and type(ctrl.sendReceiptPhoto) == "function" then
		local ok = pcall(ctrl.sendReceiptPhoto, orderId)
		if ok then
			return
		end
	end
	local remoteName = (Remotes.ClientToServer :: any).RequestPhoneAction or "RequestPhoneAction"
	ClientState.fireServer(remoteName, {
		action = "send_receipt_photo",
		orderId = orderId,
	})
end

local function press()
	local printer = device
	local index = counter
	if not printer or os.clock() < nextPress then
		return
	end

	-- Cabang 1: Mode cetak khusus (REKAP HARIAN / KOLEKTIF / CETAK ULANG / WargaChat)
	if specialActive and specialMode then
		if specialStage == "PRINTING_RECEIPT" then
			return
		end
		if specialStage == "READY_TO_PRINT" and not isPowerOn(index) then
			nextPress = os.clock() + 0.35
			Audio.play("sfx_printer_jam")
			printer.warnPowerOff()
			emitToast("warn", "Mesin cetak masih mati. Hidupkan saklar di kiri printer dulu.")
			return
		end
		printer.press()
		nextPress = os.clock() + 0.25
		Audio.play("sfx_ui_click")

		if specialMode == "phone_order" then
			local orderId = tostring(specialData.orderId or Players.LocalPlayer:GetAttribute("PhoneActiveOrderId") or "")
			if specialStage == "READY_TO_PRINT" then
				if orderId == "" then
					emitToast("warn", "Belum ada struk pesanan chat yang perlu dicetak.")
					return
				end
				firePPOBAction({
					action = "print_phone_receipt",
					counterIndex = index,
					phoneOrderId = orderId,
				})
			elseif specialStage == "READY_PHOTO" then
				local tok = specialToken
				nextPress = os.clock() + 1.15
				printer.snapPhoto(function()
					if not specialActive or specialToken ~= tok then
						return
					end
					Audio.play("sfx_qris_beep")
					triggerPhonePhotoSend(if orderId ~= "" then orderId else nil)
					finishSpecialPrint(true)
				end)
			end
		elseif specialStage == "READY_TO_PRINT" then
			-- Rekap / Cetak Ulang yang sempat tertunda karena printer tadi masih OFF
			if specialMode == "recap" then
				firePPOBAction({
					action = "print_recap",
					counterIndex = index,
					mode = if specialData.mode == "kolektif" then "kolektif" else "daily",
				})
			else
				firePPOBAction({
					action = "reprint_last",
					counterIndex = index,
					txId = specialData.txId,
				})
			end
		else
			-- RECAP_DONE atau REPRINT_DONE -> simpan lembar & kembali ke PC
			finishSpecialPrint(true)
		end
		return
	end

	-- Cabang 2: Struk pelanggan walk-in di loket
	local id = activeCustomer
	if not id then
		return
	end
	local c = ClientState.getMyCounterCustomer(index)
	if not c or c.id ~= id then
		return
	end
	if stage == "PRINTING_RECEIPT" then
		return
	end

	if stage == "READY_TO_PRINT" and not isPowerOn(index) then
		nextPress = os.clock() + 0.35
		Audio.play("sfx_printer_jam")
		printer.warnPowerOff()
		emitToast("warn", "Nyalakan printer dulu! Tekan saklar Daya di kiri printer.")
		return
	end

	printer.press()
	nextPress = os.clock() + 0.22
	Audio.play("sfx_ui_click")
	if stage == "PRINTER_JAMMED" then
		Audio.play("sfx_printer_jam")
		ClientState.requestFixMachine("PRINTER_JAMMED", index)
	elseif stage == "READY_TO_PRINT" then
		ClientState.fireServer(Remotes.ClientToServer.RequestPrintReceipt, index)
	elseif stage == "READY_HANDOVER" then
		local token = revision
		nextPress = os.clock() + 1.45
		printer.handOver(function()
			local current = ClientState.getMyCounterCustomer(index)
			if revision ~= token or not current or current.id ~= id or current.state ~= "READY_HANDOVER" then
				return
			end
			ClientState.fireServer(Remotes.ClientToServer.RequestHandoverReceipt, index)
		end)
	end
end

function ReceiptModal.onClosed(cb: () -> ())
	onClose = cb
end

function ReceiptModal.onInfoToast(cb: (string, string) -> ())
	onToast = cb
end

function ReceiptModal.setPrinterPower(counterIndex: number, isOn: boolean)
	printerPowerByCounter[counterIndex] = isOn
	if counterIndex == counter then
		syncDevicePower()
		if activeCustomer and not specialActive then
			local c = ClientState.getMyCounterCustomer(counter)
			if c and c.id == activeCustomer then
				update(c, nil)
			end
		elseif specialActive and specialMode and device then
			device.showSpecial(specialMode, specialStage, specialData, nil)
		end
	end
end

function ReceiptModal.isPrinterPowerOn(counterIndex: number?): boolean
	return isPowerOn(counterIndex)
end

function ReceiptModal.isSpecialPrintActive(): boolean
	return specialActive
end

local function enrichPhoneOrderData(raw: { [string]: any }): { [string]: any }
	local out = table.clone(raw)
	local ctrl = getPhoneOrderController()
	if ctrl and type(ctrl.getActiveOrder) == "function" then
		local ok, ord = pcall(ctrl.getActiveOrder)
		if ok and typeof(ord) == "table" then
			for k, v in pairs(ord :: { [string]: any }) do
				if out[k] == nil then
					out[k] = v
				end
			end
		end
	end
	return out
end

function ReceiptModal.openSpecialPrint(
	index: number,
	mode: SpecialMode,
	data: { [string]: any }?,
	onDone: (() -> ())?
)
	if not device then
		return
	end
	counter = index
	local incomingData = if typeof(data) == "table" then table.clone(data) else {}
	if mode == "phone_order" then
		incomingData = enrichPhoneOrderData(incomingData)
	elseif mode == "reprint" and incomingData.serverConfirmed ~= true and typeof(incomingData.receipt) ~= "table" then
		-- Cari entri SUKSES terakhir bila dipanggil optimistik dari PPOBAppUI; bila belum ada transaksi,
		-- tunggu jawaban server (jangan cetak kertas kosong).
		local entries = if typeof(incomingData.entries) == "table"
			then incomingData.entries
			elseif typeof(incomingData.recap) == "table" and typeof(incomingData.recap.entries) == "table" then incomingData.recap.entries
			else nil
		local chosen: any = nil
		if typeof(entries) == "table" then
			local list = entries :: { any }
			for i = #list, 1, -1 do
				if typeof(list[i]) == "table" and list[i].status == "SUKSES" then
					chosen = list[i]
					break
				end
			end
		end
		if chosen then
			incomingData.receipt = chosen
		elseif isPowerOn(index) then
			return
		end
	end

	-- Dedup bila callback optimistik PC & FXTrigger server datang berurutan saat sudah mencetak mode yang sama
	if specialActive and specialMode == mode and specialStage == "PRINTING_RECEIPT" then
		for k, v in pairs(incomingData) do
			specialData[k] = v
		end
		if onDone then
			specialOnDone = onDone
		end
		device.showSpecial(mode, "PRINTING_RECEIPT", specialData, tonumber(incomingData.duration))
		return
	end

	specialToken += 1
	local tok = specialToken
	specialActive = true
	specialMode = mode
	specialData = incomingData
	specialOnDone = onDone

	local view = viewBridge
	if view then
		local prev = view.getCurrentPhase()
		specialReturnPhase = if prev ~= "" and prev ~= "struk" then prev else "pc"
	else
		specialReturnPhase = "pc"
	end

	syncDevicePower()

	local duration = tonumber(specialData.duration) or (if mode == "recap" then 1.35 else 1.25)
	if mode == "phone_order" then
		local initialStatus = string.upper(tostring(specialData.status or Players.LocalPlayer:GetAttribute("PhoneActiveOrderStatus") or ""))
		if initialStatus == "PRINTED" then
			specialStage = "READY_PHOTO"
			device.showSpecial("phone_order", "READY_PHOTO", specialData, nil)
		elseif specialData.autoPrint == true and isPowerOn(index) then
			specialStage = "PRINTING_RECEIPT"
			Audio.play("sfx_dotmatrix_print")
			device.showSpecial("phone_order", "PRINTING_RECEIPT", specialData, duration)
		else
			specialStage = "READY_TO_PRINT"
			if not isPowerOn(index) then
				device.warnPowerOff()
				emitToast("warn", "Mesin cetak masih mati. Hidupkan saklar di kiri printer dulu.")
			end
			device.showSpecial("phone_order", "READY_TO_PRINT", specialData, nil)
		end
	else
		-- recap / reprint: wajib printer ON! Jika masih OFF, arahkan kamera ke printer & ingatkan nyalakan daya.
		if not isPowerOn(index) and specialData.serverConfirmed ~= true then
			specialStage = "READY_TO_PRINT"
			device.warnPowerOff()
			emitToast("warn", "Mesin cetak masih mati. Hidupkan saklar di kiri printer dulu.")
			device.showSpecial(mode, "READY_TO_PRINT", specialData, nil)
		else
			specialStage = "PRINTING_RECEIPT"
			Audio.play("sfx_dotmatrix_print")
			device.showSpecial(mode, "PRINTING_RECEIPT", specialData, duration)
			task.delay(duration, function()
				if not specialActive or specialToken ~= tok or not device then
					return
				end
				Audio.stop("sfx_dotmatrix_print")
				specialStage = if mode == "recap" then "RECAP_DONE" else "REPRINT_DONE"
				device.showSpecial(mode, specialStage, specialData, nil)
			end)
		end
	end

	if view and view.isSeated() then
		view.phase("struk")
	end
end

function ReceiptModal.setPowerInteractive(enabled: boolean)
	powerInteractive = enabled
	if device and (device :: any).setPowerInteractive then
		(device :: any).setPowerInteractive(enabled)
	end
end

function ReceiptModal.setCounterIndex(index: number)
	counter = index
	syncDevicePower()
end

function ReceiptModal.syncPhoneOrderOnPrinterView()
	if not device or activeCustomer ~= nil or specialActive then
		return
	end
	local st = string.upper(tostring(Players.LocalPlayer:GetAttribute("PhoneActiveOrderStatus") or ""))
	local oid = tostring(Players.LocalPlayer:GetAttribute("PhoneActiveOrderId") or "")
	if oid ~= "" and (st == "PAID" or st == "PRINTED") then
		ReceiptModal.openSpecialPrint(counter, "phone_order", {
			orderId = oid,
			status = st,
		}, nil)
	end
end

function ReceiptModal.openPhoneOrderPrint(index: number, orderData: { [string]: any }, onDone: (() -> ())?)
	ReceiptModal.openSpecialPrint(index, "phone_order", orderData, onDone)
end

function ReceiptModal.close()
	revision += 1
	if specialActive then
		finishSpecialPrint(false)
	end
	if activeCustomer then
		Audio.stop("sfx_dotmatrix_print")
	end
	activeCustomer, stage, nextPress = nil, "", 0
	if device then
		device.hide()
	end
end

function ReceiptModal.unmount()
	ReceiptModal.close()
	if device then
		device.destroy()
	end
	device = nil
end

function ReceiptModal.mount(base: CFrame, folder: Folder)
	if device then
		ReceiptModal.unmount()
	end
	device = Printer.new(base, folder, press, onPowerSwitchClicked)
	if device and (device :: any).setPowerInteractive then
		(device :: any).setPowerInteractive(powerInteractive)
	end
	syncDevicePower()
	if activeCustomer then
		local c = ClientState.getMyCounterCustomer(counter)
		if c and c.id == activeCustomer then
			update(c, nil)
		end
	end
end

function ReceiptModal.open(index: number, c: ClientState.ClientCustomer, seconds: number?)
	if activeCustomer ~= c.id then
		revision += 1
		activeCustomer, counter, stage = c.id, index, ""
	end
	Tangan.setCustomer(c.id, index)
	update(c, seconds)
end

function ReceiptModal.isVisible(): boolean
	return activeCustomer ~= nil or specialActive
end

function ReceiptModal.view(): (CFrame, number, Vector3)
	if device then
		return device.view()
	end
	local cam = workspace.CurrentCamera
	if cam then
		return cam.CFrame, cam.FieldOfView, cam.Focus.Position
	end
	return CFrame.identity, 50, Vector3.zero
end

local function handlePPOBStateSync(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.dailyRecap) == "table" then
		lastDailyRecap = payload.dailyRecap
	end
	if typeof(payload.printerPowerOn) == "boolean" then
		ReceiptModal.setPrinterPower(counter, payload.printerPowerOn)
	end
	if typeof(payload.pcPowerState) == "string" then
		MejaPC.setPowerState(payload.pcPowerState)
	end
	local counters = payload.counters
	if typeof(counters) == "table" then
		for idx = 1, 3 do
			local cData = counters[tostring(idx)] or counters[idx]
			if typeof(cData) == "table" then
				if typeof(cData.printerPowerOn) == "boolean" then
					ReceiptModal.setPrinterPower(idx, cData.printerPowerOn)
				end
				if idx == counter and typeof(cData.pcState) == "string" then
					MejaPC.setPowerState(cData.pcState)
				end
			end
		end
	end
end

function ReceiptModal.init(_parentGui: ScreenGui)
	if initialized then
		return
	end
	initialized = true

	-- Sambung ke PPOBStateSync untuk sinkronisasi daya Printer & LED PC
	task.spawn(function()
		local remoteName = (Remotes.ServerToClient :: any).PPOBStateSync or "PPOBStateSync"
		local rem = ClientState.getRemote(remoteName)
		if not rem then
			local folder = ReplicatedStorage:WaitForChild(Remotes.FolderName, 10)
			local found = folder and folder:WaitForChild(remoteName, 10)
			if found and found:IsA("RemoteEvent") then
				rem = found
			end
		end
		if rem then
			rem.OnClientEvent:Connect(handlePPOBStateSync)
		end
	end)

	-- Pantau atribut order WargaChat agar cetak khusus otomatis ditutup bila order selesai
	Players.LocalPlayer:GetAttributeChangedSignal("PhoneActiveOrderStatus"):Connect(function()
		if not specialActive or specialMode ~= "phone_order" then
			return
		end
		local st = string.upper(tostring(Players.LocalPlayer:GetAttribute("PhoneActiveOrderStatus") or ""))
		if st == "PRINTED" and specialStage ~= "READY_PHOTO" and device then
			specialStage = "READY_PHOTO"
			Audio.stop("sfx_dotmatrix_print")
			device.showSpecial("phone_order", "READY_PHOTO", specialData, nil)
		elseif st == "" or st == "COMPLETED" then
			finishSpecialPrint(true)
		end
	end)

	ClientState.onStateChanged(function()
		if not activeCustomer or specialActive then
			return
		end
		local c = ClientState.getMyCounterCustomer(counter)
		if c and c.id == activeCustomer then
			update(c, nil)
		end
	end)

	ClientState.onFX(function(event)
		if event.plotIndex ~= ClientState.getMyPlotIndex() then
			return
		end
		local cIdx = tonumber(event.counterIndex) or counter
		local payload = if typeof(event.payload) == "table" then event.payload else {}

		if event.kind == "print_recap_sheet" then
			local data = table.clone(payload)
			data.serverConfirmed = true
			if data.recap == nil and lastDailyRecap ~= nil then
				data.recap = lastDailyRecap
			end
			ReceiptModal.openSpecialPrint(cIdx, "recap", data, nil)
			return
		elseif event.kind == "reprint_receipt" then
			local data = table.clone(payload)
			data.serverConfirmed = true
			ReceiptModal.openSpecialPrint(cIdx, "reprint", data, nil)
			return
		elseif event.kind == "phone_order_print" then
			local data = table.clone(payload)
			if typeof(data.phoneOrderId) == "string" and data.orderId == nil then
				data.orderId = data.phoneOrderId
			end
			if data.autoPrint == nil then
				data.autoPrint = true
			end
			ReceiptModal.openSpecialPrint(cIdx, "phone_order", data, nil)
			return
		elseif event.kind == "dotmatrix_start" then
			if typeof(payload.phoneOrderId) == "string" and payload.phoneOrderId ~= "" then
				local data = table.clone(payload)
				data.orderId = payload.phoneOrderId
				data.autoPrint = true
				ReceiptModal.openSpecialPrint(cIdx, "phone_order", data, nil)
				if device then
					device.started(payload.phoneOrderId, tonumber(payload.duration) or 1.4)
				end
				return
			end
			if cIdx ~= counter or not activeCustomer then
				return
			end
			if payload.customerId and payload.customerId ~= activeCustomer then
				return
			end
			local c = ClientState.getMyCounterCustomer(counter)
			if c and c.id == activeCustomer and device then
				device.started(c.id, tonumber(payload.duration) or 2)
			end
		elseif event.kind == "dotmatrix_done" then
			if typeof(payload.phoneOrderId) == "string" and payload.phoneOrderId ~= "" and specialActive and specialMode == "phone_order" and device then
				Audio.stop("sfx_dotmatrix_print")
				specialStage = "READY_PHOTO"
				device.showSpecial("phone_order", "READY_PHOTO", specialData, nil)
			end
		end
	end)
end

return ReceiptModal
