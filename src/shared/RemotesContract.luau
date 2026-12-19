--!strict
-- RemotesContract.luau
-- Sumber tunggal nama RemoteEvent di ReplicatedStorage.Remotes.

local RemotesContract = {
	FolderName = "Remotes",

	ClientToServer = {
		RequestOpeningStep = "RequestOpeningStep",
		RequestInvite = "RequestInvite",
		RequestSyncState = "RequestSyncState",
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
		RequestSetLoketName = "RequestSetLoketName",
		RequestToggleLoketOpen = "RequestToggleLoketOpen",
		RequestStoryAction = "RequestStoryAction",
		RequestSeatAction = "RequestSeatAction",
		RequestPPOBAction = "RequestPPOBAction",
		RequestDepositAction = "RequestDepositAction",
		RequestNightAction = "RequestNightAction",
		RequestPhoneAction = "RequestPhoneAction",
		RequestBugReportAction = "RequestBugReportAction",
		RequestMonetizationAction = "RequestMonetizationAction",
	},

	ServerToClient = {
		InvitationAnswer = "InvitationAnswer",
		StateSync = "StateSync",
		CustomerSpawned = "CustomerSpawned",
		CustomerUpdated = "CustomerUpdated",
		CustomerRemoved = "CustomerRemoved",
		FXTrigger = "FXTrigger",
		NotificationToast = "NotificationToast",
		PromptMonetization = "PromptMonetization",
		StorySync = "StorySync",
		PPOBStateSync = "PPOBStateSync",
		DepositEvent = "DepositEvent",
		NightStateSync = "NightStateSync",
		PhoneOrderSync = "PhoneOrderSync",
		BugReportSync = "BugReportSync",
		MonetizationSync = "MonetizationSync",
	},
}

return table.freeze(RemotesContract)
