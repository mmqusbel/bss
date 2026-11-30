--[[
	ATLAS RELOADED v3.0
	- MỘT vòng lặp di chuyển duy nhất, có ưu tiên (hết giật qua lại)
	- Không phụ thuộc FieldZones: đọc field từ attribute/StringValue/tên hoa
	- Cache instance + cache hoa + cache PData => hết lag
	- Monthly: quét cả Model/Part theo tên, bán kính rộng
]]

if _G.__AtlasReloaded then
	pcall(function() _G.__AtlasReloaded:Destroy() end)
	_G.__AtlasReloaded = nil
end

local cloneref = cloneref or function(o) return o end

local Players     = cloneref(game:GetService("Players"))
local RS          = cloneref(game:GetService("ReplicatedStorage"))
local WS          = cloneref(game:GetService("Workspace"))
local UIS         = cloneref(game:GetService("UserInputService"))
local Tween       = cloneref(game:GetService("TweenService"))
local StarterGui  = cloneref(game:GetService("StarterGui"))
local Http        = cloneref(game:GetService("HttpService"))
local VirtualUser = cloneref(game:GetService("VirtualUser"))
local Teleport    = cloneref(game:GetService("TeleportService"))

local VERSION = "3.0"
local LP = Players.LocalPlayer
local MOBILE = UIS.TouchEnabled and not UIS.KeyboardEnabled

local function notify(title, text, dur)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = title, Text = text, Duration = dur or 5 })
	end)
end

local function guard(fn, ...)
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
	return nil
end

local function fireSig(sig)
	if not sig then return end
	if firesignal then guard(firesignal, sig) else guard(function() sig:Fire() end) end
end

--============================================================
local LOG_MAX = 150
local LOG_COLOR = {
	Info = Color3.fromRGB(170, 176, 188),
	Success = Color3.fromRGB(88, 214, 141),
	Warn = Color3.fromRGB(255, 196, 61),
	Error = Color3.fromRGB(255, 110, 110),
}
local logStore, logScroll

local function ts()
	local ok, t = pcall(os.date, "*t")
	if ok and t then return string.format("[%02d:%02d:%02d]", t.hour, t.min, t.sec) end
	return "[--:--:--]"
end

local function log(level, msg)
	local line = ts() .. " [" .. level .. "] " .. tostring(msg)
	print(line)
	logStore[#logStore + 1] = { level = level, text = line }
	if #logStore > LOG_MAX then table.remove(logStore, 1) end
	if logScroll and logScroll.Parent then
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, -10, 0, 15)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Code
		l.TextSize = 11
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextColor3 = LOG_COLOR[level] or LOG_COLOR.Info
		l.Text = line
		l.ZIndex = 60
		l.Parent = logScroll
		local kids = logScroll:GetChildren()
		if #kids > LOG_MAX + 2 then
			for _, k in ipairs(kids) do
				if k:IsA("TextLabel") then k:Destroy(); break end
			end
		end
		logScroll.CanvasSize = UDim2.new(0, 0, 0, (#logStore + 2) * 15 + 8)
	end
end

logStore = {}
log("Info", "Started — version " .. VERSION)

--============================================================
local cfg = {
	Speed = 32, StealthWalk = false, RemoteCD = 0.35, FarmDelay = 0.22, Jitter = 3,
	ConvertAt = 0.85, WaitConvert = 1.2, SproutMinRar = "Common",
	PuffMin = 1, PuffMax = 8, AutoReconnect = true, RejoinDelay = 8,
	Webhook = "", Console = true, AutoStart = true, AutoMonthly = true,
}

local run = {
	Farm = false, Sprinkler = false, Dig = false,
	PopStar = false, ScorchingStar = false, GuidingStar = false,
	Balloon = false, Bubble = false, Fire = false, Coconut = false,
	Meteor = false, Firefly = false, FuzzBomb = false, Leaf = false, Mark = false,
	Convert = false, Sprout = false, Puff = false,
	Mobs = false, Windy = false, Vicious = false, Crab = false, Mondo = false, Snail = false,
	Quest = false, Planter = false, Toys = false,
}

local fields, planters, lastFire = {}, {}, {}
local statusText = "Idle"
local startedAt = os.clock()

--============================================================
local function char() return LP.Character end
local function hum() local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp() local c = char(); return c and (c:FindFirstChild("HumanoidRootPart") or c.PrimaryPart) end
local function pos() local h = hrp(); return h and h.Position end
local function alive() local h = hum(); return h and h.Health > 0 end
local function dist(p)
	local a = pos()
	if not a or not p then return math.huge end
	return (a - p).Magnitude
end

local function fire(remote, key, ...)
	if not remote then return false end
	key = key or tostring(remote)
	local now = os.clock()
	if now - (lastFire[key] or 0) < cfg.RemoteCD then return false end
	lastFire[key] = now
	local args = table.pack(...)
	guard(function() remote:FireServer(table.unpack(args, 1, args.n)) end)
	return true
end

local function useItem(name)
	local remotes = RS:FindFirstChild("Remotes")
	local item = remotes and remotes:FindFirstChild("Item")
	if not item then return false end
	return fire(item, "item:" .. name, name)
end

local function firePrompt(prompt)
	if not prompt then return end
	if fireproximityprompt then
		guard(fireproximityprompt, prompt)
	else
		guard(function()
			prompt:InputHoldBegin()
			task.wait(prompt.HoldDuration or 0.1)
			prompt:InputHoldEnd()
		end)
	end
end

--============================================================
local travelToken = 0

local function travel(target)
	if not target or not alive() then return end
	travelToken = travelToken + 1
	local my = travelToken
	local h, root = hum(), hrp()
	if not h or not root then return end

	if cfg.StealthWalk then
		h:MoveTo(target)
		local t0 = os.clock()
		while my == travelToken and alive() and dist(target) > 4 and os.clock() - t0 < 4 do task.wait(0.1) end
		return
	end

	local d = dist(target)
	if d > 350 then
		root.CFrame = CFrame.new(target)
		task.wait(0.1)
		return
	end
	root.Velocity = Vector3.zero
	local dur = math.clamp(d / math.max(cfg.Speed, 10), 0.06, 1.6)
	local tw = Tween:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(target) })
	tw:Play()
	local t0 = os.clock()
	while tw.PlaybackState == Enum.PlaybackState.Playing and os.clock() - t0 < dur + 0.6 do task.wait(0.04) end
end

local function setStatus(s) statusText = s end

--============================================================
-- CACHE
--============================================================
local snap, snapAt = {}, 0
local function getSnap()
	if os.clock() - snapAt > 2 then
		snap = WS:GetDescendants()
		snapAt = os.clock()
	end
	return snap
end

local function positionOf(o)
	if o:IsA("BasePart") then return o.Position end
	if o:IsA("Model") and o.PrimaryPart then return o.PrimaryPart.Position end
	return nil
end

local function nearestIn(list, folder, radius)
	local a = pos()
	if not a or not folder then return nil end
	local best, bp, bd = nil, nil, radius or 200
	for _, o in ipairs(folder:GetChildren()) do
		local p = positionOf(o)
		if p then
			local nm = o.Name:lower()
			for _, n in ipairs(list) do
				if nm:find(n:lower(), 1, true) then
					local d = (p - a).Magnitude
					if d < bd then bd, best, bp = d, o, p end
					break
				end
			end
		end
	end
	return best, bp
end

local function scanSnap(list, radius)
	local a = pos()
	if not a then return nil end
	local best, bp, bd = nil, nil, radius or 200
	for _, o in ipairs(getSnap()) do
		local p = positionOf(o)
		if p then
			local nm = o.Name:lower()
			for _, n in ipairs(list) do
				if nm:find(n:lower(), 1, true) then
					local d = (p - a).Magnitude
					if d < bd then bd, best, bp = d, o, p end
					break
				end
			end
		end
	end
	return best, bp
end

--============================================================
local KNOWN_FIELDS = {
	"Dandelion","Sunflower","Mushroom","Blue Flower","Clover","Spider","Bamboo",
	"Strawberry","Pineapple","Pine Tree","Rose","Pumpkin","Cactus","Stump","Coconut","Pepper",
}

local function fieldOfFlower(f)
	local a = f:GetAttribute("Field")
	if type(a) == "string" then return a end
	for _, n in ipairs({ "Field", "FieldName", "FieldType" }) do
		local v = f:FindFirstChild(n)
		if v and v:IsA("StringValue") then return v.Value end
	end
	local nm = f.Name
	for _, n in ipairs(KNOWN_FIELDS) do
		if nm:find(n, 1, true) then return n end
	end
	return nil
end

local flowerCache, flowerCacheAt = {}, 0

local function flowersFor(field)
	if os.clock() - flowerCacheAt > 5 then
		flowerCache = {}
		flowerCacheAt = os.clock()
		local folder = WS:FindFirstChild("Flowers")
		if folder then
			for _, f in ipairs(folder:GetChildren()) do
				local fld = fieldOfFlower(f)
				local p = positionOf(f)
				if fld and p then
					local t = flowerCache[fld]
					if not t then t = {}; flowerCache[fld] = t end
					t[#t + 1] = p
				end
			end
		end
	end
	return flowerCache[field] or {}
end

local function fieldList()
	local out, seen = {}, {}
	local folder = WS:FindFirstChild("Flowers")
	if folder then
		for _, f in ipairs(folder:GetChildren()) do
			local fld = fieldOfFlower(f)
			if fld and not seen[fld] then seen[fld] = true; out[#out + 1] = fld end
		end
	end
	for _, n in ipairs(KNOWN_FIELDS) do
		if not seen[n] then seen[n] = true; out[#out + 1] = n end
	end
	table.sort(out)
	return out
end

local function pickField()
	local list = {}
	for k in pairs(fields) do list[#list + 1] = k end
	if #list == 0 then return nil end
	return list[math.random(#list)]
end

--============================================================
local pdataRef, pdataAt = nil, 0

local function pdata()
	if pdataRef and pdataRef.IStats then return pdataRef end
	if os.clock() - pdataAt < 2 then return pdataRef end
	pdataAt = os.clock()
	local pg = LP:FindFirstChild("PlayerGui")
	local ui = pg and pg:FindFirstChild("UI")
	if not ui then return nil end
	for _, ch in ipairs(ui:GetChildren()) do
		local env = guard(getsenv, ch)
		if type(env) == "table" then
			local g = env._G
			if type(g) == "table" and g.PData then pdataRef = g.PData; return pdataRef end
		end
	end
	return nil
end

local function pollenRatio()
	local d = pdata()
	if d and d.IStats and d.IStats.Capacity and d.IStats.Capacity > 0 then
		return (d.IStats.Pollen or 0) / d.IStats.Capacity
	end
	return 0
end

local function convertNow()
	setStatus("Đang convert")
	log("Info", "Converting at hive")
	if useItem("Instant Converter") then return true end
	local hives = WS:FindFirstChild("Hives")
	local hive = hives and hives:FindFirstChild(LP.Name)
	if not hive then log("Warn", "Không thấy hive"); return false end
	travel(hive.Position + Vector3.new(0, 3, 0))
	task.wait(cfg.WaitConvert)
	for _, o in ipairs(hive:GetDescendants()) do
		if o:IsA("ProximityPrompt") then
			firePrompt(o)
			task.wait(0.2)
		end
	end
	return true
end

--============================================================
local TOKENS = {
	PopStar = { "PopStar" }, ScorchingStar = { "ScorchingStar" }, GuidingStar = { "GuidingStar" },
	Balloon = { "Balloon" }, Bubble = { "Bubble" }, Fire = { "Fire" }, Coconut = { "Coconut" },
	Meteor = { "Meteor" }, Firefly = { "Firefly" }, FuzzBomb = { "FuzzBomb" },
	Leaf = { "Leaf" }, Mark = { "Mark" },
}

local function wantedTokens()
	local out = {}
	for k in pairs(TOKENS) do
		if run[k] then
			for _, n in ipairs(TOKENS[k]) do out[#out + 1] = n end
		end
	end
	return out
end

local function findToken()
	local wanted = wantedTokens()
	if #wanted == 0 then return nil end
	local t = WS:FindFirstChild("Tokens")
	if t and t:FindFirstChild(LP.Name) then
		local o, p = nearestIn(wanted, t[LP.Name], 200)
		if o then return o, p end
	end
	local st = WS:FindFirstChild("ServerTokens")
	if st then
		local o, p = nearestIn(wanted, st, 200)
		if o then return o, p end
	end
	local se = WS:FindFirstChild("ServerEffects")
	if se then
		local o, p = nearestIn(wanted, se, 150)
		if o then return o, p end
	end
	return scanSnap(wanted, 120)
end

local MOB_NAMES = { "Ladybug","Rhino Beetle","Mantis","Scorpion","Werewolf","Cave Monster","King Beetle","Spider","Stump Snail" }

local RARITY = { common = 1, rare = 2, epic = 3, legendary = 4, mythic = 5, divine = 6 }

local function rarityOf(name)
	local best, bv = "common", 1
	for k, v in pairs(RARITY) do
		if name:lower():find(k, 1, true) and v > bv then best, bv = k, v end
	end
	return best, bv
end

local function findSprout()
	local minR = RARITY[(cfg.SproutMinRar or "Common"):lower()] or 1
	local a = pos()
	if not a then return nil end
	local best, bp, bd = nil, nil, 250
	for _, o in ipairs(getSnap()) do
		if o:IsA("Model") and o.Name:lower():find("sprout", 1, true) then
			local p = positionOf(o)
			if p then
				local _, r = rarityOf(o.Name)
				local d = (p - a).Magnitude
				if r >= minR and d < bd then bd, best, bp = d, o, p end
			end
		end
	end
	return best, bp
end

local function findPuff()
	local a = pos()
	if not a then return nil end
	local best, bp, bd = nil, nil, 250
	for _, o in ipairs(getSnap()) do
		if o:IsA("Model") and o.Name:lower():find("puffshroom", 1, true) then
			local p = positionOf(o)
			if p then
				local lvl = tonumber(o:GetAttribute("Level") or o.Name:match("(%d+)")) or 1
				local d = (p - a).Magnitude
				if lvl >= cfg.PuffMin and lvl <= cfg.PuffMax and d < bd then bd, best, bp = d, o, p end
			end
		end
	end
	return best, bp
end

local function findMob()
	local names = {}
	if run.Mobs then for _, n in ipairs(MOB_NAMES) do names[#names + 1] = n end end
	if run.Vicious then names[#names + 1] = "Vicious Bee" end
	if run.Windy then names[#names + 1] = "Windy Bee" end
	if run.Crab then names[#names + 1] = "Coconut Crab" end
	if run.Mondo then names[#names + 1] = "Mondo Chick" end
	if run.Snail then names[#names + 1] = "Stump Snail" end
	if #names == 0 then return nil end
	return scanSnap(names, 120)
end

local function attack()
	local c = char()
	local tool = c and c:FindFirstChildWhichIsA("Tool")
	if tool then
		guard(function() tool:Activate() end)
	else
		guard(function()
			VirtualUser:CaptureController()
			VirtualUser:ClickButton1(Vector2.new(500, 500))
		end)
	end
end

--============================================================
-- VÒNG LẶP CHÍNH DUY NHẤT
--============================================================
local lastLog = {}
local function logThrottled(key, level, msg, gap)
	gap = gap or 3
	if os.clock() - (lastLog[key] or 0) < gap then return end
	lastLog[key] = os.clock()
	log(level, msg)
end

local function mainLoop()
	while true do
		if alive() then
			local did = false

			if run.Convert and pollenRatio() >= cfg.ConvertAt then
				convertNow()
				did = true
			end

			if not did then
				local tok, tp = findToken()
				if tok and tp then
					setStatus("Nhặt: " .. tok.Name)
					logThrottled("tok" .. tok.Name, "Info", "Farming " .. tok.Name, 4)
					travel(tp + Vector3.new(0, 1.5, 0))
					did = true
				end
			end

			if not did and run.Dig then
				local d, dp = scanSnap({ "DigSpot", "DiggingSpot", "DirtPile" }, 200)
				if d and dp then
					setStatus("Đào")
					logThrottled("dig", "Info", "Digging", 4)
					travel(dp + Vector3.new(0, 1, 0))
					did = true
				end
			end

			if not did and run.Sprout then
				local s, sp = findSprout()
				if s and sp then
					local rar = rarityOf(s.Name)
					setStatus("Sprout: " .. rar)
					logThrottled("sprout", "Info", "Farming " .. rar .. " sprout", 4)
					travel(sp + Vector3.new(0, 2, 0))
					did = true
				end
			end

			if not did and run.Puff then
				local p, pp = findPuff()
				if p and pp then
					local lvl = tonumber(p:GetAttribute("Level") or p.Name:match("(%d+)")) or 1
					local rar = rarityOf(p.Name)
					setStatus("Puff lvl " .. lvl)
					logThrottled("puff", "Info", string.format("Farming lvl %d %s puffshroom", lvl, rar), 4)
					travel(pp + Vector3.new(0, 2, 0))
					did = true
				end
			end

			if not did and (run.Mobs or run.Vicious or run.Windy or run.Crab or run.Mondo or run.Snail) then
				local m, mp = findMob()
				if m and mp then
					setStatus("Đánh: " .. m.Name)
					logThrottled("mob" .. m.Name, "Info", "Attacking " .. m.Name, 4)
					travel(mp + Vector3.new(0, 2, 0))
					attack()
					did = true
				end
			end

			if not did and run.Farm then
				local field = pickField()
				if field then
					local fl = flowersFor(field)
					if #fl > 0 then
						local t = fl[math.random(#fl)]
						setStatus("Farm: " .. field)
						logThrottled("field", "Info", "Farming flower in " .. field, 5)
						travel(t + Vector3.new(math.random(-cfg.Jitter, cfg.Jitter), 0, math.random(-cfg.Jitter, cfg.Jitter)))
						task.wait(cfg.FarmDelay + math.random() * 0.25)
						did = true
					end
				end
			end

			if not did then task.wait(0.25) end
			task.wait(0.05)
		else
			task.wait(0.4)
		end
	end
end

local function loopSprinkler()
	while true do
		if run.Sprinkler and alive() then
			useItem("Sprinkler")
			task.wait(15 + math.random() * 4)
		else
			task.wait(1)
		end
	end
end

local function loopQuest()
	while true do
		if run.Quest and alive() then
			local npcs = WS:FindFirstChild("NPCs")
			local remotes = RS:FindFirstChild("Remotes")
			local q = remotes and remotes:FindFirstChild("Quest")
			if npcs and q then
				for _, n in ipairs(npcs:GetChildren()) do
					if n:FindFirstChild("Pad") then
						fire(q, "quest:" .. n.Name, n.Name)
						task.wait(0.3)
					end
				end
				log("Success", "Quest pass xong 1 vòng")
			end
			task.wait(4)
		else
			task.wait(1)
		end
	end
end

local function loopPlanter()
	while true do
		if run.Planter and alive() then
			for _, p in ipairs(planters) do
				useItem(p)
				task.wait(1.2)
			end
			for _, o in ipairs(getSnap()) do
				if o:IsA("ProximityPrompt") and o.ActionText:lower():find("harvest") then firePrompt(o) end
			end
			task.wait(3)
		else
			task.wait(1)
		end
	end
end

local function loopToys()
	while true do
		if run.Toys and alive() then
			useItem("Field Booster")
			task.wait(1)
			useItem("Dispenser")
			task.wait(1)
			local pg = LP:FindFirstChild("PlayerGui")
			if pg then
				for _, l in ipairs(pg:GetDescendants()) do
					if l:IsA("TextButton") and (l.Text:find("Match") or l.Name:find("Memory")) then
						fireSig(l.MouseButton1Click)
					end
				end
			end
			task.wait(5)
		else
			task.wait(1)
		end
	end
end

local function setFlag(key, v) run[key] = v end

--============================================================
local function clickGui(pattern)
	local hit = 0
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return hit end
	for _, o in ipairs(pg:GetDescendants()) do
		if (o:IsA("TextButton") or o:IsA("ImageButton")) and o.Visible then
			local label = (o:IsA("TextButton") and o.Text or "") .. "|" .. o.Name
			if label:lower():find(pattern, 1, true) then
				fireSig(o.MouseButton1Click)
				hit = hit + 1
			end
		end
	end
	return hit
end

local function claimReward(kind)
	setStatus("Claim " .. kind)
	log("Info", "Claiming " .. kind)
	local patterns = kind == "monthly"
		and { "monthly", "tháng" }
		or { "daily", "hằng ngày" }

	for _, p in ipairs(patterns) do clickGui(p) end

	local obj, op = scanSnap({ "monthly", "gift" }, 900)
	if obj and op then
		log("Info", "Đi tới " .. obj.Name)
		travel(op + Vector3.new(0, 2, 0))
		task.wait(0.7)
		local prompts = obj:IsA("Model") and obj:GetDescendants() or {}
		for _, o in ipairs(prompts) do
			if o:IsA("ProximityPrompt") then firePrompt(o) end
		end
	end

	local bp = LP:FindFirstChild("Backpack")
	if bp then
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and (t.Name:lower():find("monthly") or t.Name:lower():find("gift")) then
				log("Info", "Dùng tool " .. t.Name)
				guard(function() t.Parent = char() end)
				task.wait(0.4)
				guard(function() t:Activate() end)
				task.wait(0.3)
			end
		end
	end

	local remotes = RS:FindFirstChild("Remotes")
	if remotes then
		for _, n in ipairs({ "MonthlyReward", "Monthly", "ClaimMonthly" }) do
			local r = remotes:FindFirstChild(n)
			if r then fire(r, "claim:" .. n) end
		end
	end
	log("Success", "Xong claim " .. kind)
end

local function claimAll()
	claimReward("daily")
	task.wait(1)
	claimReward("monthly")
	task.wait(1)
	setStatus("Claim xong")
	notify("Atlas Reloaded", "Đã chạy claim Daily + Monthly.", 5)
end

local function autoMonthlyLoop()
	log("Success", "Auto Monthly ON")
	while run.__autoMonthly do
		guard(claimReward, "monthly")
		for _ = 1, 1800 do
			task.wait(1)
			if not run.__autoMonthly then break end
		end
	end
	log("Info", "Auto Monthly OFF")
end

local function setAutoMonthly(v)
	run.__autoMonthly = v
	if v then task.spawn(autoMonthlyLoop) end
end

--============================================================
guard(function()
	LP.Idled:Connect(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end)

guard(function()
	Players.PlayerRemoving:Connect(function(p)
		if p == LP and cfg.AutoReconnect then
			task.wait(cfg.RejoinDelay)
			guard(function() Teleport:Teleport(game.PlaceId, LP) end)
		end
	end)
end)

local function sendHook(title, desc)
	if cfg.Webhook == "" then return end
	guard(function()
		local fn = request or http_request or (syn and syn.request)
		if not fn then return end
		fn({
			Url = cfg.Webhook, Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = Http:JSONEncode({ embeds = { { title = title, description = desc, color = 16766720 } } }),
		})
	end)
end

--============================================================
local T = {
	bg = Color3.fromRGB(15, 16, 19), panel = Color3.fromRGB(23, 25, 30),
	row = Color3.fromRGB(30, 33, 39), stroke = Color3.fromRGB(48, 52, 62),
	text = Color3.fromRGB(233, 235, 240), sub = Color3.fromRGB(140, 146, 158),
	accent = Color3.fromRGB(255, 196, 61), on = Color3.fromRGB(88, 214, 141),
}

local function mk(class, props, parent)
	local o = Instance.new(class)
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

local root = mk("ScreenGui", {
	Name = "AtlasReloaded", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 999999, Enabled = true,
})

do
	local parent = guard(gethui) or guard(function() return game:GetService("CoreGui") end)
		or LP:FindFirstChild("PlayerGui")
	local ok = pcall(function() root.Parent = parent end)
	if not ok or not root.Parent then root.Parent = LP:FindFirstChild("PlayerGui") end
end

local console = mk("Frame", {
	Size = UDim2.fromOffset(430, 150), Position = UDim2.new(0, 16, 1, -170),
	BackgroundColor3 = T.bg, BorderSizePixel = 0, Visible = cfg.Console, ZIndex = 50,
}, root)
corner(console, 10); stroke(console, T.stroke)

local conHead = mk("Frame", {
	Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = T.panel, BorderSizePixel = 0,
}, console)
corner(conHead, 10)
mk("TextLabel", {
	Size = UDim2.new(1, -120, 1, 0), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = T.accent,
	TextXAlignment = Enum.TextXAlignment.Left, Text = "CONSOLE  •  v" .. VERSION,
}, conHead)

local function cbtn(text, x, cb)
	local b = mk("TextButton", {
		Size = UDim2.fromOffset(46, 18), Position = UDim2.new(1, x, 0.5, -9),
		BackgroundColor3 = T.row, BorderSizePixel = 0, Font = Enum.Font.Gotham,
		TextSize = 10, TextColor3 = T.text, Text = text, AutoButtonColor = false,
	}, conHead)
	corner(b, 6)
	b.MouseButton1Click:Connect(cb)
end
cbtn("Copy", -112, function()
	local out = {}
	for _, l in ipairs(logStore) do out[#out + 1] = l.text end
	if setclipboard then guard(setclipboard, table.concat(out, "\n")) end
end)
cbtn("Clear", -62, function()
	for _, k in ipairs(logScroll:GetChildren()) do
		if k:IsA("TextLabel") then k:Destroy() end
	end
	logStore = {}
	logScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
end)
cbtn("–", -12, function() console.Visible = false end)

logScroll = mk("ScrollingFrame", {
	Size = UDim2.new(1, -8, 1, -32), Position = UDim2.fromOffset(4, 28),
	BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
	CanvasSize = UDim2.new(), ZIndex = 55,
}, console)
mk("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 1) }, logScroll)
logScroll.CanvasSize = UDim2.new(0, 0, 0, (#logStore + 2) * 15 + 8)

local main = mk("Frame", {
	Size = MOBILE and UDim2.fromScale(0.94, 0.72) or UDim2.fromOffset(520, 360),
	Position = UDim2.fromScale(0.5, 0.44), AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = T.bg, BorderSizePixel = 0, Visible = true, ZIndex = 10,
}, root)
corner(main, 12); stroke(main, T.accent)

local header = mk("Frame", {
	Size = UDim2.new(1, 0, 0, 42), BackgroundColor3 = T.panel, BorderSizePixel = 0,
}, main)
corner(header, 12)
mk("Frame", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12),
	BackgroundColor3 = T.panel, BorderSizePixel = 0 }, header)

mk("TextLabel", {
	Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(14, 0), BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = T.accent, Text = "ATLAS RELOADED  •  v" .. VERSION,
}, header)

local function hbtn(text, x, cb)
	local b = mk("TextButton", {
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, x, 0.5, -14),
		BackgroundColor3 = T.row, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
		TextSize = 12, TextColor3 = T.text, Text = text, AutoButtonColor = false,
	}, header)
	corner(b, 7); stroke(b)
	b.MouseButton1Click:Connect(cb)
end
hbtn("LOG", -98, function() console.Visible = not console.Visible end)
hbtn("–", -66, function() main.Visible = false end)
hbtn("×", -34, function() root:Destroy(); _G.__AtlasReloaded = nil end)

do
	local dragging, start, startPos
	header.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = true; start = i.Position; startPos = main.Position
		end
	end)
	UIS.InputChanged:Connect(function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - start
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local sidebar = mk("Frame", {
	Size = UDim2.new(0, 116, 1, -52), Position = UDim2.fromOffset(8, 48),
	BackgroundColor3 = T.panel, BorderSizePixel = 0,
}, main)
corner(sidebar, 10)

local sideScroll = mk("ScrollingFrame", {
	Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 3, CanvasSize = UDim2.new(),
}, sidebar)
mk("UIPadding", { PaddingTop = UDim.new(0, 6) }, sideScroll)
mk("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, sideScroll)

local content = mk("Frame", {
	Size = UDim2.new(1, -136, 1, -96), Position = UDim2.fromOffset(128, 48),
	BackgroundTransparency = 1,
}, main)

local statusLbl = mk("TextLabel", {
	Size = UDim2.new(1, -136, 0, 18), Position = UDim2.new(0, 128, 1, -44),
	BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
	TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = "Idle",
}, main)

mk("TextLabel", {
	Size = UDim2.new(1, -136, 0, 18), Position = UDim2.new(0, 128, 1, -26),
	BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
	TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left,
	Text = "Real / Delta / Wave / Fluxus",
}, main)

local reopen = mk("TextButton", {
	Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -58, 1, -110),
	BackgroundColor3 = T.accent, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
	TextSize = 18, TextColor3 = T.bg, Text = "A", AutoButtonColor = false, ZIndex = 900,
}, root)
corner(reopen, 22); stroke(reopen, T.bg)
reopen.MouseButton1Click:Connect(function() main.Visible = not main.Visible end)

local tabs, tabBtn, tabOrder = {}, {}, 0

local function openTab(name)
	for n, p in pairs(tabs) do
		p.Visible = (n == name)
		tabBtn[n].BackgroundColor3 = (n == name) and T.accent or T.row
		tabBtn[n].TextColor3 = (n == name) and T.bg or T.text
	end
end

local function makeTab(name)
	tabOrder = tabOrder + 1
	local btn = mk("TextButton", {
		Size = UDim2.new(1, -12, 0, 30), BackgroundColor3 = T.row, BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = T.text,
		Text = name, AutoButtonColor = false, LayoutOrder = tabOrder,
	}, sideScroll)
	corner(btn, 7)

	local page = mk("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, content)
	mk("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)

	tabs[name] = page; tabBtn[name] = btn
	sideScroll.CanvasSize = UDim2.new(0, 0, 0, tabOrder * 34 + 12)
	btn.MouseButton1Click:Connect(function() openTab(name) end)
	return page
end

local function label(parent, text, sub)
	local l = mk("TextLabel", {
		Size = UDim2.new(1, -12, 0, sub and 32 or 22), BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = T.text,
		TextXAlignment = Enum.TextXAlignment.Left, Text = text, TextWrapped = true,
	}, parent)
	if sub then
		l.TextYAlignment = Enum.TextYAlignment.Top
		mk("TextLabel", {
			Size = UDim2.new(1, 0, 0, 13), Position = UDim2.fromOffset(0, 16),
			BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 10,
			TextColor3 = T.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = sub,
		}, l)
	end
	return l
end

local function toggle(parent, text, key, cb)
	local row = mk("Frame", {
		Size = UDim2.new(1, -12, 0, 32), BackgroundColor3 = T.row, BorderSizePixel = 0,
	}, parent)
	corner(row, 8)
	mk("TextLabel", {
		Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12,
		TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left, Text = text,
	}, row)
	local sw = mk("Frame", {
		Size = UDim2.fromOffset(38, 18), Position = UDim2.new(1, -48, 0.5, -9),
		BackgroundColor3 = T.stroke, BorderSizePixel = 0,
	}, row)
	corner(sw, 9)
	local knob = mk("Frame", {
		Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(2, 2),
		BackgroundColor3 = T.text, BorderSizePixel = 0,
	}, sw)
	corner(knob, 7)
	local btn = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, row)

	local state = false
	btn.MouseButton1Click:Connect(function()
		state = not state
		if key then setFlag(key, state) end
		sw.BackgroundColor3 = state and T.on or T.stroke
		knob.Position = state and UDim2.new(1, -16, 0, 2) or UDim2.fromOffset(2, 2)
		if cb then cb(state) end
	end)
	return row
end

local function slider(parent, text, min, max, def, cb)
	local row = mk("Frame", {
		Size = UDim2.new(1, -12, 0, 46), BackgroundColor3 = T.row, BorderSizePixel = 0,
	}, parent)
	corner(row, 8)
	local lbl = mk("TextLabel", {
		Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 5),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12,
		TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left,
		Text = text .. "  [" .. def .. "]",
	}, row)
	local track = mk("Frame", {
		Size = UDim2.new(1, -20, 0, 6), Position = UDim2.new(0, 10, 1, -14),
		BackgroundColor3 = T.stroke, BorderSizePixel = 0,
	}, row)
	corner(track, 3)
	local fill = mk("Frame", {
		Size = UDim2.new((def - min) / (max - min), 0, 1, 0), BackgroundColor3 = T.accent,
		BorderSizePixel = 0,
	}, track)
	corner(fill, 3)
	local hit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, track)

	local function setFromX(x)
		local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		local v = math.floor(min + (max - min) * a + 0.5)
		fill.Size = UDim2.new(a, 0, 1, 0)
		lbl.Text = text .. "  [" .. v .. "]"
		cb(v)
	end

	local dragging = false
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	return row
end

local function button(parent, text, cb, color)
	local b = mk("TextButton", {
		Size = UDim2.new(1, -12, 0, 32), BackgroundColor3 = color or T.row,
		BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 12,
		TextColor3 = color and T.bg or T.text, Text = text, AutoButtonColor = false,
	}, parent)
	corner(b, 8); if not color then stroke(b) end
	b.MouseButton1Click:Connect(function() pcall(cb) end)
	return b
end

local function multi(parent, text, options, store)
	local wrap = mk("Frame", {
		Size = UDim2.new(1, -12, 0, 32), BackgroundColor3 = T.row, BorderSizePixel = 0,
	}, parent)
	corner(wrap, 8)
	local lbl = mk("TextLabel", {
		Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12,
		TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left, Text = text,
	}, wrap)
	local open = false
	local list = mk("Frame", {
		Size = UDim2.new(1, 0, 0, 0), Position = UDim2.new(0, 0, 1, 4),
		BackgroundColor3 = T.panel, BorderSizePixel = 0, Visible = false, ZIndex = 400,
	}, wrap)
	corner(list, 8); stroke(list)
	mk("UIListLayout", { Padding = UDim.new(0, 2) }, list)
	mk("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, list)

	for _, opt in ipairs(options) do
		local ob = mk("TextButton", {
			Size = UDim2.new(1, -8, 0, 26), BackgroundColor3 = T.bg, BorderSizePixel = 0,
			Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.sub,
			TextXAlignment = Enum.TextXAlignment.Left, Text = "  " .. opt,
			AutoButtonColor = false, ZIndex = 401,
		}, list)
		corner(ob, 6)
		ob.MouseButton1Click:Connect(function()
			if store[opt] then
				store[opt] = nil; ob.TextColor3 = T.sub; ob.Text = "  " .. opt
			else
				store[opt] = true; ob.TextColor3 = T.on; ob.Text = "  ✓ " .. opt
			end
		end)
	end

	local btn = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 402 }, wrap)
	btn.MouseButton1Click:Connect(function()
		open = not open
		list.Visible = open
		list.Size = UDim2.new(1, 0, 0, #options * 28 + 8)
		lbl.Text = text .. (open and "  ▲" or "  ▼")
	end)
	return wrap
end

--==================== TABS ====================
local tFarm = makeTab("Farm")
multi(tFarm, "Chọn field", fieldList(), fields)
toggle(tFarm, "Autofarm", "Farm", function(v) log(v and "Success" or "Info", "Autofarm " .. (v and "ON" or "OFF")) end)
toggle(tFarm, "Stealth (đi bộ)", nil, function(v) cfg.StealthWalk = v end)
slider(tFarm, "Tween speed", 15, 90, cfg.Speed, function(v) cfg.Speed = v end)
slider(tFarm, "Độ trễ mỗi hoa (x0.01s)", 5, 80, cfg.FarmDelay * 100, function(v) cfg.FarmDelay = v / 100 end)
toggle(tFarm, "Auto Sprinkler", "Sprinkler")
toggle(tFarm, "Auto Dig", "Dig")

local tCollect = makeTab("Collect")
for _, d in ipairs({
	{ "Pop Star", "PopStar" }, { "Scorching Star", "ScorchingStar" }, { "Guiding Star", "GuidingStar" },
	{ "Balloon", "Balloon" }, { "Bubble", "Bubble" }, { "Fire", "Fire" }, { "Coconut", "Coconut" },
	{ "Meteor", "Meteor" }, { "Firefly", "Firefly" }, { "Fuzz Bomb", "FuzzBomb" },
	{ "Leaf", "Leaf" }, { "Mark", "Mark" },
}) do toggle(tCollect, d[1], d[2]) end
button(tCollect, "Bật tất cả token", function()
	for _, k in ipairs({ "PopStar","ScorchingStar","GuidingStar","Balloon","Bubble","Fire","Coconut","Meteor","Firefly","FuzzBomb","Leaf","Mark" }) do
		setFlag(k, true)
	end
end, T.accent)

local tConv = makeTab("Convert")
toggle(tConv, "Auto Convert", "Convert")
slider(tConv, "Convert khi pollen %", 50, 100, cfg.ConvertAt * 100, function(v) cfg.ConvertAt = v / 100 end)
button(tConv, "Convert ngay", convertNow, T.accent)

local tSprout = makeTab("Sprout")
toggle(tSprout, "Farm Sprout", "Sprout")
toggle(tSprout, "Farm Puffshroom", "Puff")
slider(tSprout, "Puff level min", 1, 8, cfg.PuffMin, function(v) cfg.PuffMin = v end)
slider(tSprout, "Puff level max", 1, 8, cfg.PuffMax, function(v) cfg.PuffMax = v end)

local tCombat = makeTab("Combat")
toggle(tCombat, "Auto Kill Mobs", "Mobs")
toggle(tCombat, "Vicious Bee", "Vicious")
toggle(tCombat, "Windy Bee", "Windy")
toggle(tCombat, "Coconut Crab", "Crab")
toggle(tCombat, "Mondo Chick", "Mondo")
toggle(tCombat, "Train Stump Snail", "Snail")

local tQuest = makeTab("Quest")
toggle(tQuest, "Auto Accept / Claim Quest", "Quest")
button(tQuest, "Claim 1 lần ngay", function()
	local npcs = WS:FindFirstChild("NPCs")
	local remotes = RS:FindFirstChild("Remotes")
	local q = remotes and remotes:FindFirstChild("Quest")
	if npcs and q then
		for _, n in ipairs(npcs:GetChildren()) do fire(q, "quest:" .. n.Name, n.Name); task.wait(0.3) end
	end
end)

local tPlanter = makeTab("Planter")
multi(tPlanter, "Chọn planter", {
	"Plastic Planter","Candy Planter","Red Clay Planter","Blue Clay Planter",
	"Ticket Planter","Festive Planter","Hydroponic Planter","Pesticide Planter",
	"Petal Planter","Heat-Treated Planter","The Planter Of Plenty",
}, planters)
toggle(tPlanter, "Auto Plant / Harvest", "Planter")

local tToys = makeTab("Toys")
toggle(tToys, "Auto Toys", "Toys")
button(tToys, "Dùng Field Booster", function() useItem("Field Booster") end)
button(tToys, "Dùng Dispenser", function() useItem("Dispenser") end)

local tReward = makeTab("Reward")
button(tReward, "CLAIM MONTHLY REWARD", function() claimReward("monthly") end, T.on)
button(tReward, "Claim Daily Reward", function() claimReward("daily") end)
button(tReward, "Claim tất cả", claimAll, T.accent)
label(tReward, "Auto Monthly", "Tự thử claim monthly mỗi 30 phút khi bật")
toggle(tReward, "Auto Monthly Reward", nil, function(v) setAutoMonthly(v) end)

local tSet = makeTab("Settings")
slider(tSet, "Remote cooldown (x0.01s)", 10, 120, cfg.RemoteCD * 100, function(v) cfg.RemoteCD = v / 100 end)
toggle(tSet, "Hiện console", nil, function(v) cfg.Console = v; console.Visible = v end)
toggle(tSet, "Tự farm khi load", nil, function(v) cfg.AutoStart = v end)
toggle(tSet, "Auto Monthly khi load", nil, function(v) cfg.AutoMonthly = v end)
toggle(tSet, "Auto Reconnect khi kick", nil, function(v) cfg.AutoReconnect = v end)
button(tSet, "Rejoin server", function() Teleport:Teleport(game.PlaceId, LP) end)
button(tSet, "Gửi webhook test", function() sendHook("Atlas Reloaded", "Test webhook OK") end)
button(tSet, "Unload script", function()
	for k in pairs(run) do run[k] = false end
	root:Destroy(); _G.__AtlasReloaded = nil
end)

openTab("Farm")
log("Success", "GUI sẵn sàng")

task.spawn(function()
	while root.Parent do
		statusLbl.Text = statusText .. "   •   uptime " .. math.floor(os.clock() - startedAt) .. "s"
		task.wait(0.5)
	end
end)

--============================================================
_G.__AtlasReloaded = root

task.spawn(function()
	if not LP.Character then LP.CharacterAdded:Wait() end
	LP.Character:WaitForChild("HumanoidRootPart", 15)
	local t = 0
	repeat task.wait(0.5); t = t + 1 until WS:FindFirstChild("Flowers") or t > 30

	notify("Atlas Reloaded v" .. VERSION, "Đã load.", 6)
	log("Success", "Script sẵn sàng")

	if cfg.AutoStart then
		local fl = fieldList()
		for _, f in ipairs(fl) do fields[f] = true end
		setFlag("Farm", true)
		setFlag("Convert", true)
		log("Success", "Tự farm: chọn " .. #fl .. " field")
	end

	if cfg.AutoMonthly then setAutoMonthly(true) end

	task.spawn(mainLoop)
	task.spawn(loopSprinkler)
	task.spawn(loopQuest)
	task.spawn(loopPlanter)
	task.spawn(loopToys)

	task.wait(3)
	guard(claimReward, "daily")
end)
