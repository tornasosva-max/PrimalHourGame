-- Survival/Press (v180): connects a prompt to what it does. In Studio it also remembers it, so a test on the server can
-- press it without a screen: RunTest:Invoke("Press", prompt, player). In the real game nothing is remembered.

local STUDIO = game:GetService("RunService"):IsStudio()

local Press = {}
local known: { [ProximityPrompt]: (Player) -> () } = setmetatable({}, { __mode = "k" }) :: any

function Press.On(prompt: ProximityPrompt, done: (Player) -> ())
	prompt.Triggered:Connect(done)
	if STUDIO then
		known[prompt] = done
	end
end

function Press.Test(prompt: ProximityPrompt, player: Player): boolean
	local f = known[prompt]
	if f and prompt.Enabled then
		f(player)
		return true
	end
	return false
end

return Press