--!strict
-- RemotesContract.luau
-- Sumber tunggal nama RemoteEvent di ReplicatedStorage.Remotes.

local RemotesContract = {
	FolderName = "Remotes",

	ClientToServer = {
		RequestStartTransaction = "RequestStartTransaction",
		RequestVerifyIdpel = "RequestVerifyIdpel",
		RequestSelectPayment = "RequestSelectPayment",
		RequestConfirmChange = "RequestConfirmChange",
		RequestAskExactCash = "RequestAskExactCash",
		RequestPrintReceipt = "RequestPrintReceipt",
		RequestHandoverReceipt = "RequestHandoverReceipt",
		RequestFixMachine = "RequestFixMachine",
		RequestExchangeCash = "RequestExchangeCash",
		RequestBuyUpgrade = "RequestBuyUpgrade",
		RequestCollectTray = "RequestCollectTray",
		RequestRebirth = "RequestRebirth",
		RequestClaimDailyReward = "RequestClaimDailyReward",
		RequestClaimQuest = "RequestClaimQuest",
		RequestRedeemCode = "RequestRedeemCode",
		RequestUpdateSettings = "RequestUpdateSettings",
	},

	ServerToClient = {
		StateSync = "StateSync",
		CustomerSpawned = "CustomerSpawned",
		CustomerUpdated = "CustomerUpdated",
		CustomerRemoved = "CustomerRemoved",
		FXTrigger = "FXTrigger",
		NotificationToast = "NotificationToast",
		PromptMonetization = "PromptMonetization",
	},
}

return table.freeze(RemotesContract)
