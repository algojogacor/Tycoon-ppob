// Uji logika saja, tanpa akses Studio, tanpa mengubah place atau data.
// PowerShell, dari root proyek
// npm install --prefix "$env:TEMP/ppob-syntax-kampung" --ignore-scripts --no-audit --no-fund luau-web@1.5.1
// node tools/polish/verify_kampung.mjs
import { readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const wasm = join(tmpdir(), 'ppob-syntax-kampung/node_modules/luau-web/src/index.js')
const { LuauState } = await import(pathToFileURL(wasm))
const state = await LuauState.createAsync()
const source = path => readFileSync(new URL('../../src/' + path + '.luau', import.meta.url), 'utf8')
const wrap = path => '(function()\n' + source(path) + '\nend)()'

const weather = `
local atmo = { Density = 0.125, Glare = 0.12 }
local sky = { CelestialBodiesShown = true }
local lighting = { EnvironmentSpecularScale = 0.35, FindFirstChildOfClass = function(_,class)
    return if class == "Sky" then sky else atmo
end }
local world = {
    SetAttribute = function(self, k, v) self[k] = v end,
    GetAttribute = function(self, k) return self[k] end,
}
local game = { GetService = function(_, key) return if key == "Lighting" then lighting else world end }
local color = { Lerp = function(self) return self end }
local Color3 = { fromRGB = function() return color end }
local mt = {}
local function vec(x,y,z)
    return setmetatable({X=x,Y=y,Z=z,Magnitude=math.sqrt(x*x+y*y+z*z)}, mt)
end
mt.__add = function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
mt.__sub = function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
mt.__mul = function(a,b)
    if type(b) == "number" then return vec(a.X*b,a.Y*b,a.Z*b) end
    return vec(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
mt.__index = { Dot = function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end }
local Vector3 = { new = vec, yAxis = vec(0,1,0), zAxis = vec(0,0,1) }
local CFrame = { lookAt = function() return {} end, ToObjectSpace = function() return {} end }
local created = {}
local Instance = { new = function(class)
    local item = { class = class, Destroy = function(self) self.destroyed = true end }
    table.insert(created,item)
    return item
end }
local RaycastParams = Instance
local Enum = { RaycastFilterType = { Include = 1 }, Material = { Asphalt=1, Glass=2, Neon=3, SmoothPlastic=4 } }
Enum.NormalId, Enum.ParticleOrientation = { Front=1, Bottom=2 }, { FacingCameraWorldUp=1 }
local function range(a,b) return { Min=a, Max=b or a } end
local NumberRange, NumberSequence, ColorSequence, NumberSequenceKeypoint = {new=range},{new=range},{new=range},{new=range}
local raycasts = 0
function world:Raycast() raycasts += 1 return nil end
local Weather = ${wrap("client/KampungWeather")}
Weather.init()
local function present() return true end
local road = {
    Name = "JalanAspal", Material = 1, Color = color, Reflectance = 0,
    CurrentPhysicalProperties = "traction", FindFirstAncestor = present
}
local glass = {
    Name = "KacaJendela", Material = 2, Color = color, Transparency = .32,
    Position = Vector3.new(12,5,88), FindFirstAncestor = present
}
Weather.add(road)
Weather.add(glass)
local count, rising, previous = 0, 0, false
for i=0,719 do
    local h = i / 30
    local rain = Weather.time(h, true)
    assert(rain >= 0 and rain <= 1)
    if world.KampungHujan then
        count += 1
        assert(road.Material == 4 and road.CustomPhysicalProperties == "traction")
        if not previous then rising += 1 end
    end
    if h == 7 then
        assert(atmo.Density > .39 and glass.Material == 2 and road.Material == 1)
    elseif h == 21 then
        assert(world.KampungHujan and glass.Material == 3 and road.Reflectance > .15)
        assert(lighting.EnvironmentSpecularScale > .89 and not sky.CelestialBodiesShown)
    end
    previous = world.KampungHujan
end
assert(rising == 2 and count > 90 and count < 120)
assert(road.CustomPhysicalProperties == nil and road.Material == 1)
Weather.time(21, true)
Weather.time(21, false)
assert(not world.KampungHujan and glass.Material == 2 and road.Material == 1)
assert(atmo.Density == 0.125 and lighting.EnvironmentSpecularScale == 0.35 and sky.CelestialBodiesShown)
Weather.time(21, true)
Weather.remove(road)
Weather.remove(glass)
assert(road.Material == 1 and road.Reflectance == 0 and glass.Material == 2 and glass.Transparency == .32)
-- Kasus ekstrem, 44 tiang lampu berada dalam radius nyala.
for i = 1, 44 do
    Weather.add({Name="MeshPart", Position=vec(i,28,-i), Material=2, Color=color, CFrame=CFrame,
        FindFirstAncestor=present})
end
local camera = { Position=vec(0,5,0), LookVector=vec(0,0,-1) }
local function inspect(hour, low, expected, limit)
    Weather.time(hour,true)
    raycasts = 0
    Weather.step(camera,low)
    local lights, droplets = 0, 0
    for _, obj in created do
        if obj.class == "SpotLight" and obj.Enabled then lights += 1 end
        if obj.class == "ParticleEmitter" and obj.Enabled and not obj.Parent.destroyed then
            droplets += math.ceil(obj.Rate * obj.Lifetime.Max)
        end
    end
    assert(lights == expected and droplets <= limit and raycasts <= 9)
    return droplets
end
local phone = inspect(21, true, 3, 162)
local desktop = inspect(21, false, 6, 288)
camera.Position = vec(0,150,0)
inspect(21, true, 0, 180)
inspect(21, false, 6, 333)
inspect(9, false, 0, 0)
return rising, count, phone, desktop
`

const audio = `
local bank = ${wrap("shared/Config/AmbienceBank")}
local clock, active, muted = 0, false, false
local os = { clock = function() return clock end }
local script = { Parent = { AudioController = { setPrayerActive = function(v) active = v end } } }
local acc, onMute = {}, nil
local api = {
    LocalPlayer = {
        GetAttribute = function() return muted end,
        GetAttributeChangedSignal = function() return { Connect = function(_,f) onMute = f end } end,
    },
    Shared = { Config = { AmbienceBank = bank } },
    Create = function(_,p,info,t) return { Play = function() p.Volume = t.Volume end } end,
}
local game = { GetService = function() return api end }
local require = function(x) return x end
local obj = { IsReady = true }
function obj:Play()
    self.IsPlaying = true
    local n = self.Name
    if not acc[n] then acc[n]={count=0} end
    local entry = acc[n]
    if n == "Ayam" or n == "Motor" then
        assert(entry.asset ~= self.Asset)
    end
    entry.count += 1
    entry.p = self
    entry.asset = self.Asset
end
function obj:Stop()
    self.IsPlaying = false
end
local Instance = { new = function() return table.clone(obj) end }
local TweenInfo = Instance
local Random = { new = function() return { NextNumber = function(self,a,b) return (a+b)/2 end } end }
local task = { delay = function(_,fn) fn() end }
local Audio = ${wrap("client/KampungAudio")}
Audio.init()
for i=0,719 do
    clock = i
    local h = i/30
    local rain = if h >= 20 and h <= 22 then 1 else 0
    if i == 606 then acc.Adzan.p.IsPlaying = false end
    Audio.step(h,rain,false)
    if i == 541 then assert(active and acc.Adzan.count == 1) end
    if i == 607 then assert(not active and acc.Hujan.p.Volume == bank.Hujan.volume) end
    if i == 630 then
        muted = true
        onMute()
        for _,n in acc do assert(not n.p.IsPlaying) end
    end
    if i == 644 then muted = false onMute() end
    if i == 646 then assert(acc.Hujan.p.IsPlaying and acc.Jangkrik.p.IsPlaying) end
end
assert(acc.Adzan.count == 1 and acc.Hujan.count == 2)
return acc.Ayam.count, acc.Motor.count, acc.Jangkrik.count, acc.Adzan.count, acc.Hujan.count
`

try {
  for (const name of ['InteriorLoket','AudioController','KampungKitten','KampungController']) {
    state.loadstring(source('client/' + name), name, true)
  }
  const climate = await state.loadstring(weather, 'Weather', true)()
  console.log('Cuaca 720 detik, jumlah hujan, total detik hujan, batas tetes HP dan desktop saat kamera 5 stud', climate)
  const mix = await state.loadstring(audio, 'Audio', true)()
  console.log('Putar ayam, motor, jangkrik, adzan, hujan. Suara dimatikan dan diaktifkan saat hujan malam', mix)
} finally {
  state.destroy()
}
