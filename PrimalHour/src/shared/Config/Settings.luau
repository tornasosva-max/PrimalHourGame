-- Player settings shown in the tablet's Settings app. Shared so the server can validate saves.
-- Kind "Slider": number in [Min, Max] shown as a %; Kind "Toggle": boolean; Kind "Choice" (v154): one of Options.

local List = {
	{ Key = "MusicVolume", Label = "Music volume", Kind = "Slider", Min = 0, Max = 1, Default = 1, Section = "AUDIO" },
	{ Key = "SfxVolume", Label = "Sound effects", Kind = "Slider", Min = 0, Max = 1, Default = 1, Section = "AUDIO" },
	{ Key = "AmbienceVolume", Label = "Ambience (birds, rain, insects)", Kind = "Slider", Min = 0, Max = 1, Default = 1, Section = "AUDIO" },
	{ Key = "CameraShake", Label = "Camera shake", Kind = "Slider", Min = 0, Max = 1.5, Default = 0.6, Section = "CAMERA" },
	{ Key = "ShoulderRight", Label = "Camera over right shoulder", Kind = "Toggle", Default = true, Section = "CAMERA" },
	{ Key = "HitFlash", Label = "Red flash when hit", Kind = "Toggle", Default = true, Section = "SCREEN" },
	{ Key = "HitKnockback", Label = "Knockback when hit", Kind = "Toggle", Default = true, Section = "SCREEN" },
	{ Key = "DinoTags", Label = "Dino name tags + health bars", Kind = "Toggle", Default = true, Section = "SCREEN" },
	{ Key = "ShowControls", Label = "Controls card on screen (C)", Kind = "Toggle", Default = true, Section = "SCREEN" },
	{ Key = "BigText", Label = "Bigger text (easier to read)", Kind = "Toggle", Default = false, Section = "SCREEN" }, -- v154
	-- v154: Auto = Spanish for players whose Roblox language is Spanish, English for everyone else
	{ Key = "Language", Label = "Language / Idioma", Kind = "Choice", Options = { "Auto", "English", "Español" }, Default = "Auto", Section = "LANGUAGE" },
}

local ByKey = {}
for _, def in List do
	ByKey[def.Key] = def
end

-- Returns a valid value for this setting, or nil if `value` can't be used.
local function Clean(def, value: any): any
	if def.Kind == "Slider" then
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		return math.clamp(math.floor(value * 100 + 0.5) / 100, def.Min, def.Max)
	elseif def.Kind == "Toggle" then
		return if type(value) == "boolean" then value else nil
	elseif def.Kind == "Choice" then
		return if type(value) == "string" and table.find(def.Options, value) then value else nil
	end
	return nil
end

return {
	List = List,
	ByKey = ByKey,
	Clean = Clean,
}
