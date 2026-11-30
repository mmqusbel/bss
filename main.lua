--[[ ATLAS RELOADED v4.1 — dùng tool thay remote, dò hoa đa nguồn, chống giật ]]
if _G.__AtlasReloaded then pcall(function() _G.__AtlasReloaded:Destroy() end) end

local cloneref = cloneref or function(o) return o end
local Players = cloneref(game:GetService("Players"))
local RS = cloneref(game:GetService("ReplicatedStorage"))
local WS = cloneref(game:GetService("Workspace"))
local UIS = cloneref(game:GetService("UserInputService"))
local Tween = cloneref(game:GetService("TweenService"))
local SGui = cloneref(game:GetService("StarterGui"))
local VU = cloneref(game:GetService("VirtualUser"))
local TP = cloneref(game:GetService("TeleportService"))

local VERSION = "4.1"
local LP = Players.LocalPlayer

local function guard(f, ...) local ok, a, b = pcall(f, ...); if ok then return a, b end end
local function fireSig(s)
	if not s then return end
	if firesignal then guard(firesignal, s) else guard(function() s:Fire() end) end
end

local LOG_MAX = 120
local LC = { Info = Color3.fromRGB(170,176,188), Success = Color3.fromRGB(88,214,141),
	Warn = Color3.fromRGB(255,196,61), Error = Color3.fromRGB(255,110,110) }
local logStore, logBox
local function stamp()
	local ok, t = pcall(os.date, "*t")
	if ok and t then return string.format("[%02d:%02d:%02d]", t.hour, t.min, t.sec) end
	return "[--:--:--]"
end
local function log(lv, msg)
	local line = stamp() .. " [" .. lv .. "] " .. tostring(msg)
	print(line)
	logStore[#logStore+1] = { lv = lv, t = line }
	if #logStore > LOG_MAX then table.remove(logStore, 1) end
	if logBox and logBox.Parent then
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1,-10,0,15); l.BackgroundTransparency = 1
		l.Font = Enum.Font.Code; l.TextSize = 11
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = LC[lv] or LC.Info; l.Text = line; l.ZIndex = 60
		l.Parent = logBox
		logBox.CanvasSize = UDim2.new(0,0,0,(#logStore+2)*15+8)
	end
end
logStore = {}
log("Info", "Started v" .. VERSION)

local cfg = {
	Move = "Tween", Speed = 34, FarmDelay = 0.25, Jitter = 3, RemoteCD = 0.3,
	ConvertHoney = true, ConvertAt = 85, InstantConvert = false, WaitBefore = 1,
	FarmBlooms = true, FarmPetals = true, FarmBubbles = true, FarmCoconuts = false,
	FarmFires = false, FarmFuzz = false, FarmLeaves = true, FarmMarks = true,
	FarmShowers = false, FarmUnderClouds = false, IgnoreHoney = true, FarmDuped = true,
	FarmPopStar = true, FarmScorchingStar = true, FarmGuidingStar = false, FarmGummyStar = false,
	AutoSprinkler = true, AutoDig = true,
	FarmSprouts = false, SproutRarity = "Common", AutoPlantSprouts = false,
	FarmPuffs = false, PuffMin = 1, PuffMax = 15, HighPuffPriority = false,
	AvoidMobs = false, KillAphid = true, KillLadybug = true, KillRhino = false,
	KillSpider = true, KillMantis = false, KillScorpion = false, KillWerewolf = true,
	KillVicious = false, KillCrab = false, KillMondo = false, KillTunnel = false, TrainSnail = false,
	AutoQuest = false, AutoClaimQuest = false,
	AutoPlanters = false, HarvestAt = 100,
	AutoToys = false, AutoDispenser = false, AutoMemory = false, AutoWindShrine = false,
	AutoMonthly = true, FarmSwirled = false, FarmCaustic = false,
	HideTokens = true, HideFlowers = true, HideParticles = true, DestroyBalloons = true,
	DestroyDecor = true, HideOtherPlayers = false, NoRender = false,
	AutoRejoin = true, Anonymous = false,
}

local run = { Farm = false, Sprinkler = false, Dig = false, Convert = false, Sprout = false,
	Puff = false, Combat = false, Quest = false, Planter = false, Toys = false }

local fields, planters, lastFire = {}, {}, {}
local statusText = "Idle"
local startedAt = os.clock()

local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart) end
local function pos() local h = hrp(); return h and h.Position end
local function alive() local h = hum(); return h and h.Health > 0 end
local function dist(p) local a = pos(); if not a or not p then return math.huge end; return (a-p).Magnitude end
local function setStatus(s) statusText = s end

--=========================== REMOTE / TOOL
local function remote(name)
	local r = RS:FindFirstChild("Remotes")
	if r then
		local x = r:FindFirstChild(name)
		if x and x:IsA("RemoteEvent") then return x end
	end
	local pk = RS:FindFirstChild("Packets")
	if pk then
		local x = pk:FindFirstChild(name)
		if x and x:IsA("RemoteEvent") then return x end
	end
end

local function fire(rem, key, ...)
	if not rem then return false end
	key = key or tostring(rem)
	local now = os.clock()
	if now - (lastFire[key] or 0) < cfg.RemoteCD then return false end
	lastFire[key] = now
	local a = table.pack(...)
	guard(function() rem:FireServer(table.unpack(a, 1, a.n)) end)
	return true
end

local function findTool(pat)
	local bp = LP:FindFirstChild("Backpack")
	if not bp then return nil end
	for _, t in ipairs(bp:GetChildren()) do
		if t:IsA("Tool") and t.Name:lower():find(pat, 1, true) then return t end
	end
end

local function useTool(pat)
	local t = findTool(pat)
	if not t then return false end
	local c = char()
	if not c then return false end
	guard(function() t.Parent = c end)
	task.wait(0.25)
	guard(function() t:Activate() end)
	task.wait(0.15)
	local bp = LP:FindFirstChild("Backpack")
	if bp and t.Parent == c then guard(function() t.Parent = bp end) end
	return true
end

local function useItem(name)
	if useTool(name) then return true end
	local item = remote("Item")
	if item then return fire(item, "item:" .. name, name) end
	return false
end

local function firePrompt(p)
	if not p then return end
	if fireproximityprompt then guard(fireproximityprompt, p)
	else guard(function() p:InputHoldBegin(); task.wait(p.HoldDuration or 0.1); p:InputHoldEnd() end) end
end

--=========================== DI CHUYỂN
local tToken = 0
local function travel(target)
	if not target or not alive() then return end
	if dist(target) < 2.5 then return end
	tToken = tToken + 1
	local my = tToken
	local h, root = hum(), hrp()
	if not h or not root then return end
	if cfg.Move == "Walk" then
		h:MoveTo(target)
		local t0 = os.clock()
		while my == tToken and alive() and dist(target) > 4 and os.clock()-t0 < 4 do task.wait(0.1) end
		return
	end
	local d = dist(target)
	if d > 350 then root.CFrame = CFrame.new(target); task.wait(0.12); return end
	root.Velocity = Vector3.zero
	local dur = math.clamp(d / math.max(cfg.Speed, 12), 0.18, 1.6)
	local tw = Tween:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(target) })
	tw:Play()
	local t0 = os.clock()
	while tw.PlaybackState == Enum.PlaybackState.Playing and os.clock()-t0 < dur+0.6 do task.wait(0.04) end
end

--=========================== CACHE
local snap, snapAt = {}, 0
local function getSnap()
	if os.clock() - snapAt > 2 then snap = WS:GetDescendants(); snapAt = os.clock() end
	return snap
end

local function posOf(o)
	if o:IsA("BasePart") then return o.Position end
	if o:IsA("Model") then
		local ok, cf = pcall(function() return o:GetPivot() end)
		if ok and cf then return cf.Position end
		if o.PrimaryPart then return o.PrimaryPart.Position end
	end
end

local KNOWN_FIELDS = { "Dandelion","Sunflower","Mushroom","Blue Flower","Clover","Spider","Bamboo",
	"Strawberry","Pineapple","Pine Tree","Rose","Pumpkin","Cactus","Stump","Coconut","Pepper" }

local function fieldOfFlower(f)
	local a = f:GetAttribute("Field"); if type(a) == "string" then return a end
	for _, n in ipairs({"Field","FieldName","FieldType"}) do
		local v = f:FindFirstChild(n)
		if v and v:IsA("StringValue") then return v.Value end
	end
	for _, n in ipairs(KNOWN_FIELDS) do if f.Name:find(n, 1, true) then return n end end
	local par = f.Parent
	while par and par ~= WS do
		for _, n in ipairs(KNOWN_FIELDS) do if par.Name:find(n, 1, true) then return n end end
		par = par.Parent
	end
end

local fCache, fAt = {}, 0

local function addFlower(fld, p)
	local t = fCache[fld]
	if not t then t = {}; fCache[fld] = t end
	t[#t+1] = p
end

local function rebuildFlowers()
	fCache = {}; fAt = os.clock()
	local only = nil
	local n = 0
	for k in pairs(fields) do n = n + 1; only = k end
	if n ~= 1 then only = nil end

	local folders = {}
	for _, nm in ipairs({ "Flowers", "FlowerPatches", "Patches", "Fields" }) do
		local f = WS:FindFirstChild(nm)
		if f then folders[#folders+1] = f end
	end

	if #folders > 0 then
		for _, folder in ipairs(folders) do
			for _, f in ipairs(folder:GetChildren()) do
				local fld = fieldOfFlower(f) or only
				local p = posOf(f)
				if fld and p then addFlower(fld, p) end
			end
		end
	else
		for _, o in ipairs(getSnap()) do
			if o.Name:lower():find("flower", 1, true) or o.Name:lower():find("patch", 1, true) then
				local fld = fieldOfFlower(o) or only
				local p = posOf(o)
				if fld and p then addFlower(fld, p) end
			end
		end
	end
end

local function flowersFor(field)
	if os.clock() - fAt > 4 then rebuildFlowers() end
	return fCache[field] or {}
end

local function fieldList()
	local out, seen = {}, {}
	local found = false
	for k in pairs(fCache) do found = true; break end
	if not found then rebuildFlowers() end
	for k in pairs(fCache) do if not seen[k] then seen[k] = true; out[#out+1] = k end end
	for _, n in ipairs(KNOWN_FIELDS) do if not seen[n] then seen[n] = true; out[#out+1] = n end end
	table.sort(out)
	return out
end

local function pickField()
	local l = {}
	for k in pairs(fields) do if #(fCache[k] or {}) > 0 then l[#l+1] = k end end
	if #l == 0 then for k in pairs(fields) do l[#l+1] = k end end
	if #l == 0 then return nil end
	return l[math.random(#l)]
end

--=========================== POLLEN
local pRef, pAt = nil, 0
local function pdata()
	if pRef and pRef.IStats then return pRef end
	if os.clock() - pAt < 2 then return pRef end
	pAt = os.clock()
	local pg = LP:FindFirstChild("PlayerGui")
	local ui = pg and pg:FindFirstChild("UI")
	if not ui then return nil end
	for _, ch in ipairs(ui:GetChildren()) do
		local env = guard(getsenv, ch)
		if type(env) == "table" then
			local g = env._G
			if type(g) == "table" and g.PData then pRef = g.PData; return pRef end
		end
	end
end

local function pollenRatio()
	local d = pdata()
	if d and d.IStats and d.IStats.Capacity and d.IStats.Capacity > 0 then
		return (d.IStats.Pollen or 0) / d.IStats.Capacity
	end
	return 0
end

local function convertNow()
	setStatus("Convert")
	if cfg.InstantConvert and useItem("Instant Converter") then return end
	local hives = WS:FindFirstChild("Hives")
	local hive = hives and hives:FindFirstChild(LP.Name)
	if not hive then return end
	travel(hive.Position + Vector3.new(0,3,0))
	task.wait(cfg.WaitBefore)
	for _, o in ipairs(hive:GetDescendants()) do
		if o:IsA("ProximityPrompt") then firePrompt(o); task.wait(0.2) end
	end
end

--=========================== TOKEN
local TOKENS = {
	FarmPopStar = { "PopStar" }, FarmScorchingStar = { "ScorchingStar" },
	FarmGuidingStar = { "GuidingStar" }, FarmGummyStar = { "GummyStar" },
	FarmBlooms = { "Bloom" }, FarmPetals = { "Petal" }, FarmBubbles = { "Bubble" },
	FarmCoconuts = { "Coconut" }, FarmFires = { "Fire" }, FarmFuzz = { "FuzzBomb" },
	FarmLeaves = { "Leaf" }, FarmMarks = { "Mark" }, FarmShowers = { "Shower" },
	FarmDuped = { "Duped" }, FarmSwirled = { "Swirled" }, FarmCaustic = { "Caustic" },
}
local function wantedTokens()
	local out = {}
	for k, l in pairs(TOKENS) do if cfg[k] then for _, n in ipairs(l) do out[#out+1] = n end end end
	if not cfg.IgnoreHoney then out[#out+1] = "Honey" end
	return out
end
local function nearestIn(list, folder, radius)
	local a = pos(); if not a or not folder then return nil end
	local best, bp, bd = nil, nil, radius
	for _, o in ipairs(folder:GetChildren()) do
		local p = posOf(o)
		if p then
			local nm = o.Name:lower()
			for _, n in ipairs(list) do
				if nm:find(n:lower(), 1, true) then
					local d = (p-a).Magnitude
					if d < bd then bd, best, bp = d, o, p end
					break
				end
			end
		end
	end
	return best, bp
end
local function findToken()
	local w = wantedTokens(); if #w == 0 then return nil end
	local tk = WS:FindFirstChild("Tokens")
	if tk and tk:FindFirstChild(LP.Name) then local o,p = nearestIn(w, tk[LP.Name], 90); if o then return o,p end end
	local st = WS:FindFirstChild("ServerTokens")
	if st then local o,p = nearestIn(w, st, 90); if o then return o,p end end
	local se = WS:FindFirstChild("ServerEffects")
	if se then local o,p = nearestIn(w, se, 70); if o then return o,p end end
end

local MOBS = { KillAphid = "Aphid", KillLadybug = "Ladybug", KillRhino = "Rhino Beetle",
	KillSpider = "Spider", KillMantis = "Mantis", KillScorpion = "Scorpion",
	KillWerewolf = "Werewolf", KillVicious = "Vicious Bee", KillCrab = "Coconut Crab",
	KillMondo = "Mondo Chick", KillTunnel = "Tunnel Bear", TrainSnail = "Stump Snail" }
local function findMob()
	local names = {}
	for k, n in pairs(MOBS) do if cfg[k] then names[#names+1] = n end end
	if #names == 0 then return nil end
	local a = pos(); if not a then return nil end
	local best, bp, bd = nil, nil, 120
	for _, o in ipairs(getSnap()) do
		if o:IsA("Model") then
			local p = posOf(o)
			if p then
				for _, n in ipairs(names) do
					if o.Name:lower():find(n:lower(), 1, true) then
						local d = (p-a).Magnitude
						if d < bd then bd, best, bp = d, o, p end
						break
					end
				end
			end
		end
	end
	return best, bp
end

local RAR = { common = 1, rare = 2, epic = 3, legendary = 4, mythic = 5, divine = 6 }
local function rarityOf(n)
	local b, bv = "common", 1
	for k, v in pairs(RAR) do if n:lower():find(k, 1, true) and v > bv then b, bv = k, v end end
	return b, bv
end
local function findModelBy(keyword, minLv, maxLv)
	local a = pos(); if not a then return nil end
	local best, bp, bd = nil, nil, 250
	for _, o in ipairs(getSnap()) do
		if o:IsA("Model") and o.Name:lower():find(keyword, 1, true) then
			local p = posOf(o)
			if p then
				local lv = tonumber(o:GetAttribute("Level") or o.Name:match("(%d+)")) or 1
				local d = (p-a).Magnitude
				if lv >= minLv and lv <= maxLv and d < bd then bd, best, bp = d, o, p end
			end
		end
	end
	return best, bp
end

local function attack()
	local c = char()
	local tool = c and c:FindFirstChildWhichIsA("Tool")
	if tool then guard(function() tool:Activate() end)
	else guard(function() VU:CaptureController(); VU:ClickButton1(Vector2.new(500,500)) end) end
end

--=========================== ANTILAG
local function hideFolder(name, hide)
	local f = WS:FindFirstChild(name)
	if not f then return end
	for _, o in ipairs(f:GetDescendants()) do
		if o:IsA("BasePart") then o.LocalTransparencyModifier = hide and 1 or 0 end
	end
end
local function applyAntiLag()
	hideFolder("Tokens", cfg.HideTokens)
	hideFolder("ServerTokens", cfg.HideTokens)
	hideFolder("ServerEffects", cfg.HideParticles)
	hideFolder("Flowers", cfg.HideFlowers)
	hideFolder("Balloons", cfg.DestroyBalloons)
	hideFolder("Decorations", cfg.DestroyDecor)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LP and p.Character then
			for _, o in ipairs(p.Character:GetDescendants()) do
				if o:IsA("BasePart") then o.LocalTransparencyModifier = cfg.HideOtherPlayers and 1 or 0 end
			end
		end
	end
end

--=========================== REWARD
local function clickGui(pat)
	local hit = 0
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return hit end
	for _, o in ipairs(pg:GetDescendants()) do
		if (o:IsA("TextButton") or o:IsA("ImageButton")) and o.Visible then
			local l = (o:IsA("TextButton") and o.Text or "") .. "|" .. o.Name
			if l:lower():find(pat, 1, true) then fireSig(o.MouseButton1Click); hit = hit + 1 end
		end
	end
	return hit
end

local function claimMonthly()
	setStatus("Claim monthly")
	log("Info", "Claim monthly")
	local okTool = useTool("monthly")
	if not okTool then okTool = useTool("gift") end
	if okTool then log("Success", "Đã dùng tool Monthly Gift") end

	local sent = 0
	local item = remote("Item")
	if item then
		for _, n in ipairs({ "Monthly Gift", "MonthlyReward", "Monthly" }) do
			fire(item, "m:"..n, n); task.wait(0.3); sent = sent + 1
		end
	end

	local hits = 0
	for _, p in ipairs({ "monthly", "tháng" }) do hits = hits + clickGui(p) end

	log("Success", string.format("Monthly: tool=%s remote=%d gui=%d", tostring(okTool), sent, hits))
	if not okTool and sent == 0 and hits == 0 then log("Warn", "Không thấy Monthly Gift ở đâu cả") end
end

local function claimDaily()
	setStatus("Claim daily")
	if useTool("daily") then return end
	local item = remote("Item")
	if item then for _, n in ipairs({ "Daily Reward", "Daily" }) do fire(item, "d:"..n, n); task.wait(0.3) end end
	for _, p in ipairs({ "daily", "hằng ngày" }) do clickGui(p) end
end

local function printTimers()
	local d = pdata()
	if not d or not d.Cooldowns2 then log("Warn", "Không đọc được PData"); return end
	for k, v in pairs(d.Cooldowns2) do
		if type(v) == "number" and v > 0 then log("Info", string.format("%s: %.0fs", tostring(k), v)) end
	end
end

local function autoMonthlyLoop()
	log("Success", "Auto Monthly ON")
	while cfg.AutoMonthly do
		guard(claimMonthly)
		for _ = 1, 1800 do task.wait(1); if not cfg.AutoMonthly then break end end
	end
end

--=========================== MAIN LOOP
local lastLog = {}
local function tl(k, lv, m, g)
	g = g or 4
	if os.clock() - (lastLog[k] or 0) < g then return end
	lastLog[k] = os.clock(); log(lv, m)
end

local function mainLoop()
	while true do
		if alive() then
			local did = false

			if run.Convert and cfg.ConvertHoney and pollenRatio() * 100 >= cfg.ConvertAt then
				convertNow(); did = true
			end

			if not did then
				local t, p = findToken()
				if t then setStatus("Nhặt "..t.Name); tl("tk"..t.Name, "Info", "Token "..t.Name); travel(p + Vector3.new(0,1.5,0)); did = true end
			end

			if not did and run.Dig then
				local a = pos()
				if a then
					for _, o in ipairs(getSnap()) do
						if o:IsA("BasePart") and o.Name:lower():find("dig", 1, true) then
							local p = o.Position
							if (p-a).Magnitude < 150 then tl("dig","Info","Digging"); travel(p + Vector3.new(0,1,0)); did = true; break end
						end
					end
				end
			end

			if not did and run.Sprout and cfg.FarmSprouts then
				local s, p = findModelBy("sprout", RAR[(cfg.SproutRarity or "Common"):lower()] or 1, 99)
				if s then tl("sp","Info","Sprout "..rarityOf(s.Name)); travel(p + Vector3.new(0,2,0)); did = true end
			end

			if not did and run.Puff and cfg.FarmPuffs then
				local s, p = findModelBy("puffshroom", cfg.PuffMin, cfg.PuffMax)
				if s then tl("pf","Info","Puffshroom"); travel(p + Vector3.new(0,2,0)); did = true end
			end

			if not did and run.Combat then
				local m, p = findMob()
				if m then setStatus("Đánh "..m.Name); travel(p + Vector3.new(0,2,0)); attack(); did = true end
			end

			if not did and run.Farm then
				local f = pickField()
				if f then
					local fl = flowersFor(f)
					if #fl > 0 then
						local p = fl[math.random(#fl)]
						setStatus("Farm "..f); tl("fld","Info","Farming "..f, 5)
						travel(p + Vector3.new(math.random(-cfg.Jitter,cfg.Jitter),0,math.random(-cfg.Jitter,cfg.Jitter)))
						task.wait(cfg.FarmDelay); did = true
					else
						setStatus("Không thấy hoa")
					end
				end
			end

			if not did then task.wait(0.3) end
			task.wait(0.05)
		else task.wait(0.4) end
	end
end

local function loopSprinkler()
	while true do
		if run.Sprinkler and alive() then useTool("sprinkler"); task.wait(16 + math.random()*4) else task.wait(1) end
	end
end
local function loopQuest()
	while true do
		if run.Quest and alive() then
			local npcs = WS:FindFirstChild("NPCs")
			local q = remote("Quest")
			if npcs and q then
				for _, n in ipairs(npcs:GetChildren()) do
					if n:FindFirstChild("Pad") then fire(q, "q:"..n.Name, n.Name); task.wait(0.3) end
				end
			end
			task.wait(4)
		else task.wait(1) end
	end
end
local function loopPlanter()
	while true do
		if run.Planter and alive() then
			for _, p in ipairs(planters) do useTool(p); task.wait(1.2) end
			for _, o in ipairs(getSnap()) do
				if o:IsA("ProximityPrompt") and o.ActionText:lower():find("harvest") then firePrompt(o) end
			end
			task.wait(3)
		else task.wait(1) end
	end
end
local function loopToys()
	while true do
		if run.Toys and alive() then
			if cfg.AutoToys then useTool("field booster") end
			task.wait(1)
			if cfg.AutoDispenser then useTool("dispenser") end
			task.wait(1)
			if cfg.AutoMemory then
				local pg = LP:FindFirstChild("PlayerGui")
				if pg then
					for _, l in ipairs(pg:GetDescendants()) do
						if l:IsA("TextButton") and (l.Text:find("Match") or l.Name:find("Memory")) then fireSig(l.MouseButton1Click) end
					end
				end
			end
			if cfg.AutoWindShrine then useTool("wind shrine") end
			task.wait(4)
		else task.wait(1) end
	end
end

--=========================== UI
local T = { bg = Color3.fromRGB(15,16,19), panel = Color3.fromRGB(23,25,30),
	row = Color3.fromRGB(30,33,39), stroke = Color3.fromRGB(48,52,62),
	text = Color3.fromRGB(233,235,240), sub = Color3.fromRGB(140,146,158),
	accent = Color3.fromRGB(255,196,61), on = Color3.fromRGB(88,214,141) }
local function mk(cl, props, parent)
	local o = Instance.new(cl)
	for k, v in pairs(props) do o[k] = v end
	if parent then
		if props.ZIndex == nil and o:IsA("GuiObject") and parent:IsA("GuiObject") then
			o.ZIndex = math.min(parent.ZIndex + 1, 2000)
		end
		o.Parent = parent
	end
	return o
end
local function corner(o, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function stroke(o, c) mk("UIStroke", { Color = c or T.stroke, Thickness = 1 }, o) end

local root = mk("ScreenGui", { Name = "AtlasReloaded", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999999 })
do
	local par = guard(gethui) or guard(function() return game:GetService("CoreGui") end) or LP:FindFirstChild("PlayerGui")
	local ok = pcall(function() root.Parent = par end)
	if not ok or not root.Parent then root.Parent = LP:FindFirstChild("PlayerGui") end
end

local console = mk("Frame", { Size = UDim2.fromOffset(430,140), Position = UDim2.new(0,16,1,-160),
	BackgroundColor3 = T.bg, BorderSizePixel = 0, ZIndex = 50 }, root)
corner(console,10); stroke(console)
local chh = mk("Frame", { Size = UDim2.new(1,0,0,24), BackgroundColor3 = T.panel, BorderSizePixel = 0 }, console)
corner(chh,10)
mk("TextLabel", { Size = UDim2.new(1,-120,1,0), Position = UDim2.fromOffset(10,0), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = T.accent, TextXAlignment = Enum.TextXAlignment.Left,
	Text = "CONSOLE • v"..VERSION }, chh)
local function cb2(t, x, f)
	local b = mk("TextButton", { Size = UDim2.fromOffset(46,17), Position = UDim2.new(1,x,0.5,-8),
		BackgroundColor3 = T.row, BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = 10,
		TextColor3 = T.text, Text = t, AutoButtonColor = false }, chh)
	corner(b,6); b.MouseButton1Click:Connect(f)
end
cb2("Clear", -56, function()
	for _, k in ipairs(logBox:GetChildren()) do if k:IsA("TextLabel") then k:Destroy() end end
	logStore = {}; logBox.CanvasSize = UDim2.new()
end)
cb2("–", -8, function() console.Visible = false end)
logBox = mk("ScrollingFrame", { Size = UDim2.new(1,-8,1,-30), Position = UDim2.fromOffset(4,26),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new() }, console)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0,1) }, logBox)

local main = mk("Frame", { Size = UDim2.fromOffset(540,380), Position = UDim2.fromScale(0.5,0.42),
	AnchorPoint = Vector2.new(0.5,0.5), BackgroundColor3 = T.bg, BorderSizePixel = 0, ZIndex = 10 }, root)
corner(main,12); stroke(main, T.accent)
local header = mk("Frame", { Size = UDim2.new(1,0,0,40), BackgroundColor3 = T.panel, BorderSizePixel = 0 }, main)
corner(header,12)
mk("TextLabel", { Size = UDim2.new(1,-150,1,0), Position = UDim2.fromOffset(14,0), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = T.accent, Text = "ATLAS RELOADED • v"..VERSION }, header)
local function hb(t, x, f)
	local b = mk("TextButton", { Size = UDim2.fromOffset(28,26), Position = UDim2.new(1,x,0.5,-13),
		BackgroundColor3 = T.row, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12,
		TextColor3 = T.text, Text = t, AutoButtonColor = false }, header)
	corner(b,7); b.MouseButton1Click:Connect(f)
end
hb("LOG", -94, function() console.Visible = not console.Visible end)
hb("–", -62, function() main.Visible = false end)
hb("×", -32, function() root:Destroy(); _G.__AtlasReloaded = nil end)
do
	local dr, st, sp
	header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dr = true; st = i.Position; sp = main.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dr and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - st
			main.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dr = false end
	end)
end

local side = mk("Frame", { Size = UDim2.new(0,112,1,-50), Position = UDim2.fromOffset(8,46),
	BackgroundColor3 = T.panel, BorderSizePixel = 0 }, main)
corner(side,10)
local sideS = mk("ScrollingFrame", { Size = UDim2.fromScale(1,1), BackgroundTransparency = 1,
	BorderSizePixel = 0, ScrollBarThickness = 3, CanvasSize = UDim2.new() }, side)
mk("UIPadding", { PaddingTop = UDim.new(0,6) }, sideS)
mk("UIListLayout", { Padding = UDim.new(0,3), SortOrder = Enum.SortOrder.LayoutOrder }, sideS)
local content = mk("Frame", { Size = UDim2.new(1,-132,1,-92), Position = UDim2.fromOffset(124,46),
	BackgroundTransparency = 1 }, main)
local statusLbl = mk("TextLabel", { Size = UDim2.new(1,-132,0,16), Position = UDim2.new(0,124,1,-28),
	BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.sub,
	TextXAlignment = Enum.TextXAlignment.Left, Text = "Idle" }, main)

local reopen = mk("TextButton", { Size = UDim2.fromOffset(42,42), Position = UDim2.new(1,-56,1,-104),
	BackgroundColor3 = T.accent, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 17,
	TextColor3 = T.bg, Text = "A", AutoButtonColor = false, ZIndex = 900 }, root)
corner(reopen,21); reopen.MouseButton1Click:Connect(function() main.Visible = not main.Visible end)

local tabs, tabBtn, order = {}, {}, 0
local function openTab(n)
	for k, p in pairs(tabs) do
		p.Visible = (k == n)
		tabBtn[k].BackgroundColor3 = (k == n) and T.accent or T.row
		tabBtn[k].TextColor3 = (k == n) and T.bg or T.text
	end
end
local function makeTab(n)
	order = order + 1
	local b = mk("TextButton", { Size = UDim2.new(1,-12,0,27), BackgroundColor3 = T.row,
		BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 11, TextColor3 = T.text,
		Text = n, AutoButtonColor = false, LayoutOrder = order }, sideS)
	corner(b,7)
	local page = mk("ScrollingFrame", { Size = UDim2.fromScale(1,1), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false }, content)
	mk("UIListLayout", { Padding = UDim.new(0,5), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	tabs[n] = page; tabBtn[n] = b
	sideS.CanvasSize = UDim2.new(0,0,0, order*31+12)
	b.MouseButton1Click:Connect(function() openTab(n) end)
	return page
end
local function lbl(p, t)
	mk("TextLabel", { Size = UDim2.new(1,-12,0,20), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = T.accent,
		TextXAlignment = Enum.TextXAlignment.Left, Text = t }, p)
end
local function tog(p, t, key, cb)
	local row = mk("Frame", { Size = UDim2.new(1,-12,0,29), BackgroundColor3 = T.row, BorderSizePixel = 0 }, p)
	corner(row,8)
	mk("TextLabel", { Size = UDim2.new(1,-54,1,0), Position = UDim2.fromOffset(10,0), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left, Text = t }, row)
	local sw = mk("Frame", { Size = UDim2.fromOffset(32,15), Position = UDim2.new(1,-42,0.5,-7),
		BackgroundColor3 = T.stroke, BorderSizePixel = 0 }, row)
	corner(sw,8)
	local kn = mk("Frame", { Size = UDim2.fromOffset(11,11), Position = UDim2.fromOffset(2,2),
		BackgroundColor3 = T.text, BorderSizePixel = 0 }, sw)
	corner(kn,6)
	local b = mk("TextButton", { Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Text = "" }, row)
	local st = cfg[key]
	local function paint()
		sw.BackgroundColor3 = st and T.on or T.stroke
		kn.Position = st and UDim2.new(1,-13,0,2) or UDim2.fromOffset(2,2)
	end
	paint()
	b.MouseButton1Click:Connect(function()
		st = not st
		if key then cfg[key] = st end
		paint(); if cb then cb(st) end
	end)
end
local function sld(p, t, min, max, key)
	local row = mk("Frame", { Size = UDim2.new(1,-12,0,42), BackgroundColor3 = T.row, BorderSizePixel = 0 }, p)
	corner(row,8)
	local l = mk("TextLabel", { Size = UDim2.new(1,-20,0,15), Position = UDim2.fromOffset(10,4),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left, Text = t.."  ["..cfg[key].."]" }, row)
	local tr = mk("Frame", { Size = UDim2.new(1,-20,0,6), Position = UDim2.new(0,10,1,-12),
		BackgroundColor3 = T.stroke, BorderSizePixel = 0 }, row)
	corner(tr,3)
	local f = mk("Frame", { Size = UDim2.new((cfg[key]-min)/(max-min),0,1,0), BackgroundColor3 = T.accent }, tr)
	corner(f,3)
	local hit = mk("TextButton", { Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Text = "" }, tr)
	local function setX(x)
		local a = math.clamp((x - tr.AbsolutePosition.X)/math.max(tr.AbsoluteSize.X,1),0,1)
		local v = math.floor(min + (max-min)*a + 0.5)
		f.Size = UDim2.new(a,0,1,0); l.Text = t.."  ["..v.."]"; cfg[key] = v
	end
	local dr = false
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dr = true; setX(i.Position.X) end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dr = false end
	end)
	UIS.InputChanged:Connect(function(i)
		if dr and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setX(i.Position.X) end
	end)
end
local function btn(p, t, f, col)
	local b = mk("TextButton", { Size = UDim2.new(1,-12,0,29), BackgroundColor3 = col or T.row,
		BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 11,
		TextColor3 = col and T.bg or T.text, Text = t, AutoButtonColor = false }, p)
	corner(b,8); if not col then stroke(b) end
	b.MouseButton1Click:Connect(function() pcall(f) end)
end
local function multi(p, t, opts, store)
	local w = mk("Frame", { Size = UDim2.new(1,-12,0,29), BackgroundColor3 = T.row, BorderSizePixel = 0 }, p)
	corner(w,8)
	local l = mk("TextLabel", { Size = UDim2.new(1,-20,1,0), Position = UDim2.fromOffset(10,0),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left, Text = t.."  ▼" }, w)
	local open = false
	local list = mk("Frame", { Size = UDim2.new(1,0,0,0), Position = UDim2.new(0,0,1,4),
		BackgroundColor3 = T.panel, BorderSizePixel = 0, Visible = false, ZIndex = 400 }, w)
	corner(list,8); stroke(list)
	mk("UIListLayout", { Padding = UDim.new(0,2) }, list)
	mk("UIPadding", { PaddingTop = UDim.new(0,4), PaddingBottom = UDim.new(0,4) }, list)
	for _, o in ipairs(opts) do
		local ob = mk("TextButton", { Size = UDim2.new(1,-8,0,23), BackgroundColor3 = T.bg,
			BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = T.sub,
			TextXAlignment = Enum.TextXAlignment.Left, Text = "  "..o, AutoButtonColor = false, ZIndex = 401 }, list)
		corner(ob,6)
		ob.MouseButton1Click:Connect(function()
			if store[o] then store[o] = nil; ob.TextColor3 = T.sub; ob.Text = "  "..o
			else store[o] = true; ob.TextColor3 = T.on; ob.Text = "  ✓ "..o end
		end)
	end
	local b = mk("TextButton", { Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Text = "", ZIndex = 402 }, w)
	b.MouseButton1Click:Connect(function()
		open = not open; list.Visible = open
		list.Size = UDim2.new(1,0,0,#opts*25+8)
		l.Text = t..(open and "  ▲" or "  ▼")
	end)
end

--=========================== TABS
local tF = makeTab("Farming")
tog(tF, "Auto Sprinkler", "AutoSprinkler", function(v) run.Sprinkler = v end)
tog(tF, "Auto Dig", "AutoDig", function(v) run.Dig = v end)
lbl(tF, "Farm Settings")
tog(tF, "Auto Scorching Star", "FarmScorchingStar")
tog(tF, "Auto Pop Star", "FarmPopStar")
tog(tF, "Auto Guiding Star", "FarmGuidingStar")
tog(tF, "Auto Gummy Star", "FarmGummyStar")
tog(tF, "Farm Blooms", "FarmBlooms")
tog(tF, "Farm Petals", "FarmPetals")
tog(tF, "Farm Bubbles", "FarmBubbles")
tog(tF, "Farm Coconuts", "FarmCoconuts")
tog(tF, "Farm Fires", "FarmFires")
tog(tF, "Farm Fuzz Bombs", "FarmFuzz")
tog(tF, "Farm Leaves", "FarmLeaves")
tog(tF, "Farm Marks", "FarmMarks")
tog(tF, "Farm Showers", "FarmShowers")
tog(tF, "Farm Under Clouds", "FarmUnderClouds")
tog(tF, "Farm Duped Tokens", "FarmDuped")
tog(tF, "Ignore Honey Tokens", "IgnoreHoney")
multi(tF, "Allowed Fields", fieldList(), fields)

local tC = makeTab("Convert")
tog(tC, "Auto Convert", "ConvertHoney", function(v) run.Convert = v end)
sld(tC, "Convert At %", 50, 100, "ConvertAt")
tog(tC, "Instant Convert", "InstantConvert")
sld(tC, "Wait Before Convert (x0.1s)", 1, 30, "WaitBefore")
btn(tC, "Convert Now", convertNow, T.accent)

local tS = makeTab("Sprout")
tog(tS, "Farm Sprouts", "FarmSprouts", function(v) run.Sprout = v end)
tog(tS, "Auto Plant Sprouts", "AutoPlantSprouts")
tog(tS, "Farm Puffshrooms", "FarmPuffs", function(v) run.Puff = v end)
tog(tS, "High Level Priority", "HighPuffPriority")
sld(tS, "Puff Min Level", 1, 15, "PuffMin")
sld(tS, "Puff Max Level", 1, 15, "PuffMax")

local tK = makeTab("Combat")
tog(tK, "Auto Avoid Mobs", "AvoidMobs")
lbl(tK, "Monsters")
tog(tK, "Aphid", "KillAphid", function(v) run.Combat = v end)
tog(tK, "Ladybug", "KillLadybug")
tog(tK, "Rhino Beetle", "KillRhino")
tog(tK, "Spider", "KillSpider")
tog(tK, "Mantis", "KillMantis")
tog(tK, "Scorpion", "KillScorpion")
tog(tK, "Werewolf", "KillWerewolf")
lbl(tK, "Bosses")
tog(tK, "Vicious Bee", "KillVicious")
tog(tK, "Coconut Crab", "KillCrab")
tog(tK, "Mondo Chick", "KillMondo")
tog(tK, "Tunnel Bear", "KillTunnel")
tog(tK, "Train Stump Snail", "TrainSnail")

local tQ = makeTab("Quests")
tog(tQ, "Auto Complete Quests", "AutoQuest", function(v) run.Quest = v end)
tog(tQ, "Auto Claim Quests", "AutoClaimQuest", function(v) run.Quest = v end)
btn(tQ, "Claim tất cả NPC ngay", function()
	local npcs = WS:FindFirstChild("NPCs")
	local q = remote("Quest")
	if npcs and q then for _, n in ipairs(npcs:GetChildren()) do fire(q, "q:"..n.Name, n.Name); task.wait(0.3) end end
end)

local tP = makeTab("Planters")
tog(tP, "Auto Planters", "AutoPlanters", function(v) run.Planter = v end)
sld(tP, "Harvest At %", 50, 100, "HarvestAt")
multi(tP, "Allowed Planters", { "Plastic Planter","Candy Planter","Red Clay Planter","Blue Clay Planter",
	"Ticket Planter","Festive Planter","Hydroponic Planter","Pesticide Planter","Petal Planter",
	"Heat-Treated Planter","The Planter Of Plenty" }, planters)
lbl(tP, "Monthly Rewards")
tog(tP, "Auto Monthly Rewards", "AutoMonthly")
tog(tP, "Farm Swirled Wax", "FarmSwirled")
tog(tP, "Farm Caustic Wax", "FarmCaustic")
btn(tP, "Claim Monthly ngay", claimMonthly, T.on)
btn(tP, "Print Timers", printTimers)

local tT = makeTab("Toys")
tog(tT, "Auto Toys", "AutoToys", function(v) run.Toys = v end)
tog(tT, "Auto Dispenser", "AutoDispenser")
tog(tT, "Auto Memory Match", "AutoMemory")
tog(tT, "Auto Wind Shrine", "AutoWindShrine")

local tA = makeTab("Anti Lag")
tog(tA, "Hide Tokens", "HideTokens", applyAntiLag)
tog(tA, "Hide Flowers", "HideFlowers", applyAntiLag)
tog(tA, "Hide Particles", "HideParticles", applyAntiLag)
tog(tA, "Destroy Balloons", "DestroyBalloons", applyAntiLag)
tog(tA, "Destroy Decorations", "DestroyDecor", applyAntiLag)
tog(tA, "Hide Other Players", "HideOtherPlayers", applyAntiLag)
btn(tA, "Áp dụng lại Anti Lag", applyAntiLag, T.accent)

local tCf = makeTab("Config")
lbl(tCf, "Movement")
tog(tCf, "Walk (thay Tween)", nil, function(v) cfg.Move = v and "Walk" or "Tween" end)
sld(tCf, "Tween Speed", 15, 90, "Speed")
tog(tCf, "Auto Rejoin", "AutoRejoin")
multi(tCf, "Chọn field farm", fieldList(), fields)

local tR = makeTab("Reward")
btn(tR, "CLAIM MONTHLY REWARD", claimMonthly, T.on)
btn(tR, "Claim Daily Reward", claimDaily)
btn(tR, "Print Timers", printTimers)

local tD = makeTab("Debug")
btn(tD, "Kiểm tra cấu trúc game", function()
	local r = RS:FindFirstChild("Remotes")
	local pk = RS:FindFirstChild("Packets")
	log("Info", "Remotes: " .. tostring(r and "CÓ" or "không"))
	if r then log("Info", "  Item: " .. tostring(r:FindFirstChild("Item"))) end
	log("Info", "Packets: " .. tostring(pk and "CÓ" or "không"))
	local fl = WS:FindFirstChild("Flowers")
	log("Info", "Flowers folder: " .. tostring(fl and "CÓ" or "không"))
	if fl then
		local k = fl:GetChildren()[1]
		log("Info", "  mẫu: " .. tostring(k and k.Name) .. " | class " .. tostring(k and k.ClassName))
		log("Info", "  số lượng: " .. #fl:GetChildren())
	end
	rebuildFlowers()
	local n = 0
	for k in pairs(fCache) do n = n + 1; log("Info", "  field tìm được: " .. k) end
	log("Info", "Tổng field: " .. n)
end, T.accent)
btn(tD, "Bật tất cả token", function() for k in pairs(TOKENS) do cfg[k] = true end end)
btn(tD, "Rejoin", function() TP:Teleport(game.PlaceId, LP) end)
btn(tD, "Unload", function() root:Destroy(); _G.__AtlasReloaded = nil end)

openTab("Farming")
task.spawn(function()
	while root.Parent do
		statusLbl.Text = statusText .. "   •   uptime " .. math.floor(os.clock()-startedAt) .. "s"
		task.wait(0.5)
	end
end)

--=========================== START
_G.__AtlasReloaded = root
guard(function() LP.Idled:Connect(function() VU:CaptureController(); VU:ClickButton2(Vector2.new()) end) end)
guard(function()
	Players.PlayerRemoving:Connect(function(p)
		if p == LP and cfg.AutoRejoin then task.wait(8); guard(function() TP:Teleport(game.PlaceId, LP) end) end
	end)
end)

task.spawn(function()
	if not LP.Character then LP.CharacterAdded:Wait() end
	LP.Character:WaitForChild("HumanoidRootPart", 15)
	local n = 0
	repeat task.wait(0.5); n = n + 1 until WS:FindFirstChild("Flowers") or n > 30

	applyAntiLag()
	rebuildFlowers()
	local fl = fieldList()
	for _, f in ipairs(fl) do fields[f] = true end
	run.Farm = true; run.Convert = true; run.Sprinkler = true; run.Dig = true
	log("Success", "Sẵn sàng — " .. #fl .. " field")

	task.spawn(mainLoop); task.spawn(loopSprinkler); task.spawn(loopQuest)
	task.spawn(loopPlanter); task.spawn(loopToys); task.spawn(autoMonthlyLoop)
end)
