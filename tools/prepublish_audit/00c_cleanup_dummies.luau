--!strict
-- tools/prepublish_audit/00c_cleanup_dummies.luau
-- Runs in Studio Edit mode immediately after capturing Category 1 BEFORE (or AFTER) PNGs.
-- Removes Workspace._TEMP_AUDIT_R15_DUMMIES and verifies zero temp dummies remain.

local Workspace = game:GetService("Workspace")

local removed = 0
for _, child in ipairs(Workspace:GetChildren()) do
	if child.Name == "_TEMP_AUDIT_R15_DUMMIES" or string.find(child.Name, "_TEMP_AUDIT_") then
		child:Destroy()
		removed += 1
	end
end

local remaining = 0
for _, d in ipairs(Workspace:GetDescendants()) do
	if string.find(d.Name, "_TEMP_AUDIT_") or string.find(d.Name, "ScaleRuler_5_5Studs") then
		d:Destroy()
		remaining += 1
	end
end

return string.format("CLEANUP_DUMMIES_OK: removedFolders=%d extraRemoved=%d tempDummyPresent=%s",
	removed, remaining, tostring(Workspace:FindFirstChild("_TEMP_AUDIT_R15_DUMMIES") ~= nil))
