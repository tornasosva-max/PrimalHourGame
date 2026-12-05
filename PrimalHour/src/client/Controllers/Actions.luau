-- Actions: a registry of the ContextActionService handlers, so the mobile button pad can run
-- the exact same code a key press runs (ContextActionService:CallFunction is engine-only).
--   Actions.Bind(name, handler, touchButton, ...)  -> ContextActionService:BindAction + register
--   Actions.BindAtPriority(name, handler, touchButton, priority, ...)
--   Actions.Call(name, state, input?)               -> runs the handler

local ContextActionService = game:GetService("ContextActionService")

local Actions = {}

type Handler = (string, Enum.UserInputState, any) -> any
local handlers: { [string]: Handler } = {}

-- stand-in for an InputObject when a button has none to pass (handlers only read these fields)
local FAKE_TOUCH = {
	UserInputType = Enum.UserInputType.Touch,
	KeyCode = Enum.KeyCode.Unknown,
	Position = Vector3.zero,
	Delta = Vector3.zero,
}

function Actions.Bind(name: string, handler: Handler, touchButton: boolean, ...: any)
	handlers[name] = handler
	ContextActionService:BindAction(name, handler, touchButton, ...)
end

function Actions.BindAtPriority(name: string, handler: Handler, touchButton: boolean, priority: number, ...: any)
	handlers[name] = handler
	ContextActionService:BindActionAtPriority(name, handler, touchButton, priority, ...)
end

function Actions.Call(name: string, state: Enum.UserInputState, input: any?)
	local fn = handlers[name]
	if fn then
		local ok, err = pcall(fn, name, state, input or FAKE_TOUCH)
		if not ok then
			warn("[Actions]", name, err)
		end
	end
end

return Actions
