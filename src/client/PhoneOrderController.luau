--!strict
-- PhoneOrderController.luau
-- Pengendali klien untuk Item 9: HP Hadiah Event & Pesanan `WargaChat`.
-- Menyinkronkan `PhoneOrderSync` dari server, memelihara atribut klien untuk `PrinterLoket` (`tangan`)
-- dan `PPOBAppUI` (`visual`), serta mengekspor helper `sendReceiptPhoto` & `openPhone`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)

local AudioController = require(script.Parent.AudioController)
local ClientState = require(script.Parent.ClientState)
local PhoneChatUI = require(script.Parent.UI.PhoneChatUI)

local PhoneOrderController = {}

local player = Players.LocalPlayer
local started = false

local latestState: PhoneChatUI.PhoneClientState = {
	hasPhoneWA = false,
	eventClaimable = false,
	activeEventName = "",
	selectedOrderId = "",
	activeOrders = {},
	history = {},
	unreadCount = 0,
}

local function firePhoneAction(action: string, orderId: string?)
	local remoteName = (RemotesContract.ClientToServer :: any).RequestPhoneAction or "RequestPhoneAction"
	ClientState.fireServer(remoteName, {
		action = action,
		orderId = orderId,
	})
end

local function onPhoneSync(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	latestState = {
		hasPhoneWA = payload.hasPhoneWA == true,
		eventClaimable = payload.eventClaimable == true,
		activeEventName = if typeof(payload.activeEventName) == "string" then payload.activeEventName else "",
		selectedOrderId = if typeof(payload.selectedOrderId) == "string" then payload.selectedOrderId else "",
		activeOrders = if typeof(payload.activeOrders) == "table" then payload.activeOrders else {},
		history = if typeof(payload.history) == "table" then payload.history else {},
		unreadCount = tonumber(payload.unreadCount) or 0,
	}
	PhoneChatUI.updateState(latestState)

	if typeof(payload.event) == "table" and typeof(payload.event.kind) == "string" then
		local kind = payload.event.kind
		if kind == "phone_unlocked" or kind == "receipt_photo_sent" then
			AudioController.play("quest_claim")
		elseif kind == "order_arrived" then
			AudioController.play("sfx_ui_click")
		end
	end
end

function PhoneOrderController.getState(): PhoneChatUI.PhoneClientState
	return latestState
end

function PhoneOrderController.getActiveOrder(): PhoneChatUI.ClientPhoneOrder?
	if latestState.selectedOrderId ~= "" then
		for _, ord in ipairs(latestState.activeOrders) do
			if ord.orderId == latestState.selectedOrderId then
				return ord
			end
		end
	end
	for _, ord in ipairs(latestState.activeOrders) do
		if ord.status == "PRINTED" or ord.status == "PAID" or ord.status == "SELECTED" then
			return ord
		end
	end
	return latestState.activeOrders[1]
end

-- Dipanggil oleh tombol `Foto & Kirim` di PrinterLoket (`tangan`) maupun di PhoneChatUI
function PhoneOrderController.sendReceiptPhoto(orderId: string?)
	local targetId = orderId
	if not targetId or targetId == "" then
		local ord = PhoneOrderController.getActiveOrder()
		targetId = if ord then ord.orderId else nil
	end
	firePhoneAction("send_receipt_photo", targetId)
end

function PhoneOrderController.openPhone(orderId: string?)
	PhoneChatUI.openPhone(orderId)
end

function PhoneOrderController.closePhone()
	PhoneChatUI.closePhone()
end

function PhoneOrderController.init(mainGui: ScreenGui)
	if started then
		return
	end
	started = true

	PhoneChatUI.init(mainGui)
	PhoneChatUI.setCallbacks({
		onClaimEventPhone = function()
			firePhoneAction("claim_event_phone", nil)
		end,
		onSelectOrder = function(orderId: string)
			firePhoneAction("select_order", orderId)
		end,
		onDismissOrder = function(orderId: string)
			firePhoneAction("dismiss_order", orderId)
		end,
		onPrintReceipt = function(orderId: string)
			local ppobName = (RemotesContract.ClientToServer :: any).RequestPPOBAction or "RequestPPOBAction"
			ClientState.fireServer(ppobName, {
				action = "print_phone_receipt",
				counterIndex = 1,
				phoneOrderId = orderId,
			})
		end,
		onSendReceiptPhoto = function(orderId: string)
			firePhoneAction("send_receipt_photo", orderId)
		end,
	})

	local remotes = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
	local syncName = (RemotesContract.ServerToClient :: any).PhoneOrderSync or "PhoneOrderSync"
	local syncRemote = if remotes then remotes:WaitForChild(syncName, 10) else nil
	if syncRemote and syncRemote:IsA("RemoteEvent") then
		syncRemote.OnClientEvent:Connect(onPhoneSync)
	end

	ClientState.onStateChanged(function()
		PhoneChatUI.refreshHudVisibility()
	end)

	player:GetAttributeChangedSignal("KasirTahap"):Connect(function()
		PhoneChatUI.refreshHudVisibility()
	end)
	player:GetAttributeChangedSignal("OpeningStep"):Connect(function()
		PhoneChatUI.refreshHudVisibility()
	end)
	player:GetAttributeChangedSignal("StoryCinematicActive"):Connect(function()
		PhoneChatUI.refreshHudVisibility()
	end)
	player.CharacterRemoving:Connect(function()
		PhoneChatUI.closePhone()
	end)

	-- Loop ringan 2 Hz: selaraskan posisi terhadap StoryTrackerBtn bila berubah
	task.spawn(function()
		while player.Parent do
			task.wait(0.5)
			PhoneChatUI.refreshHudVisibility()
		end
	end)

	if RunService:IsStudio() then
		local pg = player:WaitForChild("PlayerGui")
		local old = pg:FindFirstChild("_StudioPhoneClientBridge")
		if old then
			old:Destroy()
		end
		local cbf = Instance.new("BindableFunction")
		cbf.Name = "_StudioPhoneClientBridge"
		cbf.OnInvoke = function(action: string, arg1: any): (any, any)
			if action == "getState" then
				return {
					phoneState = latestState,
					phoneOpen = PhoneChatUI.isPhoneOpen(),
				}, nil
			elseif action == "openPhone" then
				PhoneChatUI.openPhone(if typeof(arg1) == "string" then arg1 else nil)
				return PhoneChatUI.isPhoneOpen(), nil
			elseif action == "closePhone" then
				PhoneChatUI.closePhone()
				return true, nil
			elseif action == "claimEventPhone" then
				firePhoneAction("claim_event_phone", nil)
				return true, nil
			elseif action == "selectOrder" and typeof(arg1) == "string" then
				firePhoneAction("select_order", arg1)
				return true, nil
			elseif action == "sendReceiptPhoto" then
				PhoneOrderController.sendReceiptPhoto(if typeof(arg1) == "string" then arg1 else nil)
				return true, nil
			end
			return false, "unknown action: " .. tostring(action)
		end
		cbf.Parent = pg
	end

	task.defer(function()
		firePhoneAction("request_sync", nil)
	end)
end

return PhoneOrderController
