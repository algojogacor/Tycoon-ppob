local run=game:GetService("RunService")
local stats=game:GetService("Stats")
local pl=game.Players.LocalPlayer
local camera=workspace.CurrentCamera
pl.PlayerGui.PPOB_MainHUD.Enabled=true
run:UnbindFromRenderStep("TestView")
local view=CFrame.lookAt(Vector3.new(-66,8,145),Vector3.new(-66,6,188))
run:BindToRenderStep("TestView",Enum.RenderPriority.Camera.Value+10,function()
 camera.CameraType=Enum.CameraType.Scriptable
 camera.FieldOfView=57
 camera.Focus=CFrame.new(-66,6,188)
 camera.CFrame=view
end)
task.wait(2.5)
local frames,cpu={},{}
local t0=os.clock()
repeat
 local d=run.PreRender:Wait()
 table.insert(frames,d*1000)
 table.insert(cpu,stats.RenderCPUFrameTime*1000)
until os.clock()-t0>=10
local dur=os.clock()-t0
local function summary(ls)
 table.sort(ls)
 local function p(f) return math.round(ls[math.max(1,math.ceil(f*#ls))]*100)/100 end
 return {median=p(0.5),p95=p(0.95),p99=p(.99),max=p(1)}
end
local parts=0
for _,d in workspace:GetDescendants() do if d:IsA("BasePart") then parts+=1 end end
return game:GetService("HttpService"):JSONEncode({n=#frames,seconds=dur,fps=#frames/dur,frameMs=summary(frames),renderCpuMs=summary(cpu),parts=parts,streaming=workspace.StreamingEnabled,viewport=tostring(camera.ViewportSize),quality=tostring(settings().Rendering.QualityLevel),device=game:GetService("StudioDeviceSimulatorService"):GetDeviceAsync(),input=game:GetService("UserInputService").PreferredInput.Name,clock=workspace:GetAttribute("KampungClockTime")})
