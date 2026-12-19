--!strict
-- MonetizationController.luau
-- Pengendali klien untuk Katalog Mitra & Donasi Sukarela:
--   - Sinkronisasi `MonetizationSync` dari server
--   - Mengambil harga regional live & status `IsForSale` via `MarketplaceService:GetProductInfoAsync`
--   - Mengelola `funnelSessionId` GUID per kunjungan katalog (OfferViewed -> OfferClicked -> PromptOpened -> Purchased)
--   - Menerima event `PromptMonetization` dari prop 3D diegetik (Mas Hendri, Katalog Meja, Poster, Kotak Donasi, Papan Donatur)

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local RemotesContract = require(ReplicatedStorage.Shared.RemotesContract)
local ClientState = require(script.Parent.ClientState)

local MonetizationController = {}

export type LivePriceInfo = {
	price: number?,
	isForSale: boolean,
	loaded: boolean,
}

export type DonorBoardEntry = {
	userId: number,
	displayName: string,
	totalRobux: number,
	title: string,
}

export type ClientMonetizationState = {
	ownedPasses: { [string]: boolean },
	permanentPasses: { [string]: boolean },
	trialPasses: { [string]: boolean },
	starterBundleClaimed: boolean,
	boostExpiresAt: number,
	boostRemainingSec: number,
	boostMultiplier: number,
	coffeeBuffExpiresAt: number,
	coffeeBuffRemainingSec: number,
	kopiInventory: number,
	bankSkipCoupons: number,
	vipInviteTokens: number,
	equippedRollingColor: string,
	equippedUniform: string,
	equippedSignTheme: string,
	totalDonatedRobux: number,
	donationCount: number,
	donorTitle: string,
	donorBoard: { DonorBoardEntry },
	subscription: {
		enabled: boolean,
		active: boolean,
		canClaimDaily: boolean,
	},
	serverTime: number,
	syncedAtClock: number,
}

local state: ClientMonetizationState = {
	ownedPasses = {},
	permanentPasses = {},
	trialPasses = {},
	starterBundleClaimed = false,
	boostExpiresAt = 0,
	boostRemainingSec = 0,
	boostMultiplier = 1.0,
	coffeeBuffExpiresAt = 0,
	coffeeBuffRemainingSec = 0,
	kopiInventory = 0,
	bankSkipCoupons = 0,
	vipInviteTokens = 0,
	equippedRollingColor = "klasik",
	equippedUniform = "none",
	equippedSignTheme = "klasik",
	totalDonatedRobux = 0,
	donationCount = 0,
	donorTitle = "",
	donorBoard = {},
	subscription = { enabled = false, active = false, canClaimDaily = false },
	serverTime = os.time(),
	syncedAtClock = os.clock(),
}

local livePriceCache: { [string]: LivePriceInfo } = {}
local livePriceFetching: { [string]: boolean } = {}
local listeners: { (ClientMonetizationState) -> () } = {}
local priceListeners: { () -> () } = {}
local openCatalogHandler: ((string, string) -> ())? = nil
local activeSessionId = HttpService:GenerateGUID(false)
local activeSurface = "katalog_meja"
local started = false

local function notifyState()
	for _, cb in ipairs(listeners) do
		pcall(cb, state)
	end
end

local function notifyPrices()
	for _, cb in ipairs(priceListeners) do
		pcall(cb)
	end
end

local function fireAction(payload: { [string]: any })
	local remoteName = (RemotesContract.ClientToServer :: any).RequestMonetizationAction or "RequestMonetizationAction"
	ClientState.fireServer(remoteName, payload)
end

function MonetizationController.onStateChanged(cb: (ClientMonetizationState) -> ())
	table.insert(listeners, cb)
end

function MonetizationController.onPricesUpdated(cb: () -> ())
	table.insert(priceListeners, cb)
end

function MonetizationController.setOpenCatalogHandler(fn: (string, string) -> ())
	openCatalogHandler = fn
end

function MonetizationController.getState(): ClientMonetizationState
	return state
end

function MonetizationController.getBoostRemainingSec(): number
	local exp = state.boostExpiresAt
	if exp > 0 then
		return math.max(0, math.floor(exp - os.time()))
	end
	return math.max(0, math.floor(state.boostRemainingSec - (os.clock() - state.syncedAtClock)))
end

function MonetizationController.getCoffeeRemainingSec(): number
	local exp = state.coffeeBuffExpiresAt
	if exp > 0 then
		return math.max(0, math.floor(exp - os.time()))
	end
	return math.max(0, math.floor(state.coffeeBuffRemainingSec - (os.clock() - state.syncedAtClock)))
end

function MonetizationController.getBankSkipCoupons(): number
	return math.max(0, math.floor(state.bankSkipCoupons))
end

function MonetizationController.hasPass(passKey: string): boolean
	return state.ownedPasses[passKey] == true
end

function MonetizationController.ownsPassPermanently(passKey: string): boolean
	return state.permanentPasses[passKey] == true
end

function MonetizationController.getLivePrice(itemKey: string): LivePriceInfo
	local cached = livePriceCache[itemKey]
	if cached then
		return cached
	end
	local itemKind, def = MonetizationConfig.getItem(itemKey)
	if not itemKind or not def then
		return { price = nil, isForSale = false, loaded = true }
	end
	local assetId = tonumber(def.id) or 0
	if assetId <= 0 then
		return { price = def.fallbackPriceRobux, isForSale = false, loaded = true }
	end
	if not livePriceFetching[itemKey] then
		livePriceFetching[itemKey] = true
		task.spawn(function()
			local infoType = if itemKind == "gamepass" then Enum.InfoType.GamePass else Enum.InfoType.Product
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfoAsync(assetId, infoType)
			end)
			if ok and typeof(info) == "table" then
				livePriceCache[itemKey] = {
					price = if typeof(info.PriceInRobux) == "number" then math.floor(info.PriceInRobux) else nil,
					isForSale = info.IsForSale == true,
					loaded = true,
				}
			else
				livePriceCache[itemKey] = {
					price = def.fallbackPriceRobux,
					isForSale = false,
					loaded = true,
				}
			end
			livePriceFetching[itemKey] = nil
			notifyPrices()
		end)
	end
	return { price = def.fallbackPriceRobux, isForSale = false, loaded = false }
end

function MonetizationController.prefetchAllPrices()
	for _, k in ipairs(MonetizationConfig.Batch1PassOrder) do
		MonetizationController.getLivePrice(k)
	end
	for _, k in ipairs(MonetizationConfig.Batch1CosmeticOrder) do
		MonetizationController.getLivePrice(k)
	end
	for _, k in ipairs(MonetizationConfig.Batch1ConsumableOrder) do
		MonetizationController.getLivePrice(k)
	end
	for _, k in ipairs(MonetizationConfig.Batch1DonationOrder) do
		MonetizationController.getLivePrice(k)
	end
end

function MonetizationController.beginCatalogSession(surface: string, category: string)
	activeSessionId = HttpService:GenerateGUID(false)
	activeSurface = if surface ~= "" then surface else "katalog_meja"
	fireAction({
		action = "log_offer_view",
		surface = activeSurface,
		category = category,
		funnelSessionId = activeSessionId,
	})
end

function MonetizationController.logOfferClick(itemKey: string)
	fireAction({
		action = "log_offer_click",
		itemKey = itemKey,
		surface = activeSurface,
		funnelSessionId = activeSessionId,
	})
end

function MonetizationController.requestPurchase(itemKey: string)
	fireAction({
		action = "request_purchase",
		itemKey = itemKey,
		surface = activeSurface,
		funnelSessionId = activeSessionId,
	})
end

function MonetizationController.equipCosmetic(slot: "rollingColor" | "uniform" | "signTheme", value: string)
	fireAction({
		action = "equip_cosmetic",
		slot = slot,
		value = value,
	})
end

function MonetizationController.useInventory(itemType: "kopi" | "vip_invite")
	fireAction({
		action = "use_inventory_item",
		itemType = itemType,
	})
end

function MonetizationController.claimSubscriptionDaily()
	fireAction({
		action = "claim_subscription_daily",
	})
end

function MonetizationController.requestSync()
	fireAction({ action = "request_sync" })
end

function MonetizationController.openCatalog(tab: string?, surface: string?)
	if openCatalogHandler then
		openCatalogHandler(tab or "mitra", surface or "katalog_meja")
	end
end

local function onSyncPayload(raw: any)
	if typeof(raw) ~= "table" then
		return
	end
	state = {
		ownedPasses = if typeof(raw.ownedPasses) == "table" then raw.ownedPasses else {},
		permanentPasses = if typeof(raw.permanentPasses) == "table" then raw.permanentPasses else {},
		trialPasses = if typeof(raw.trialPasses) == "table" then raw.trialPasses else {},
		starterBundleClaimed = raw.starterBundleClaimed == true,
		boostExpiresAt = tonumber(raw.boostExpiresAt) or 0,
		boostRemainingSec = tonumber(raw.boostRemainingSec) or 0,
		boostMultiplier = tonumber(raw.boostMultiplier) or 1.0,
		coffeeBuffExpiresAt = tonumber(raw.coffeeBuffExpiresAt) or 0,
		coffeeBuffRemainingSec = tonumber(raw.coffeeBuffRemainingSec) or 0,
		kopiInventory = tonumber(raw.kopiInventory) or 0,
		bankSkipCoupons = tonumber(raw.bankSkipCoupons) or 0,
		vipInviteTokens = tonumber(raw.vipInviteTokens) or 0,
		equippedRollingColor = if typeof(raw.equippedRollingColor) == "string" then raw.equippedRollingColor else "klasik",
		equippedUniform = if typeof(raw.equippedUniform) == "string" then raw.equippedUniform else "none",
		equippedSignTheme = if typeof(raw.equippedSignTheme) == "string" then raw.equippedSignTheme else "klasik",
		totalDonatedRobux = tonumber(raw.totalDonatedRobux) or 0,
		donationCount = tonumber(raw.donationCount) or 0,
		donorTitle = if typeof(raw.donorTitle) == "string" then raw.donorTitle else "",
		donorBoard = if typeof(raw.donorBoard) == "table" then raw.donorBoard else {},
		subscription = if typeof(raw.subscription) == "table"
			then {
				enabled = raw.subscription.enabled == true,
				active = raw.subscription.active == true,
				canClaimDaily = raw.subscription.canClaimDaily == true,
			}
			else { enabled = false, active = false, canClaimDaily = false },
		serverTime = tonumber(raw.serverTime) or os.time(),
		syncedAtClock = os.clock(),
	}
	notifyState()
end

function MonetizationController.init()
	if started then
		return
	end
	started = true

	local remotes = ReplicatedStorage:WaitForChild(RemotesContract.FolderName, 10)
	if remotes then
		local syncName = (RemotesContract.ServerToClient :: any).MonetizationSync or "MonetizationSync"
		local syncRemote = remotes:FindFirstChild(syncName) or remotes:WaitForChild(syncName, 10)
		if syncRemote and syncRemote:IsA("RemoteEvent") then
			syncRemote.OnClientEvent:Connect(onSyncPayload)
		end

		local promptRemote = remotes:FindFirstChild(RemotesContract.ServerToClient.PromptMonetization)
		if promptRemote and promptRemote:IsA("RemoteEvent") then
			promptRemote.OnClientEvent:Connect(function(payload: any)
				if typeof(payload) == "table" and payload.action == "open_catalog" then
					local tab = if typeof(payload.tab) == "string" then payload.tab else "mitra"
					local surface = if typeof(payload.surface) == "string" then payload.surface else "katalog_meja"
					MonetizationController.openCatalog(tab, surface)
				end
			end)
		end
	end

	task.defer(function()
		if Players.LocalPlayer then
			MonetizationController.requestSync()
			MonetizationController.prefetchAllPrices()
		end
	end)
end

return MonetizationController
