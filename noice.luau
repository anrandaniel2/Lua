local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local VirtualUser = select(2, pcall(function() return game:GetService("VirtualUser") end))
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait(0.1)
	LocalPlayer = Players.LocalPlayer
end

local G = {}

--===========================  HELPERS  ===========================--
function G.hui()
	local ok, h = pcall(function() return gethui and gethui() end)
	if ok and h then return h end
end
function G.getChar()
	local c = LocalPlayer.Character
	if c and c.Parent then return c end
end
function G.getHRP()
	local c = G.getChar()
	return c and c:FindFirstChild("HumanoidRootPart")
end
function G.getHum()
	local c = G.getChar()
	return c and c:FindFirstChildOfClass("Humanoid")
end
function G.notify(t, c, i)
	pcall(function() G.WindUI:Notify({ Title = t, Content = c, Icon = i or "bell", Duration = 4 }) end)
end
function G.markTp()
	_G.__BananaTpFlag = true
	task.delay(0.4, function() _G.__BananaTpFlag = false end)
end
function G.rootOf(m)
	if not m then return nil end
	local ok, r = pcall(function()
		return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Root") or m.PrimaryPart
	end)
	if ok then return r end
end
function G.findDesc(root, name, class)
	if not root then return nil end
	for _, d in ipairs(root:GetDescendants()) do
		if d.Name == name and (not class or d:IsA(class)) then return d end
	end
end

--===========================  STATE  ===========================--
G.ws, G.jp = 16, 50
G.walkOv, G.jumpOv = false, false
G.inv = false
G.noclip, G.byp, G.infJump = false, false, false
G.full, G.nofog, G.noeff = false, false, false
G.antiPeel = false
G.antiVoid = true
G.autoKill, G.autoPeel, G.coinFarm = false, false, false
G.autoEsc, G.cakeAura, G.autoTake = false, false, false
G.farmOn = false
G.role = "Auto"
G.noCd = false
G.solveCake, G.solveValve, G.solvePic = false, false, false
G.retreat = 200
G.State = { AntiEat = false, Radius = 25 }
G.Cfg = {
	Ghost = true, Radius = 30, Margin = 55, Kill = true, KillRange = 900,
	KillInterval = 0.25, Peel = true, CoinsWhileGhosted = true, SkipNearPuzzles = true,
}
G.Refs = {}
G.KillSel = {}
G.NoclipSaved = setmetatable({}, { __mode = "k" })
G.Bananas = { list = {} }
G.Farm = {
	phase = "tasks", idle = 0, trapFlip = false, nextKill = 0, holding = false,
	holdSince = 0, current = nil, fail = {}, latch = nil, lastGrab = 0,
}
G.CoinSkip, G.CoinTries, G.Trapped = {}, {}, {}
G.Void = { y = nil, cd = 0, arm = 0 }
G.Stash = {
	active = false, building = false, conn = nil, origin = nil, height = nil, floor = nil,
	ghost = nil, ghostHum = nil, ghostHRP = nil, tracks = {}, linger = nil, restY = nil,
	lastImpulse = 0, jumpPending = false, jumpPendingAt = 0, groundMode = false,
	ghostY = nil, playerDip = false, cam = nil,
}
G.Avoid = { nextEnter = 0, fails = 0 }
G.VERT = 60
G.OFF = 3
G.GJUMP = 45
G.GREF = 0.25
G.GPROBE = 12
G.holdAt, G.holdVal = 0, false
G.COLORS = {
	Players = Color3.fromRGB(0, 90, 255),
	Banana = Color3.fromRGB(255, 0, 0),
	Traps = Color3.fromRGB(255, 140, 0),
	Coins = Color3.fromRGB(255, 230, 0),
	Puzzles = Color3.fromRGB(255, 70, 110),
}
G.ESP = { Players = false, Banana = false, Traps = false, Coins = false, Puzzles = false }
G.ORDER = { "Banana", "Players", "Puzzles", "Traps", "Coins" }
G.Range = 400
G.tracked = {}
G.live = 0
G.serial = 0
G.memo = {}
G.pickers = {}
G.probe = RaycastParams.new()
G.probe.FilterType = Enum.RaycastFilterType.Exclude
G.dangerAt, G.dangerM, G.dangerD = 0, nil, nil
G.doneAt, G.doneVal = 0, false
G.taskAt, G.taskCache = 0, {}
G.boxAt, G.boxVal = 0, nil
G.roundAt, G.roundVal = 0, false
G.CONFIG_DIR = "BananaEats"
G.SENS = 0.0032
G.Cam = { on = false, yaw = 0, pitch = 0, dist = 13, focus = nil, conn = nil }
G.touchStarts, G.touchGuis = {}, {}
G.camBlocked, G.MenuGui = false, nil
G.Stash.cam = G.Cam

--===========================  ESP  ===========================--
function G.paintHL(hl, color)
	pcall(function()
		hl.FillColor = color
		hl.FillTransparency = 0.65
		hl.OutlineColor = color
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Enabled = true
	end)
end

function G.dropVisuals(d)
	if d.hls then
		for _, hl in ipairs(d.hls) do pcall(function() hl:Destroy() end) end
		d.hls = nil
	end
	if d.tag then pcall(function() d.tag:Destroy() end) d.tag = nil d.label = nil d.text = nil end
end

function G.one(list, part, color)
	local hl = Instance.new("Highlight")
	hl.Name = "BananaEatsESP"
	hl.Adornee = part
	hl.Parent = part
	G.paintHL(hl, color)
	list[#list + 1] = hl
end

function G.buildHL(inst, color, mode)
	local list = {}
	if mode == "parts" then
		if inst:IsA("BasePart") then
			G.one(list, inst, color)
		elseif inst:IsA("Model") then
			local n = 0
			for _, part in ipairs(inst:GetDescendants()) do
				if part:IsA("BasePart") and part.Transparency < 0.98 then
					G.one(list, part, color)
					n += 1
					if n >= 24 then break end
				end
			end
			if n == 0 then
				local r = G.rootOf(inst)
				if r then G.one(list, r, color) end
			end
		end
	elseif inst:IsA("BasePart") or inst:IsA("Model") then
		G.one(list, inst, color)
	end
	return list
end

function G.evict(prio)
	local key, victim, vp
	for k, v in pairs(G.tracked) do
		local p = v.prio or 0
		if p <= prio and (not vp or p < vp or (p == vp and v.at < victim.at)) then
			key, victim, vp = k, v, p
		end
	end
	if not key then return false end
	G.tracked[key] = nil
	G.live -= 1
	G.dropVisuals(victim)
	return true
end

function G.billboardPart(inst)
	if inst:IsA("BasePart") then return inst end
	if inst:IsA("Model") then
		if inst.PrimaryPart then return inst.PrimaryPart end
		return inst:FindFirstChildWhichIsA("BasePart", true)
	end
end

pcall(function() LocalPlayer.NameDisplayDistance = 0 end)

function G.labelText(d, inst, hp)
	local t = (d and d.name) or (inst and inst.Name) or "?"
	if hp then t = t .. " " .. hp end
	return t
end

function G.attachTag(inst, d)
	local part = G.billboardPart(inst)
	if not part then return end
	local h = inst:FindFirstChildOfClass("Humanoid")
	if h and Players:GetPlayerFromCharacter(inst) then
		if d.dispDist == nil then d.dispDist = h.DisplayDistanceType end
		pcall(function() h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end)
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "BananaEatsTag"
	bb.Adornee = part
	bb.Size = UDim2.fromOffset(190, 36)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 10000
	local text = Instance.new("TextLabel")
	text.Name = "Label"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = G.labelText(d, inst, nil)
	text.TextColor3 = d.color
	text.TextStrokeColor3 = Color3.new(0, 0, 0)
	text.TextStrokeTransparency = 0.15
	text.TextSize = 14
	text.Font = Enum.Font.GothamBold
	text.Parent = bb
	bb.Parent = inst
	d.tag = bb
	d.label = text
	d.text = text.Text
end

function G.clearOne(inst)
	local d = G.tracked[inst]
	if not d then return end
	G.tracked[inst] = nil
	G.live -= 1
	if d.dispDist then
		local h = inst:FindFirstChildOfClass("Humanoid")
		if h then pcall(function() h.DisplayDistanceType = d.dispDist end) end
	end
	G.dropVisuals(d)
end

function G.clearAllESP()
	for inst, d in pairs(G.tracked) do
		G.dropVisuals(d)
		G.tracked[inst] = nil
	end
	G.live = 0
end

function G.addESP(inst, color, display, prio, wantsLabel, mode)
	if not inst or not inst.Parent then return end
	prio = prio or 50
	mode = mode or "model"
	local d = G.tracked[inst]
	if d then
		if prio >= (d.prio or 0) then
			if d.color ~= color then
				d.color = color
				if d.hls then
					for _, hl in ipairs(d.hls) do G.paintHL(hl, color) end
				end
				if d.label then pcall(function() d.label.TextColor3 = color end) end
			end
			d.prio = prio
		end
		if display then
			d.name = display
			if d.label then pcall(function() d.label.Text = G.labelText(d, inst, nil) end) end
		end
		if d.mode ~= mode then
			G.dropVisuals(d)
			d.mode = mode
		end
		if not d.hls or #d.hls == 0 then d.hls = G.buildHL(inst, d.color, mode) end
		if wantsLabel and not d.tag then G.attachTag(inst, d) end
		if not d.root or not d.root.Parent then d.root = G.rootOf(inst) end
		return
	end
	local hls = G.buildHL(inst, color, mode)
	if #hls == 0 then return end
	if G.live >= 100 and not G.evict(prio) then
		for _, hl in ipairs(hls) do pcall(function() hl:Destroy() end) end
		return
	end
	G.serial += 1
	local data = { color = color, name = display, prio = prio, at = G.serial, root = G.rootOf(inst), mode = mode, hls = hls }
	G.tracked[inst] = data
	G.live += 1
	if wantsLabel then G.attachTag(inst, data) end
end

function G.refreshESP()
	for inst, d in pairs(G.tracked) do
		if not inst.Parent then
			G.dropVisuals(d)
			G.tracked[inst] = nil
		else
			local alive = false
			if d.hls then
				for _, hl in ipairs(d.hls) do
					if hl.Parent then
						alive = true
						break
					end
				end
			end
			if not alive then d.hls = G.buildHL(inst, d.color, d.mode) end
		end
	end
	local n = 0
	for _ in pairs(G.tracked) do n += 1 end
	G.live = n
end

--===========================  KILL PICKERS  ===========================--
function G.killNames()
	local o = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then table.insert(o, p.Name) end
	end
	table.sort(o)
	return o
end
function G.killSelected()
	local o = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and G.KillSel[p.UserId] ~= false then table.insert(o, p.Name) end
	end
	return o
end
function G.isKillTarget(plr) return G.KillSel[plr.UserId] ~= false end
function G.refreshKillPickers()
	local n, s = G.killNames(), G.killSelected()
	for _, p in ipairs(G.pickers) do
		if p.dd then
			pcall(function()
				p.dd._syncing = true
				p.dd:Refresh(n)
				p.dd:Set(p.multi and s or (s[1] or "All players"))
				p.dd._syncing = false
			end)
		end
	end
end
function G.applyKill(list)
	local set = {}
	for _, x in ipairs(list or {}) do set[x] = true end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then G.KillSel[p.UserId] = set[p.Name] and true or false end
	end
	G.refreshKillPickers()
end
function G.makeKillPicker(section, note)
	local dd, multi = nil, true
	local ok = pcall(function()
		dd = section:Dropdown({
			Title = "Kill Targets", Desc = note, Values = G.killNames(), Value = G.killSelected(),
			Multi = true, AllowNone = true,
			Callback = function(sel)
				if dd and dd._syncing then return end
				if type(sel) == "string" then sel = { sel } end
				if type(sel) == "table" then G.applyKill(sel) end
			end,
		})
	end)
	if not ok or not dd then
		multi = false
		local list = { "All players" }
		for _, n in ipairs(G.killNames()) do table.insert(list, n) end
		pcall(function()
			dd = section:Dropdown({
				Title = "Kill Target", Desc = note, Values = list,
				Value = "All players", AllowNone = false,
				Callback = function(sel)
					if dd and dd._syncing then return end
					if sel == "All players" then
						for _, p in ipairs(Players:GetPlayers()) do
							if p ~= LocalPlayer then G.KillSel[p.UserId] = nil end
						end
						G.refreshKillPickers()
					elseif type(sel) == "string" then
						G.applyKill({ sel })
					end
				end,
			})
		end)
	end
	if not dd then return nil end
	local rec = { dd = dd, multi = multi }
	table.insert(G.pickers, rec)
	return rec
end

--===========================  ROUND / ROLE  ===========================--
function G.mapBox()
	if tick() - G.boxAt < 2 then return G.boxVal end
	G.boxAt = tick()
	local gk = Workspace:FindFirstChild("GameKeeper")
	local map = gk and gk:FindFirstChild("Map")
	if not map then
		G.boxVal = nil
		return nil
	end
	local lo, hi, n
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") then
			local p, s = d.Position, d.Size * 0.5
			local a = p - s
			local b = p + s
			lo = lo and Vector3.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y), math.min(lo.Z, a.Z)) or a
			hi = hi and Vector3.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y), math.max(hi.Z, b.Z)) or b
			n = (n or 0) + 1
			if n >= 900 then break end
		end
	end
	G.boxVal = lo and { lo = lo, hi = hi } or nil
	return G.boxVal
end

function G.inRound()
	if tick() - G.roundAt < 0.4 then return G.roundVal end
	G.roundAt = tick()
	local v = false
	local gk = Workspace:FindFirstChild("GameKeeper")
	local pz = gk and gk:FindFirstChild("Puzzles")
	if pz and #pz:GetChildren() > 0 then
		v = true
		local box = G.mapBox()
		local hrp = G.getHRP()
		if box and hrp then
			local p = G.Stash.active and G.Stash.origin and Vector3.new(hrp.Position.X, G.Stash.origin.Y, hrp.Position.Z)
				or hrp.Position
			v = p.X >= box.lo.X - 80 and p.X <= box.hi.X + 80
				and p.Y >= box.lo.Y - 140 and p.Y <= box.hi.Y + 140
				and p.Z >= box.lo.Z - 80 and p.Z <= box.hi.Z + 80
		end
	end
	G.roundVal = v
	return v
end

function G.roleName()
	if G.role == "Banana" then return "banana" end
	if G.role == "Runner" then return "runner" end
	if not G.inRound() then return nil end
	local c = G.getChar()
	if not c then return nil end
	local h = c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return nil end
	if c:FindFirstChild("Banana") then return "banana" end
	for _, k in ipairs({ "Role", "role", "Class", "Type" }) do
		local v = c:GetAttribute(k)
		if type(v) == "string" and string.find(string.lower(v), "banana", 1, true) then return "banana" end
	end
	local t = LocalPlayer.Team
	if t and string.find(string.lower(t.Name), "banana", 1, true) then return "banana" end
	return "runner"
end

function G.isBanana() return G.roleName() == "banana" end
function G.isRunner() return G.roleName() == "runner" end

--===========================  BANANAS  ===========================--
function G.bananaName(n)
	local s = string.lower(n)
	if not string.find(s, "banana", 1, true) then return false end
	if string.find(s, "peel", 1, true) or string.find(s, "sign", 1, true) then return false end
	return s ~= "bananaghost" and s ~= "bananastashfloor"
end
function G.aliveRoot(m)
	local h = m:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then return nil end
	return G.rootOf(m)
end
G.bananaAt, G.bananaCache = 0, {}
function G.scanBananas()
	local out, seen = {}, {}
	local function consider(v)
		if seen[v] then return end
		seen[v] = true
		if v:IsA("Model") and G.bananaName(v.Name) and G.aliveRoot(v) then table.insert(out, v) end
	end
	local function walk(root, depth)
		if depth > 5 or not root then return end
		for _, v in ipairs(root:GetChildren()) do
			if v:IsA("Model") then
				consider(v)
				if not v:FindFirstChildOfClass("Humanoid") then walk(v, depth + 1) end
			elseif v:IsA("Folder") and v.Name ~= "Map" then
				walk(v, depth + 1)
			end
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer then
			local c = p.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if h and h.Health > 0 and c:FindFirstChild("HumanoidRootPart") then
				local teamed = p.Team and string.find(string.lower(p.Team.Name), "banana", 1, true)
				if teamed or c:FindFirstChild("Banana") then table.insert(out, c) end
			end
		end
	end
	walk(Workspace, 0)
	local gk = Workspace:FindFirstChild("GameKeeper")
	if gk then walk(gk, 0) end
	return out
end
function G.findBananas()
	if tick() - G.bananaAt < 0.3 then return G.bananaCache end
	G.bananaAt = tick()
	local o = {}
	for _, m in ipairs(G.scanBananas()) do
		if m.Parent and G.aliveRoot(m) then table.insert(o, m) end
	end
	G.bananaCache = o
	return o
end
function G.findBanana()
	local hrp = G.getHRP()
	local best, bestD
	for _, m in ipairs(G.findBananas()) do
		local h = G.rootOf(m)
		if h then
			if not hrp then return m end
			local d = (h.Position - hrp.Position).Magnitude
			if not bestD or d < bestD then best, bestD = m, d end
		end
	end
	return best
end
function G.findNearestPlayer(range, filter)
	local hrp = G.getHRP()
	if not hrp then return nil end
	local best, bestH, bestD
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and p.Character and (not filter or filter(p)) then
			local h = p.Character:FindFirstChildOfClass("Humanoid")
			local r = p.Character:FindFirstChild("HumanoidRootPart")
			if h and r and h.Health > 0 then
				local d = (r.Position - hrp.Position).Magnitude
				if (not range or d <= range) and (not bestD or d < bestD) then
					best, bestH, bestD = p.Character, r, d
				end
			end
		end
	end
	return best, bestH, bestD
end
function G.isUs(m)
	if not m then return true end
	local c = G.getChar()
	return (c and m == c) or (G.Stash.ghost and m == G.Stash.ghost)
end
function G.bananaNear(pos, margin)
	if not pos then return false, math.huge end
	local best = math.huge
	for _, m in ipairs(G.findBananas()) do
		if not G.isUs(m) then
			local h = G.rootOf(m)
			if h then
				local d = (h.Position - pos).Magnitude
				if d < best then best = d end
			end
		end
	end
	return best <= (margin or G.State.Radius), best
end
function G.bananaClosing(pos, margin)
	local near, dist = G.bananaNear(pos, margin)
	if near then return true, dist end
	for _, m in ipairs(G.findBananas()) do
		if not G.isUs(m) then
			local h = G.rootOf(m)
			if h then
				local vel = h.AssemblyLinearVelocity
				local flat = Vector3.new(vel.X, 0, vel.Z)
				local d = (h.Position - pos).Magnitude
				if flat.Magnitude > 6 and d < margin * 2 then
					local to = Vector3.new(pos.X - h.Position.X, 0, pos.Z - h.Position.Z)
					if to.Magnitude > 0.1 and flat.Unit:Dot(to.Unit) > 0.75 then return true, d end
				end
			end
		end
	end
	return false, dist
end

--===========================  MOVEMENT  ===========================--
function G.setNoclip(on)
	local c = G.getChar()
	if on then
		if not c then return end
		for _, p in ipairs(c:GetDescendants()) do
			if p:IsA("BasePart") then
				if G.NoclipSaved[p] == nil then G.NoclipSaved[p] = p.CanCollide end
				p.CanCollide = false
			end
		end
	else
		for p, s in pairs(G.NoclipSaved) do
			if p.Parent then pcall(function() p.CanCollide = s end) end
		end
		G.NoclipSaved = setmetatable({}, { __mode = "k" })
	end
end

function G.clampSafe(pos, radius)
	if not pos then return nil end
	radius = radius or G.State.Radius
	local p = Vector3.new(pos.X, pos.Y, pos.Z)
	if radius <= 0 then return p end
	for _ = 1, 3 do
		local moved = false
		for _, m in ipairs(G.findBananas()) do
			local r = G.rootOf(m)
			if r then
				local flat = Vector3.new(p.X - r.Position.X, 0, p.Z - r.Position.Z)
				local d = flat.Magnitude
				if math.abs(p.Y - r.Position.Y) <= G.VERT and d < radius then
					local dir = d < 0.1 and Vector3.new(0, 0, 1) or flat.Unit
					p = Vector3.new(r.Position.X + dir.X * radius, p.Y, r.Position.Z + dir.Z * radius)
					moved = true
				end
			end
		end
		if not moved then break end
	end
	return p
end

function G.tpSafe(pos, radius)
	local hrp = G.getHRP()
	if not hrp or not pos then return false end
	local dest = Vector3.new(pos.X, pos.Y, pos.Z)
	local threatened = radius ~= 0 and G.isRunner()
		and G.bananaClosing(dest, radius or G.State.Radius)
	if threatened and not G.Stash.active then
		G.Avoid.nextEnter = 0
		G.stashEnter()
		if not G.Stash.active or not G.Stash.ghost or not G.Stash.ghost.Parent then
			G.notify("Teleport blocked", "Could not create Anti Eat refuge", "warning")
			return false
		end
	end
	G.markTp()
	if G.Stash.active and not G.Stash.building and not G.Stash.playerDip then
		local upY = G.Stash.restY or (G.Stash.height and (G.Stash.height + G.OFF))
		if not upY then return false end
		hrp.CFrame = CFrame.new(dest.X, upY, dest.Z)
		hrp.AssemblyLinearVelocity = Vector3.zero
		G.Stash.ghostY = dest.Y
		G.Stash.groundMode = true
		local g = G.Stash.ghost
		if g and g.Parent then
			pcall(function() g:PivotTo(CFrame.new(dest)) end)
		end
	else
		hrp.CFrame = CFrame.new(dest)
		hrp.AssemblyLinearVelocity = Vector3.zero
		G.Stash.ghostY = dest.Y
	end
	return true
end

function G.clickCD(cd, arg)
	if not cd then return false end
	local ok = pcall(function() fireclickdetector(cd, arg or 0, "mouseclick") end)
	if not ok then ok = pcall(function() fireclickdetector(cd) end) end
	return ok
end

function G.firePrompt(prompt)
	if not prompt then return false end
	local old = prompt.MaxActivationDistance
	pcall(function() prompt.MaxActivationDistance = 1000000 end)
	local ok = pcall(function()
		prompt:InputHoldBegin()
		task.wait(math.max(prompt.HoldDuration or 0, 0.05) + 0.1)
		prompt:InputHoldEnd()
	end)
	task.wait(0.02)
	pcall(function() prompt.MaxActivationDistance = old end)
	return ok
end

function G.touch(part)
	if not part or not part.Parent then return false end
	local hrp = G.getHRP()
	local suspended = G.Stash.active and not G.Stash.building and not G.Stash.playerDip
		and G.Stash.groundMode
	local ghost = suspended and G.Stash.ghostHRP
	local actor = hrp
	if suspended then
		actor = ghost and ghost.Parent and ghost or nil
		local upY = G.Stash.restY or (G.Stash.height and (G.Stash.height + G.OFF))
		if not actor or not hrp or not upY or hrp.Position.Y < upY - 1 then return false end
	end
	if not actor then return false end
	return pcall(function()
		firetouchinterest(actor, part, 0)
		task.wait(0.05)
		firetouchinterest(actor, part, 1)
	end)
end

function G.aimAt(pos)
	local cam = Workspace.CurrentCamera
	if not cam or not pos then return end
	pcall(function() cam.CFrame = CFrame.lookAt(pos + Vector3.new(0, 7, 7), pos) end)
end

function G.tapAtPart(part)
	local cam = Workspace.CurrentCamera
	if not part or not part.Parent or not cam or not G.getHRP() or not VirtualUser then return false end
	G.aimAt(part.Position)
	task.wait(0.05)
	local ok, pos = pcall(function() return cam:WorldToViewportPoint(part.Position) end)
	if not ok or not pos or pos.Z <= 0 then return false end
	local v = Vector2.new(pos.X, pos.Y)
	return pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:Button1Down(v, cam.CFrame)
		task.wait(0.06)
		VirtualUser:Button1Up(v, cam.CFrame)
	end)
end

function G.tapPart(part)
	if not part or not part.Parent then return false end
	local did = false
	local prompt = part:FindFirstChildWhichIsA("ProximityPrompt")
	if prompt then
		G.firePrompt(prompt)
		did = true
	end
	local cd = part:FindFirstChildOfClass("ClickDetector")
	if cd then
		G.clickCD(cd, 0)
		did = true
	end
	if not did then
		local host = part.Parent
		if host and host:IsA("Model") then
			for _, d in ipairs(host:GetDescendants()) do
				local hcd = d:FindFirstChildOfClass("ClickDetector")
				if hcd then
					G.clickCD(hcd, 0)
					did = true
				end
				local hp = d:FindFirstChildWhichIsA("ProximityPrompt")
				if hp then
					G.firePrompt(hp)
					did = true
				end
			end
		end
	end
	if UserInputService.TouchEnabled and G.tapAtPart(part) then did = true end
	if not did then
		G.touch(part)
		task.wait(0.05)
		G.touch(part)
	end
	return did
end

function G.safeSpot(part, ref, dist)
	if not part or not part.Parent then return nil end
	local dirs = {
		Vector3.new(0, 0, 1), Vector3.new(0, 0, -1),
		Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0),
	}
	if ref and ref:IsA("BasePart") then
		table.insert(dirs, 1, ref.CFrame.LookVector)
		table.insert(dirs, 2, -ref.CFrame.LookVector)
		table.insert(dirs, 3, ref.CFrame.RightVector)
		table.insert(dirs, 4, -ref.CFrame.RightVector)
	end
	local filter = {}
	local function exclude(inst)
		if inst then table.insert(filter, inst) end
	end
	exclude(G.getChar())
	exclude(G.Stash.ghost)
	exclude(part)
	exclude(ref)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = filter
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = filter
	overlap.RespectCanQuery = true
	local reach = math.max(dist or 6, 2)
	local rad = G.State.Radius
	local threatened = G.isRunner() and G.bananaClosing(part.Position, rad)
	local extent = math.max(part.Size.X, part.Size.Z) * 0.5
	local origin = part.Position + Vector3.new(0, part.Size.Y * 0.5 + 1.5, 0)
	local offsets = { math.min(3, reach), math.min(6, reach) }
	if threatened and rad > 0 then table.insert(offsets, math.max(rad + 2, extent + 2)) end
	for _, offset in ipairs(offsets) do
		for _, d in ipairs(dirs) do
			if d.Magnitude > 0.05 then
				local dir = d.Unit
				local flat = Vector3.new(dir.X, 0, dir.Z)
				if flat.Magnitude > 0.05 then
					dir = flat.Unit
					local candidate = part.Position + dir * (offset + extent) + Vector3.new(0, 3, 0)
					local floorHit = Workspace:Raycast(candidate, Vector3.new(0, -8, 0), params)
					if floorHit and floorHit.Instance.CanCollide then
						candidate = Vector3.new(candidate.X, floorHit.Position.Y + 3, candidate.Z)
						if threatened and G.bananaClosing(candidate, rad) then continue end
						local blocked = Workspace:GetPartBoundsInBox(CFrame.new(candidate), Vector3.new(2.2, 4.5, 2.2), overlap)
						local travel = candidate - origin
						if #blocked == 0 and travel.Magnitude <= reach + 4
							and not Workspace:Raycast(origin, travel, params) then
							return candidate
						end
					end
				end
			end
		end
	end
	return nil
end

--===========================  LOOKUPS  ===========================--
function G.hit(k, ttl)
	local m = G.memo[k]
	if m and tick() - m.at < ttl then return m.val end
end
function G.put(k, v)
	G.memo[k] = { at = tick(), val = v }
	return v
end
function G.puzzleFolder()
	local gk = Workspace:FindFirstChild("GameKeeper")
	return gk and gk:FindFirstChild("Puzzles")
end
function G.getPuzzleByName(n)
	local f = G.puzzleFolder()
	if not f then return nil end
	return f:FindFirstChild(n)
end
function G.getPuzzlesByName(n)
	local o = {}
	local f = G.puzzleFolder()
	if not f then return o end
	for _, v in ipairs(f:GetChildren()) do
		if v.Name == n then table.insert(o, v) end
	end
	return o
end
function G.getCakePuzzleRoot()
	local p = G.getPuzzleByName("CakePuzzle")
	local r = p and p:FindFirstChild("Root")
	if r and r:IsA("BasePart") then return r end
end
function G.cakePuzzleModel()
	return G.getPuzzleByName("CakePuzzle")
end

function G.getCakeTargets(fresh)
	if not fresh then
		local c = G.hit("cake", 0.6)
		if c then return c end
	end
	local o = {}
	local gk = Workspace:FindFirstChild("GameKeeper")
	local map = gk and gk:FindFirstChild("Map")
	local items = map and map:FindFirstChild("Items")
	if not items then return G.put("cake", o) end
	for _, v in ipairs(items:GetChildren()) do
		local n = string.lower(v.Name)
		if n:find("cake", 1, true) or n:find("slice", 1, true) then
			local part = G.findDesc(v, "Root", "BasePart")
				or (v:IsA("BasePart") and v)
				or v:FindFirstChildWhichIsA("BasePart", true)
			if part then table.insert(o, { root = part, holder = v }) end
		end
	end
	return G.put("cake", o)
end
function G.getValveTargets(p)
	local o = {}
	local b = p and p:FindFirstChild("Buttons")
	if not b then return o end
	for _, v in ipairs(b:GetChildren()) do
		local cd = v:FindFirstChildOfClass("ClickDetector")
		if v:IsA("BasePart") and cd then table.insert(o, { part = v, cd = cd }) end
	end
	return o
end
function G.isValveDone(p)
	local c = p and p:FindFirstChild("Completed")
	return (c and c.Value) and true or false
end
function G.isPictureDone(p)
	local b = p and p:FindFirstChild("Buttons")
	if not b then return false end
	local any = false
	for _, v in ipairs(b:GetChildren()) do
		local i = v:FindFirstChild("RotationIndex")
		if i then
			any = true
			if i.Value ~= 1 then return false end
		end
	end
	return any
end
function G.getComboSolution(p)
	local key = p and p:FindFirstChild("CombinationKey")
	local b = key and key:FindFirstChild("Buttons")
	if not b then return nil end
	local function lbl(i)
		local btn = b:FindFirstChild("Button" .. i)
		local holder = btn and btn:FindFirstChild("ButtonLabel")
		local l = holder and holder:FindFirstChild("Label")
		return l and l.Text
	end
	local a, x, y = lbl(1), lbl(2), lbl(3)
	if not a or not x or not y then return nil end
	return a .. x .. y, { tonumber(a), tonumber(x), tonumber(y) }
end
function G.isComboDone(p)
	local _, digits = G.getComboSolution(p)
	if not digits then return false end
	local b = p:FindFirstChild("Buttons")
	if not b then return false end
	for i = 1, #digits do
		local btn = b:FindFirstChild("Button" .. i)
		local idx = btn and btn:FindFirstChild("ComboIndex")
		if not idx or idx.Value ~= digits[i] then return false end
	end
	return true
end
function G.isSlimeNear(pos, range)
	if not pos then return false end
	local c = G.hit("slime", 0.35)
	if c then
		for _, p in ipairs(c) do
			if (p - pos).Magnitude <= (range or 30) then return true end
		end
		return false
	end
	local gk = Workspace:FindFirstChild("GameKeeper")
	local map = gk and gk:FindFirstChild("Map")
	if not map then return false end
	local spots = {}
	for _, v in ipairs(map:GetDescendants()) do
		if v.Name == "Slime" and v:IsA("BasePart") and v.CanTouch and v.Transparency < 0.95 then
			table.insert(spots, v.Position)
		end
	end
	G.put("slime", spots)
	for _, p in ipairs(spots) do
		if (p - pos).Magnitude <= (range or 30) then return true end
	end
	return false
end
function G.isToken(part)
	if not part or not part.Parent or not part:IsA("BasePart") then return false end
	if part.Transparency >= 0.98 or part.CanTouch == false then return false end
	local c = G.getChar()
	if c and part:IsDescendantOf(c) then return false end
	local n = string.lower(part.Name)
	if not (n == "token" or n:find("coin", 1, true) or n:find("cash", 1, true) or n == "money") then return false end
	if part:FindFirstChildOfClass("ClickDetector") then return true end
	if part:FindFirstChildOfClass("TouchTransmitter") then return true end
	return part.CanTouch
end
function G.getCollectibles()
	local c = G.hit("coins", 0.6)
	if c then return c end
	local o, seen = {}, {}
	local function add(v)
		if v and not seen[v] and G.isToken(v) then
			seen[v] = true
			table.insert(o, v)
		end
	end
	local gk = Workspace:FindFirstChild("GameKeeper")
	local map = gk and gk:FindFirstChild("Map")
	if map then
		for _, n in ipairs({ "Tokens", "Items", "Coins" }) do
			local f = map:FindFirstChild(n)
			if f then
				for _, v in ipairs(f:GetDescendants()) do add(v) end
			end
		end
	end
	return G.put("coins", o)
end
function G.scanTraps()
	local c = G.hit("traps", 0.5)
	if c then return c end
	local o, seen = {}, {}
	local function addModel(m)
		if not m or seen[m] then return end
		seen[m] = true
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 0.98 then table.insert(o, d) end
		end
	end
	local gk = Workspace:FindFirstChild("GameKeeper")
	local map = gk and gk:FindFirstChild("Map")
	if map then
		local peels = map:FindFirstChild("Peels")
		if peels then
			for _, p in ipairs(peels:GetChildren()) do addModel(p) end
		end
	end
	return G.put("traps", o)
end

--===========================  ESP SOURCES  ===========================--
function G.findSkinModel(Container)
	if not Container then return nil end
	if Container:IsA("Model") or Container:IsA("BasePart") then return Container end
	for _, Object in ipairs(Container:GetDescendants()) do
		if Object:IsA("Model") then return Object end
	end
	return Container:FindFirstChildWhichIsA("BasePart", true)
end

function G.addDesired(Desired, Object, Color, DisplayName, Prio, Mode)
	if Object and Object.Parent and (Object:IsA("Model") or Object:IsA("BasePart")) then
		Prio = Prio or 50
		Desired[Object] = {
			Color = Color,
			Name = DisplayName or Object.Name,
			Prio = Prio,
			Label = Prio >= 60,
			Mode = Mode or "model",
		}
	end
end

function G.addChildrenRecursively(Desired, Container, Color, Prefix, Prio)
	if not Container then return end
	for _, Object in ipairs(Container:GetChildren()) do
		if Object:IsA("Model") or Object:IsA("BasePart") then
			G.addDesired(Desired, Object, Color, Prefix .. Object.Name, Prio, "model")
		else
			G.addChildrenRecursively(Desired, Object, Color, Prefix, Prio)
		end
	end
end

function G.runESP()
	local any = G.ESP.Players or G.ESP.Banana or G.ESP.Puzzles or G.ESP.Traps or G.ESP.Coins
	if not any then
		if G.live > 0 then G.clearAllESP() end
		return
	end
	local hrp = G.getHRP()
	local Desired = {}
	local bananaPlayers = {}
	local bf = Workspace:FindFirstChild("GameBananas")
	if bf then
		for _, pf in ipairs(bf:GetChildren()) do bananaPlayers[pf.Name] = true end
	end
	if G.ESP.Players then
		for _, Player in ipairs(Players:GetPlayers()) do
			if Player ~= LocalPlayer and Player.Character and Player.Character.Parent then
				if bananaPlayers[Player.Name] and G.ESP.Banana then
					G.addDesired(Desired, Player.Character, G.COLORS.Banana, Player.DisplayName .. " (BANANA)", 110, "parts")
				else
					G.addDesired(Desired, Player.Character, G.COLORS.Players, Player.DisplayName, 100, "model")
				end
			end
		end
	end
	if G.ESP.Banana then
		if bf then
			for _, pf in ipairs(bf:GetChildren()) do
				if pf.Name ~= LocalPlayer.Name then
					G.addDesired(Desired, G.findSkinModel(pf), G.COLORS.Banana, pf.Name .. " (BANANA)", 110, "parts")
				end
			end
		end
		local bot = Workspace:FindFirstChild("gamebanana")
		if bot then G.addDesired(Desired, G.findSkinModel(bot), G.COLORS.Banana, "BANANA BOT", 110, "parts") end
	end
	local Keeper = Workspace:FindFirstChild("GameKeeper")
	if Keeper and G.ESP.Puzzles then
		local Puzzles = Keeper:FindFirstChild("Puzzles")
		if Puzzles then
			for _, Puzzle in ipairs(Puzzles:GetChildren()) do
				local Target
				if Puzzle.Name == "CakePuzzle" and (Puzzle:IsA("Model") or Puzzle:IsA("BasePart")) then
					Target = Puzzle
				else
					Target = G.findSkinModel(Puzzle)
				end
				G.addDesired(Desired, Target, G.COLORS.Puzzles, Puzzle.Name, 60, "model")
			end
		end
		local Map = Keeper:FindFirstChild("Map")
		local Items = Map and Map:FindFirstChild("Items")
		if Items then G.addChildrenRecursively(Desired, Items, G.COLORS.Puzzles, "Cake: ", 60) end
	end
	if Keeper and G.ESP.Traps then
		local Map = Keeper:FindFirstChild("Map")
		local Peels = Map and Map:FindFirstChild("Peels")
		if Peels then
			for _, v in ipairs(Peels:GetChildren()) do
				G.addDesired(Desired, v, G.COLORS.Traps, "Peel", 40, "parts")
			end
		end
	end
	if G.ESP.Coins and hrp then
		local list = G.getCollectibles()
		local sorted = {}
		for _, c in ipairs(list) do
			if c.Parent then table.insert(sorted, c) end
		end
		table.sort(sorted, function(a, b)
			return (a.Position - hrp.Position).Magnitude < (b.Position - hrp.Position).Magnitude
		end)
		for i = 1, math.min(#sorted, 12) do
			G.addDesired(Desired, sorted[i], G.COLORS.Coins, "Coin", 20, "model")
		end
	end
	if hrp then
		for Object, Data in pairs(Desired) do
			if Data.Prio <= 60 then
				local p = Object:IsA("BasePart") and Object.Position or G.rootOf(Object) and G.rootOf(Object).Position
				if p and (p - hrp.Position).Magnitude > G.Range then Desired[Object] = nil end
			end
		end
	end
	for inst in pairs(G.tracked) do
		if not inst.Parent or not Desired[inst] then G.clearOne(inst) end
	end
	for inst, Data in pairs(Desired) do
		G.addESP(inst, Data.Color, Data.Name, Data.Prio, Data.Label, Data.Mode)
	end
	G.refreshESP()
end

--===========================  STASH  ===========================--
function G.groundRef()
	local hrp = G.getHRP()
	if not hrp then return nil end
	if G.Stash.active and G.Stash.origin then
		return Vector3.new(hrp.Position.X, G.Stash.origin.Y, hrp.Position.Z)
	end
	return hrp.Position
end

function G.findDanger()
	if tick() - G.dangerAt < 0.12 then return G.dangerM, G.dangerD end
	G.dangerAt = tick()
	local ref = G.groundRef()
	if not ref then return nil end
	local best, bestD
	for _, m in ipairs(G.findBananas()) do
		if not G.isUs(m) then
			local h = G.rootOf(m)
			if h then
				local d = Vector3.new(ref.X - h.Position.X, 0, ref.Z - h.Position.Z).Magnitude
				if math.abs(ref.Y - h.Position.Y) <= G.VERT and (not bestD or d < bestD) then
					best, bestD = m, d
				end
			end
		end
	end
	G.dangerM, G.dangerD = best, bestD
	return best, bestD
end

function G.dipStart()
	if not G.Stash.active or G.Stash.building then return false end
	G.Stash.groundMode = true
	return true
end
function G.dipEnd(was)
	if was then G.Stash.groundMode = false end
end

function G.prepPart(p)
	pcall(function() p.Massless = false end)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

function G.restPose(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			pcall(function() d.Transform = CFrame.new() end)
		elseif d:IsA("AnimationConstraint") then
			pcall(function() d.IsKinematic = true end)
		end
	end
end

function G.grounded()
	local g = G.Stash.ghostHRP
	if not g or not g.Parent then return false end
	G.probe.FilterDescendantsInstances = G.Stash.ghost and { G.Stash.ghost } or {}
	return Workspace:Raycast(g.Position, Vector3.new(0, -G.GPROBE, 0), G.probe) ~= nil
end

function G.syncAnim(real, ghost)
	local ra = real:FindFirstChildOfClass("Animator")
	if not ra then return end
	local ga = ghost:FindFirstChildOfClass("Animator")
	if not ga then
		ga = Instance.new("Animator")
		ga.Parent = ghost
	end
	local active = {}
	for _, t in ipairs(ra:GetPlayingAnimationTracks()) do
		local id = t.Animation and t.Animation.AnimationId
		if id and id ~= "" then
			active[id] = true
			local gt = G.Stash.tracks[id]
			if not gt then
				local ok, loaded = pcall(function()
					local a = Instance.new("Animation")
					a.Name = "BEAnim"
					a.AnimationId = id
					a.Parent = ghost
					return ga:LoadAnimation(a)
				end)
				if ok and loaded then
					gt = loaded
					G.Stash.tracks[id] = gt
					pcall(function() gt.Priority = t.Priority end)
					pcall(function() gt.Looped = t.Looped end)
					pcall(function() gt:Play(0, 1, t.Speed) end)
				end
			end
			if gt then
				pcall(function() gt:AdjustSpeed(t.Speed) end)
				pcall(function()
					if not gt.IsPlaying then gt:Play(0, 1, t.Speed) end
				end)
			end
		end
	end
	for id, gt in pairs(G.Stash.tracks) do
		if not active[id] and gt.IsPlaying then pcall(function() gt:Stop(0.15) end) end
	end
end

function G.makeAvatar()
	local c = G.getChar()
	if c then
		local prev = c.Archivable
		c.Archivable = true
		local ok, clone = pcall(function() return c:Clone() end)
		c.Archivable = prev
		if ok and clone and clone:FindFirstChild("HumanoidRootPart") and clone:FindFirstChildOfClass("Humanoid") then
			return clone
		end
	end
	local ok2, m = pcall(function() return Players:CreateHumanoidModelFromUserId(LocalPlayer.UserId) end)
	if ok2 and m and m:FindFirstChild("HumanoidRootPart") then return m end
end

function G.destroyGhost()
	if G.Stash.ghost then pcall(function() G.Stash.ghost:Destroy() end) end
	G.Stash.ghost, G.Stash.ghostHum, G.Stash.ghostHRP = nil, nil, nil
	G.Stash.tracks = {}
	G.Stash.ghostY = nil
	G.Stash.groundMode = false
	G.Stash.playerDip = false
end

function G.buildGhost()
	if not G.Stash.origin then return nil end
	local ghost = G.makeAvatar()
	local parts, subject
	if not ghost then
		ghost = Instance.new("Model")
		parts = {}
		local base = G.Stash.origin
		local function mk(n, size, off)
			local p = Instance.new("Part")
			p.Name = n
			p.Size = size
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Color = Color3.fromRGB(240, 205, 70)
			p.CFrame = CFrame.new(base + off)
			p.Parent = ghost
			table.insert(parts, p)
			return p
		end
		local torso = mk("Torso", Vector3.new(2, 2, 1), Vector3.zero)
		mk("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0))
		for _, p in ipairs(parts) do
			if p ~= torso then
				local w = Instance.new("WeldConstraint")
				w.Part0 = torso
				w.Part1 = p
				w.Parent = torso
			end
		end
		torso.CanCollide = true
		ghost.PrimaryPart = torso
		subject = torso
	else
		ghost.Name = "BananaGhost"
		parts = {}
		for _, d in ipairs(ghost:GetDescendants()) do
			if d:IsA("BasePart") then
				G.prepPart(d)
				table.insert(parts, d)
			elseif d:IsA("LocalScript") or d:IsA("Script") or d:IsA("BillboardGui") then
				d:Destroy()
			end
		end
		local h = ghost:FindFirstChildOfClass("Humanoid")
		if h then
			h.WalkSpeed = 0
			h.AutoRotate = false
			h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			subject = h
		end
		G.restPose(ghost)
		local r = ghost:FindFirstChild("HumanoidRootPart")
		if r then
			r.CanCollide = true
			ghost.PrimaryPart = r
		end
		subject = subject or ghost.PrimaryPart
	end
	if not subject or #parts == 0 then
		ghost:Destroy()
		return nil
	end
	ghost.Parent = Workspace
	ghost:PivotTo(CFrame.new(G.Stash.origin.X, G.Stash.origin.Y + G.OFF, G.Stash.origin.Z))
	G.Stash.ghost = ghost
	G.Stash.ghostHum = ghost:FindFirstChildOfClass("Humanoid")
	G.Stash.ghostHRP = ghost.PrimaryPart
	G.Stash.lastImpulse = 0
	G.Stash.jumpPending = false
	G.Stash.groundMode = false
	G.Stash.playerDip = false
	G.Stash.ghostY = nil
	return subject
end

--===========================  FREECAM  ===========================--
function G.guiAt(pos)
	if not G.MenuGui or not G.MenuGui.Parent then return false end
	local ok, objs = pcall(function() return G.MenuGui:GetGuiObjectsAtPosition(pos.X, pos.Y) end)
	if not ok or not objs then return false end
	for _, o in ipairs(objs) do
		if o.Visible and o.AbsoluteSize.X > 4 and o.AbsoluteSize.Y > 4 then return true end
	end
	return false
end

function G.camInput(input)
	if not G.Cam.on then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if G.camBlocked then return end
		G.Cam.yaw -= input.Delta.X * G.SENS
		G.Cam.pitch = math.clamp(G.Cam.pitch - input.Delta.Y * G.SENS, math.rad(-82), math.rad(82))
	elseif input.UserInputType == Enum.UserInputType.Touch then
		if G.touchGuis[input] then return end
		local origin = G.touchStarts[input] or input.Position
		local cam = Workspace.CurrentCamera
		if cam and origin.X > cam.ViewportSize.X * 0.5 then
			G.Cam.yaw -= input.Delta.X * G.SENS * 1.8
			G.Cam.pitch = math.clamp(G.Cam.pitch - input.Delta.Y * G.SENS * 1.8, math.rad(-82), math.rad(82))
		end
	end
end

function G.camApply(dt)
	if not G.Cam.on then return end
	local cam = Workspace.CurrentCamera
	local target = G.Stash.ghostHRP
	if not cam or not target or not target.Parent then return end
	cam.CameraType = Enum.CameraType.Scriptable
	local focus = target.Position + Vector3.new(0, 2, 0)
	G.Cam.focus = G.Cam.focus and G.Cam.focus:Lerp(focus, math.clamp(dt * 14, 0, 1)) or focus
	cam.CFrame = CFrame.new(G.Cam.focus) * CFrame.fromEulerAnglesYXZ(G.Cam.pitch, G.Cam.yaw, 0) * CFrame.new(0, 0, G.Cam.dist)
end

function G.startCamRig()
	if G.Cam.on then return end
	local cam = Workspace.CurrentCamera
	local hrp = G.getHRP()
	if not cam or not hrp then return end
	local rel = hrp.CFrame:ToObjectSpace(cam.CFrame)
	local look = rel.LookVector
	G.Cam.yaw = math.atan2(-look.X, -look.Z)
	G.Cam.pitch = math.clamp(math.asin(math.clamp(look.Y, -1, 1)), math.rad(-82), math.rad(82))
	local d = rel.Position.Magnitude
	if d < 3 or d > 60 then d = 12 end
	G.Cam.dist = math.clamp(d, 5, 60)
	G.Cam.focus = hrp.Position + Vector3.new(0, 2, 0)
	G.Cam.on = true
	cam.CameraType = Enum.CameraType.Scriptable
	G.Cam.conn = UserInputService.InputChanged:Connect(G.camInput)
	pcall(function()
		RunService:BindToRenderStep("BananaCam", Enum.RenderPriority.Camera.Value + 2, G.camApply)
	end)
end

function G.stopCamRig()
	if not G.Cam.on then return end
	G.Cam.on = false
	G.touchStarts, G.touchGuis = {}, {}
	G.camBlocked = false
	pcall(function() RunService:UnbindFromRenderStep("BananaCam") end)
	if G.Cam.conn then
		G.Cam.conn:Disconnect()
		G.Cam.conn = nil
	end
	G.Cam.focus = nil
end

UserInputService.TouchStarted:Connect(function(t, processed)
	if not G.Cam.on then return end
	G.touchStarts[t] = t.Position
	G.touchGuis[t] = processed or false
end)
UserInputService.TouchEnded:Connect(function(t)
	G.touchStarts[t] = nil
	G.touchGuis[t] = nil
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not G.Cam.on then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		G.camBlocked = processed or G.guiAt(input.Position)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then G.camBlocked = false end
end)

function G.stashExit()
	if not G.Stash.active then
		G.Stash.building = false
		G.stopCamRig()
		G.destroyGhost()
		return
	end
	G.Stash.active = false
	if G.Stash.conn then
		G.Stash.conn:Disconnect()
		G.Stash.conn = nil
	end
	local hum = G.getHum()
	local hrp = G.getHRP()
	local landed = hrp and G.Stash.ghostHRP and G.Stash.ghostHRP.Parent
	local look = CFrame.fromEulerAnglesYXZ(G.Cam.pitch, G.Cam.yaw, 0).LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
	flat = flat.Unit
	if landed then
		local land = G.clampSafe(G.Stash.ghostHRP.Position)
		if land then hrp.CFrame = CFrame.lookAt(land, land + flat) end
	end
	G.stopCamRig()
	local cam = Workspace.CurrentCamera
	if cam and hum then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = hum
	end
	if G.Stash.floor then pcall(function() G.Stash.floor:Destroy() end) G.Stash.floor = nil end
	G.destroyGhost()
	if hum then
		hum.WalkSpeed = G.walkOv and G.ws or 16
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
	end
	G.Stash.origin, G.Stash.height, G.Stash.linger, G.Stash.restY = nil, nil, nil, nil
	G.Stash.jumpPending, G.Stash.groundMode = false, false
end

function G.stashEnter()
	if G.Stash.active or G.Stash.building then return end
	local hrp = G.getHRP()
	if not hrp then return end
	local hum = G.getHum()
	G.Stash.building = true
	local startPos = hrp.Position
	local ok, err = pcall(function()
		G.Stash.origin = hrp.Position
		G.Stash.height = G.Stash.origin.Y + G.retreat
		G.Stash.linger, G.Stash.restY = nil, nil
		G.Stash.lastImpulse, G.Stash.jumpPending, G.Stash.groundMode = 0, false, false
		G.Stash.ghostY, G.Stash.playerDip = nil, false
		G.startCamRig()
		local rot = hrp.CFrame.Rotation
		local floor = Instance.new("Part")
		floor.Name = "BananaStashFloor"
		floor.Size = Vector3.new(9000, 1, 9000)
		floor.Anchored = true
		floor.CanCollide = true
		floor.CanTouch = false
		floor.Transparency = 1
		floor.CFrame = CFrame.new(G.Stash.origin.X, G.Stash.height - 0.5, G.Stash.origin.Z)
		floor.Parent = Workspace
		G.Stash.floor = floor
		if G.noclip or G.byp then G.setNoclip(false) end
		hrp.CFrame = CFrame.new(G.Stash.origin.X, G.Stash.height + G.OFF, G.Stash.origin.Z) * rot
		if hum then
			hum.WalkSpeed = G.walkOv and G.ws or 16
			hum.UseJumpPower = true
			hum.JumpPower = G.jumpOv and G.jp or 50
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Running) end)
		end
		G.Stash.active = true
		if not G.buildGhost() then error("ghost build failed") end
		G.Stash.conn = RunService.RenderStepped:Connect(function()
			if not G.Stash.active then return end
			local h = G.getHRP()
			local hh = G.getHum()
			if not h or not G.Stash.origin then return end
			if not G.Stash.restY and hh and hh.FloorMaterial ~= Enum.Material.Air
				and math.abs(h.AssemblyLinearVelocity.Y) < 2 then
				G.Stash.restY = h.Position.Y
			end
			local pos = h.Position
			local baseY = G.Stash.restY or (G.Stash.height + G.OFF)
			if G.Stash.floor then G.Stash.floor.CFrame = CFrame.new(pos.X, G.Stash.height - 0.5, pos.Z) end
			if not G.Stash.playerDip and pos.Y < baseY - 1 then
				h.CFrame = CFrame.new(pos.X, baseY, pos.Z) * h.CFrame.Rotation
				h.AssemblyLinearVelocity = Vector3.new(h.AssemblyLinearVelocity.X, 0, h.AssemblyLinearVelocity.Z)
				pos = h.Position
			end
			local g = G.Stash.ghostHRP
			if G.Stash.ghost and G.Stash.ghost.Parent and g then
				if G.Stash.groundMode then
					G.Stash.ghost:PivotTo(CFrame.new(pos.X, G.Stash.ghostY or (pos.Y - 1), pos.Z) * h.CFrame.Rotation)
				else
					local gp = g.Position
					if gp.Y < G.Stash.origin.Y - 400 then
						g.CFrame = CFrame.new(pos.X, pos.Y - G.retreat, pos.Z)
						g.AssemblyLinearVelocity = Vector3.zero
						gp = g.Position
					end
					G.Stash.ghost:PivotTo(CFrame.new(pos.X, gp.Y, pos.Z) * h.CFrame.Rotation)
					local now = os.clock()
					if G.Stash.jumpPending and now - G.Stash.jumpPendingAt > 0.4 then G.Stash.jumpPending = false end
					if G.Stash.jumpPending and now - G.Stash.lastImpulse > G.GREF then
						local vy = g.AssemblyLinearVelocity.Y
						if G.infJump or G.grounded() or math.abs(vy) < 5 then
							G.Stash.jumpPending = false
							G.Stash.lastImpulse = now
							g.AssemblyLinearVelocity = Vector3.new(0, G.GJUMP, 0)
						end
					end
				end
			end
			if hh and G.Stash.ghostHum then pcall(G.syncAnim, hh, G.Stash.ghostHum) end
		end)
	end)
	G.Stash.building = false
	if ok then
		G.Avoid.fails = 0
		G.Avoid.nextEnter = 0
	else
		G.Avoid.fails += 1
		G.Avoid.nextEnter = os.clock() + 0.1
		G.Stash.active = false
		if G.Stash.floor then pcall(function() G.Stash.floor:Destroy() end) G.Stash.floor = nil end
		G.Stash.origin, G.Stash.height, G.Stash.restY = nil, nil, nil
		G.stopCamRig()
		G.destroyGhost()
		if hrp.Parent then
			hrp.CFrame = CFrame.new(startPos)
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		warn("[BE] ghost failed: " .. tostring(err))
	end
end

function G.updateRetreat(dangerDist, radius, closing)
	if G.Stash.building or G.inv then return end
	if type(dangerDist) ~= "number" then dangerDist = nil end
	if type(radius) ~= "number" or radius <= 0 then radius = G.State.Radius end
	if closing or (dangerDist and dangerDist <= radius * 1.6) then
		G.Stash.linger = nil
		if not G.Stash.active and os.clock() >= G.Avoid.nextEnter then G.stashEnter() end
		return
	end
	if not G.Stash.active then return end
	if dangerDist and dangerDist <= radius * 2 then
		G.Stash.linger = nil
		return
	end
	G.Stash.linger = G.Stash.linger or os.clock()
	if os.clock() - G.Stash.linger > 1.5 then
		G.stashExit()
		G.Avoid.nextEnter = os.clock() + 0.1
	end
end

--===========================  ANTI VOID  ===========================--
function G.voidReset()
	G.Void.y = nil
	G.Void.cd = 0
	G.Void.arm = os.clock() + 1
end

function G.voidCheck()
	if not G.antiVoid then return end
	if os.clock() < G.Void.arm then return end
	local hrp = G.getHRP()
	local hum = G.getHum()
	if not hrp or not hum or hum.Health <= 0 then
		G.Void.y = nil
		return
	end
	if G.Stash.active or G.Stash.building or G.Stash.playerDip then
		G.Void.y = nil
		return
	end
	if _G.__BananaTpFlag then return end
	local pos = hrp.Position
	if hum.FloorMaterial ~= Enum.Material.Air then
		G.Void.y = pos.Y
		return
	end
	if not G.Void.y then
		G.Void.y = pos.Y
		return
	end
	if pos.Y >= G.Void.y - 14 then return end
	if os.clock() < G.Void.cd then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = G.getChar() and { G.getChar() } or {}
	if Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -400, 0), params) then
		G.Void.y = pos.Y
		return
	end
	G.Void.cd = os.clock() + 0.25
	G.markTp()
	hrp.CFrame = CFrame.new(pos.X, G.Void.y + 2, pos.Z) * hrp.CFrame.Rotation
	hrp.AssemblyLinearVelocity = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
end

--===========================  FARM  ===========================--
function G.prune()
	for p in pairs(G.CoinSkip) do
		if not p.Parent then
			G.CoinSkip[p] = nil
			G.CoinTries[p] = nil
		end
	end
	for k in pairs(G.Farm.fail) do
		if typeof(k) == "Instance" and not k.Parent then G.Farm.fail[k] = nil end
	end
end

function G.exitsOpen()
	local gp = Workspace:FindFirstChild("GameProperties")
	local sig = gp and gp:FindFirstChild("EscapeSignal")
	return (sig and sig.Value) and true or false
end

function G.exitParts()
	local o = {}
	local gk = Workspace:FindFirstChild("GameKeeper")
	local exits = gk and gk:FindFirstChild("Exits")
	if not exits then return o end
	for _, d in ipairs(exits:GetDescendants()) do
		if d.Name == "Neon" and d:IsA("BasePart") then table.insert(o, d) end
	end
	return o
end

function G.doEscape()
	if not G.exitsOpen() then return false end
	local parts = G.exitParts()
	if #parts == 0 then return false end
	for _, p in ipairs(parts) do
		if not G.exitsOpen() then break end
		if p.Parent then
			G.tpSafe(p.Position + Vector3.new(0, 3, 0))
			task.wait(0.5)
		end
	end
	return true
end

function G.allTasksDone()
	if G.isHolding() then return false end
	if tick() - G.doneAt < 0.5 then return G.doneVal end
	G.doneAt = tick()
	G.doneVal = false
	if G.getCakePuzzleRoot() and #G.getCakeTargets() > 0 then return false end
	for _, v in ipairs(G.getPuzzlesByName("ValvePuzzle")) do
		if not G.isValveDone(v) then return false end
	end
	local combo = G.getPuzzleByName("CombinationPuzzle")
	if combo and not G.isComboDone(combo) then return false end
	for _, p in ipairs(G.getPuzzlesByName("PicturePuzzle")) do
		if not G.isPictureDone(p) then return false end
	end
	G.doneVal = true
	return true
end

function G.waitSlime(pos, title)
	if not G.isSlimeNear(pos) then return true end
	G.notify(title, "Blocked by slime - waiting", "info")
	local t0 = tick()
	while G.isSlimeNear(pos) and tick() - t0 < 8 do task.wait(0.3) end
	return not G.isSlimeNear(pos)
end

function G.solveCombo(p)
	if not p or G.isComboDone(p) then return false end
	local _, digits = G.getComboSolution(p)
	if not digits then return false end
	local root = p:FindFirstChild("Root") or p:FindFirstChildWhichIsA("BasePart")
	if root and not G.waitSlime(root.Position, "Combination") then return false end
	local b = p:FindFirstChild("Buttons")
	if not b then return false end
	for i = 1, #digits do
		local btn = b:FindFirstChild("Button" .. i)
		local idx = btn and btn:FindFirstChild("ComboIndex")
		local cd = btn and btn:FindFirstChildOfClass("ClickDetector")
		if idx and cd then
			local tries = 0
			while idx.Value ~= digits[i] and tries < 10 do
				local spot = G.safeSpot(btn, root, 10)
				if spot then G.tpSafe(spot) end
				task.wait(0.05)
				local before = idx.Value
				G.clickCD(cd, 0)
				local t0 = tick()
				while idx.Value == before and tick() - t0 < 0.5 do task.wait(0.02) end
				tries += 1
			end
		end
	end
	task.wait(0.4)
	return G.isComboDone(p)
end

function G.solveValve(p)
	if G.isValveDone(p) then return true end
	local t = G.getValveTargets(p)
	if #t == 0 then return false end
	local spot = G.safeSpot(t[1].part, nil, 10)
	if not spot or not G.tpSafe(spot) then return false end
	task.wait(0.15)
	for i = 1, 50 do
		if G.isValveDone(p) then return true end
		if not t[1].part.Parent then break end
		if i % 10 == 1 then G.tpSafe(spot) end
		G.clickCD(t[1].cd, 0)
		task.wait(0.07)
	end
	return G.isValveDone(p)
end

function G.solvePicture(p)
	if not p then return false end
	local b = p:FindFirstChild("Buttons")
	if not b then return false end
	local root = p:FindFirstChild("Root") or p:FindFirstChildWhichIsA("BasePart")
	if root and not G.waitSlime(root.Position, "Picture") then return false end
	local progress = false
	for _, btn in ipairs(b:GetChildren()) do
		local idx = btn:FindFirstChild("RotationIndex")
		local cd = btn:FindFirstChildOfClass("ClickDetector")
		if idx and cd then
			local tries = 0
			while idx.Value ~= 1 and tries < 4 do
				local spot = G.safeSpot(btn, root, 10)
				if spot then G.tpSafe(spot) end
				task.wait(0.05)
				local before = idx.Value
				G.clickCD(cd, 0)
				local t0 = tick()
				while idx.Value == before and tick() - t0 < 0.35 do task.wait(0.02) end
				if idx.Value ~= before then progress = true end
				tries += 1
			end
		end
	end
	if G.isPictureDone(p) then return true end
	return progress
end

--===========================  CAKE  ===========================--
function G.isCakeName(n)
	if type(n) ~= "string" then return false end
	local s = string.lower(n)
	return s:find("cake", 1, true) ~= nil or s:find("slice", 1, true) ~= nil or s:find("platter", 1, true) ~= nil
end

-- Carrying = something unanchored welded to me, near me, that is not part of my body.
-- A placed slice becomes anchored/welded to the platter, so it stops counting.
function G.rawHolding()
	local c = G.getChar()
	if not c then return false end
	local hrp = G.getHRP()
	if not hrp then return false end
	local function carried(x)
		if not x or not x:IsA("BasePart") then return false end
		if x:IsDescendantOf(c) then return false end
		if x.Anchored then return false end
		return (x.Position - hrp.Position).Magnitude < 12
	end
	for _, part in ipairs(c:GetDescendants()) do
		if part:IsA("BasePart") then
			for _, w in ipairs(part:GetChildren()) do
				if w:IsA("Weld") or w:IsA("WeldConstraint") then
					local a, b = w.Part0, w.Part1
					if a == part and carried(b) then return true end
					if b == part and carried(a) then return true end
				end
			end
		end
	end
	-- weld may be parented to the carried part instead
	for _, d in ipairs(Workspace:GetChildren()) do
		if d:IsA("BasePart") or d:IsA("Model") then
			local p = d:IsA("BasePart") and d or d.PrimaryPart
			if p and not p.Anchored and (p.Position - hrp.Position).Magnitude < 12 then
				for _, w in ipairs(d:GetDescendants()) do
					if w:IsA("Weld") or w:IsA("WeldConstraint") then
						local a, b = w.Part0, w.Part1
						if (a and a:IsDescendantOf(c)) or (b and b:IsDescendantOf(c)) then return true end
					end
				end
			end
		end
	end
	-- last resort: an unanchored cake-named part sitting on me
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("Tool") and G.isCakeName(d.Name) then return true end
	end
	return false
end

function G.isHolding()
	if os.clock() - G.holdAt < 0.15 then return G.holdVal end
	G.holdAt = os.clock()
	local raw = G.rawHolding()
	G.holdVal = raw or (G.Farm.latch ~= nil and os.clock() < G.Farm.latch)
	return G.holdVal
end

function G.clearHeld()
	G.Farm.holding = false
	G.Farm.latch = nil
	G.holdAt = 0
end

function G.grabCake(t)
	if G.isHolding() then return true end
	local root = t and t.root
	if not root or not root.Parent then return false end
	G.Farm.lastGrab = os.clock()
	local before = #G.getCakeTargets(true)
	for _ = 1, 3 do
		if not root.Parent then break end
		local spot = G.safeSpot(root, G.getCakePuzzleRoot() or root, 10)
		if not spot or not G.tpSafe(spot) then return false end
		task.wait(0.08)
		G.tapPart(root)
		local t0 = os.clock()
		while os.clock() - t0 < 0.5 do
			task.wait(0.05)
			if G.rawHolding() then break end
		end
		if G.rawHolding() or #G.getCakeTargets(true) < before then
			G.Farm.latch = os.clock() + 8
			G.Farm.holding = true
			G.holdAt = 0
			return true
		end
	end
	return false
end

function G.depositCake()
	local root = G.getCakePuzzleRoot()
	if not root then
		G.clearHeld()
		return true
	end
	if not G.rawHolding() and not (G.Farm.latch and os.clock() < G.Farm.latch) then
		G.clearHeld()
		return true
	end
	local spot = G.safeSpot(root, root, 12)
	if not spot or not G.tpSafe(spot) then return false end
	task.wait(0.08)
	for _ = 1, 3 do
		G.touch(root)
		task.wait(0.06)
	end
	local t0 = os.clock()
	while G.rawHolding() and os.clock() - t0 < 0.7 do
		task.wait(0.05)
	end
	if G.rawHolding() then return false end
	G.clearHeld()
	return true
end

function G.collectNearestCoin(margin, dip)
	local hrp = G.getHRP()
	if not hrp then return false end
	local now = os.clock()
	local best, bestD, fb, fbD
	for _, c in ipairs(G.getCollectibles()) do
		local rel = G.CoinSkip[c]
		if not rel or now >= rel then
			local d = (c.Position - hrp.Position).Magnitude
			if d <= 700 then
				if margin and G.bananaNear(c.Position, margin) then
					if not fbD or d < fbD then fb, fbD = c, d end
				elseif not bestD or d < bestD then
					best, bestD = c, d
				end
			end
		end
	end
	if not best then
		best = fb
		if not best then
			G.prune()
			return false
		end
	end
	local tries = (G.CoinTries[best] or 0) + 1
	G.CoinTries[best] = tries
	G.tpSafe(best.Position + Vector3.new(0, 3, 0))
	task.wait(0.06)
	local cd = best:FindFirstChildOfClass("ClickDetector")
	if cd then
		G.clickCD(cd, 0)
		task.wait(0.05)
	else
		G.touch(best)
		task.wait(0.06)
		G.touch(best)
	end
	task.wait(0.06)
	if best.Parent then
		G.CoinSkip[best] = os.clock() + (tries >= 3 and 30 or 3)
		return true
	end
	G.CoinTries[best] = nil
	return true
end

function G.dropPeel()
	local ev = ReplicatedStorage:FindFirstChild("Events")
	local remote = ev and ev:FindFirstChild("DropPeel")
	if remote and pcall(function() remote:InvokeServer() end) then return true end
	local c = G.getChar()
	local tool = c and c:FindFirstChildOfClass("Tool")
	if tool then
		pcall(function() tool:Activate() end)
		return true
	end
	return false
end

function G.peelNear(pos, radius)
	for _, part in ipairs(G.scanTraps()) do
		if (part.Position - pos).Magnitude <= (radius or 9) then return true end
	end
	return false
end

function G.trapNearCrawlway()
	local hrp = G.getHRP()
	if not hrp then return false end
	local gk = Workspace:FindFirstChild("GameKeeper")
	local map = gk and gk:FindFirstChild("Map")
	local vents = map and map:FindFirstChild("Vents")
	if not vents then return G.dropPeel() end
	local now = os.clock()
	for part, at in pairs(G.Trapped) do
		if not part.Parent or now - at > 25 then G.Trapped[part] = nil end
	end
	local all = {}
	for _, v in ipairs(vents:GetChildren()) do
		if v.Name:lower():find("crawlway") then
			local part = v:FindFirstChildWhichIsA("BasePart", true)
			if part and part.Parent then table.insert(all, part) end
		end
	end
	if #all == 0 then return G.dropPeel() end
	local cands = {}
	for _, part in ipairs(all) do
		if not G.Trapped[part] and not G.peelNear(part.Position, 9) then table.insert(cands, part) end
	end
	if #cands == 0 then
		G.Trapped = {}
		cands = all
	end
	local best, bestD
	for _, part in ipairs(cands) do
		local d = (part.Position - hrp.Position).Magnitude
		if not bestD or d < bestD then best, bestD = part, d end
	end
	if not best then return G.dropPeel() end
	G.tpSafe(best.Position + Vector3.new(0, 3, 0))
	task.wait(0.12)
	G.Trapped[best] = now
	return G.dropPeel()
end

function G.killTarget(range)
	if not G.isBanana() then return false end
	local _, h = G.findNearestPlayer(range or 4000, G.isKillTarget)
	local hrp = G.getHRP()
	if not h or not hrp then return false end
	local vel = h.AssemblyLinearVelocity
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local aim = h.Position
	if flat.Magnitude > 3 then aim = h.Position + flat.Unit * math.clamp(flat.Magnitude * 0.16, 2, 11) end
	G.tpSafe(aim, 0)
	return true
end

function G.taskOk(key)
	local f = G.Farm.fail[key]
	return not f or tick() >= f.expire
end

function G.taskList()
	if tick() - G.taskAt < 0.4 then return G.taskCache end
	G.taskAt = tick()
	local o = {}
	for _, t in ipairs(G.getCakeTargets()) do
		if t.root and t.root.Parent and G.taskOk(t.root) then
			local platter = G.getCakePuzzleRoot()
			table.insert(o, { kind = "cake", pos = t.root.Position, alt = platter and platter.Position or nil, target = t, key = t.root })
		end
	end
	for _, v in ipairs(G.getPuzzlesByName("ValvePuzzle")) do
		if not G.isValveDone(v) and G.taskOk(v) then
			local b = G.getValveTargets(v)
			if b[1] then table.insert(o, { kind = "valve", pos = b[1].part.Position, puzzle = v, key = v }) end
		end
	end
	local combo = G.getPuzzleByName("CombinationPuzzle")
	if combo and not G.isComboDone(combo) and G.taskOk(combo) then
		local r = combo:FindFirstChild("Root") or combo:FindFirstChildWhichIsA("BasePart")
		if r then table.insert(o, { kind = "combo", pos = r.Position, puzzle = combo, key = combo }) end
	end
	for _, p in ipairs(G.getPuzzlesByName("PicturePuzzle")) do
		if not G.isPictureDone(p) and G.taskOk(p) then
			local r = p:FindFirstChild("Root") or p:FindFirstChildWhichIsA("BasePart")
			if r then table.insert(o, { kind = "picture", pos = r.Position, puzzle = p, key = p }) end
		end
	end
	G.taskCache = o
	return o
end

-- Gating distance is the Anti Eat radius, not a separate margin.
function G.taskSafe(t, ghosted)
	if not t then return false end
	if not (ghosted and G.Cfg.SkipNearPuzzles) then return true end
	local rad = G.State.Radius
	if G.bananaClosing(t.pos, rad) then return false end
	if t.alt and G.bananaClosing(t.alt, rad) then return false end
	return true
end

function G.runTask(t)
	local dipped = G.dipStart()
	local ok = false
	if t.kind == "cake" then
		if G.isHolding() then
			ok = G.depositCake()
		else
			ok = G.grabCake(t.target)
		end
	elseif t.kind == "valve" then
		ok = G.solveValve(t.puzzle)
	elseif t.kind == "combo" then
		ok = G.solveCombo(t.puzzle)
	elseif t.kind == "picture" then
		ok = G.solvePicture(t.puzzle)
	end
	G.dipEnd(dipped)
	return ok
end

--===========================  CONFIG  ===========================--
function G.cfgReady() return writefile ~= nil and readfile ~= nil end
function G.cfgEnsure()
	if not G.cfgReady() then return end
	pcall(function()
		if isfolder and makefolder and not isfolder(G.CONFIG_DIR) then makefolder(G.CONFIG_DIR) end
	end)
end
function G.cfgPath(n) return G.CONFIG_DIR .. "/" .. n .. ".json" end
function G.cfgList()
	local o = {}
	if not (listfiles and isfolder and isfolder(G.CONFIG_DIR)) then return o end
	local ok, files = pcall(listfiles, G.CONFIG_DIR)
	if not ok or type(files) ~= "table" then return o end
	for _, f in ipairs(files) do
		local n = tostring(f):gsub("\\", "/"):match("([^/]+)%.json$")
		if n then table.insert(o, n) end
	end
	table.sort(o)
	return o
end
function G.cfgSnapshot()
	return {
		WalkSpeed = G.ws, JumpPower = G.jp, Noclip = G.noclip, InfJump = G.infJump,
		Invisible = G.inv, ESP = G.ESP, EspRange = G.Range, Fullbright = G.full,
		NoFog = G.nofog, NoEffects = G.noeff, AntiPeels = G.antiPeel, AntiEat = G.State.AntiEat,
		Radius = G.State.Radius, AntiVoid = G.antiVoid, AutoKill = G.autoKill,
		AutoSolveCake = G.solveCake, AutoSolveValves = G.solveValve,
		AutoSolvePictures = G.solvePic, AutoEscape = G.autoEsc,
		AutoFarm = G.farmOn, RoleOverride = G.role, FarmCfg = G.Cfg,
	}
end
function G.cfgApply(t)
	if type(t) ~= "table" then return end
	local function tg(k, v)
		if v == nil then return end
		local c = G.Refs[k]
		if c then pcall(function() c:Set(v and true or false) end) end
	end
	local function sl(k, v)
		if type(v) ~= "number" then return end
		local c = G.Refs[k]
		if c then pcall(function() c:Set(v) end) end
	end
	sl("walkspeed", t.WalkSpeed)
	sl("jumpPower", t.JumpPower)
	tg("noclip", t.Noclip)
	tg("infJump", t.InfJump)
	tg("invisible", t.Invisible)
	if type(t.ESP) == "table" then
		for k in pairs(G.ESP) do tg("esp" .. k, t.ESP[k]) end
	end
	sl("espRange", t.EspRange)
	tg("fullbright", t.Fullbright)
	tg("noFog", t.NoFog)
	tg("noEffects", t.NoEffects)
	tg("antiPeels", t.AntiPeels)
	tg("antiEat", t.AntiEat)
	sl("radius", t.Radius)
	tg("antiVoid", t.AntiVoid)
	tg("autoKill", t.AutoKill)
	tg("autoCake", t.AutoSolveCake)
	tg("autoValves", t.AutoSolveValves)
	tg("autoPictures", t.AutoSolvePictures)
	tg("autoEscape", t.AutoEscape)
	if type(t.RoleOverride) == "string" and G.Refs.role then
		pcall(function() G.Refs.role:Set(t.RoleOverride) end)
	end
	if type(t.FarmCfg) == "table" then
		tg("farmGhost", t.FarmCfg.Ghost)
		sl("farmRadius", t.FarmCfg.Radius)
		sl("farmMargin", t.FarmCfg.Margin)
		tg("farmKill", t.FarmCfg.Kill)
		sl("farmKillRange", t.FarmCfg.KillRange)
		sl("farmKillInterval", t.FarmCfg.KillInterval)
		tg("farmPeel", t.FarmCfg.Peel)
		tg("farmCoins", t.FarmCfg.CoinsWhileGhosted)
		tg("farmSkip", t.FarmCfg.SkipNearPuzzles)
	end
	tg("autoFarm", t.AutoFarm)
end

--===========================  WINDOW  ===========================--
function G.boot()
	local ok, lib = pcall(function()
		local src = game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua")
		return loadstring(src)()
	end)
	if not ok or type(lib) ~= "table" then
		ok, lib = pcall(function()
			local src = game:HttpGet("https://cdn.jsdelivr.net/gh/Footagesus/WindUI@main/dist/main.lua")
			return loadstring(src)()
		end)
	end
	if not ok or type(lib) ~= "table" then error("WindUI failed to load", 0) end
	G.WindUI = lib
	G.Window = lib:CreateWindow({
		Title = "Banana Eats", Author = "by Me", Folder = "BananaEats",
		Icon = "banana", Theme = "Dark", Size = UDim2.fromOffset(620, 460),
	})
	pcall(function() G.Window:SetToggleKey(Enum.KeyCode.RightControl) end)

	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui")
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromOffset(46, 46)
	btn.Position = UDim2.new(0, 10, 0.5, -23)
	btn.BackgroundColor3 = Color3.fromRGB(255, 205, 60)
	btn.TextColor3 = Color3.fromRGB(24, 24, 28)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 16
	btn.Text = "BE"
	btn.Active = true
	btn.Parent = pg
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = btn
	local drag, from, at
	btn.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			drag, from, at = true, i.Position, btn.Position
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end
	end)
	UserInputService.InputChanged:Connect(function(i)
		if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
			local d = i.Position - from
			btn.Position = UDim2.new(at.X.Scale, at.X.Offset + d.X, at.Y.Scale, at.Y.Offset + d.Y)
		end
	end)
	btn.MouseButton1Click:Connect(function() pcall(function() G.Window:Toggle() end) end)
	G.MenuGui = G.Window.Gui
end

function G.makeTab(t, i) return G.Window:Tab({ Title = t, Icon = i }) end
function G.sec(tab, t) return tab:Section({ Title = t, Opened = true }) end

--===========================  TABS  ===========================--
function G.buildTabs()
	local PlayerTab = G.makeTab("Player", "user")
	local VisualTab = G.makeTab("Visual", "eye")
	local AntiTab = G.makeTab("Anti", "shield")
	local BananaTab = G.makeTab("Banana", "banana")
	local RunTab = G.makeTab("Runners", "users")
	local OpTab = G.makeTab("OP", "zap")
	local MiscTab = G.makeTab("Misc", "box")
	local CfgTab = G.makeTab("Config", "save")
	local R = G.Refs

	local Move = G.sec(PlayerTab, "Movement")
	R.walkspeed = Move:Slider({
		Title = "Walkspeed", Step = 1, Value = { Min = 16, Max = 300, Default = 16 },
		Callback = function(v)
			G.ws = v
			G.walkOv = v ~= 16
			local h = G.getHum()
			if h then h.WalkSpeed = v end
		end,
	})
	R.jumpPower = Move:Slider({
		Title = "Jumppower", Step = 1, Value = { Min = 50, Max = 500, Default = 50 },
		Callback = function(v)
			G.jp = v
			G.jumpOv = v ~= 50
			local h = G.getHum()
			if h then
				h.UseJumpPower = true
				h.JumpPower = v
			end
		end,
	})
	R.noclip = Move:Toggle({
		Title = "Noclip", Value = false,
		Callback = function(v)
			G.noclip = v
			if v then G.setNoclip(true) elseif not G.byp then G.setNoclip(false) end
		end,
	})
	R.infJump = Move:Toggle({
		Title = "Inf Jump", Value = false,
		Callback = function(v) G.infJump = v end,
	})
	R.invisible = Move:Toggle({
		Title = "Invisibility", Value = false,
		Callback = function(v)
			G.inv = v
			if v then G.stashEnter() else G.stashExit() end
		end,
	})
	Move:Button({ Title = "Respawn", Callback = function()
		local h = G.getHum()
		if h then h.Health = 0 end
	end })

	local Esp = G.sec(VisualTab, "ESP")
	local titles = { Banana = "Bananas", Players = "Players", Puzzles = "Puzzles", Traps = "Traps", Coins = "Coins" }
	for _, kind in ipairs(G.ORDER) do
		R["esp" .. kind] = Esp:Toggle({
			Title = titles[kind] or kind, Value = false,
			Callback = function(v)
				G.ESP[kind] = v
				G.clearAllESP()
				task.defer(G.runESP)
			end,
		})
	end
	R.espRange = Esp:Slider({
		Title = "Range", Step = 10, Value = { Min = 50, Max = 2000, Default = 400 },
		Callback = function(v)
			G.Range = v
			task.defer(G.runESP)
		end,
	})
	Esp:Button({ Title = "Clear ESP", Callback = function() G.clearAllESP() end })

	local Light = G.sec(VisualTab, "Lighting")
	local lightCache, effectCache = {}, {}
	R.fullbright = Light:Toggle({
		Title = "Fullbright", Value = false,
		Callback = function(v)
			G.full = v
			if v then
				lightCache = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime }
				Lighting.Brightness = 2
				Lighting.ClockTime = 12
			else
				for k, val in pairs(lightCache) do pcall(function() Lighting[k] = val end) end
			end
		end,
	})
	R.noFog = Light:Toggle({
		Title = "No Fog", Value = false,
		Callback = function(v)
			G.nofog = v
			if v then
				lightCache.FogEnd = Lighting.FogEnd
				Lighting.FogEnd = 1000000
			elseif lightCache.FogEnd then
				Lighting.FogEnd = lightCache.FogEnd
			end
		end,
	})
	R.noEffects = Light:Toggle({
		Title = "No Effects", Value = false,
		Callback = function(v)
			G.noeff = v
			if v then
				for _, o in ipairs(Lighting:GetChildren()) do
					if o:IsA("BlurEffect") or o:IsA("BloomEffect") or o:IsA("ColorCorrectionEffect") then
						effectCache[o] = true
						o.Enabled = false
					end
				end
			else
				for o in pairs(effectCache) do
					if o and o.Parent then o.Enabled = true end
				end
				effectCache = {}
			end
		end,
	})

	local Peels = G.sec(AntiTab, "Traps")
	R.antiPeels = Peels:Toggle({
		Title = "Anti Peels", Value = false,
		Callback = function(v) G.antiPeel = v end,
	})

	local Safe = G.sec(AntiTab, "Safety")
	R.antiEat = Safe:Toggle({
		Title = "Anti Eat", Value = false,
		Callback = function(v)
			G.State.AntiEat = v
			if not v and not G.farmOn and not G.inv then G.stashExit() end
		end,
	})
	R.radius = Safe:Slider({
		Title = "Radius", Step = 5, Value = { Min = 15, Max = 250, Default = 25 },
		Callback = function(v) G.State.Radius = v end,
	})
	R.antiVoid = Safe:Toggle({
		Title = "Anti Void", Value = true,
		Callback = function(v)
			G.antiVoid = v
			G.voidReset()
		end,
	})

	local Kill = G.sec(BananaTab, "Hunting")
	R.autoKill = Kill:Toggle({
		Title = "Auto Kill", Value = false,
		Callback = function(v)
			G.autoKill = v
			if v then
				task.spawn(function()
					while G.autoKill do
						pcall(G.killTarget)
						task.wait(math.max(G.Cfg.KillInterval, 0.05))
					end
				end)
			end
		end,
	})
	R.killPicker = G.makeKillPicker(Kill, "Everyone is targeted by default.")

	local PeelSec = G.sec(BananaTab, "Peels")
	R.noCooldown = PeelSec:Toggle({
		Title = "No Cooldown Peels", Value = false,
		Callback = function(v)
			G.noCd = v
			if not v then return end
			task.spawn(function()
				local lb = ReplicatedStorage:FindFirstChild("Library")
				local mod = lb and lb:FindFirstChild("ShopItems")
				if not mod then return end
				local okI, items = pcall(require, mod)
				if not okI or type(items) ~= "table" then return end
				while G.noCd do
					task.wait(0.02)
					if G.isBanana() and items.peel1 then pcall(function() items.peel1.PeelDelay = 0 end) end
				end
			end)
		end,
	})
	R.autoPeel = PeelSec:Toggle({
		Title = "Auto Peel Crawlway", Value = false,
		Callback = function(v)
			G.autoPeel = v
			if not v then return end
			task.spawn(function()
				while G.autoPeel do
					if G.isBanana() then pcall(G.trapNearCrawlway) end
					task.wait(0.15)
				end
			end)
		end,
	})
	PeelSec:Button({ Title = "Drop Peel Now", Callback = function() G.dropPeel() end })

	local Cake = G.sec(RunTab, "Cake")
	R.autoCake = Cake:Toggle({
		Title = "Auto Solve Cake", Value = false,
		Callback = function(v)
			G.solveCake = v
			if not v then return end
			task.spawn(function()
				while G.solveCake do
					task.wait(0.2)
					if G.isRunner() then
						if G.isHolding() then
							G.depositCake()
						else
							local hrp = G.getHRP()
							local list = G.getCakeTargets()
							if hrp and #list > 0 then
								table.sort(list, function(a, b)
									return (a.root.Position - hrp.Position).Magnitude < (b.root.Position - hrp.Position).Magnitude
								end)
								G.grabCake(list[1])
							end
						end
					end
				end
			end)
		end,
	})
	R.cakeAura = Cake:Toggle({
		Title = "Cake Grab Aura", Value = false,
		Callback = function(v)
			G.cakeAura = v
			if not v then return end
			task.spawn(function()
				while G.cakeAura do
					task.wait(0.15)
					if G.isRunner() then
						local hrp = G.getHRP()
						if hrp then
							for _, t in ipairs(G.getCakeTargets()) do
								if t.root and t.root.Parent and (t.root.Position - hrp.Position).Magnitude <= 24 then
									G.tapPart(t.root)
								end
							end
							local r = G.getCakePuzzleRoot()
							if r and (r.Position - hrp.Position).Magnitude <= 24 then G.tapPart(r) end
						end
					end
				end
			end)
		end,
	})
	R.takeCake = Cake:Toggle({
		Title = "Auto Take Cake", Value = false,
		Callback = function(v)
			G.autoTake = v
			if not v then return end
			task.spawn(function()
				while G.autoTake do
					task.wait(0.15)
					if G.isRunner() then
						local hrp = G.getHRP()
						if hrp then
							for _, t in ipairs(G.getCakeTargets()) do
								if (t.root.Position - hrp.Position).Magnitude <= 15 then G.tapPart(t.root) end
							end
						end
					end
				end
			end)
		end,
	})

	local Valve = G.sec(RunTab, "Valves")
	Valve:Button({ Title = "Solve Valve Puzzle", Callback = function()
		task.spawn(function()
			for _, p in ipairs(G.getPuzzlesByName("ValvePuzzle")) do
				if not G.isValveDone(p) then G.solveValve(p) end
			end
		end)
	end })
	R.autoValves = Valve:Toggle({
		Title = "Auto Solve Valves", Value = false,
		Callback = function(v)
			G.solveValve = v
			if not v then return end
			task.spawn(function()
				while G.solveValve do
					task.wait(0.15)
					if G.isRunner() then
						for _, p in ipairs(G.getPuzzlesByName("ValvePuzzle")) do
							if not G.isValveDone(p) then G.solveValve(p) end
						end
					end
				end
			end)
		end,
	})

	local Code = G.sec(RunTab, "Combination")
	Code:Button({ Title = "Get Combination Code", Callback = function()
		local p = G.getPuzzleByName("CombinationPuzzle")
		local code = p and G.getComboSolution(p)
		G.notify("Combination", code and ("Code: " .. code) or "Not found", code and "check" or "x")
	end })
	Code:Button({ Title = "Solve Combination", Callback = function()
		task.spawn(function()
			local p = G.getPuzzleByName("CombinationPuzzle")
			if p then G.solveCombo(p) end
		end)
	end })

	local Picture = G.sec(RunTab, "Picture")
	Picture:Button({ Title = "Solve Picture Puzzle", Callback = function()
		task.spawn(function()
			for _, p in ipairs(G.getPuzzlesByName("PicturePuzzle")) do
				if not G.isPictureDone(p) then G.solvePicture(p) end
			end
		end)
	end })
	R.autoPictures = Picture:Toggle({
		Title = "Auto Solve Pictures", Value = false,
		Callback = function(v)
			G.solvePic = v
			if not v then return end
			task.spawn(function()
				while G.solvePic do
					task.wait(0.2)
					if G.isRunner() then
						for _, p in ipairs(G.getPuzzlesByName("PicturePuzzle")) do
							if not G.isPictureDone(p) then G.solvePicture(p) end
						end
					end
				end
			end)
		end,
	})

	local Esc = G.sec(RunTab, "Escape")
	R.autoEscape = Esc:Toggle({
		Title = "Auto Escape", Value = false,
		Callback = function(v)
			G.autoEsc = v
			if v then
				task.spawn(function()
					while G.autoEsc do
						if G.isRunner() then pcall(G.doEscape) end
						task.wait(0.5)
					end
				end)
			end
		end,
	})

	local FarmSec = G.sec(OpTab, "Autofarm")
	pcall(function()
		G.statusBox = FarmSec:Paragraph({ Title = "Status", Desc = "Idle." })
	end)
	G.setStatus = function(text)
		if text == G.lastStatus then return end
		G.lastStatus = text
		if G.statusBox then pcall(function() G.statusBox:SetDesc(text) end) end
	end

	R.autoFarm = FarmSec:Toggle({
		Title = "Auto Farm", Value = false,
		Callback = function(v)
			G.farmOn = v
			G.Farm.phase, G.Farm.idle, G.Farm.trapFlip, G.Farm.nextKill = "tasks", 0, false, 0
			G.Farm.holding, G.Farm.holdSince, G.Farm.current, G.Farm.fail = false, 0, nil, {}
			G.Farm.latch, G.Farm.lastGrab = nil, 0
			G.holdAt = 0
			G.CoinSkip, G.CoinTries, G.Trapped = {}, {}, {}
			G.voidReset()
			if v then
				G.notify("Auto Farm", "Started", "check")
			else
				G.setStatus("Idle.")
				if G.Stash.active and not G.inv and not G.State.AntiEat then G.stashExit() end
			end
		end,
	})
	R.role = FarmSec:Dropdown({
		Title = "Role Override", Values = { "Auto", "Runner", "Banana" },
		Value = "Auto", AllowNone = false,
		Callback = function(v) G.role = v end,
	})

	local FarmSet = G.sec(OpTab, "Farm Settings")
	R.farmGhost = FarmSet:Toggle({
		Title = "Anti Banana", Value = true,
		Callback = function(v)
			G.Cfg.Ghost = v
			if not v and not G.State.AntiEat and not G.inv and G.Stash.active then G.stashExit() end
		end,
	})
	R.farmRadius = FarmSet:Slider({
		Title = "Retreat Radius", Step = 5, Value = { Min = 15, Max = 250, Default = 30 },
		Callback = function(v) G.Cfg.Radius = v end,
	})
	R.farmSkip = FarmSet:Toggle({
		Title = "Skip Puzzles Near Banana", Value = true,
		Callback = function(v) G.Cfg.SkipNearPuzzles = v end,
	})
	R.farmCoins = FarmSet:Toggle({
		Title = "Coins While Ghosted", Value = true,
		Callback = function(v) G.Cfg.CoinsWhileGhosted = v end,
	})
	R.farmKill = FarmSet:Toggle({
		Title = "Auto Kill", Value = true,
		Callback = function(v) G.Cfg.Kill = v end,
	})
	R.farmKillPicker = G.makeKillPicker(FarmSet, "Shared with the Banana tab.")
	R.farmKillRange = FarmSet:Slider({
		Title = "Kill Range", Step = 50, Value = { Min = 50, Max = 4000, Default = 900 },
		Callback = function(v) G.Cfg.KillRange = v end,
	})
	R.farmKillInterval = FarmSet:Slider({
		Title = "Kill Interval", Step = 0.05, Value = { Min = 0.05, Max = 2, Default = 0.25 },
		Callback = function(v) G.Cfg.KillInterval = v end,
	})
	R.farmPeel = FarmSet:Toggle({
		Title = "Auto Peel", Value = true,
		Callback = function(v) G.Cfg.Peel = v end,
	})

	local Op = G.sec(OpTab, "Bypass")
	R.noclipBypass = Op:Toggle({
		Title = "Noclip Bypass", Value = false,
		Callback = function(v)
			G.byp = v
			if v then G.setNoclip(true) elseif not G.noclip then G.setNoclip(false) end
		end,
	})

	local Money = G.sec(OpTab, "Money")
	R.coinFarm = Money:Toggle({
		Title = "Coin Farm", Value = false,
		Callback = function(v)
			G.coinFarm = v
			if not v then return end
			task.spawn(function()
				while G.coinFarm do
					pcall(function() G.collectNearestCoin(nil, false) end)
					task.wait(0.15)
				end
			end)
		end,
	})

	local Misc = G.sec(MiscTab, "Tools")
	Misc:Button({ Title = "Teleport to Banana", Callback = function()
		local h = G.rootOf(G.findBanana())
		if h then G.tpSafe(h.Position) end
	end })
	Misc:Button({ Title = "Teleport to Nearest Player", Callback = function()
		local _, h = G.findNearestPlayer(4000)
		if h then G.tpSafe(h.Position) end
	end })
	Misc:Button({ Title = "Teleport to Vault Door", Callback = function()
		local parts = G.exitParts()
		if parts[1] then G.tpSafe(parts[1].Position) end
	end })

	if not G.cfgReady() then
		CfgTab:Paragraph({ Title = "Configs unavailable", Desc = "No file support." })
	else
		local cfgName = "default"
		local cfgDrop
		local function refreshCfg()
			if cfgDrop then pcall(function() cfgDrop:Refresh(G.cfgList()) end) end
		end
		local nameBox = CfgTab:Input({
			Title = "Config Name", Value = "default",
			Callback = function(v) if v and v ~= "" then cfgName = v end end,
		})
		cfgDrop = CfgTab:Dropdown({
			Title = "Saved Configs", Values = {}, AllowNone = true,
			Callback = function(v)
				if not v then return end
				cfgName = v
				pcall(function() nameBox:Set(v) end)
			end,
		})
		refreshCfg()
		CfgTab:Button({ Title = "Save Config", Callback = function()
			G.cfgEnsure()
			local ok, data = pcall(function() return HttpService:JSONEncode(G.cfgSnapshot()) end)
			if not ok then return end
			if pcall(writefile, G.cfgPath(cfgName), data) then
				G.notify("Saved", cfgName, "check")
				refreshCfg()
			end
		end })
		CfgTab:Button({ Title = "Load Config", Callback = function()
			local ok, raw = pcall(readfile, G.cfgPath(cfgName))
			if not ok or not raw then return end
			local okd, data = pcall(function() return HttpService:JSONDecode(raw) end)
			if okd and type(data) == "table" then
				G.cfgApply(data)
				G.notify("Loaded", cfgName, "check")
			end
		end })
		CfgTab:Button({ Title = "Delete Config", Callback = function()
			pcall(delfile, G.cfgPath(cfgName))
			refreshCfg()
		end })
	end

	pcall(function() G.Window:SelectTab(1) end)
end

--===========================  LOOPS  ===========================--
function G.loops()
	task.spawn(function()
		while task.wait(0.1) do
			pcall(function()
				if not (G.noclip or G.byp) then return end
				if G.Stash.active then return end
				local c = G.getChar()
				if not c then return end
				for _, p in ipairs(c:GetDescendants()) do
					if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
				end
			end)
		end
	end)

	UserInputService.JumpRequest:Connect(function()
		pcall(function()
			if G.Stash.active and not G.Stash.building then
				G.Stash.jumpPending = true
				G.Stash.jumpPendingAt = os.clock()
				return
			end
			if not G.infJump then return end
			local h = G.getHum()
			if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
		end)
	end)

	task.spawn(function()
		while task.wait(0.15) do
			pcall(function()
				local h = G.getHum()
				if h and h.Health > 0 then
					if G.walkOv and h.WalkSpeed ~= G.ws then h.WalkSpeed = G.ws end
					if G.jumpOv then
						h.UseJumpPower = true
						if h.JumpPower ~= G.jp then h.JumpPower = G.jp end
					end
				end
			end)
		end
	end)

	task.spawn(function()
		while task.wait(0.5) do
			if G.antiPeel then
				pcall(function()
					for _, d in ipairs(G.scanTraps()) do d.CanTouch = false end
				end)
			end
		end
	end)

	task.spawn(function()
		while task.wait(0.5) do
			local ok, res = pcall(G.scanBananas)
			if ok and type(res) == "table" then G.Bananas.list = res end
		end
	end)

	task.spawn(function()
		while task.wait(1) do pcall(G.prune) end
	end)

	task.spawn(function()
		while task.wait(0.1) do pcall(G.voidCheck) end
	end)

	task.spawn(function()
		while task.wait(0.1) do
			pcall(function()
				if G.inv then return end
				local want = G.State.AntiEat or (G.farmOn and G.Cfg.Ghost)
				if not want or not G.isRunner() then
					if G.Stash.active then G.stashExit() end
					return
				end
				local hrp = G.getHRP()
				local pos = hrp and hrp.Position
				local radius = G.State.Radius
				if G.farmOn and pos and not G.Stash.active and not G.Stash.building and G.bananaNear(pos, radius) then
					G.Avoid.nextEnter = 0
					G.stashEnter()
					return
				end
				local _, dist = G.findDanger()
				G.updateRetreat(dist, radius, pos and G.bananaClosing(pos, radius * 1.6) or false)
			end)
		end
	end)

	task.spawn(function()
		while task.wait(0.15) do
			pcall(function()
				for inst, d in pairs(G.tracked) do
					if d.label then
						local h = inst:FindFirstChildOfClass("Humanoid")
						if h then
							local hp = math.max(math.floor(h.Health + 0.5), 0)
							local mx = math.max(math.floor(h.MaxHealth + 0.5), 1)
							local t = G.labelText(d, inst, "[" .. hp .. "/" .. mx .. "]")
							if t ~= d.text then
								d.text = t
								pcall(function() d.label.Text = t end)
							end
						end
					end
				end
			end)
		end
	end)

	task.spawn(function()
		while task.wait(0.4) do pcall(G.runESP) end
	end)

	task.spawn(function()
		while task.wait(0.1) do
			if G.farmOn then
				pcall(function()
					if G.Stash.building then
						G.setStatus("Building ghost...")
						return
					end
					if G.role == "Auto" and not G.inRound() then
						G.setStatus("Lobby - waiting.")
						if G.Stash.active then G.stashExit() end
						return
					end
					local role = G.roleName()
					if not role then
						G.setStatus("No role - waiting.")
						if G.Stash.active then G.stashExit() end
						return
					end
					if role == "banana" then
						local doPeel = G.Cfg.Peel and not G.autoPeel
						local doKill = G.Cfg.Kill and not G.autoKill
						if not doPeel and not doKill then
							G.setStatus("Banana - all actions off.")
							return
						end
						local now = os.clock()
						if now < G.Farm.nextKill then return end
						G.Farm.nextKill = now + math.max(G.Cfg.KillInterval, 0.05)
						G.Farm.trapFlip = not G.Farm.trapFlip
						if doPeel and (G.Farm.trapFlip or not doKill) then
							G.setStatus("Banana - peeling.")
							G.trapNearCrawlway()
						elseif G.killTarget(G.Cfg.KillRange) then
							G.setStatus("Banana - hunting.")
						elseif doPeel then
							G.trapNearCrawlway()
						end
						return
					end
					if G.exitsOpen() then
						G.setStatus("Exits open - escaping.")
						G.doEscape()
						return
					end
					local ghosted = G.Stash.active and not G.Stash.building
					if G.Farm.phase == "tasks" then
						if G.isHolding() then
							G.setStatus("Phase 1/3 - delivering cake.")
							G.depositCake()
							return
						end
						if G.allTasksDone() then
							G.Farm.phase = "coins"
							G.notify("Farm", "Tasks done. Collecting coins.", "check")
							return
						end
						local hrp = G.getHRP()
						local list = G.taskList()
						if hrp then
							table.sort(list, function(a, b)
								return (a.pos - hrp.Position).Magnitude < (b.pos - hrp.Position).Magnitude
							end)
						end
						local valid = {}
						for _, t in ipairs(list) do valid[t.key] = t end
						local chosen
						if G.Farm.current and valid[G.Farm.current] and G.taskSafe(valid[G.Farm.current], ghosted) then
							chosen = valid[G.Farm.current]
						else
							G.Farm.current = nil
							for _, t in ipairs(list) do
								if t.kind == "cake" and G.taskSafe(t, ghosted) then
									chosen = t
									break
								end
							end
							if not chosen then
								for _, t in ipairs(list) do
									if t.kind ~= "cake" and G.taskSafe(t, ghosted) then
										chosen = t
										break
									end
								end
							end
						end
						if chosen then
							if chosen.kind == "cake" and os.clock() < (G.Farm.lastGrab or 0) + 1.0 then
								G.setStatus("Phase 1/3 - cakes.")
								return
							end
							G.Farm.current = chosen.key
							G.Farm.idle = 0
							G.setStatus("Phase 1/3 - puzzles.")
							if not G.runTask(chosen) then
								local f = G.Farm.fail[chosen.key] or { n = 0, expire = 0 }
								f.n += 1
								f.expire = tick() + math.min(f.n, 4) * 3
								G.Farm.fail[chosen.key] = f
								G.Farm.current = nil
							else
								G.Farm.fail[chosen.key] = nil
							end
							return
						end
						if ghosted and G.Cfg.CoinsWhileGhosted then
							G.setStatus("All tasks blocked - coins.")
							if G.collectNearestCoin(G.State.Radius, true) then
								G.Farm.idle = 0
								return
							end
						end
						G.Farm.idle += 1
						if G.Farm.idle >= 20 then
							G.Farm.phase = "coins"
							G.Farm.idle = 0
						else
							G.setStatus("Phase 1/3 - holding.")
						end
						return
					end
					if G.collectNearestCoin(ghosted and G.State.Radius or nil, ghosted) then
						G.Farm.idle = 0
						G.setStatus("Phase 2/3 - coins.")
					else
						G.Farm.idle += 1
						if G.Farm.idle >= 8 then
							G.CoinSkip, G.CoinTries = {}, {}
							G.Farm.idle = 0
						end
					end
				end)
			end
		end
	end)

	Players.PlayerAdded:Connect(function() task.defer(G.refreshKillPickers) end)
	Players.PlayerRemoving:Connect(function(p)
		G.KillSel[p.UserId] = nil
		task.defer(G.refreshKillPickers)
	end)
	task.defer(G.refreshKillPickers)

	LocalPlayer.Idled:Connect(function()
		if VirtualUser then
			pcall(function()
				VirtualUser:CaptureController()
				VirtualUser:ClickButton2(Vector2.new())
			end)
		end
	end)

	LocalPlayer.CharacterAdded:Connect(function(char)
		pcall(function()
			G.stashExit()
			G.Bananas.list = {}
			G.NoclipSaved = setmetatable({}, { __mode = "k" })
			G.CoinSkip, G.CoinTries, G.Trapped = {}, {}, {}
			G.Avoid.nextEnter, G.Avoid.fails = 0, 0
			G.Farm.phase, G.Farm.idle, G.Farm.trapFlip, G.Farm.nextKill = "tasks", 0, false, 0
			G.Farm.holding, G.Farm.holdSince, G.Farm.current, G.Farm.fail = false, 0, nil, {}
			G.Farm.latch, G.Farm.lastGrab = nil, 0
			G.holdAt = 0
			G.voidReset()
			G.clearAllESP()
			task.wait(0.6)
			local h = char:FindFirstChildOfClass("Humanoid")
			if h then
				if G.walkOv then h.WalkSpeed = G.ws end
				if G.jumpOv then
					h.UseJumpPower = true
					h.JumpPower = G.jp
				end
			end
			if G.inv then G.stashEnter() end
		end)
	end)
end

G.boot()
G.buildTabs()
G.loops()
print("[BE] loaded")
