--!strict
-- Satu bidang sentuh berimpit dengan mulut laci. Sisi +Z bidang ini
-- menghadap kamera, sumbu tegak cetak mengikuti -Z lokal meja.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Denoms = require(Shared.Config.DenominationsConfig)
local money = require(Shared.FormatUtil).formatRupiah
local Audio = require(script.Parent.Parent.AudioController)
local Tangan = require(script.Parent.Parent.TanganKasir)
local Theme = require(script.Parent.Theme)
local Laci = {}
type Notes = {[string]:number}
type State = {
	bill:number, paid:number, change:number, picked:number, stock:Notes, notes:Notes,
	minus:boolean, qr:boolean, scanning:boolean, unlocked:boolean, preferred:boolean,
	name:string, exact:boolean, later:boolean, candy:number, suggest:boolean,
	demandMode:boolean?,
}
export type Drawer = {
	show:(boolean)->(), update:(State)->(), destroy:()->(),
	pick:(string,boolean)->(), count:()->(), hand:(boolean,string?)->(),
}
type TrayNoteSlot = {
	part: Part,
	gui: SurfaceGui,
	paper: Frame,
	stroke: UIStroke,
	topVal: TextLabel,
	band: Frame,
	denomKey: string,
}

local MAX_TRAY_VISUAL = 24
local MAX_HAND_VISUAL = 12
local hex = Color3.fromHex
local ink, cream, gold = hex("123B33"), hex("FFF4D7"), hex("FFCA39")
local deep, green, muted = hex("0A2F2C"), hex("087952"), hex("AEC4B4")
local metal, rail, brass = hex("263E3F"), hex("657E74"), hex("E5B76D")
local function calm(): boolean
	return GuiService.ReducedMotionEnabled or Players.LocalPlayer:GetAttribute("KasirTanpaGerak") == true
end
local skin = {
	{"F0D695","714A16"}, {"D1DEDD","354559"}, {"FFB576","933514"}, {"DDC1F9","61236D"},
	{"A6E8BA","086041"}, {"9FCFFB","154A92"}, {"FFA2A0","94233B"},
}
local denomIndexByKey: {[string]: number} = {}
local denomShortLabel: {[string]: string} = {}
for idx, val in Denoms.Values do
	local k = tostring(val)
	denomIndexByKey[k] = idx
	denomShortLabel[k] = money(val):sub(3)
end
local denomsHighToLow = table.clone(Denoms.Values)
table.sort(denomsHighToLow, function(a, b) return a > b end)

local function rect(parent:Instance,x:number,y:number,w:number,h:number,c:Color3,r:number?):Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = c
	f.Position, f.Size = UDim2.fromOffset(x,y), UDim2.fromOffset(w,h)
	if r then Theme.addCorner(f,r) end
	f.Parent = parent
	return f
end

local function text(parent:Instance,x:number,y:number,w:number,h:number,sz:number,c:Color3,s:string):TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position, t.Size = UDim2.fromOffset(x,y), UDim2.fromOffset(w,h)
	t.Font = Enum.Font.BuilderSansExtraBold
	t.TextColor3 = c
	t.TextSize = sz
	t.AutoLocalize = false
	t.Text = s
	t.Parent = parent
	return t
end

local function face(part: BasePart, w:number, h:number, input:boolean): SurfaceGui
	local sg = Instance.new("SurfaceGui")
	sg.Name = if input then "PaymentDrawer" else "Cetak"
	sg.Face = Enum.NormalId.Back
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(w,h)
	sg.LightInfluence = 0
	sg.Active = input
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	if input then
		sg.Adornee = part
		sg.ResetOnSpawn = false
		sg.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	else
		sg.Parent = part
	end
	return sg
end

-- Ukiran fiktif. Matahari, gunung kembar, rumah panggung dan teras sawah.
local function printNote(part:BasePart, i:number, value:number)
	local a,b = hex(skin[i][1]), hex(skin[i][2])
	local sheet = face(part,240,440,false)
	local paper = rect(sheet,0,0,240,440,a)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 32
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,hex("E5D9C3")),ColorSequenceKeypoint.new(.42,Color3.new(1,1,1)),
		ColorSequenceKeypoint.new(1,hex("E8EBDA")),
	})
	grad.Parent = paper
	local border = rect(sheet,10,10,220,420,b,6)
	border.BackgroundTransparency = 1
	Theme.addStroke(border,b,3)
	text(sheet,7,12,226,62,if i==7 then 58 else 64,b,money(value):sub(3))
	text(sheet,8,74,224,34,30,b,"RUPIAH")
	rect(sheet,21,113,198,3,b)
	local art = rect(sheet,21,123,198,180,a:Lerp(cream,.4))
	art.ClipsDescendants = true
	rect(art,98+(i%3)*13,12,54,54,hex("FFEBAB"),28)
	local m = rect(art,-8,60,126,126,b:Lerp(a,.25))
	m.Rotation = 45
	local n = rect(art,85,83,112,112,b)
	n.Rotation = 45
	rect(art,0,119,198,64,a)
	for j=1,4 do
		local terrace = rect(art,-14,113+14*j,230,5,b)
		terrace.Rotation = if j%2==0 then -4 else -5
	end
	rect(art,34,95,85,44,cream)
	rect(art,66,109,18,30,b)
	for _,x in {43,93} do rect(art,x,106,12,15,b) end
	local roof = rect(art,42,54,69,69,cream)
	roof.Rotation = 45
	rect(art,24,87,105,10,b)
	for _,sign in {-1,1} do
		local edge = rect(art,if sign==-1 then 15 else 70,60,68,10,b)
		edge.Rotation=sign*40
	end
	rect(art,139,76,6,64,b)
	for j=0,3 do
		local blade = rect(art,117,63,49,14,b,10)
		blade.Rotation = j*45
	end
	local ribbon = rect(sheet,22,315,196,13,b)
	for j=0,7 do
		local cut = rect(ribbon,8+24*j,1,10,10,a)
		cut.Rotation = 45
	end
	text(sheet,7,331,226,56,50,b,tostring(value))
	local serial = text(sheet,13,391,214,32,22,b,"LK  "..tostring(183200+i*873))
	serial.Font = Enum.Font.RobotoMono
end

-- Lembar mini hemat GPU untuk tumpukan baki (>7 lembar hingga 24 lembar di-pool).
-- Hanya memakai 3 GuiObject (bukan 33 seperti printNote) agar FPS HP tetap ringan.
local function createTrayNoteSlot(parent: Instance, idx: number): TrayNoteSlot
	local p = Instance.new("Part")
	p.Name = "BakiLembar_" .. tostring(idx)
	p.Size = Vector3.new(0.235, 0.355, 0.008)
	p.Color = cream
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Parent = parent

	local sg = face(p, 120, 180, false)
	sg.Enabled = false
	local paper = rect(sg, 0, 0, 120, 180, cream)
	local border = rect(paper, 5, 5, 110, 170, cream, 4)
	border.BackgroundTransparency = 1
	local stroke = Theme.addStroke(border, ink, 3)
	local topVal = text(paper, 4, 8, 112, 36, 28, ink, "")
	local band = rect(paper, 10, 52, 100, 112, cream, 4)
	return {
		part = p,
		gui = sg,
		paper = paper,
		stroke = stroke,
		topVal = topVal,
		band = band,
		denomKey = "",
	}
end

local function styleTrayNoteSlot(slot: TrayNoteSlot, k: string)
	if slot.denomKey == k then return end
	slot.denomKey = k
	local i = denomIndexByKey[k] or 1
	local a, b = hex(skin[i][1]), hex(skin[i][2])
	slot.part.Color = a
	slot.paper.BackgroundColor3 = a
	slot.stroke.Color = b
	slot.topVal.TextColor3 = b
	slot.topVal.Text = denomShortLabel[k] or k
	slot.topVal.TextSize = if i == 7 then 24 else 28
	slot.band.BackgroundColor3 = b:Lerp(a, 0.58)
end

local function buildVisualNoteList(notes: Notes, limit: number): ({string}, number)
	local total = 0
	local present: {string} = {}
	for _, v in denomsHighToLow do
		local k = tostring(v)
		local n = notes[k] or 0
		if n > 0 then
			total += n
			table.insert(present, k)
		end
	end
	if total == 0 then
		return {}, 0
	end
	local list: {string} = {}
	if total <= limit then
		for _, k in present do
			for _ = 1, (notes[k] or 0) do
				table.insert(list, k)
			end
		end
		return list, total
	end
	-- Saat lembar > limit (mis. 30 lembar Rp1.000), jaga minimal 1 lembar per pecahan aktif,
	-- lalu isi sisa slot secara proporsional sampai limit tercapai.
	local alloc: {[string]: number} = {}
	local used = 0
	for _, k in present do
		alloc[k] = 1
		used += 1
	end
	local remainingBudget = math.max(0, limit - used)
	local extraTotal = math.max(1, total - used)
	for _, k in present do
		local extra = math.max(0, (notes[k] or 0) - 1)
		local add = math.floor(remainingBudget * (extra / extraTotal))
		add = math.min(add, extra)
		alloc[k] += add
		used += add
	end
	while used < limit do
		local added = false
		for _, k in present do
			if used >= limit then break end
			if alloc[k] < (notes[k] or 0) then
				alloc[k] += 1
				used += 1
				added = true
			end
		end
		if not added then break end
	end
	for _, k in present do
		for _ = 1, alloc[k] do
			table.insert(list, k)
		end
	end
	return list, total
end

local function tween(obj:Instance,duration:number,props:{[string]:any}):Tween
	local t=TweenService:Create(obj,TweenInfo.new(duration,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),props)
	t:Play()
	return t
end

function Laci.new(base:CFrame,folder:Folder,act:(string,string?)->()):Drawer
	local model = Instance.new("Model")
	model.Name = "LaciTunai"
	local tilt = CFrame.Angles(-math.pi/2,0,0)
	local center = base*CFrame.new(0,-.69,1.59)*tilt
	local shut = center*CFrame.new(0,3.08,0)
	local function at(x:number,y:number,h:number):CFrame
		return center*CFrame.new((x-600)/200,(296-y)/200,h)
	end
	local function part(name:string,x:number,y:number,h:number,w:number,d:number,th:number,
		col:Color3, mat:Enum.Material?):Part
		local p = Instance.new("Part")
		p.Name=name
		p.Size=Vector3.new(w/200,d/200,th)
		p.Color=col
		p.Anchored=true
		p.CanCollide,p.CanQuery,p.CanTouch,p.CastShadow=false,false,false,false
		p.Material=mat or Enum.Material.SmoothPlastic
		p.CFrame=at(x,y,h)
		p.Parent=model
		return p
	end
	local floor=part("KotakBaja",600,296,-.174,1200,592,.08,metal,Enum.Material.Metal)
	model.PrimaryPart=floor
	part("BantalanBeludru",600,284,-.126,1152,328,.015,deep,Enum.Material.Fabric)
	-- Ceruk baki kembalian (diperlebar menjadi 210 px cetak agar >7 hingga 24 lembar terbaca jelas)
	part("BakiAlas",853,72,-.115,204,102,.018,hex("0D3631"),Enum.Material.Fabric)
	part("BakiLis",853,22,-.098,208,6,.024,brass,Enum.Material.Metal)
	part("BakiLisBawah",853,122,-.098,208,6,.024,brass,Enum.Material.Metal)
	local trayBaseStack = part("BakiTumpukDasar",853,72,-.095,152,72,.02,cream)
	trayBaseStack.Transparency = 1
	for _,x in {11,1189} do
		part("Rel",x,296,-.072,22,592,.18,rail,Enum.Material.Metal)
		part("Siku",x,296,.018,4,592,.013,brass,Enum.Material.Metal)
	end
	for _,y in {9,583} do
		part("BingkaiJati",600,y,-.056,1180,18,.21,hex("875039"),Enum.Material.Wood)
		part("LisKuningan",600,y,.055,1180,4,.012,brass,Enum.Material.Metal)
	end
	part("GagangLaci",600,589,-.04,335,18,.21,brass,Enum.Material.Metal)
	for _,x in {46,1154} do
		for _,y in {9,583} do
			local screw=part("Sekrup",x,y,.068,14,14,.026,brass,Enum.Material.Metal)
			screw.Shape=Enum.PartType.Ball
			part("Alur",x,y,.084,9,3,.01,metal)
		end
	end
	for i=0,8 do
		part("Sekat",24+i*144,288,-.075,9,310,.13,rail,Enum.Material.Metal)
	end
	for _,y in {130,443} do
		part("Ambang",600,y,-.07,1155,9,.16,rail,Enum.Material.Metal)
	end
	local panel = part("PermukaanLaci",600,296,.019,1200,592,.012,metal)
	panel.Transparency=1
	local gui=face(panel,1200,592,true)
	gui.Enabled=false
	local cash=rect(gui,0,0,1200,592,deep)
	cash.BackgroundTransparency=1
	cash.SelectionGroup=true
	local function key(parent:Instance,id:string,action:string,s:string,x:number,y:number,w:number,h:number,
		bg:Color3,fg:Color3,denom:string?):TextButton
		local b=Instance.new("TextButton")
		b.Name=id
		b.AnchorPoint=Vector2.new(.5,.5)
		b.Position,b.Size=UDim2.fromOffset(x,y),UDim2.fromOffset(w,h)
		b.BackgroundColor3,b.TextColor3=bg,fg
		b.Text,b.TextSize,b.Font=s,30,Enum.Font.BuilderSansExtraBold
		b.AutoLocalize=false
		b.BorderSizePixel=0
		b.AutoButtonColor=false
		Theme.addCorner(b,11)
		if not denom and action~="candy" then
			Theme.tactile(b)
		else
			b.BackgroundTransparency=1
			b:GetPropertyChangedSignal("GuiState"):Connect(function()
				b.BackgroundTransparency=if b.GuiState==Enum.GuiState.Press then .75 elseif b.GuiState==Enum.GuiState.Hover then .88 else 1
			end)
		end
		b.Activated:Connect(function() if b.Active and gui.Enabled then act(action,denom) end end)
		b.Parent=parent
		return b
	end
	local lcd=rect(cash,22,20,720,104,deep,10)
	local lcdStroke = Theme.addStroke(lcd, hex("FF9966"), 4)
	lcdStroke.Transparency = 1
	local headers:{TextLabel}={}
	local values:{TextLabel}={}
	for i,txt in {"TAGIHAN","DIBAYAR","KEMBALI","DI BAKI"} do
		local x=(i-1)*180
		local col=if i==3 then gold elseif i==4 then hex("9DFFC1") else cream
		if i>1 then rect(lcd,x,12,2,80,rail) end
		headers[i]=text(lcd,x,4,180,36,27,col,txt)
		values[i]=text(lcd,x,40,180,56,36,col,"")
	end
	local trayBadge = text(cash,874,88,88,36,28,ink,"")
	trayBadge.Name = "BakiCountBadge"
	trayBadge.BackgroundColor3 = gold
	trayBadge.BackgroundTransparency = 0
	trayBadge.ZIndex = 6
	trayBadge.Visible = false
	Theme.addCorner(trayBadge, 10)
	Theme.addStroke(trayBadge, deep, 3)

	local qrBtn=key(cash,"PayModeQrisBtn","qr","QRIS",1069,72,212,104,green,cream)
	local exact=key(cash,"AskExactCashBtn","exact","Minta\npas",100,512,148,108,cream,ink)
	local later=key(cash,"PostponeExchangeBtn","later","Tunda &\ntukar",266,512,160,108,cream,ink)
	local suggest=key(cash,"AutoSuggestChangeBtn","suggest","Bantu\nHitung",424,512,134,108,cream,ink)
	key(cash,"ResetChangeBtn","reset","Ulang",567,512,130,108,cream,ink)
	local minus=key(cash,"UbahModePecahan","minus","Ambil\nUang",714,512,142,108,green,cream)
	local confirm=key(cash,"ConfirmChangeBtn","confirm","Serahkan",988,512,370,108,gold,ink)
	local slots:{[string]:any}={}
	for i,v in Denoms.Values do
		local k=tostring(v)
		local x=96+(i-1)*144
		local note=part("Uang_"..k,x,255,-.047,123,218,.014,hex(skin[i][1]))
		printNote(note,i,v)
		local stack=part("Bundel_"..k,x,261,-.093,124,218,.06,hex(skin[i][1]):Lerp(cream,.45))
		local touch=key(cash,"Denom_"..k,"note","",x,287,138,298,cream,ink,k)
		local empty=text(touch,1,60,136,50,32,muted,money(v):sub(3))
		local count=text(touch,0,235,138,60,30,cream,"")
		local badge=text(touch,48,163,87,60,33,ink,"")
		badge.BackgroundColor3,badge.BackgroundTransparency=gold,0
		Theme.addCorner(badge,15)
		Theme.addStroke(badge,deep,3)
		slots[k]={note=note, stack=stack, empty=empty, count=count, badge=badge, val=v}
	end
	local candy = key(cash,"PermenDaruratBtn","candy","",1104,287,138,298,cream,ink)
	local candyLabel = text(candy,0,198,138,90,28,cream,"Permen\nKembalian")
	local sweets={}
	for i,col in {hex("FF7C65"),hex("50C299"),gold} do
		local x=1104+(if i%2==0 then 10 else -6)
		local y=183+(i-1)*62
		local angle=if i%2==0 then -.19 else .18
		local cf=at(x,y,-.06)*CFrame.Angles(0,0,angle)
		for j=-1,1 do
			local p=part("Permen",x,y,-.06,if j==0 then 63 else 27,if j==0 then 43 else 30,.05,col)
			p.CFrame=cf*CFrame.new(j*.203,0,0)*CFrame.Angles(0,0,j*.72)
			table.insert(sweets,p)
		end
		for _,j in {-1,1} do
			local p=part("Pita",x,y,-.02,8,42,.01,cream)
			p.CFrame=cf*CFrame.new(j*.085,0,.033)*CFrame.Angles(0,0,-.19)
			table.insert(sweets,p)
		end
	end
	local qrPanel=rect(gui,21,19,1158,554,cream,16)
	qrPanel.SelectionGroup=true
	qrPanel.Visible=false
	local ticket=rect(qrPanel,36,28,435,495,Color3.new(1,1,1),12)
	Theme.addStroke(ticket,green,4)
	local qrMark=rect(ticket,43,29,350,350,Color3.new(1,1,1))
	-- Kode simulasi buatan sendiri, tanpa tautan atau data pembayaran.
	for _,point in {{8,8},{246,8},{8,246}} do
		local finder=rect(qrMark,point[1],point[2],95,95,ink)
		rect(finder,14,14,67,67,cream)
		rect(finder,27,27,41,41,ink)
	end
	for y=0,13 do
		for x=0,13 do
			if (x>=5 and x<=8 or y>=5 and y<=8 or x>8 and y>8) and (x*x+3*x*y+y*5+2)%11<6 then
				rect(qrMark,8+x*24,8+y*24,23,23,ink)
			end
		end
	end
	local scan=rect(qrMark,-12,0,374,9,hex("1AB977"),4)
	local scanTween=TweenService:Create(scan,TweenInfo.new(.67,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
		{Position=UDim2.fromOffset(-12,348)})
	local shop=text(ticket,8,405,419,61,38,ink,"")
	shop.TextTruncate=Enum.TextTruncate.AtEnd
	text(qrPanel,492,65,631,67,42,green,"Pembayaran QRIS")
	local total=text(qrPanel,492,147,631,92,72,ink,"")
	text(qrPanel,492,244,631,92,31,ink,"Pelanggan membayar pas.\nStok uang di laci tetap.")
	key(qrPanel,"SwitchBackCashBtn","cash","Tunai",615,437,203,124,hex("D0E4CD"),ink)
	local qok=key(qrPanel,"ConfirmQrisBtn","qr","Terima QRIS",923,437,373,124,green,cream)

	-- Pool lembar baki (hingga 24 lembar terbaca jelas dalam 1-2 baris kipas bertingkat)
	local trayPool: {TrayNoteSlot} = {}
	local activeTrayNotes: {string} = {}
	local activeTrayTotal = 0
	local bundle=at(853,72,-.055)
	local function fan(index:number,count:number):number
		if count<=1 then return 0 end
		return (2*(index-1)/(count-1)-1)*math.min(1,.58+(count-2)*.07)
	end
	local transform=Instance.new("CFrameValue")
	transform.Value=shut
	local function move(cf:CFrame) model:PivotTo(cf*CFrame.new(0,0,-.174)) end
	transform.Changed:Connect(move)
	move(shut)
	local slide:Tween?=nil
	local opened=false
	local disposed=false
	local animQR=false
	local serial=0
	local function show(yes:boolean)
		if disposed or opened==yes then return end
		opened=yes
		serial+=1
		local current=serial
		if slide then slide:Cancel() end
		panel.CanQuery=yes
		gui.Enabled=yes
		if yes then model.Parent=folder else
			scanTween:Pause()
			animQR=false
			local selected=GuiService.SelectedObject
			if selected and selected:IsDescendantOf(gui) then GuiService.SelectedObject=nil end
		end
		local cf=if yes then center else shut
		if calm() then
			transform.Value=cf
			if not yes then model.Parent=nil end
			return
		end
		slide=tween(transform,if yes then .33 else .26,{Value=cf})
		if not yes then
			slide.Completed:Once(function()
				if serial==current and not disposed then model.Parent=nil end
			end)
		end
	end
	local function update(s:State)
		if disposed then return end
		cash.Visible=not s.qr
		qrPanel.Visible=s.qr
		if s.qr then
			total.Text=money(s.bill)
			shop.Text=s.name
			qok.Text=if s.scanning then "Memindai…" else "Terima QRIS"
			qok.Active=not s.scanning
			if not animQR and not calm() then scanTween:Play() animQR=true end
			return
		end
		if animQR then scanTween:Pause() animQR=false end
		local isDemand = s.demandMode == true and s.change > 0
		lcdStroke.Transparency = if isDemand then 0 else 1
		headers[3].Text = if isDemand then "KURANG!" else "KEMBALI"
		headers[3].TextColor3 = if isDemand then hex("FF9D76") else gold
		values[3].TextColor3 = if isDemand then hex("FF9D76") else gold
		for i,n in {s.bill,s.paid,s.change,s.picked} do
			values[i].Text=money(n)
			values[i].TextSize=if #values[i].Text>=11 then 28 elseif #values[i].Text>=9 then 32 else 36
		end
		values[4].TextColor3=if s.picked>s.change then hex("FFA283") elseif s.picked==s.change then hex("9DFFC1") else cream
		qrBtn.Text=if not s.unlocked then "Belum Ada\nQRIS" else "QRIS"
		qrBtn.BackgroundColor3=if s.preferred and s.unlocked then gold else green
		qrBtn.TextColor3=if s.preferred and s.unlocked then ink else cream
		for _,v in Denoms.Values do
			local k=tostring(v)
			local slot=slots[k]
			local n=s.notes[k] or 0
			local left=math.max(0,(s.stock[k] or 0)-n)
			slot.badge.Text="×"..n
			slot.badge.Visible=n>0
			slot.empty.Visible=left==0
			slot.count.Text=if left>0 then "Sisa "..left else "Habis"
			slot.count.TextColor3=if left>0 then cream else hex("FFAF92")
			slot.note.Transparency=if left>0 then 0 else 1
			slot.note.Cetak.Enabled=left>0
			slot.stack.Transparency=if left>1 then 0 else 1
			slot.stack.Size=Vector3.new(.62,1.09,math.min(.083,.01*left+.015))
		end

		local paperKeys, totalBills = buildVisualNoteList(s.notes, MAX_TRAY_VISUAL)
		activeTrayNotes = paperKeys
		activeTrayTotal = totalBills
		local shown = #paperKeys
		model:SetAttribute("BakiJumlahLembar", totalBills)
		model:SetAttribute("BakiTampilLembar", shown)
		trayBadge.Visible = totalBills > 0
		if totalBills > 0 then
			trayBadge.Text = tostring(totalBills) .. " lbr"
		end

		local rest = transform.Value * center:ToObjectSpace(bundle)
		-- Alas tumpukan ekstra saat jumlah lembar sangat banyak (>12)
		if totalBills > 12 then
			local extraThick = math.min(0.085, 0.014 + (totalBills - 12) * 0.004)
			trayBaseStack.Size = Vector3.new(0.76, 0.36, extraThick)
			trayBaseStack.CFrame = rest * CFrame.new(0, 0, -0.024 + extraThick * 0.5)
			trayBaseStack.Transparency = 0
		else
			trayBaseStack.Transparency = 1
		end

		local twoRows = shown > 10
		local backCount = if twoRows then math.ceil(shown / 2) else shown
		local frontCount = if twoRows then shown - backCount else 0
		local baseLift = if totalBills > 12 then math.min(0.055, (totalBills - 12) * 0.0025) else 0

		for idx = 1, shown do
			local slotObj = trayPool[idx]
			if not slotObj then
				slotObj = createTrayNoteSlot(model, idx)
				trayPool[idx] = slotObj
			end
			styleTrayNoteSlot(slotObj, paperKeys[idx])
			slotObj.part.Transparency = 0
			slotObj.gui.Enabled = true

			if not twoRows then
				local spread = fan(idx, shown)
				local zStep = baseLift + (idx - 1) * 0.009
				slotObj.part.CFrame = rest
					* CFrame.new(spread * 0.33, 0.004, zStep)
					* CFrame.Angles(0, 0, -0.145 * spread)
			elseif idx <= backCount then
				local spread = fan(idx, backCount)
				local zStep = baseLift + (idx - 1) * 0.0075
				slotObj.part.CFrame = rest
					* CFrame.new(spread * 0.355, 0.064, zStep)
					* CFrame.Angles(0, 0, -0.12 * spread)
			else
				local fIdx = idx - backCount
				local spread = fan(fIdx, frontCount)
				local zStep = baseLift + backCount * 0.0075 + 0.012 + (fIdx - 1) * 0.0075
				slotObj.part.CFrame = rest
					* CFrame.new(spread * 0.345, -0.056, zStep)
					* CFrame.Angles(0, 0, -0.12 * spread)
			end
		end
		for idx = shown + 1, #trayPool do
			local slotObj = trayPool[idx]
			if slotObj.part.Transparency ~= 1 then
				slotObj.part.Transparency = 1
				slotObj.gui.Enabled = false
			end
		end

		for b,enabled in {[exact]=s.exact,[later]=s.later,[suggest]=s.suggest} do
			b.BackgroundColor3=if enabled then cream else muted
			b.TextColor3=ink
			b.Active=enabled
		end
		suggest.Text=if s.suggest then "Bantu\nHitung" else "Hitung\nSendiri"
		minus.Text=if s.minus then "Taruh\nBalik" else "Ambil\nUang"
		minus.BackgroundColor3=if s.minus then hex("A3352D") else green
		candy.Active=s.candy>0
		candyLabel.Text=if s.candy>0 then "Permen\n"..money(s.candy) else "Permen\nKembalian"
		candyLabel.TextColor3=if s.candy>0 then gold else muted
		local gap=s.change-s.picked
		-- Fase 3 Item 12: tombol Serahkan tidak dikunci pada nominal pas; pemain bebas menyerahkan
		-- berapa pun lembar di baki (exact/lebih/kurang), termasuk menambah kekurangan saat ditagih warga tegas.
		confirm.Active = true
		if isDemand then
			confirm.Text = if s.picked > 0 then ("Tambah " .. money(s.picked)) else "Tambah Rp0"
			confirm.BackgroundColor3 = if s.picked > 0 then gold else hex("EEDDA8")
		elseif s.change == 0 and s.picked == 0 then
			confirm.Text = "Uang pas"
			confirm.BackgroundColor3 = gold
		elseif s.picked == 0 then
			confirm.Text = "Serahkan Rp0"
			confirm.BackgroundColor3 = hex("EEDDA8")
		elseif gap == 0 then
			confirm.Text = "Serahkan"
			confirm.BackgroundColor3 = gold
		else
			confirm.Text = "Serahkan " .. money(s.picked)
			confirm.BackgroundColor3 = hex("F5CF6B")
		end
		confirm.TextSize = if #confirm.Text >= 17 then 28 elseif #confirm.Text >= 12 then 31 else 39
	end

	local function pick(k:string,reverse:boolean)
		if disposed or calm() then return end
		local slot = slots[k]
		if not slot then return end
		local p = slot.note:Clone()
		p.Name = "LembarTangan_" .. k
		p.Size = Vector3.new(0.36, 0.62, 0.011)
		p.Transparency = 0
		local printFace = p:FindFirstChild("Cetak")
		if printFace and printFace:IsA("SurfaceGui") then printFace.Enabled = true end
		local trayWorld = transform.Value * center:ToObjectSpace(bundle)
		local fromCF = if reverse then trayWorld else slot.note.CFrame
		local toCF = if reverse then slot.note.CFrame else trayWorld
		local useLeft = (slot.val or 0) <= 5000
		Tangan.pickNote(p, fromCF, toCF, reverse, useLeft)
	end

	local function count()
		if disposed or calm() then return end
		local trayWorld = transform.Value * center:ToObjectSpace(bundle)
		Tangan.countTray(trayWorld)
	end

	local function hand(useCandy:boolean, customerId:string?)
		Audio.play("sfx_cash_drawer")
		if disposed or calm() then return end
		-- Bangun bundel fisik yang menempel di telapak tangan kanan kasir lalu berpindah ke tangan pelanggan.
		local packet = Instance.new("Model")
		packet.Name = "SerahKembalian"
		local rest = transform.Value * center:ToObjectSpace(bundle)
		local origin = if #activeTrayNotes > 0 then rest else (transform.Value * center:ToObjectSpace(at(1104, 245, -0.045)))

		local handNotes: {string} = {}
		local nActive = #activeTrayNotes
		if nActive <= MAX_HAND_VISUAL then
			for i = 1, nActive do table.insert(handNotes, activeTrayNotes[i]) end
		else
			for i = 1, MAX_HAND_VISUAL do
				local pickIdx = math.clamp(math.floor(((i - 1) / (MAX_HAND_VISUAL - 1)) * (nActive - 1)) + 1, 1, nActive)
				table.insert(handNotes, activeTrayNotes[pickIdx])
			end
		end

		local countNotes = #handNotes
		for layer = 1, countNotes do
			local k = handNotes[layer]
			local spread = fan(layer, countNotes)
			local paper: Part
			if layer == countNotes and slots[k] then
				-- Lembar teratas memakai ukiran penuh agar tajam terlihat saat serah terima
				paper = slots[k].note:Clone()
				paper.Name = "UangSerah_" .. tostring(layer)
				paper.Transparency = 0
				local sg = paper:FindFirstChild("Cetak")
				if sg and sg:IsA("SurfaceGui") then sg.Enabled = true end
			else
				local slotCopy = createTrayNoteSlot(packet, layer)
				styleTrayNoteSlot(slotCopy, k)
				paper = slotCopy.part
				paper.Name = "UangSerah_" .. tostring(layer)
				paper.Transparency = 0
				slotCopy.gui.Enabled = true
			end
			paper.Size = Vector3.new(0.46, 0.80, 0.011)
			paper.CFrame = origin
				* CFrame.new(0.11 * spread, 0, (layer - 1) * 0.012)
				* CFrame.Angles(0, 0, -0.18 * spread)
			paper.Parent = packet
		end

		if activeTrayTotal > MAX_HAND_VISUAL then
			local core = Instance.new("Part")
			core.Name = "IntiTumpukan"
			core.Size = Vector3.new(0.44, 0.78, math.min(0.12, (activeTrayTotal - MAX_HAND_VISUAL) * 0.008))
			core.Color = cream
			core.Anchored = true
			core.CanCollide, core.CanQuery, core.CanTouch, core.CastShadow = false, false, false, false
			core.Material = Enum.Material.SmoothPlastic
			core.CFrame = origin * CFrame.new(0, 0, -core.Size.Z * 0.5)
			core.Parent = packet
		end

		if useCandy then
			local anchor = sweets[2].CFrame
			for i = 1, 5 do
				local p = sweets[i]
				local wrapper = p:Clone()
				wrapper.CFrame = origin * CFrame.new(0, 0, countNotes * 0.012 + 0.045) * anchor:ToObjectSpace(p.CFrame)
				wrapper.Parent = packet
			end
		end

		packet.WorldPivot = origin
		Tangan.handCash(packet, origin, customerId)
	end

	local function destroy()
		disposed=true
		serial+=1
		if slide then slide:Cancel() end
		scanTween:Cancel()
		table.clear(trayPool)
		gui:Destroy()
		transform:Destroy()
		model:Destroy()
	end
	return {show=show,update=update,destroy=destroy,pick=pick,count=count,hand=hand}
end
return Laci
