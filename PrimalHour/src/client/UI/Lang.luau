-- Lang (v154): Spanish for the game's screens. Settings > Language: Auto (Spanish when your Roblox
-- language is Spanish), English or Español.
-- How: while Spanish is on, every text label in your screen UI is watched; when its text is one we
-- know (Config.LangEs: exact lines, lines with numbers in them, touch-screen wording) it's swapped
-- for the Spanish line. Text we don't know stays in English. Prompts ("Roast a marshmallow") too.
-- A label can opt out with the attribute NoTranslate. Nothing runs for English players.

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dict = require(ReplicatedStorage.Shared.Config.LangEs)

local Lang = {}

local player = Players.LocalPlayer

-- string.upper only knows plain letters: the accented ones by hand
local UP_PAIRS = { { "á", "Á" }, { "é", "É" }, { "í", "Í" }, { "ó", "Ó" }, { "ú", "Ú" }, { "ñ", "Ñ" }, { "ü", "Ü" } }
local function up(s: string): string
	local r = string.upper(s)
	for _, p in UP_PAIRS do
		r = (string.gsub(r, p[1], p[2]))
	end
	return r
end
Lang.Upper = up

local function replacePlain(s: string, a: string, b: string): string
	local i = string.find(s, a, 1, true)
	while i do
		s = string.sub(s, 1, i - 1) .. b .. string.sub(s, i + #a)
		i = string.find(s, a, i + #b, true)
	end
	return s
end

local exact: { [string]: string } = Dict.Exact
local upperIndex: { [string]: string } = {}
for en, es in exact do
	upperIndex[string.upper(en)] = es
end

local T: (string) -> string
local patterns: { { any } }

local function raw(text: string): string
	local es = exact[text]
	if es then
		return es
	end
	if string.upper(text) == text then
		es = upperIndex[text]
		if es then
			return up(es)
		end
	end
	-- the touch-screen wording of a PC line ("tap the button" for "press [E]")
	local canon, swapped = text, false
	for _, s in Dict.Swaps do
		if string.find(canon, s[1], 1, true) then
			canon = replacePlain(canon, s[1], s[2])
			swapped = true
		end
	end
	if swapped then
		es = exact[canon]
		if es then
			for _, s in Dict.Swaps do
				es = replacePlain(es, s[3], s[4])
			end
			return es
		end
	end
	for _, p in patterns do
		local caps = { string.match(text, p[1]) }
		if caps[1] ~= nil then
			return p[2](table.unpack(caps))
		end
	end
	return text
end

local cache: { [string]: string } = {}
local cached = 0
T = function(text: string): string
	if text == "" or #text > 400 then
		return text
	end
	local hit = cache[text]
	if hit then
		return hit
	end
	local out = raw(text)
	if cached < 4000 then
		cached += 1
		cache[text] = out
	end
	return out
end
patterns = Dict.Patterns(T, up)

-- Is Spanish on?
local active = false
function Lang.IsSpanish(): boolean
	return active
end
-- Translate a line (returns it unchanged when Spanish is off or the line is unknown).
function Lang.T(text: string): string
	return if active then T(text) else text
end

local orig = setmetatable({}, { __mode = "k" }) :: { [Instance]: string }
local hooked = setmetatable({}, { __mode = "k" }) :: { [Instance]: boolean }
local writing = setmetatable({}, { __mode = "k" }) :: { [Instance]: boolean }

local function apply(label: TextLabel)
	if not active or label:GetAttribute("NoTranslate") then
		return
	end
	local cur = label.Text
	local es = T(cur)
	if es ~= cur then
		orig[label] = cur
		writing[label] = true
		label.Text = es
		writing[label] = nil
	end
end

local function hook(obj: Instance)
	if hooked[obj] or not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then
		return
	end
	hooked[obj] = true
	local label = obj :: TextLabel
	label:GetPropertyChangedSignal("Text"):Connect(function()
		if not writing[label] and active then
			orig[label] = nil
			apply(label)
		end
	end)
	apply(label)
end

local promptOrig = setmetatable({}, { __mode = "k" }) :: { [ProximityPrompt]: { string } }
local function translatePrompt(prompt: ProximityPrompt)
	if not active then
		return
	end
	local o = promptOrig[prompt]
	if not o or (prompt.ActionText ~= T(o[1]) and prompt.ActionText ~= o[1]) then
		o = { prompt.ActionText, prompt.ObjectText }
		promptOrig[prompt] = o
	end
	prompt.ActionText = T(o[1])
	prompt.ObjectText = T(o[2])
end

local function setActive(on: boolean)
	if on == active then
		return
	end
	active = on
	local playerGui = player:FindFirstChild("PlayerGui")
	if on then
		if playerGui then
			for _, d in playerGui:GetDescendants() do
				hook(d)
				if hooked[d] then
					apply(d :: TextLabel)
				end
			end
		end
	else
		for label, en in orig do
			writing[label] = true;
			(label :: TextLabel).Text = en
			writing[label] = nil
		end
		table.clear(orig)
		for prompt, o in promptOrig do
			prompt.ActionText, prompt.ObjectText = o[1], o[2]
		end
		table.clear(promptOrig)
	end
end

local function wanted(choice: any): boolean
	if choice == "Español" then
		return true
	elseif choice == "English" then
		return false
	end
	local ok, locale = pcall(function()
		return LocalizationService.RobloxLocaleId
	end)
	return ok and type(locale) == "string" and string.sub(string.lower(locale), 1, 2) == "es"
end

function Lang.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	playerGui.DescendantAdded:Connect(function(d)
		if active then
			-- (after the builder has set it up, and after TextFit)
			task.defer(hook, d)
		end
	end)
	ProximityPromptService.PromptShown:Connect(translatePrompt)
	task.spawn(function()
		local SettingsController = require(script.Parent.Parent.Controllers.SettingsController)
		SettingsController.Changed:Connect(function(key, value)
			if key == "Language" then
				setActive(wanted(value))
			end
		end)
		setActive(wanted(SettingsController.Get("Language")))
	end)
end

return Lang
