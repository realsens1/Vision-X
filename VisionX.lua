--// Vision X V15 | Rayfield edition
--// Executor script (run it in your executor, not as a Studio LocalScript)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")

local LP = Players.LocalPlayer
local function cam() return workspace.CurrentCamera end

local env = (getgenv and getgenv()) or _G
if env.VisionXClose then pcall(env.VisionXClose) end

local okR, Rayfield = pcall(function()
	return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not okR or not Rayfield then
	warn("[Vision X] Rayfield failed to load. Check your executor / internet.")
	return
end

local GuiRoot = LP:WaitForChild("PlayerGui")
pcall(function() if gethui then GuiRoot = gethui() end end)
for _, n in ipairs({ "VisionXOverlay", "VisionXESP" }) do
	local old = GuiRoot:FindFirstChild(n)
	if old then old:Destroy() end
end

---------------------------------------------------------------------
-- Shared state / helpers
---------------------------------------------------------------------
local conns, cleanups = {}, {}
local function connect(sig, fn)
	local c = sig:Connect(fn)
	table.insert(conns, c)
	return c
end
local function hum() return LP.Character and LP.Character:FindFirstChildOfClass("Humanoid") end
local function hrp() return LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") end

local S = {
	flight = 5, jump = 50, walk = 16, spin = 100, fov = 70, followDist = 6, dashPow = 90, dashCd = 10,
	wcSpeed = 25, sprintMul = 18, xrayT = 60, fcSpeed = 60, roleFilter = "Everyone", notify = true,
	treeRange = 20, auraRange = 25, bringType = "Log", url = "",
}
local F = {}
local TG, SL = {}, {}   -- toggle / slider registries (used by chat commands)
local ctl = {}
local VERSION = "V15"

local function notify(title, text, dur, force)
	if S.notify == false and not force then return end
	pcall(function() Rayfield:Notify({ Title = title, Content = text, Duration = dur or 3 }) end)
end
local function setUIVisible(v)
	pcall(function() Rayfield:SetVisibility(v) end)
end
local function pick(o)
	if type(o) == "table" then return o[1] end
	return o
end

local Window = Rayfield:CreateWindow({
	Name = "Vision X " .. VERSION,
	LoadingTitle = "Vision X",
	LoadingSubtitle = "Rayfield edition",
	ConfigurationSaving = { Enabled = true, FolderName = "VisionX", FileName = "VisionXConfig" },
	Discord = { Enabled = false },
	KeySystem = false,
})
local ICON = 4483362458
local TabMain = Window:CreateTab("Main", ICON)
local TabPlayer = Window:CreateTab("Player", ICON)
local TabVis = Window:CreateTab("Visuals", ICON)
local TabServer = Window:CreateTab("Server", ICON)
local TabMM2 = Window:CreateTab("Murder Mystery 2", ICON)
local TabN99 = Window:CreateTab("99 Nights", ICON)
local TabSet = Window:CreateTab("Settings", ICON)

local function toggle(tab, name, flag, cb)
	local t = tab:CreateToggle({ Name = name, CurrentValue = false, Flag = flag, Callback = function(v) cb(v) end })
	TG[name:lower()] = t
	return t
end
local function slider(tab, name, flag, min, max, default, cb, suffix)
	local s = tab:CreateSlider({ Name = name, Range = { min, max }, Increment = 1, Suffix = suffix or "",
		CurrentValue = default, Flag = flag, Callback = function(v) cb(v) end })
	SL[name:lower()] = s
	return s
end

-- small on-screen overlay (FPS / stats)
local overlay = Instance.new("ScreenGui")
overlay.Name = "VisionXOverlay"
overlay.ResetOnSpawn = false
overlay.IgnoreGuiInset = true
overlay.DisplayOrder = 50
overlay.Parent = GuiRoot
local function overlayLabel(y)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(12, y)
	l.Size = UDim2.fromOffset(220, 50)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 12
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Top
	l.Text = ""
	l.Visible = false
	l.Parent = overlay
	return l
end
local fpsLabel = overlayLabel(60)
local statsLabel = overlayLabel(80)
table.insert(cleanups, function() overlay:Destroy() end)

---------------------------------------------------------------------
-- MAIN TAB: Movement
---------------------------------------------------------------------
TabMain:CreateSection("Movement")

-- Flight (+ Iron Man hover / Superman pose)
do
	local flyBV, flyBG
	local fp = { lean = 0, roll = 0, t = 0 }
	local function flyStop()
		if flyBV then flyBV:Destroy() flyBV = nil end
		if flyBG then flyBG:Destroy() flyBG = nil end
		local h = hum()
		if h then h.PlatformStand = false end
	end
	connect(RunService.RenderStepped, function(dt)
		local r, h = hrp(), hum()
		if not (F.fly and r and h) then
			if flyBV then flyStop() end
			return
		end
		if not (flyBV and flyBV.Parent) then
			flyStop()
			flyBV = Instance.new("BodyVelocity")
			flyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
			flyBV.Velocity = Vector3.zero
			flyBV.Parent = r
			flyBG = Instance.new("BodyGyro")
			flyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
			flyBG.P = 9e4
			flyBG.CFrame = r.CFrame
			flyBG.Parent = r
			h.PlatformStand = true
		end
		local c = cam()
		local md = h.MoveDirection
		local dir = Vector3.zero
		if md.Magnitude > 0.01 then
			local l = c.CFrame:VectorToObjectSpace(md.Unit)
			dir = c.CFrame.LookVector * -l.Z + c.CFrame.RightVector * l.X
		end
		local up = 0
		if UIS:IsKeyDown(Enum.KeyCode.Space) or UIS:IsKeyDown(Enum.KeyCode.E) then up = up + 1 end
		if UIS:IsKeyDown(Enum.KeyCode.Q) or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then up = up - 1 end
		dir = dir + Vector3.new(0, up, 0)
		local v = dir.Magnitude > 0 and dir.Unit * S.flight * 10 or Vector3.zero
		flyBV.Velocity = flyBV.Velocity:Lerp(v, 1 - math.exp(-dt * 10))
		local look = c.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then
			local fu = flat.Unit
			local vel = flyBV.Velocity
			local maxv = math.max(S.flight * 10, 1)
			local fwdC = math.clamp(vel:Dot(fu) / maxv, -1, 1)
			local rightC = math.clamp(vel:Dot(Vector3.new(-fu.Z, 0, fu.X)) / maxv, -1, 1)
			local leanT = fwdC >= 0 and math.rad(78) * fwdC or math.rad(28) * fwdC
			local k = 1 - math.exp(-dt * 6)
			fp.lean = fp.lean + (leanT - fp.lean) * k
			fp.roll = fp.roll + (math.rad(25) * rightC - fp.roll) * k
			flyBG.CFrame = CFrame.lookAt(r.Position, r.Position + flat) * CFrame.Angles(-fp.lean, 0, -fp.roll)
		end
	end)
	table.insert(cleanups, flyStop)

	-- flying pose (R15 tuned, R6 best effort)
	local poseJ, poseChar, posed, poseAn = nil, nil, false, nil
	local function poseSetup(ch)
		local h = ch:FindFirstChildOfClass("Humanoid")
		local r15 = h ~= nil and h.RigType == Enum.HumanoidRigType.R15
		local function J(n)
			if not n then return nil end
			local m = ch:FindFirstChild(n, true)
			return (m and m:IsA("Motor6D")) and m or nil
		end
		poseJ = {
			r15 = r15,
			rs = J(r15 and "RightShoulder" or "Right Shoulder"), ls = J(r15 and "LeftShoulder" or "Left Shoulder"),
			re = J(r15 and "RightElbow" or nil), le = J(r15 and "LeftElbow" or nil),
			rh = J(r15 and "RightHip" or "Right Hip"), lh = J(r15 and "LeftHip" or "Left Hip"),
			rk = J(r15 and "RightKnee" or nil), lk = J(r15 and "LeftKnee" or nil),
			nk = J("Neck"),
		}
		poseAn = ch:FindFirstChild("Animate")
		if poseAn then
			pcall(function() poseAn.Enabled = false end)
			pcall(function() poseAn.Disabled = true end)
		end
		local an = h and h:FindFirstChildOfClass("Animator")
		if an then for _, t in ipairs(an:GetPlayingAnimationTracks()) do t:Stop(0.1) end end
	end
	local function poseReset()
		if poseJ then
			for _, m in pairs(poseJ) do
				if typeof(m) == "Instance" and m.Parent then m.Transform = CFrame.new() end
			end
		end
		if poseAn and poseAn.Parent then
			pcall(function() poseAn.Enabled = true end)
			pcall(function() poseAn.Disabled = false end)
		end
		poseJ, poseChar, poseAn, posed = nil, nil, nil, false
		fp.lean, fp.roll = 0, 0
	end
	connect(RunService.RenderStepped, function(dt)
		local on = F.fly and flyBV ~= nil and flyBV.Parent ~= nil
		if not on then
			if posed then poseReset() end
			return
		end
		local ch = LP.Character
		if not ch then return end
		if poseChar ~= ch then
			poseSetup(ch)
			poseChar = ch
		end
		posed = true
		fp.t = fp.t + dt
		local j = poseJ
		local rad, A = math.rad, CFrame.Angles
		local sf = math.clamp(fp.lean / rad(78), 0, 1)
		local bob = math.sin(fp.t * 2.2)
		local armFwd = rad(-10) + (rad(165) - rad(-10)) * sf + bob * rad(3) * (1 - sf)
		local abd = rad(34) * (1 - sf) + rad(6) * sf + bob * rad(2) * (1 - sf)
		local elbow = rad(22) * (1 - sf)
		local spread = rad(9) * (1 - sf) + rad(2) * sf
		local back = rad(12) * (1 - sf) + rad(2) * sf + math.sin(fp.t * 2.2 + 1) * rad(2) * (1 - sf)
		local knee = rad(20) * (1 - sf) + rad(4) * sf
		local neck = fp.lean * 0.75
		if j.r15 then
			if j.rs then j.rs.Transform = A(armFwd, 0, abd) end
			if j.ls then j.ls.Transform = A(armFwd, 0, -abd) end
			if j.re then j.re.Transform = A(elbow, 0, 0) end
			if j.le then j.le.Transform = A(elbow, 0, 0) end
			if j.rh then j.rh.Transform = A(-back, 0, spread) end
			if j.lh then j.lh.Transform = A(-back, 0, -spread) end
			if j.rk then j.rk.Transform = A(-knee, 0, 0) end
			if j.lk then j.lk.Transform = A(-knee, 0, 0) end
			if j.nk then j.nk.Transform = A(neck, 0, 0) end
		else
			if j.rs then j.rs.Transform = A(-abd, 0, 0) * A(0, 0, armFwd) end
			if j.ls then j.ls.Transform = A(-abd, 0, 0) * A(0, 0, -armFwd) end
			if j.rh then j.rh.Transform = A(-spread, 0, 0) * A(0, 0, -back) end
			if j.lh then j.lh.Transform = A(-spread, 0, 0) * A(0, 0, back) end
			if j.nk then j.nk.Transform = A(-neck, 0, 0) end
		end
	end)
	table.insert(cleanups, function() if posed then poseReset() end end)

	toggle(TabMain, "Flight", "Fly", function(v) F.fly = v end)
	slider(TabMain, "Flight Speed", "FlySpeed", 0, 100, S.flight, function(v) S.flight = v end)
end

-- Noclip / Infinite Jump
do
	local origCollide = {}
	connect(RunService.Stepped, function()
		local ch = LP.Character
		if F.noclip and ch then
			for _, p in ipairs(ch:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then
					origCollide[p] = true
					p.CanCollide = false
				end
			end
		elseif next(origCollide) then
			for p in pairs(origCollide) do if p.Parent then p.CanCollide = true end end
			origCollide = {}
		end
	end)
	table.insert(cleanups, function()
		for p in pairs(origCollide) do if p.Parent then p.CanCollide = true end end
	end)
	connect(UIS.JumpRequest, function()
		if F.inf then
			local h = hum()
			if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
		end
	end)
	toggle(TabMain, "Noclip", "Noclip", function(v) F.noclip = v end)
	toggle(TabMain, "Infinite Jump", "InfJump", function(v) F.inf = v end)
end

-- Walkspeed / Jump Power / No Gravity / Spin
do
	local origWS, origJP
	local baseGrav = workspace.Gravity
	toggle(TabMain, "Walkspeed", "WS", function(v)
		local h = hum()
		F.ws = v
		if v and h then origWS = h.WalkSpeed elseif h and origWS then h.WalkSpeed = origWS end
	end)
	slider(TabMain, "Walk Speed Value", "WSVal", 0, 500, S.walk, function(v) S.walk = v end)
	toggle(TabMain, "Jump Power", "JP", function(v)
		local h = hum()
		F.jp = v
		if v and h then origJP = h.JumpPower elseif h and origJP then h.JumpPower = origJP end
	end)
	slider(TabMain, "Jump Power Value", "JPVal", 0, 300, S.jump, function(v) S.jump = v end)
	toggle(TabMain, "No Gravity", "NoGrav", function(v)
		F.grav = v
		if not v then workspace.Gravity = baseGrav end
	end)
	connect(RunService.Heartbeat, function()
		local h = hum()
		if h then
			if F.ws and not ctl.sprintActive then h.WalkSpeed = S.walk end
			if F.jp then h.UseJumpPower = true h.JumpPower = S.jump end
		end
		if F.grav then workspace.Gravity = 4 end
	end)
	table.insert(cleanups, function()
		local h = hum()
		if h and origWS and F.ws then h.WalkSpeed = origWS end
		if h and origJP and F.jp then h.JumpPower = origJP end
		workspace.Gravity = baseGrav
	end)

	local spinAR
	connect(RunService.RenderStepped, function(dt)
		local r, h = hrp(), hum()
		if F.spin and r and h then
			if spinAR == nil then spinAR = h.AutoRotate end
			h.AutoRotate = false
			r.CFrame = r.CFrame * CFrame.Angles(0, math.rad(S.spin * 18) * dt, 0)
		elseif spinAR ~= nil then
			if h then h.AutoRotate = spinAR end
			spinAR = nil
		end
	end)
	table.insert(cleanups, function() local h = hum() if h and spinAR ~= nil then h.AutoRotate = spinAR end end)
	toggle(TabMain, "Spin", "Spin", function(v) F.spin = v end)
	slider(TabMain, "Spin Speed", "SpinSpeed", 1, 100, S.spin, function(v) S.spin = v end)
end

-- Platform / Sprint
do
	local platPart, platY
	local function platOff()
		if platPart then platPart:Destroy() platPart = nil end
		platY = nil
	end
	connect(RunService.Heartbeat, function(dt)
		if not F.plat then return end
		local r, h = hrp(), hum()
		if not (r and h) then return end
		local off = h.RigType == Enum.HumanoidRigType.R6 and 3 or (h.HipHeight + r.Size.Y / 2)
		local feet = r.Position.Y - off
		if not platPart or not platPart.Parent then
			platPart = Instance.new("Part")
			platPart.Name = "VXPlat"
			platPart.Size = Vector3.new(14, 1, 14)
			platPart.Anchored = true
			platPart.CanCollide = true
			platPart.Transparency = 1
			platPart.Parent = cam()
			platY = feet
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { LP.Character, platPart }
		local res = workspace:Raycast(r.Position, Vector3.new(0, -(off + 3), 0), params)
		if res and res.Position.Y > platY + 0.25 then platY = res.Position.Y end
		if feet > platY + 1.2 and r.AssemblyLinearVelocity.Y <= 1 then platY = feet - 0.05 end
		if UIS:IsKeyDown(Enum.KeyCode.Q) or UIS:IsKeyDown(Enum.KeyCode.LeftControl) then platY = platY - 25 * dt end
		platPart.CFrame = CFrame.new(r.Position.X, platY - 0.5, r.Position.Z)
	end)
	table.insert(cleanups, platOff)
	toggle(TabMain, "Platform", "Platform", function(v)
		F.plat = v
		if not v then platOff() end
	end)

	local shiftHeld, sprintBase = false, 16
	connect(UIS.InputBegan, function(i, gp)
		if not gp and i.KeyCode == Enum.KeyCode.LeftShift then shiftHeld = true end
	end)
	connect(UIS.InputEnded, function(i)
		if i.KeyCode == Enum.KeyCode.LeftShift then shiftHeld = false end
	end)
	connect(RunService.Heartbeat, function()
		local h = hum()
		if not h then return end
		if F.sprint and (shiftHeld or F.sprintAlways) then
			if not ctl.sprintActive then
				ctl.sprintActive = true
				sprintBase = h.WalkSpeed
			end
			h.WalkSpeed = (F.ws and S.walk or sprintBase) * S.sprintMul / 10
		elseif ctl.sprintActive then
			ctl.sprintActive = false
			h.WalkSpeed = F.ws and S.walk or sprintBase
		end
	end)
	table.insert(cleanups, function()
		local h = hum()
		if h and ctl.sprintActive then h.WalkSpeed = F.ws and S.walk or sprintBase end
	end)
	toggle(TabMain, "Sprint Boost", "Sprint", function(v) F.sprint = v end)
	toggle(TabMain, "Sprint Always On (mobile)", "SprintAlways", function(v) F.sprintAlways = v end)
	slider(TabMain, "Sprint Multiplier", "SprintMul", 11, 40, S.sprintMul, function(v) S.sprintMul = v end, " /10")
end

---------------------------------------------------------------------
-- MAIN TAB: Abilities (Dash, Wall Climb)
---------------------------------------------------------------------
TabMain:CreateSection("Abilities")
do
	ctl.dashT, ctl.dashUntil = 0, 0
	function ctl.dashFx(dir)
		local r, h, ch = hrp(), hum(), LP.Character
		if not (r and h and ch) then return end
		local a0 = Instance.new("Attachment") a0.Position = Vector3.new(0, 1.2, 0) a0.Parent = r
		local a1 = Instance.new("Attachment") a1.Position = Vector3.new(0, -1.2, 0) a1.Parent = r
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Lifetime, tr.MinLength, tr.LightEmission, tr.FaceCamera = 0.35, 0, 1, true
		tr.Color = ColorSequence.new(Color3.fromRGB(83, 155, 255), Color3.fromRGB(160, 120, 255))
		tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		tr.Parent = r
		task.delay(0.8, function() tr:Destroy() a0:Destroy() a1:Destroy() end)
		local c = cam()
		if not F.fovActive then
			local f0 = c.FieldOfView
			TweenService:Create(c, TweenInfo.new(0.07), { FieldOfView = f0 + 14 }):Play()
			task.delay(0.09, function()
				if not F.fovActive then TweenService:Create(c, TweenInfo.new(0.35), { FieldOfView = f0 }):Play() end
			end)
		end
		if F.fly then return end
		local function J(n)
			local m = ch:FindFirstChild(n, true)
			return (m and m:IsA("Motor6D")) and m or nil
		end
		local js = {}
		if h.RigType == Enum.HumanoidRigType.R15 then
			js = { rs = J("RightShoulder"), ls = J("LeftShoulder"), rh = J("RightHip"), lh = J("LeftHip"), nk = J("Neck") }
		end
		local gyro = Instance.new("BodyGyro")
		gyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
		gyro.P, gyro.D, gyro.CFrame = 3e4, 800, r.CFrame
		gyro.Parent = r
		local t0, dur = os.clock(), 0.34
		pcall(function() RunService:UnbindFromRenderStep("VisionXDashFx") end)
		RunService:BindToRenderStep("VisionXDashFx", Enum.RenderPriority.Character.Value + 2, function()
			local k = (os.clock() - t0) / dur
			local rr = hrp()
			if k >= 1 or not rr or not gyro.Parent then
				RunService:UnbindFromRenderStep("VisionXDashFx")
				if gyro.Parent then gyro:Destroy() end
				for _, m in pairs(js) do
					if m.Parent then m.Transform = CFrame.new() end
				end
				return
			end
			local e = math.sin(math.pi * k)
			local A, rad = CFrame.Angles, math.rad
			gyro.CFrame = CFrame.lookAt(rr.Position, rr.Position + dir) * A(-rad(52) * e, 0, 0)
			if js.rs then js.rs.Transform = A(-rad(80) * e, 0, rad(12) * e) end
			if js.ls then js.ls.Transform = A(-rad(80) * e, 0, -rad(12) * e) end
			if js.rh then js.rh.Transform = A(rad(32) * e, 0, 0) end
			if js.lh then js.lh.Transform = A(-rad(32) * e, 0, 0) end
			if js.nk then js.nk.Transform = A(rad(34) * e, 0, 0) end
		end)
	end
	table.insert(cleanups, function() pcall(function() RunService:UnbindFromRenderStep("VisionXDashFx") end) end)

	function ctl.dash()
		local r, h = hrp(), hum()
		if not r then return end
		if os.clock() - ctl.dashT < S.dashCd / 10 then return end
		ctl.dashT = os.clock()
		local dir = h and h.MoveDirection or Vector3.zero
		if dir.Magnitude < 0.1 then
			local lv = r.CFrame.LookVector
			dir = Vector3.new(lv.X, 0, lv.Z)
			if dir.Magnitude < 0.01 then dir = Vector3.new(0, 0, -1) end
		end
		dir = dir.Unit
		ctl.dashUntil = os.clock() + 0.3
		local bv = Instance.new("BodyVelocity")
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Velocity = dir * S.dashPow
		bv.Parent = r
		task.delay(0.18, function() if bv.Parent then bv:Destroy() end end)
		ctl.dashFx(dir)
	end

	TabMain:CreateButton({ Name = "Dash", Callback = function() ctl.dash() end })
	slider(TabMain, "Dash Power", "DashPow", 20, 300, S.dashPow, function(v) S.dashPow = v end)
	slider(TabMain, "Dash Cooldown", "DashCd", 0, 50, S.dashCd, function(v) S.dashCd = v end, " /10 s")

	connect(RunService.Heartbeat, function()
		if not F.wc then return end
		local r, h = hrp(), hum()
		if not (r and h) then return end
		local md = h.MoveDirection
		if md.Magnitude < 0.1 then return end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { LP.Character }
		local res = workspace:Raycast(r.Position, md.Unit * 3, params)
		if res and res.Instance.CanCollide and math.abs(res.Normal.Y) < 0.5 then
			r.AssemblyLinearVelocity = Vector3.new(-res.Normal.X * 4, S.wcSpeed, -res.Normal.Z * 4)
		end
	end)
	toggle(TabMain, "Wall Climb", "WallClimb", function(v) F.wc = v end)
	slider(TabMain, "Wall Climb Speed", "WCSpeed", 5, 80, S.wcSpeed, function(v) S.wcSpeed = v end)
end

---------------------------------------------------------------------
-- PLAYER TAB
---------------------------------------------------------------------
TabPlayer:CreateSection("Pick a player")
local selName, typedName = "", ""
local function findPlayer(q)
	q = string.lower(q or ""):match("^%s*(.-)%s*$")
	if q == "" then return nil, 0 end
	local best, bestScore, bestLen, ties = nil, 0, math.huge, 0
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then
			local n, d = p.Name:lower(), p.DisplayName:lower()
			local sc = 0
			if n == q or d == q then sc = 4
			elseif n:sub(1, #q) == q or d:sub(1, #q) == q then sc = 3
			elseif n:find(q, 1, true) or d:find(q, 1, true) then sc = 2 end
			if sc > 0 then
				local len = math.min(#n, #d)
				if sc > bestScore then best, bestScore, bestLen, ties = p, sc, len, 1
				elseif sc == bestScore then
					ties = ties + 1
					if len < bestLen then best, bestLen = p, len end
				end
			end
		end
	end
	return best, ties
end
local function targetPlayer()
	if typedName ~= "" then return findPlayer(typedName) end
	return findPlayer(selName)
end
local function playerNames()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP then table.insert(list, p.Name) end
	end
	table.sort(list, function(a, b) return a:lower() < b:lower() end)
	if #list == 0 then list = { "(no other players)" } end
	return list
end
local playerDrop = TabPlayer:CreateDropdown({
	Name = "Player list", Options = playerNames(), CurrentOption = {}, MultipleOptions = false,
	Callback = function(o) selName = pick(o) or "" typedName = "" end,
})
TabPlayer:CreateInput({
	Name = "...or type a name", PlaceholderText = "name, display name or part of it", RemoveTextAfterFocusLost = false,
	Callback = function(t) typedName = t or "" end,
})
local function refreshPlayers()
	pcall(function() playerDrop:Refresh(playerNames()) end)
end
TabPlayer:CreateButton({ Name = "Refresh player list", Callback = refreshPlayers })
connect(Players.PlayerAdded, refreshPlayers)
connect(Players.PlayerRemoving, function() task.delay(0.2, refreshPlayers) end)

TabPlayer:CreateSection("Teleport")
TabPlayer:CreateButton({ Name = "Teleport to player", Callback = function()
	local p, n = targetPlayer()
	if not p then return notify("Teleport", "No player found", 3, true) end
	local myR = hrp()
	local tR = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if not (myR and tR) then return notify("Teleport", p.DisplayName .. " has no character", 3, true) end
	myR.CFrame = tR.CFrame * CFrame.new(0, 0, 4)
	notify("Teleport", "Teleported to " .. p.DisplayName .. (n > 1 and (" (" .. n .. " similar)") or ""), 3)
end })

-- Click TP
do
	local M1, TCH = Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch
	local recs = {}
	local function key(i) return i.UserInputType == TCH and i or "mouse" end
	connect(UIS.InputBegan, function(i, gp)
		if gp or not F.ctp then return end
		if i.UserInputType == M1 or i.UserInputType == TCH then
			recs[key(i)] = { p = Vector2.new(i.Position.X, i.Position.Y), t = os.clock() }
		end
	end)
	connect(UIS.InputEnded, function(i)
		if i.UserInputType ~= M1 and i.UserInputType ~= TCH then return end
		local rec = recs[key(i)]
		recs[key(i)] = nil
		if not rec or not F.ctp or F.freecam then return end
		local pt = Vector2.new(i.Position.X, i.Position.Y)
		if (pt - rec.p).Magnitude > 12 or os.clock() - rec.t > 0.4 then return end
		local ray = cam():ScreenPointToRay(pt.X, pt.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { LP.Character }
		local res = workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
		local r = hrp()
		if res and r then r.CFrame = CFrame.new(res.Position + Vector3.new(0, 3, 0)) * (r.CFrame - r.CFrame.Position) end
	end)
	toggle(TabPlayer, "Click TP (tap the world)", "ClickTP", function(v) F.ctp = v end)
end

TabPlayer:CreateSection("Watch / Follow")
do
	-- Spectate
	local specTarget
	local function specStop()
		specTarget = nil
		local h = hum()
		if h and cam() then cam().CameraSubject = h end
	end
	connect(RunService.RenderStepped, function()
		local p = specTarget
		if not p then return end
		if p.Parent ~= Players then
			specStop()
			if TG["spectate"] then TG["spectate"]:Set(false) end
			return
		end
		local ph = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if ph and cam().CameraSubject ~= ph then cam().CameraSubject = ph end
	end)
	table.insert(cleanups, specStop)
	toggle(TabPlayer, "Spectate", nil, function(v)
		if v then
			local p = targetPlayer()
			if not p then
				notify("Spectate", "Pick or type a player first", 3, true)
				if TG["spectate"] then TG["spectate"]:Set(false) end
				return
			end
			specTarget = p
		else
			specStop()
		end
	end)

	-- Follow
	local followTarget
	local function followStop()
		followTarget = nil
		pcall(function() RunService:UnbindFromRenderStep("VisionXFollow") end)
	end
	toggle(TabPlayer, "Follow", nil, function(v)
		if not v then return followStop() end
		local p = targetPlayer()
		if not p then
			notify("Follow", "Pick or type a player first", 3, true)
			if TG["follow"] then TG["follow"]:Set(false) end
			return
		end
		followStop()
		followTarget = p
		RunService:BindToRenderStep("VisionXFollow", Enum.RenderPriority.Character.Value + 1, function()
			local t = followTarget
			if not t or t.Parent ~= Players then
				followStop()
				return
			end
			local r, h = hrp(), hum()
			local tr = t.Character and t.Character:FindFirstChild("HumanoidRootPart")
			if not (r and h and tr) then return end
			local d = tr.Position - r.Position
			local flat = Vector3.new(d.X, 0, d.Z)
			if flat.Magnitude > S.followDist then
				h:Move(flat.Unit, false)
				if d.Y > 3 and flat.Magnitude < S.followDist + 12 then h.Jump = true end
			end
		end)
	end)
	table.insert(cleanups, followStop)
	slider(TabPlayer, "Follow Distance", "FollowDist", 2, 30, S.followDist, function(v) S.followDist = v end)
end

TabPlayer:CreateSection("Character")
do
	function ctl.forceReset()
		local h = hum()
		if h then h.Health = 0 end
		local ch = LP.Character
		if ch then pcall(function() ch:BreakJoints() end) end
	end
	function ctl.respawnHere()
		local r = hrp()
		if not r then return end
		local cf = r.CFrame
		ctl.forceReset()
		task.spawn(function()
			local ch = LP.CharacterAdded:Wait()
			local hr = ch:WaitForChild("HumanoidRootPart", 5)
			if not hr then return end
			local t0 = os.clock()
			while os.clock() - t0 < 0.6 and hr.Parent do
				hr.CFrame = cf
				RunService.Heartbeat:Wait()
			end
		end)
	end
	TabPlayer:CreateButton({ Name = "Force Reset", Callback = function() ctl.forceReset() end })
	TabPlayer:CreateButton({ Name = "Respawn In Place", Callback = function() ctl.respawnHere() end })

	connect(RunService.Heartbeat, function()
		if F.sit then
			local h = hum()
			if h and not h.Sit then h.Sit = true end
		end
	end)
	table.insert(cleanups, function() local h = hum() if h and F.sit then h.Sit = false end end)
	toggle(TabPlayer, "Sit", "Sit", function(v)
		F.sit = v
		if not v then
			local h = hum()
			if h then h.Sit = false end
		end
	end)

	-- Fling Guard
	local fgOrig = {}
	local function fgOff()
		for part in pairs(fgOrig) do if part.Parent then part.CanCollide = true end end
		fgOrig = {}
	end
	connect(RunService.Stepped, function()
		if not F.fg then return end
		for _, pl in ipairs(Players:GetPlayers()) do
			if pl ~= LP and pl.Character then
				for _, part in ipairs(pl.Character:GetChildren()) do
					if part:IsA("BasePart") and part.CanCollide then
						fgOrig[part] = true
						part.CanCollide = false
					end
				end
			end
		end
	end)
	connect(RunService.Heartbeat, function()
		if not F.fg then return end
		local r, h = hrp(), hum()
		if not r or (h and h.SeatPart) or os.clock() < (ctl.dashUntil or 0) then return end
		local lim, up = 80, 150
		if F.ws then lim = math.max(lim, S.walk * 1.5) end
		if F.fly then
			lim = math.max(lim, S.flight * 15)
			up = math.max(up, S.flight * 15)
		end
		if F.jp then up = math.max(up, S.jump * 1.5) end
		local v = r.AssemblyLinearVelocity
		local hv = Vector3.new(v.X, 0, v.Z)
		if hv.Magnitude > lim or v.Y > up then
			if hv.Magnitude > lim then hv = hv.Unit * lim end
			r.AssemblyLinearVelocity = Vector3.new(hv.X, math.min(v.Y, up), hv.Z)
		end
		if r.AssemblyAngularVelocity.Magnitude > 30 then r.AssemblyAngularVelocity = Vector3.zero end
	end)
	table.insert(cleanups, function() F.fg = false fgOff() end)
	toggle(TabPlayer, "Fling Guard", "FlingGuard", function(v)
		F.fg = v
		if not v then fgOff() end
	end)
end

---------------------------------------------------------------------
-- VISUALS TAB
---------------------------------------------------------------------
local function mm2Role(p)
	local ch, bp = p.Character, p:FindFirstChildOfClass("Backpack")
	local function has(n) return (ch and ch:FindFirstChild(n)) or (bp and bp:FindFirstChild(n)) end
	if has("Knife") then return "Murderer", Color3.fromRGB(255, 70, 70) end
	if has("Gun") then return "Sheriff", Color3.fromRGB(70, 150, 255) end
	return "Innocent", Color3.fromRGB(70, 230, 110)
end

TabVis:CreateSection("Players")
do
	local espFolder = Instance.new("Folder")
	espFolder.Name = "VisionXESP"
	espFolder.Parent = GuiRoot
	local espData = {}
	local TEAMC, ENEMYC = Color3.fromRGB(70, 150, 255), Color3.fromRGB(255, 70, 70)
	local function espClear(p)
		local e = espData[p]
		if e then
			e.hl:Destroy()
			e.bb:Destroy()
			espData[p] = nil
		end
	end
	local function espClearAll() for p in pairs(espData) do espClear(p) end end
	local function espBuild(p, ch)
		local head = ch:FindFirstChild("Head") or ch:FindFirstChild("HumanoidRootPart")
		if not head then return end
		local hl = Instance.new("Highlight")
		hl.Adornee = ch
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.75
		hl.OutlineTransparency = 0
		hl.Parent = espFolder
		local bb = Instance.new("BillboardGui")
		bb.Adornee = head
		bb.AlwaysOnTop = true
		bb.Size = UDim2.fromOffset(230, 36)
		bb.StudsOffset = Vector3.new(0, 2.6, 0)
		bb.LightInfluence = 0
		bb.ResetOnSpawn = false
		bb.MaxDistance = math.huge
		bb.Parent = espFolder
		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 12
		lbl.TextStrokeTransparency = 0.3
		lbl.TextWrapped = true
		lbl.Parent = bb
		espData[p] = { hl = hl, bb = bb, lbl = lbl, char = ch, head = head }
	end
	connect(Players.PlayerRemoving, espClear)
	connect(RunService.Heartbeat, function()
		if not F.esp then
			if next(espData) then espClearAll() end
			return
		end
		local c = cam()
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP then
				local ch = p.Character
				local e = espData[p]
				if e and e.char ~= ch then espClear(p) e = nil end
				if ch and not e then espBuild(p, ch) e = espData[p] end
				if e and e.head.Parent then
					local col, roleTxt
					if F.roles then
						roleTxt, col = mm2Role(p)
					else
						col = (LP.Team ~= nil and p.Team == LP.Team) and TEAMC or ENEMYC
					end
					e.hl.FillColor, e.hl.OutlineColor = col, col
					e.lbl.TextColor3 = col
					local nm = p.DisplayName == p.Name and p.Name or (p.DisplayName .. " (@" .. p.Name .. ")")
					if roleTxt then nm = nm .. " [" .. roleTxt .. "]" end
					local origin = hrp() and hrp().Position or c.CFrame.Position
					local dist = (e.head.Position - origin).Magnitude
					local eh = e.char:FindFirstChildOfClass("Humanoid")
					e.lbl.Text = nm .. "\n" .. math.floor(dist + 0.5) .. " studs  |  " .. (eh and math.floor(eh.Health + 0.5) or 0) .. " HP"
					local show = true
					if F.roles then
						local f = S.roleFilter
						if f == "Innocents" then show = roleTxt == "Innocent"
						elseif f == "Sheriff" then show = roleTxt == "Sheriff"
						elseif f == "Murderer" then show = roleTxt == "Murderer" end
					end
					e.hl.Enabled, e.bb.Enabled = show, show
				end
			end
		end
	end)
	table.insert(cleanups, function() espClearAll() espFolder:Destroy() end)
	toggle(TabVis, "ESP", "ESP", function(v) F.esp = v end)

	-- Hide Players (client only)
	local hideDecal, hideActive, hideT = {}, false, 0
	local function hideSet(on)
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP and p.Character then
				for _, o in ipairs(p.Character:GetDescendants()) do
					if o:IsA("BasePart") then
						o.LocalTransparencyModifier = on and 1 or 0
					elseif o:IsA("Decal") then
						if on then
							if hideDecal[o] == nil then hideDecal[o] = o.Transparency end
							o.Transparency = 1
						elseif hideDecal[o] ~= nil then
							o.Transparency = hideDecal[o]
							hideDecal[o] = nil
						end
					end
				end
			end
		end
		if not on then
			for o, v in pairs(hideDecal) do if o.Parent then o.Transparency = v end end
			hideDecal = {}
		end
	end
	connect(RunService.Heartbeat, function(dt)
		if F.hide then
			hideT = hideT + dt
			if hideT > 0.4 then
				hideT = 0
				hideActive = true
				hideSet(true)
			end
		elseif hideActive then
			hideActive = false
			hideSet(false)
		end
	end)
	table.insert(cleanups, function() if hideActive then hideSet(false) end end)
	toggle(TabVis, "Hide Players", "HidePlayers", function(v) F.hide = v end)
end

TabVis:CreateSection("Camera")
do
	-- FOV
	connect(RunService.RenderStepped, function()
		if F.fovActive then
			local c = cam()
			c.FieldOfView = c.FieldOfView + (S.fov - c.FieldOfView) * 0.2
			if F.fovReturn and math.abs(S.fov - c.FieldOfView) < 0.05 then
				c.FieldOfView = S.fov
				F.fovActive, F.fovReturn = false, false
			end
		end
	end)
	local fovSlider = slider(TabVis, "FOV", "FOV", 30, 120, S.fov, function(v)
		S.fov = v
		F.fovActive, F.fovReturn = true, false
	end)
	TabVis:CreateButton({ Name = "Reset FOV", Callback = function()
		S.fov = 70
		pcall(function() fovSlider:Set(70) end)
		F.fovActive, F.fovReturn = true, true
	end })
	ctl.fovReset = function()
		S.fov = 70
		F.fovActive, F.fovReturn = true, true
	end

	-- Noclip camera / Infinity camera
	local camOrig
	pcall(function() camOrig = LP.DevCameraOcclusionMode end)
	toggle(TabVis, "Noclip Camera", "NoclipCam", function(v)
		pcall(function()
			LP.DevCameraOcclusionMode = v and Enum.DevCameraOcclusionMode.Invisicam or (camOrig or Enum.DevCameraOcclusionMode.Zoom)
		end)
	end)
	table.insert(cleanups, function()
		pcall(function() LP.DevCameraOcclusionMode = camOrig or Enum.DevCameraOcclusionMode.Zoom end)
	end)

	local icOrig
	local function infCam(on)
		F.infcam = on
		pcall(function()
			if on then
				icOrig = icOrig or { LP.CameraMinZoomDistance, LP.CameraMaxZoomDistance }
				LP.CameraMaxZoomDistance = 1e5
			elseif icOrig then
				LP.CameraMinZoomDistance, LP.CameraMaxZoomDistance = icOrig[1], icOrig[2]
				icOrig = nil
			end
		end)
	end
	toggle(TabVis, "Infinity Camera", "InfCam", infCam)
	local icAcc = 0
	connect(RunService.Heartbeat, function(dt)
		icAcc = icAcc + dt
		if icAcc < 0.5 then return end
		icAcc = 0
		if F.infcam then pcall(function() LP.CameraMaxZoomDistance = 1e5 end) end
	end)
	table.insert(cleanups, function() if F.infcam then infCam(false) end end)

	-- Camera lock
	local cmOrig
	local function applyCam(mode)
		pcall(function()
			if mode == "Free" then
				LP.CameraMode, LP.CameraMinZoomDistance, LP.CameraMaxZoomDistance = cmOrig[1], cmOrig[2], cmOrig[3]
				if F.infcam then LP.CameraMaxZoomDistance = 1e5 end
			elseif mode == "First Person" then
				LP.CameraMode = Enum.CameraMode.LockFirstPerson
			else
				LP.CameraMode = Enum.CameraMode.Classic
				LP.CameraMinZoomDistance = 12
				LP.CameraMaxZoomDistance = F.infcam and 1e5 or math.max(cmOrig[3], 30)
			end
		end)
	end
	S.camMode = "Free"
	TabVis:CreateDropdown({ Name = "Camera Lock", Options = { "Free", "First Person", "Third Person" }, CurrentOption = { "Free" },
		MultipleOptions = false, Flag = "CamLock", Callback = function(o)
			S.camMode = pick(o) or "Free"
			if not cmOrig then cmOrig = { LP.CameraMode, LP.CameraMinZoomDistance, LP.CameraMaxZoomDistance } end
			applyCam(S.camMode)
		end })
	local camAcc = 0
	connect(RunService.Heartbeat, function(dt)
		camAcc = camAcc + dt
		if camAcc < 0.5 then return end
		camAcc = 0
		if S.camMode ~= "Free" and cmOrig then applyCam(S.camMode) end
	end)
	table.insert(cleanups, function() if cmOrig then applyCam("Free") end end)
end

-- Freecam (drone) with on-screen controls
do
	local M1, TCH = Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch
	local fcOn = false
	local fc = Instance.new("Frame")
	fc.Name = "Freecam"
	fc.Size = UDim2.fromScale(1, 1)
	fc.BackgroundTransparency = 1
	fc.Visible = false
	fc.Parent = overlay

	local DARK = Color3.fromRGB(14, 14, 18)
	local function round(o, r)
		local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r) c.Parent = o
	end
	local function outline(o)
		local s = Instance.new("UIStroke") s.Color = Color3.fromRGB(83, 155, 255) s.Thickness = 1.5 s.Parent = o
	end
	local pad = Instance.new("Frame")
	pad.AnchorPoint = Vector2.new(0, 1)
	pad.Position = UDim2.new(0, 24, 1, -28)
	pad.Size = UDim2.fromOffset(170, 170)
	pad.BackgroundTransparency = 1
	pad.Parent = fc
	local held, heldIn, padBtns = { f = false, b = false, l = false, r = false, u = false, d = false }, {}, {}
	local function padBtn(key, label, x, y)
		local b = Instance.new("TextButton")
		b.Text = label
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(56, 56)
		b.BackgroundColor3 = DARK
		b.BackgroundTransparency = 0.2
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.Parent = pad
		round(b, 28)
		outline(b)
		b.InputBegan:Connect(function(i)
			if i.UserInputType == M1 or i.UserInputType == TCH then
				held[key], heldIn[key] = true, i
				b.BackgroundColor3 = Color3.fromRGB(46, 46, 58)
			end
		end)
		padBtns[key] = b
	end
	padBtn("f", "FWD", 85, 30)
	padBtn("b", "BACK", 85, 140)
	padBtn("l", "LEFT", 30, 85)
	padBtn("r", "RIGHT", 140, 85)
	padBtn("u", "UP", 214, 56)
	padBtn("d", "DOWN", 214, 116)
	connect(UIS.InputEnded, function(i)
		for k, inp in pairs(heldIn) do
			if inp == i or (i.UserInputType == M1 and inp.UserInputType == M1) then
				held[k], heldIn[k] = false, nil
				padBtns[k].BackgroundColor3 = DARK
			end
		end
	end)

	local base = Instance.new("Frame")
	base.AnchorPoint = Vector2.new(1, 1)
	base.Position = UDim2.new(1, -30, 1, -34)
	base.Size = UDim2.fromOffset(130, 130)
	base.BackgroundColor3 = DARK
	base.BackgroundTransparency = 0.3
	base.Active = true
	base.Parent = fc
	round(base, 65)
	outline(base)
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.fromScale(0.5, 0.5)
	knob.Size = UDim2.fromOffset(52, 52)
	knob.BackgroundColor3 = Color3.fromRGB(83, 155, 255)
	knob.BorderSizePixel = 0
	knob.Parent = base
	round(knob, 26)
	local exitBtn = Instance.new("TextButton")
	exitBtn.Text = "EXIT FREECAM"
	exitBtn.AnchorPoint = Vector2.new(1, 1)
	exitBtn.Position = UDim2.new(1, -30, 1, -176)
	exitBtn.Size = UDim2.fromOffset(130, 34)
	exitBtn.BackgroundColor3 = Color3.fromRGB(70, 24, 30)
	exitBtn.TextColor3 = Color3.fromRGB(255, 110, 115)
	exitBtn.Font = Enum.Font.GothamBold
	exitBtn.TextSize = 12
	exitBtn.BorderSizePixel = 0
	exitBtn.Parent = fc
	round(exitBtn, 8)

	local stick, sIn, sStart = Vector2.zero, nil, nil
	base.InputBegan:Connect(function(i)
		if i.UserInputType == M1 or i.UserInputType == TCH then
			sIn, sStart = i, Vector2.new(i.Position.X, i.Position.Y)
		end
	end)
	connect(UIS.InputChanged, function(i)
		if sIn and (i.UserInputType == Enum.UserInputType.MouseMovement or i == sIn) then
			local d = Vector2.new(i.Position.X, i.Position.Y) - sStart
			if d.Magnitude > 45 then d = d.Unit * 45 end
			stick = d / 45
			knob.Position = UDim2.new(0.5, d.X, 0.5, d.Y)
		end
	end)
	connect(UIS.InputEnded, function(i)
		if sIn and (i == sIn or i.UserInputType == M1) then
			sIn, stick = nil, Vector2.zero
			knob.Position = UDim2.fromScale(0.5, 0.5)
		end
	end)

	local fcPos, fcYaw, fcPitch, fcType
	local function freecam(on)
		if on == fcOn then return end
		fcOn = on
		F.freecam = on
		local c = cam()
		if on then
			fcPos = c.CFrame.Position
			fcPitch, fcYaw = c.CFrame:ToOrientation()
			fcType = c.CameraType
			c.CameraType = Enum.CameraType.Scriptable
			pcall(function()
				local pm = LP.PlayerScripts:FindFirstChild("PlayerModule")
				if pm then require(pm):GetControls():Disable() end
			end)
			fc.Visible = true
			setUIVisible(false)
		else
			fc.Visible = false
			for k in pairs(held) do held[k], heldIn[k] = false, nil end
			stick = Vector2.zero
			knob.Position = UDim2.fromScale(0.5, 0.5)
			c.CameraType = fcType or Enum.CameraType.Custom
			local h = hum()
			if h then c.CameraSubject = h end
			pcall(function()
				local pm = LP.PlayerScripts:FindFirstChild("PlayerModule")
				if pm then require(pm):GetControls():Enable() end
			end)
			setUIVisible(true)
		end
	end
	connect(RunService.RenderStepped, function(dt)
		if not fcOn then return end
		local c = cam()
		fcYaw = fcYaw - stick.X * 2.2 * dt
		fcPitch = math.clamp(fcPitch - stick.Y * 1.6 * dt, -1.5, 1.5)
		local rot = CFrame.fromOrientation(fcPitch, fcYaw, 0)
		local fwd = (held.f and 1 or 0) - (held.b and 1 or 0)
		local side = (held.r and 1 or 0) - (held.l and 1 or 0)
		local vert = (held.u and 1 or 0) - (held.d and 1 or 0)
		fcPos = fcPos + (rot.LookVector * fwd + rot.RightVector * side + Vector3.new(0, vert, 0)) * S.fcSpeed * dt
		c.CameraType = Enum.CameraType.Scriptable
		c.CFrame = CFrame.new(fcPos) * rot
	end)
	table.insert(cleanups, function() freecam(false) end)
	toggle(TabVis, "Freecam", nil, function(v)
		freecam(v)
		if v then notify("Freecam", "Menu hidden. Use the on-screen pad, EXIT FREECAM brings it back.", 5, true) end
	end)
	exitBtn.MouseButton1Click:Connect(function()
		if TG["freecam"] then TG["freecam"]:Set(false) else freecam(false) end
	end)
	slider(TabVis, "Freecam Speed", "FCSpeed", 10, 200, S.fcSpeed, function(v) S.fcSpeed = v end)
end

TabVis:CreateSection("World")
do
	-- Fullbright
	local fbOrig
	local function fullbright(on)
		F.fb = on
		if on then
			fbOrig = fbOrig or { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
				GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient }
		elseif fbOrig then
			for k, v in pairs(fbOrig) do Lighting[k] = v end
			fbOrig = nil
		end
	end
	connect(RunService.Heartbeat, function()
		if F.fb then
			Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows = 2, 14, 1e6, false
			Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178), Color3.fromRGB(178, 178, 178)
		end
	end)
	table.insert(cleanups, function() fullbright(false) end)
	toggle(TabVis, "Fullbright", "Fullbright", fullbright)

	-- X-Ray
	local xr, xrConn = {}, nil
	local function xrAdd(p)
		if xr[p] ~= nil or not p:IsA("BasePart") or p.Transparency >= 0.95 then return end
		local m = p:FindFirstAncestorOfClass("Model")
		if m and m:FindFirstChildOfClass("Humanoid") then return end
		xr[p] = true
		p.LocalTransparencyModifier = S.xrayT / 100
	end
	local function xrayUpdate()
		for p in pairs(xr) do
			if p.Parent then p.LocalTransparencyModifier = S.xrayT / 100 end
		end
	end
	local function xray(on)
		F.xray = on
		if xrConn then xrConn:Disconnect() xrConn = nil end
		if on then
			xrConn = workspace.DescendantAdded:Connect(function(d) if F.xray then xrAdd(d) end end)
			task.spawn(function()
				local n = 0
				for _, d in ipairs(workspace:GetDescendants()) do
					if not F.xray then return end
					xrAdd(d)
					n = n + 1
					if n % 500 == 0 then task.wait() end
				end
			end)
		else
			for p in pairs(xr) do
				if p.Parent then p.LocalTransparencyModifier = 0 end
			end
			xr = {}
		end
	end
	table.insert(cleanups, function() if F.xray then xray(false) end end)
	toggle(TabVis, "X-Ray", "XRay", xray)
	slider(TabVis, "X-Ray See-through", "XRayT", 10, 95, S.xrayT, function(v) S.xrayT = v xrayUpdate() end, "%")

	-- Sky changer
	local C = Color3.fromRGB
	local SKY = {
		Sunset = { clock = 18.2, amb = C(120, 80, 70), out = C(150, 100, 80), top = C(255, 150, 90), bot = C(255, 90, 60),
			atm = { c = C(255, 170, 110), d = C(255, 110, 70), den = 0.38, haze = 1.6, glare = 0.3 }, stars = 0 },
		Night = { clock = 0, amb = C(35, 38, 70), out = C(30, 34, 64), top = C(60, 80, 160), bot = C(20, 24, 50),
			atm = { c = C(60, 70, 120), d = C(40, 50, 100), den = 0.3, haze = 0.6, glare = 0 }, stars = 5000 },
		Galaxy = { clock = 0, amb = C(70, 40, 120), out = C(60, 30, 110), top = C(140, 80, 255), bot = C(60, 20, 120),
			atm = { c = C(130, 80, 220), d = C(90, 40, 170), den = 0.35, haze = 1, glare = 0 }, stars = 9000 },
		Overcast = { clock = 13, amb = C(110, 115, 125), out = C(120, 125, 135), top = C(170, 175, 185), bot = C(150, 155, 165),
			atm = { c = C(170, 175, 185), d = C(150, 155, 165), den = 0.45, haze = 2.4, glare = 0 }, stars = 0 },
		["Pink Dream"] = { clock = 17.5, amb = C(140, 90, 120), out = C(160, 100, 140), top = C(255, 130, 200), bot = C(255, 170, 220),
			atm = { c = C(255, 170, 220), d = C(255, 120, 180), den = 0.35, haze = 1.2, glare = 0.2 }, stars = 0 },
		["Bright Day"] = { clock = 13, amb = C(130, 130, 130), out = C(140, 140, 140), top = C(255, 255, 255), bot = C(255, 255, 255),
			atm = { c = C(199, 214, 235), d = C(106, 112, 125), den = 0.2, haze = 0, glare = 0 }, stars = 0 },
	}
	local skyOrig, atmOrig, starsOrig, madeAtm, madeSky
	local function setSky(name)
		if not skyOrig then
			skyOrig = { ClockTime = Lighting.ClockTime, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
				ColorShift_Top = Lighting.ColorShift_Top, ColorShift_Bottom = Lighting.ColorShift_Bottom }
			local a0 = Lighting:FindFirstChildOfClass("Atmosphere")
			if a0 then atmOrig = { Color = a0.Color, Decay = a0.Decay, Density = a0.Density, Haze = a0.Haze, Glare = a0.Glare } end
			local s0 = Lighting:FindFirstChildOfClass("Sky")
			if s0 then starsOrig = s0.StarCount end
		end
		local p = SKY[name]
		if not p then
			TweenService:Create(Lighting, TweenInfo.new(0.8), skyOrig):Play()
			local a = Lighting:FindFirstChildOfClass("Atmosphere")
			if a then
				if madeAtm and a == madeAtm then madeAtm = nil a:Destroy()
				elseif atmOrig then TweenService:Create(a, TweenInfo.new(0.8), atmOrig):Play() end
			end
			local sk = Lighting:FindFirstChildOfClass("Sky")
			if sk then
				if madeSky and sk == madeSky then madeSky = nil sk:Destroy()
				elseif starsOrig then sk.StarCount = starsOrig end
			end
			skyOrig, atmOrig, starsOrig = nil, nil, nil
			return
		end
		TweenService:Create(Lighting, TweenInfo.new(0.8), { ClockTime = p.clock, Ambient = p.amb, OutdoorAmbient = p.out,
			ColorShift_Top = p.top, ColorShift_Bottom = p.bot }):Play()
		local a = Lighting:FindFirstChildOfClass("Atmosphere")
		if not a then
			a = Instance.new("Atmosphere")
			a.Density, a.Haze, a.Glare = 0, 0, 0
			a.Parent = Lighting
			madeAtm = a
		end
		TweenService:Create(a, TweenInfo.new(0.8), { Color = p.atm.c, Decay = p.atm.d, Density = p.atm.den,
			Haze = p.atm.haze, Glare = p.atm.glare }):Play()
		local sk = Lighting:FindFirstChildOfClass("Sky")
		if not sk then
			sk = Instance.new("Sky")
			sk.Parent = Lighting
			madeSky = sk
		end
		sk.StarCount = p.stars
	end
	table.insert(cleanups, function() if skyOrig then setSky("Default") end end)
	TabVis:CreateDropdown({ Name = "Sky", Options = { "Default", "Sunset", "Night", "Galaxy", "Overcast", "Pink Dream", "Bright Day" },
		CurrentOption = { "Default" }, MultipleOptions = false, Flag = "SkyPick", Callback = function(o) setSky(pick(o) or "Default") end })
end

TabVis:CreateSection("Overlays")
do
	local frames, t0 = 0, os.clock()
	connect(RunService.RenderStepped, function()
		frames = frames + 1
		local now = os.clock()
		if now - t0 >= 0.5 then
			if F.fps then fpsLabel.Text = "FPS: " .. math.floor(frames / (now - t0) + 0.5) end
			frames, t0 = 0, now
		end
	end)
	toggle(TabVis, "FPS Counter", "FPSCounter", function(v) F.fps = v fpsLabel.Visible = v end)

	local acc = 0
	connect(RunService.Heartbeat, function(dt)
		acc = acc + dt
		if acc < 0.25 then return end
		acc = 0
		if not F.stats then return end
		local ok, ping = pcall(function() return game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
		local r = hrp()
		local p = r and r.Position or Vector3.zero
		local v = r and r.AssemblyLinearVelocity or Vector3.zero
		statsLabel.Text = string.format("Ping: %s ms\nPos: %d, %d, %d\nSpeed: %d", ok and tostring(math.floor(ping + 0.5)) or "?",
			math.floor(p.X), math.floor(p.Y), math.floor(p.Z), math.floor(Vector3.new(v.X, 0, v.Z).Magnitude + 0.5))
	end)
	toggle(TabVis, "Stats Overlay", "StatsOverlay", function(v) F.stats = v statsLabel.Visible = v end)
end

---------------------------------------------------------------------
-- SERVER TAB
---------------------------------------------------------------------
TabServer:CreateSection("Connection")
do
	function ctl.rejoin()
		pcall(function()
			if #Players:GetPlayers() <= 1 then
				LP:Kick("\nRejoining...")
				task.wait()
				TeleportService:Teleport(game.PlaceId, LP)
			else
				TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
			end
		end)
	end
	function ctl.hop()
		task.spawn(function()
			notify("Server Hop", "Searching servers...", 3, true)
			local ok, res = pcall(function()
				return HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId ..
					"/servers/Public?sortOrder=Asc&limit=100&excludeFullGames=true"))
			end)
			if not ok or type(res) ~= "table" or not res.data then return notify("Server Hop", "Couldn't fetch servers", 3, true) end
			local list = {}
			for _, sv in ipairs(res.data) do
				if sv.id ~= game.JobId and sv.playing and sv.maxPlayers and sv.playing < sv.maxPlayers then table.insert(list, sv) end
			end
			if #list == 0 then return notify("Server Hop", "No other servers found", 3, true) end
			notify("Server Hop", "Hopping...", 3, true)
			pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, list[math.random(1, #list)].id, LP) end)
		end)
	end
	TabServer:CreateButton({ Name = "Rejoin", Callback = function() ctl.rejoin() end })
	TabServer:CreateButton({ Name = "Server Hop", Callback = function() ctl.hop() end })

	connect(Players.PlayerAdded, function(p) if F.alerts then notify("Player joined", p.DisplayName, 3, true) end end)
	connect(Players.PlayerRemoving, function(p) if F.alerts then notify("Player left", p.DisplayName, 3, true) end end)
	toggle(TabServer, "Join/Leave Alerts", "Alerts", function(v) F.alerts = v end)
end

TabServer:CreateSection("Performance")
do
	local fpsbSaved, fpsbQ = {}, nil
	local function fpsbSet(inst, prop, val)
		local ok, old = pcall(function() return inst[prop] end)
		if ok then
			table.insert(fpsbSaved, { inst, prop, old })
			pcall(function() inst[prop] = val end)
		end
	end
	local function fpsBoost(on)
		F.fpsb = on
		if on then
			fpsbSaved = {}
			pcall(function()
				fpsbQ = settings().Rendering.QualityLevel
				settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
			end)
			fpsbSet(Lighting, "GlobalShadows", false)
			for _, root in ipairs({ Lighting, cam() }) do
				for _, o in ipairs(root:GetChildren()) do
					if o:IsA("PostEffect") then fpsbSet(o, "Enabled", false) end
				end
			end
			pcall(function()
				for _, o in ipairs(workspace:GetDescendants()) do
					if o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Smoke") or o:IsA("Fire") or o:IsA("Sparkles") then
						fpsbSet(o, "Enabled", false)
					end
				end
			end)
			local t = workspace:FindFirstChildOfClass("Terrain")
			if t then
				fpsbSet(t, "WaterWaveSize", 0)
				fpsbSet(t, "WaterWaveSpeed", 0)
				fpsbSet(t, "WaterReflectance", 0)
			end
		else
			for _, e in ipairs(fpsbSaved) do
				pcall(function() if e[1].Parent then e[1][e[2]] = e[3] end end)
			end
			fpsbSaved = {}
			pcall(function() if fpsbQ then settings().Rendering.QualityLevel = fpsbQ end end)
		end
	end
	table.insert(cleanups, function() if F.fpsb then fpsBoost(false) end end)
	toggle(TabServer, "FPS Boost", "FPSBoost", fpsBoost)

	-- Anti-AFK
	local afkT, afkDir = 0, 1
	local okVU, VU = pcall(function() return game:GetService("VirtualUser") end)
	connect(LP.Idled, function()
		if F.afk and okVU and VU then pcall(function() VU:CaptureController() VU:ClickButton2(Vector2.new()) end) end
	end)
	connect(RunService.Heartbeat, function(dt)
		if not F.afk then afkT = 0 return end
		afkT = afkT + dt
		if afkT >= 300 then
			afkT = 0
			local h = hum()
			if h then
				local dir = Vector3.new(afkDir, 0, 0)
				afkDir = -afkDir
				local t0 = os.clock()
				pcall(function() RunService:UnbindFromRenderStep("VisionXAfk") end)
				RunService:BindToRenderStep("VisionXAfk", Enum.RenderPriority.Character.Value + 1, function()
					if os.clock() - t0 > 0.25 or not h.Parent then RunService:UnbindFromRenderStep("VisionXAfk") return end
					h:Move(dir, false)
				end)
			end
		end
	end)
	table.insert(cleanups, function() pcall(function() RunService:UnbindFromRenderStep("VisionXAfk") end) end)
	toggle(TabServer, "Anti-AFK", "AntiAFK", function(v) F.afk = v afkT = 0 end)
end

TabServer:CreateSection("Auto Re-Execute")
do
	local function queueReload()
		local url = (S.url or ""):gsub('"', "")
		if url == "" then return false end
		local q = queue_on_teleport or (syn and syn.queue_on_teleport) or queueonteleport
		if not q then return false end
		return (pcall(q, 'loadstring(game:HttpGet("' .. url .. '"))()'))
	end
	TabServer:CreateInput({ Name = "Raw script link", PlaceholderText = "https://pastebin.com/raw/...", RemoveTextAfterFocusLost = false,
		Callback = function(t) S.url = (t or ""):match("^%s*(.-)%s*$") end })
	toggle(TabServer, "Auto Re-Execute", nil, function(v)
		if not v then return end
		if S.url == "" then
			notify("Auto Re-Execute", "Paste your raw link first, then turn it on", 4, true)
			return
		end
		local ok = queueReload()
		notify("Auto Re-Execute", ok and "Queued for next teleport" or "Not supported by this executor", 4, true)
	end)
end

---------------------------------------------------------------------
-- MURDER MYSTERY 2 TAB
---------------------------------------------------------------------
TabMM2:CreateSection("ESP")
do
	toggle(TabMM2, "Role ESP", "RoleESP", function(v)
		F.roles = v
		if v and TG["esp"] and not F.esp then TG["esp"]:Set(true) end
	end)
	TabMM2:CreateDropdown({ Name = "Show roles", Options = { "Everyone", "Innocents", "Sheriff", "Murderer" }, CurrentOption = { "Everyone" },
		MultipleOptions = false, Flag = "RoleFilter", Callback = function(o) S.roleFilter = pick(o) or "Everyone" end })
end

TabMM2:CreateSection("Teleport")
do
	local function findRole(role)
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LP then
				local rt = mm2Role(p)
				if rt == role then return p end
			end
		end
	end
	function ctl.tpRole(role)
		local p = findRole(role)
		local r = hrp()
		local tr = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not (r and tr) then return notify("MM2", "No " .. role:lower() .. " found", 3, true) end
		r.CFrame = tr.CFrame * CFrame.new(0, 0, 4)
		notify("MM2", "Teleported to the " .. role:lower(), 3)
	end
	TabMM2:CreateButton({ Name = "Teleport to Murderer", Callback = function() ctl.tpRole("Murderer") end })
	TabMM2:CreateButton({ Name = "Teleport to Sheriff", Callback = function() ctl.tpRole("Sheriff") end })
end

TabMM2:CreateSection("Helpers")
do
	-- Auto Grab Gun
	local grabbing = false
	local function grabGun()
		if not F.grabGun or grabbing then return end
		local drop = workspace:FindFirstChild("GunDrop")
		local r = hrp()
		if not (drop and drop:IsA("BasePart") and r) then return end
		local ch, bp = LP.Character, LP:FindFirstChildOfClass("Backpack")
		if (ch and ch:FindFirstChild("Knife")) or (bp and bp:FindFirstChild("Knife")) then return end
		grabbing = true
		local back = r.CFrame
		pcall(function()
			if firetouchinterest then
				firetouchinterest(r, drop, 0)
				task.wait(0.05)
				firetouchinterest(r, drop, 1)
			else
				r.CFrame = drop.CFrame + Vector3.new(0, 2, 0)
				task.wait(0.35)
				r.CFrame = back
			end
		end)
		task.wait(0.5)
		grabbing = false
	end
	connect(workspace.DescendantAdded, function(d)
		if F.grabGun and d.Name == "GunDrop" then task.defer(grabGun) end
	end)
	local gAcc = 0
	connect(RunService.Heartbeat, function(dt)
		gAcc = gAcc + dt
		if gAcc < 0.3 then return end
		gAcc = 0
		if F.grabGun then task.spawn(grabGun) end
	end)
	toggle(TabMM2, "Auto Grab Gun", "AutoGrabGun", function(v) F.grabGun = v end)

	-- Dodge Sword
	local knives, lastDodge = {}, 0
	local function isKnife(d)
		if not d:IsA("BasePart") or not string.find(string.lower(d.Name), "knife", 1, true) then return false end
		local m = d:FindFirstAncestorOfClass("Model")
		if m and m:FindFirstChildOfClass("Humanoid") then return false end
		if d:FindFirstAncestorOfClass("Tool") then return false end
		return true
	end
	connect(workspace.DescendantAdded, function(d)
		if F.dodge and isKnife(d) then knives[d] = { pos = d.Position, t = os.clock() } end
	end)
	connect(workspace.DescendantRemoving, function(d) knives[d] = nil end)
	connect(RunService.Heartbeat, function()
		if not F.dodge then
			if next(knives) then knives = {} end
			return
		end
		local r = hrp()
		if not r then return end
		local now = os.clock()
		for part, info in pairs(knives) do
			if not part.Parent then
				knives[part] = nil
			else
				local dt = now - info.t
				if dt > 0 then
					local vel = (part.Position - info.pos) / dt
					info.pos, info.t = part.Position, now
					if vel.Magnitude > 25 and now - lastDodge > 0.4 then
						local toMe = r.Position - part.Position
						if toMe.Magnitude < 80 and vel.Unit:Dot(toMe.Unit) > 0.88 then
							local side = vel.Unit:Cross(Vector3.yAxis)
							if side.Magnitude > 0.01 then
								side = side.Unit
								if toMe:Dot(side) < 0 then side = -side end
								lastDodge = now
								r.CFrame = r.CFrame + side * 7
							end
						end
					end
				end
			end
		end
	end)
	toggle(TabMM2, "Dodge Sword", "DodgeSword", function(v) F.dodge = v end)
end

---------------------------------------------------------------------
-- 99 NIGHTS IN THE FOREST TAB
-- The script LEARNS the game's real actions from you (chop once, hit once,
-- plant once) and then repeats them on every target in range. No guessed names.
---------------------------------------------------------------------
do
	local ORANGE = Color3.fromRGB(255, 170, 60)
	local TEMPLATES, LOG = {}, {}
	local learnKind, replaying, hooked, dead, logOn, dirty = nil, 0, false, false, false, false
	local keys = { tree = "tree", chest = "chest", custom = "" }
	local KDEF = { tree = "tree", chest = "chest", custom = "" }
	local TEACH = { chop = "Chop", hit = "Attack", plant = "Plant" }
	local HINT = {
		chop = "Chop ONE tree by hand now.",
		hit = "Hit ONE enemy with your weapon now.",
		plant = "Plant ONE sapling by hand now.",
	}
	local KEYWORDS = {
		Log = { "log" },
		Sapling = { "sapling" },
		Scrap = { "scrap", "bolt", "sheet", "radio", "fan", "tyre", "tire", "washing", "engine", "metal", "gear", "ufo", "cable" },
		Fuel = { "coal", "fuel", "oil", "barrel", "canister" },
		Food = { "carrot", "meat", "steak", "berry", "apple", "mushroom", "pumpkin", "cake", "stew", "morsel" },
		Tools = { "axe", "saw", "spear", "sword", "katana", "revolver", "rifle", "shotgun", "armor", "bandage", "medkit" },
	}
	local ov = OverlapParams.new()
	local statusLabel, logPara

	local function has(o, key)
		return key ~= "" and string.find(string.lower(o.Name), string.lower(key), 1, true) ~= nil
	end
	local function getTool()
		local ch = LP.Character
		return ch and ch:FindFirstChildOfClass("Tool")
	end
	local function pivotPos(m)
		if m:IsA("Model") then return m:GetPivot().Position end
		return m.Position
	end

	-- log ------------------------------------------------------------
	local function logline(s)
		table.insert(LOG, s)
		if #LOG > 120 then table.remove(LOG, 1) end
		dirty = true
	end
	local uiAcc = 0
	connect(RunService.Heartbeat, function(dt)
		uiAcc = uiAcc + dt
		if uiAcc < 0.4 or not dirty or not logPara then return end
		uiAcc, dirty = 0, false
		local from = math.max(1, #LOG - 13)
		local lines = {}
		for i = from, #LOG do table.insert(lines, LOG[i]) end
		pcall(function() logPara:Set({ Title = "Log (last " .. #lines .. " lines)", Content = table.concat(lines, "\n") }) end)
	end)

	local function fmtArg(a)
		local t = typeof(a)
		if t == "Instance" then
			local s = a:GetFullName()
			if #s > 46 then s = ".." .. s:sub(-45) end
			return s .. "<" .. a.ClassName .. ">"
		elseif t == "string" then return '"' .. a:sub(1, 24) .. '"'
		elseif t == "number" then return (a % 1 == 0) and tostring(a) or string.format("%.2f", a)
		elseif t == "Vector3" then return string.format("V(%.0f,%.0f,%.0f)", a.X, a.Y, a.Z)
		elseif t == "CFrame" then return string.format("CF(%.0f,%.0f,%.0f)", a.X, a.Y, a.Z)
		elseif t == "table" then return "{table}"
		end
		return tostring(a)
	end

	-- target finders -------------------------------------------------
	local function isTree(o) return o:IsA("Model") and has(o, keys.tree) end
	local function isChest(o) return o:IsA("Model") and has(o, keys.chest) end
	local function isSapling(o) return o:IsA("Model") and has(o, "sapling") end
	local function isEnemy(o)
		if not o:IsA("Model") or o == LP.Character then return false end
		local h = o:FindFirstChildOfClass("Humanoid")
		if not h or h.Health <= 0 then return false end
		return Players:GetPlayerFromCharacter(o) == nil
	end
	local function ancestorMatching(inst, pred)
		local o, n = inst, 0
		while o and o ~= workspace and n < 10 do
			if pred(o) then return o end
			o, n = o.Parent, n + 1
		end
		return nil
	end
	local function partsAround(range)
		local r = hrp()
		if not r then return {} end
		ov.FilterType = Enum.RaycastFilterType.Exclude
		ov.FilterDescendantsInstances = { LP.Character }
		local ok, parts = pcall(function() return workspace:GetPartBoundsInRadius(r.Position, range, ov) end)
		return ok and parts or {}
	end
	local function nearby(range, pred, limit)
		local r = hrp()
		if not r then return {} end
		local seen, out = {}, {}
		for _, p in ipairs(partsAround(range)) do
			local m = ancestorMatching(p, pred)
			if m and not seen[m] then
				seen[m] = true
				table.insert(out, m)
			end
		end
		local o = r.Position
		table.sort(out, function(a, b) return (pivotPos(a) - o).Magnitude < (pivotPos(b) - o).Magnitude end)
		while #out > limit do table.remove(out) end
		return out
	end
	local function topItem(part)
		local o = part
		while o.Parent and o.Parent ~= workspace and o.Parent:IsA("Model") do o = o.Parent end
		return o
	end
	local function nearbyItems(range, kw, limit)
		local r = hrp()
		if not r then return {} end
		local seen, out = {}, {}
		for _, p in ipairs(partsAround(range)) do
			local top = topItem(p)
			if not seen[top] then
				seen[top] = true
				local skip = false
				if top:IsA("Model") then
					if top:FindFirstChildOfClass("Humanoid") then skip = true end
					if not skip and top:GetExtentsSize().Magnitude > 25 then skip = true end
					if not skip and isTree(top) then skip = true end
				end
				if not skip then
					for _, k in ipairs(kw) do
						if has(top, k) then
							table.insert(out, top)
							break
						end
					end
				end
			end
		end
		local o = r.Position
		table.sort(out, function(a, b) return (pivotPos(a) - o).Magnitude < (pivotPos(b) - o).Magnitude end)
		while #out > limit do table.remove(out) end
		return out
	end

	-- learning / replaying remotes ----------------------------------
	local function buildTemplate(kind, remote, method, args)
		local slots, found = {}, false
		for i = 1, args.n do
			local a = args[i]
			if kind == "plant" then
				if typeof(a) == "Instance" and not slots[i] then
					local m = ancestorMatching(a, isSapling)
					if m then
						slots[i] = { role = "target", orig = a, model = m }
						found = true
					end
				elseif typeof(a) == "Vector3" or typeof(a) == "CFrame" then
					slots[i] = { role = "pos", orig = a }
				end
			elseif typeof(a) == "Instance" and not found then
				local pred = (kind == "chop") and isTree or isEnemy
				local m = ancestorMatching(a, pred)
				if m then
					slots[i] = { role = "target", orig = a, model = m }
					found = true
				end
			end
		end
		if not found then return nil end
		return { remote = remote, method = method, args = args, slots = slots }
	end

	local function resolveTarget(slot, nm)
		if slot.orig == slot.model then return nm end
		local p = nm:FindFirstChild(slot.orig.Name, true)
		if p then return p end
		return nm.PrimaryPart or nm:FindFirstChildWhichIsA("BasePart", true) or nm
	end

	local function replay(kind, target, pos)
		local t = TEMPLATES[kind]
		if not t or not t.remote.Parent then return false end
		local args = {}
		for i = 1, t.args.n do args[i] = t.args[i] end
		for i, slot in pairs(t.slots) do
			if slot.role == "target" and target then
				args[i] = resolveTarget(slot, target)
			elseif slot.role == "pos" and pos then
				if typeof(slot.orig) == "CFrame" then
					args[i] = CFrame.new(pos) * (slot.orig - slot.orig.Position)
				else
					args[i] = pos
				end
			end
		end
		replaying = replaying + 1
		local ok = pcall(function()
			if t.method == "FireServer" then t.remote:FireServer(table.unpack(args, 1, t.args.n))
			else t.remote:InvokeServer(table.unpack(args, 1, t.args.n)) end
		end)
		replaying = replaying - 1
		return ok
	end

	local function refreshStatus()
		local parts = {}
		for k, name in pairs(TEACH) do
			local mark = TEMPLATES[k] and "learned" or (learnKind == k and "waiting..." or "not learned")
			table.insert(parts, name .. ": " .. mark)
		end
		table.sort(parts)
		if statusLabel then pcall(function() statusLabel:Set(table.concat(parts, "  |  ")) end) end
	end

	local lastLine = ""
	local function onRemote(remote, method, args)
		pcall(function()
			if logOn then
				local parts = {}
				for i = 1, math.min(args.n, 6) do parts[i] = fmtArg(args[i]) end
				local line = remote.Name .. ":" .. (method == "FireServer" and "Fire" or "Invoke") .. "(" .. table.concat(parts, ", ") .. ")"
				if line ~= lastLine then
					lastLine = line
					logline(line)
				end
			end
			if learnKind then
				local t = buildTemplate(learnKind, remote, method, args)
				if t then
					local k = learnKind
					TEMPLATES[k] = t
					learnKind = nil
					logline("LEARNED " .. k .. " = " .. remote.Name)
					refreshStatus()
					setUIVisible(true)
					notify("Learned " .. TEACH[k], "Using remote: " .. remote.Name .. ". You can turn the feature on now.", 5, true)
				end
			end
		end)
	end

	local function installHook()
		if hooked then return true end
		if not (hookmetamethod and getnamecallmethod) then return false end
		local ok = pcall(function()
			local old
			local wrap = newcclosure or function(f) return f end
			old = hookmetamethod(game, "__namecall", wrap(function(self, ...)
				if not dead and replaying == 0 then
					local m = getnamecallmethod()
					if (m == "FireServer" or m == "InvokeServer") and typeof(self) == "Instance" then
						task.defer(onRemote, self, m, table.pack(...))
					end
				end
				return old(self, ...)
			end))
		end)
		hooked = ok
		return ok
	end

	local function teach(kind)
		if learnKind == kind then
			learnKind = nil
			refreshStatus()
			setUIVisible(true)
			return
		end
		if not installHook() then
			notify("Can't learn", "Your executor doesn't support hookmetamethod, so remotes can't be captured.", 6, true)
			return
		end
		TEMPLATES[kind] = nil
		learnKind = kind
		refreshStatus()
		notify("Teaching: " .. TEACH[kind], HINT[kind] .. " Menu hides for 30s.", 6, true)
		setUIVisible(false)
		task.delay(30, function()
			if learnKind == kind then
				learnKind = nil
				refreshStatus()
				setUIVisible(true)
				notify("Teaching timed out", "Nothing captured. Try again.", 4, true)
			end
		end)
	end
	local function need(kind)
		if not TEMPLATES[kind] and learnKind ~= kind then teach(kind) end
	end

	-- bring / drag helpers ------------------------------------------
	local dragStart, dragStop, dragSearched = nil, nil, false
	local function findDrag()
		if dragSearched then return end
		dragSearched = true
		for _, d in ipairs(RS:GetDescendants()) do
			if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
				local n = d.Name:lower()
				if n:find("startdrag", 1, true) then dragStart = d
				elseif n:find("stopdrag", 1, true) then dragStop = d end
			end
		end
	end
	local function rfire(rem, ...)
		if rem:IsA("RemoteEvent") then rem:FireServer(...) else rem:InvokeServer(...) end
	end
	local function moveItem(item, cf)
		task.spawn(function()
			findDrag()
			if dragStart then pcall(rfire, dragStart, item) end
			pcall(function()
				if item:IsA("Model") then item:PivotTo(cf) else item.CFrame = cf end
			end)
			if dragStop then pcall(rfire, dragStop, item) end
		end)
	end

	-- fast chest (hold-to-open prompts) -----------------------------
	local promptOrig, promptConn = {}, nil
	local function fixPrompt(p)
		if not p:IsA("ProximityPrompt") or promptOrig[p] ~= nil then return end
		local at = string.lower(p.ActionText or "")
		local isC = ancestorMatching(p, isChest) ~= nil or at:find("chest", 1, true) ~= nil or at:find("open", 1, true) ~= nil
		if isC and p.HoldDuration > 0 then
			promptOrig[p] = p.HoldDuration
			p.HoldDuration = 0
		end
	end
	local function chestPrompts(on)
		F.fastChest = on
		if promptConn then promptConn:Disconnect() promptConn = nil end
		if on then
			promptConn = workspace.DescendantAdded:Connect(function(d) if F.fastChest then fixPrompt(d) end end)
			task.spawn(function()
				local n = 0
				for _, d in ipairs(workspace:GetDescendants()) do
					if not F.fastChest then return end
					fixPrompt(d)
					n = n + 1
					if n % 800 == 0 then task.wait() end
				end
			end)
		else
			for p, v in pairs(promptOrig) do if p.Parent then p.HoldDuration = v end end
			promptOrig = {}
		end
	end

	-- campfire ------------------------------------------------------
	local fireCache
	local function findFire()
		if fireCache and fireCache.Parent then return fireCache end
		for _, d in ipairs(workspace:GetDescendants()) do
			if d:IsA("Model") or d:IsA("BasePart") then
				local n = string.lower(d.Name)
				if string.find(n, "campfire", 1, true) or n == "mainfire" or n == "main fire" then
					fireCache = d
					return d
				end
			end
		end
		return nil
	end

	-- main loop -----------------------------------------------------
	local acc = { chop = 0, hit = 0, plant = 0, bring = 0, prompt = 0 }
	local plantIdx = 0
	connect(RunService.Heartbeat, function(dt)
		-- Auto Tree Break
		if F.autoTree then
			acc.chop = acc.chop + dt
			if acc.chop >= 0.35 then
				acc.chop = 0
				local tool = getTool()
				if tool and (has(tool, "axe") or has(tool, "saw")) then
					local list = nearby(S.treeRange, isTree, 3)
					if #list > 0 then
						if TEMPLATES.chop then
							for _, m in ipairs(list) do task.spawn(replay, "chop", m) end
						else
							pcall(function() tool:Activate() end)
						end
					end
				end
			end
		else acc.chop = 0 end

		-- Kill Aura
		if F.killAura then
			acc.hit = acc.hit + dt
			if acc.hit >= 0.25 then
				acc.hit = 0
				if getTool() then
					local list = nearby(S.auraRange, isEnemy, 3)
					if #list > 0 then
						if TEMPLATES.hit then
							for _, m in ipairs(list) do task.spawn(replay, "hit", m) end
						else
							pcall(function() getTool():Activate() end)
						end
					end
				end
			end
		else acc.hit = 0 end

		-- Bring Items
		if F.bring then
			acc.bring = acc.bring + dt
			if acc.bring >= 0.6 then
				acc.bring = 0
				local r = hrp()
				if r then
					local kw
					if S.bringType == "All" then
						kw = {}
						for _, list in pairs(KEYWORDS) do for _, k in ipairs(list) do table.insert(kw, k) end end
					elseif S.bringType == "Custom" then
						kw = { keys.custom }
					else
						kw = KEYWORDS[S.bringType] or { "log" }
					end
					if not (S.bringType == "Custom" and keys.custom == "") then
						for _, item in ipairs(nearbyItems(200, kw, 10)) do
							if (pivotPos(item) - r.Position).Magnitude > 8 then
								local spot = r.Position + r.CFrame.LookVector * 5 + Vector3.new(math.random(-2, 2), 3, math.random(-2, 2))
								moveItem(item, CFrame.new(spot))
							end
						end
					end
				end
			end
		else acc.bring = 0 end

		-- Auto Sapling Plant
		if F.autoSapling then
			acc.plant = acc.plant + dt
			if acc.plant >= 2 and TEMPLATES.plant then
				acc.plant = 0
				task.spawn(function()
					local fire, r = findFire(), hrp()
					if not (fire and r) then return end
					local fpos = pivotPos(fire)
					local s
					for _, it in ipairs(nearbyItems(150, { "sapling" }, 12)) do
						if (pivotPos(it) - fpos).Magnitude > 30 then s = it break end
					end
					if not s then return end
					plantIdx = plantIdx + 1
					local ang = plantIdx * 0.9
					local rad = 9 + (plantIdx % 3) * 3
					local base = fpos + Vector3.new(math.cos(ang) * rad, 0, math.sin(ang) * rad)
					local rp = RaycastParams.new()
					rp.FilterType = Enum.RaycastFilterType.Exclude
					rp.FilterDescendantsInstances = { LP.Character, s }
					local hit = workspace:Raycast(base + Vector3.new(0, 40, 0), Vector3.new(0, -80, 0), rp)
					local pos = hit and hit.Position or base
					moveItem(s, CFrame.new(pos + Vector3.new(0, 2, 0)))
					task.wait(0.4)
					replay("plant", s, pos)
				end)
			end
		else acc.plant = 0 end

		-- keep chest prompts instant
		if F.fastChest then
			acc.prompt = acc.prompt + dt
			if acc.prompt >= 1 then
				acc.prompt = 0
				for p in pairs(promptOrig) do
					if p.Parent and p.HoldDuration > 0 then p.HoldDuration = 0 end
				end
			end
		end
	end)

	-- scan ----------------------------------------------------------
	local function scan()
		local r = hrp()
		if not r then return notify("Scan", "No character yet", 3, true) end
		task.spawn(function()
			logline("--- SCAN (40 studs) ---")
			local tool = getTool()
			logline("Equipped: " .. (tool and tool.Name or "nothing"))
			local counts, list, prompts = {}, {}, {}
			for _, p in ipairs(partsAround(40)) do
				local top = topItem(p)
				local key = top.Name .. " [" .. (top.Parent and top.Parent.Name or "?") .. "]"
				if top:IsA("Model") and top:FindFirstChildOfClass("Humanoid") then key = key .. " (humanoid)" end
				if not counts[key] then
					counts[key] = 0
					table.insert(list, key)
				end
				counts[key] = counts[key] + 1
				local pr = p:FindFirstChildOfClass("ProximityPrompt") or (p.Parent and p.Parent:FindFirstChildOfClass("ProximityPrompt"))
				if pr then
					local at = (pr.ActionText ~= "" and pr.ActionText or "?")
					prompts[at .. " on " .. top.Name] = pr.HoldDuration
				end
			end
			table.sort(list, function(a, b) return counts[a] > counts[b] end)
			for i = 1, math.min(#list, 25) do logline(list[i] .. " x" .. counts[list[i]]) end
			for k, hd in pairs(prompts) do logline("Prompt: " .. k .. " hold=" .. hd) end
			local names, seen = {}, {}
			for _, d in ipairs(RS:GetDescendants()) do
				if (d:IsA("RemoteEvent") or d:IsA("RemoteFunction")) and not seen[d.Name] then
					seen[d.Name] = true
					table.insert(names, d.Name)
				end
			end
			table.sort(names)
			local line = ""
			for _, nme in ipairs(names) do
				if #line + #nme > 60 then
					logline("R: " .. line)
					line = ""
				end
				line = line .. nme .. ", "
			end
			if line ~= "" then logline("R: " .. line) end
			logline("--- END SCAN ---")
		end)
	end

	table.insert(cleanups, function()
		dead = true
		learnKind = nil
		chestPrompts(false)
		F.autoTree, F.killAura, F.bring, F.autoSapling = false, false, false, false
	end)

	-- UI -------------------------------------------------------------
	TabN99:CreateSection("How to use")
	TabN99:CreateParagraph({ Title = "One-time setup", Content =
		"1) Press a Teach button below.\n2) The menu hides. Do that action ONCE by hand in the game.\n3) It says Learned. Turn the feature on.\nAxe must be equipped for Tree Break, any weapon for Kill Aura." })
	statusLabel = TabN99:CreateLabel("Chop: not learned  |  Attack: not learned  |  Plant: not learned")
	TabN99:CreateButton({ Name = "Teach: Chop a tree", Callback = function() teach("chop") end })
	TabN99:CreateButton({ Name = "Teach: Attack an enemy", Callback = function() teach("hit") end })
	TabN99:CreateButton({ Name = "Teach: Plant a sapling", Callback = function() teach("plant") end })
	TabN99:CreateButton({ Name = "Forget everything learned", Callback = function()
		TEMPLATES = {}
		learnKind = nil
		refreshStatus()
	end })

	TabN99:CreateSection("Gathering")
	toggle(TabN99, "Auto Tree Break", nil, function(v)
		F.autoTree = v
		if v then need("chop") end
	end)
	slider(TabN99, "Tree Range", "N99TreeRange", 5, 80, S.treeRange, function(v) S.treeRange = v end, " studs")
	toggle(TabN99, "Auto Sapling Plant", nil, function(v)
		F.autoSapling = v
		if v then need("plant") end
	end)
	toggle(TabN99, "Bring Items", "N99Bring", function(v) F.bring = v end)
	TabN99:CreateDropdown({ Name = "Bring type", Options = { "Log", "Sapling", "Scrap", "Fuel", "Food", "Tools", "Custom", "All" },
		CurrentOption = { "Log" }, MultipleOptions = false, Flag = "N99BringType", Callback = function(o) S.bringType = pick(o) or "Log" end })

	TabN99:CreateSection("Combat")
	toggle(TabN99, "Kill Aura", nil, function(v)
		F.killAura = v
		if v then need("hit") end
	end)
	slider(TabN99, "Kill Aura Range", "N99AuraRange", 5, 100, S.auraRange, function(v) S.auraRange = v end, " studs")

	TabN99:CreateSection("Utility")
	toggle(TabN99, "Fast Chest Open", "N99Chest", chestPrompts)

	TabN99:CreateSection("Name filters (if something isn't detected)")
	TabN99:CreateInput({ Name = "Tree name contains", PlaceholderText = "tree", RemoveTextAfterFocusLost = false, Callback = function(t)
		t = (t or ""):match("^%s*(.-)%s*$")
		keys.tree = t ~= "" and t or KDEF.tree
	end })
	TabN99:CreateInput({ Name = "Chest name contains", PlaceholderText = "chest", RemoveTextAfterFocusLost = false, Callback = function(t)
		t = (t or ""):match("^%s*(.-)%s*$")
		keys.chest = t ~= "" and t or KDEF.chest
	end })
	TabN99:CreateInput({ Name = "Custom bring keyword", PlaceholderText = "e.g. bolt", RemoveTextAfterFocusLost = false, Callback = function(t)
		keys.custom = (t or ""):match("^%s*(.-)%s*$")
	end })

	TabN99:CreateSection("Debug (send me this if something fails)")
	TabN99:CreateToggle({ Name = "Remote Logger", CurrentValue = false, Callback = function(v)
		logOn = v
		if v and not installHook() then notify("Remote Logger", "Executor can't hook remotes", 5, true) end
	end })
	TabN99:CreateButton({ Name = "Scan nearby (names + remotes)", Callback = scan })
	TabN99:CreateButton({ Name = "Copy log to clipboard", Callback = function()
		local c = setclipboard or toclipboard
		if c then
			pcall(c, table.concat(LOG, "\n"))
			notify("Log", "Copied. Paste it in the chat.", 3, true)
		else
			notify("Log", "Clipboard not supported. Screenshot the log instead.", 4, true)
		end
	end })
	TabN99:CreateButton({ Name = "Clear log", Callback = function() LOG = {} dirty = true end })
	logPara = TabN99:CreateParagraph({ Title = "Log", Content = "(turn on Remote Logger or press Scan)" })
end

---------------------------------------------------------------------
-- SETTINGS TAB + chat commands
---------------------------------------------------------------------
TabSet:CreateSection("Behavior")
toggle(TabSet, "Notifications", "Notify", function(v) S.notify = v end)
do
	local ALIAS = {
		fly = "flight", flight = "flight", noclip = "noclip", infjump = "infinite jump", ij = "infinite jump",
		ws = "walkspeed", walkspeed = "walkspeed", speed = "walkspeed", jp = "jump power", jump = "jump power",
		nograv = "no gravity", spin = "spin", sit = "sit", afk = "anti-afk", esp = "esp", fps = "fps counter",
		fullbright = "fullbright", fb = "fullbright", freecam = "freecam", fpsboost = "fps boost",
		flingguard = "fling guard", fg = "fling guard", wc = "wall climb", stats = "stats overlay",
		hide = "hide players", plat = "platform", sprint = "sprint boost", xray = "x-ray",
		noclipcam = "noclip camera", infcam = "infinity camera", tree = "auto tree break", aura = "kill aura",
		bring = "bring items", chest = "fast chest open", sapling = "auto sapling plant",
	}
	local NUM = { flight = "flight speed", walkspeed = "walk speed value", ["jump power"] = "jump power value", spin = "spin speed" }
	local lastChat, lastChatT = "", 0

	local function runCommand(text)
		local words = {}
		for w in text:gmatch("%S+") do table.insert(words, w) end
		if #words == 0 then return nil end
		local cmd = words[1]:lower()
		local rest = table.concat(words, " ", 2)
		if cmd == "stop" or cmd == "off" then
			local a = (words[2] or ""):lower()
			if a == "all" then
				for _, t in pairs(TG) do pcall(function() t:Set(false) end) end
				return "Stopped everything"
			end
			local name = ALIAS[a]
			if name and TG[name] then
				TG[name]:Set(false)
				return name .. " OFF"
			end
			return "Unknown command: " .. a
		end
		if cmd == "tp" then
			local p = findPlayer(rest)
			local r = hrp()
			local tr = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if not (r and tr) then return "No player found" end
			r.CFrame = tr.CFrame * CFrame.new(0, 0, 4)
			return "Teleported to " .. p.DisplayName
		end
		if cmd == "reset" then ctl.forceReset() return "Reset" end
		if cmd == "rejoin" then ctl.rejoin() return "Rejoining..." end
		if cmd == "hop" then ctl.hop() return "Hopping..." end
		if cmd == "dash" then ctl.dash() return "Dash" end
		local num = tonumber(words[2])
		if cmd == "fov" then
			if not num then return "Usage: fov <number>" end
			if SL["fov"] then SL["fov"]:Set(num) end
			return "FOV " .. num
		end
		local name = ALIAS[cmd]
		if name and TG[name] then
			if num and NUM[name] and SL[NUM[name]] then SL[NUM[name]]:Set(num) end
			TG[name]:Set(true)
			return name .. " ON"
		end
		return "Unknown command"
	end
	local function onChat(text)
		if not F.chatCmd or type(text) ~= "string" or text:sub(1, 1) ~= ";" then return end
		if text == lastChat and os.clock() - lastChatT < 0.4 then return end
		lastChat, lastChatT = text, os.clock()
		local ok, msg = pcall(runCommand, text:sub(2))
		if ok and msg then notify("Command", msg, 3, true) end
	end
	connect(LP.Chatted, onChat)
	pcall(function()
		local TCS = game:GetService("TextChatService")
		connect(TCS.MessageReceived, function(m)
			if m.TextSource and m.TextSource.UserId == LP.UserId then onChat(m.Text) end
		end)
	end)
	toggle(TabSet, "Chat Commands (;fly  ;ws 50  ;stop all)", "ChatCmd", function(v) F.chatCmd = v end)
end

TabSet:CreateSection("Window")
TabSet:CreateParagraph({ Title = "Tips", Content = "Press K to hide/show the menu (PC). Your settings save automatically." })
TabSet:CreateButton({ Name = "Close Vision X completely", Callback = function()
	if env.VisionXClose then env.VisionXClose() end
end })

---------------------------------------------------------------------
-- Shutdown + load saved config
---------------------------------------------------------------------
local closed = false
env.VisionXClose = function()
	if closed then return end
	closed = true
	for _, f in ipairs(cleanups) do pcall(f) end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	pcall(function() Rayfield:Destroy() end)
	env.VisionXClose = nil
end

pcall(function() Rayfield:LoadConfiguration() end)
notify("Vision X " .. VERSION, "Loaded. Go to the 99 Nights tab for the new features.", 4, true)
warn("[Vision X] " .. VERSION .. " loaded (Rayfield)")
