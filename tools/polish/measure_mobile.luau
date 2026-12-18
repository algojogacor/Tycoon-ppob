-- Studio local, client. Jalankan tanpa modal untuk uji semua, atau dengan modal untuk mengukur satu.
local gui = game.Players.LocalPlayer.PlayerGui
local root = gui.PPOB_MainHUD.HUDRoot
local bridge = gui:FindFirstChild("_StudioClientBridge")
local function enabled(g)
    local q=g
    while q~=root do
        if not q or q:IsA("GuiObject") and not q.Visible then return false end
        q=q.Parent
    end
    return true
end
local function report()
    task.wait(.34)
    local count, lowX, lowY, labels = 0, math.huge, math.huge, 0
    local tooSmall, textOverflow, textTruncated, centers={}, {}, {}, {}
    for _,g in root:GetDescendants() do
        if g:IsA("GuiObject") and enabled(g) then
            if g:IsA("GuiButton") then
                local s=g.AbsoluteSize
                count+=1 lowX=math.min(lowX, s.X) lowY=math.min(lowY,s.Y)
                if s.X<43.9 or s.Y<43.9 then table.insert(tooSmall,string.format("%s %.1fx%.1f",g.Name,s.X,s.Y)) end
                if g.Name:match("^Denom_") or g.Name:match("^Key_") then
                    local p=g.AbsolutePosition + g.AbsoluteSize*.5
                    local hits=gui:GetGuiObjectsAtPosition(p.X,p.Y)
                    local actual="none"
                    for _,o in hits do if o:IsA("GuiButton") then actual=o.Name break end end
                    if actual~=g.Name then table.insert(centers,g.Name.." @ "..math.floor(p.X)..","..math.floor(p.Y).." -> "..actual) end
                end
            end
            if (g:IsA("TextLabel") or g:IsA("TextButton")) and g.Text~="" then
                labels+=1
                if not g.TextFits then
                    local bad=if g.TextTruncate==Enum.TextTruncate.None then textOverflow else textTruncated
                    if #bad<8 then table.insert(bad,g.Name.." "..g.Text) end
                end
            end
        end
    end
    return {buttons=count,minWidth=lowX,minHeight=lowY,small=tooSmall,textCount=labels,overflow=textOverflow,truncated=textTruncated,wrongHit=centers}
end
local out={viewport=tostring(workspace.CurrentCamera.ViewportSize),safe=tostring(root.AbsoluteSize),current=report()}
if bridge and not bridge:Invoke("getUIState").anyModalOpen then
    -- Uji layar fisik di ukur_kasir.luau. Untuk bank, berdiri dekat petugas sebelum menjalankan.
    for _,case in {{"openQuest","misi"},{"openQuest","harian"},{"openQuest","warga"},{"openQuest","kode"},{"openShop","peralatan"},{"openShop","karyawan"},{"openRebirth"}} do
        local ok=bridge:Invoke(table.unpack(case))
        local section=case[1].."_"..tostring(case[2] or "")..(case[3] and "_qr" or "")
        out[section]=if ok then report() else false
    end
    bridge:Invoke("closeAllModals")
end
return game.HttpService:JSONEncode(out)
