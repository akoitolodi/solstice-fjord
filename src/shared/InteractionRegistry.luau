--!strict
-- InteractionRegistry.luau
-- Central runtime registry for all HUD buttons, handlers, controls, RemoteEvent listeners,
-- and safe bounded WaitForChild helper for Round 1 [SF-TEST] auditing and error reporting.

local InteractionRegistry = {}

export type HandlerEntry = {
	id: string,
	button: GuiButton?,
	fn: () -> (),
	category: string,
	tab: string?,
	subTab: string?,
	context: string?,
}

InteractionRegistry.Handlers = {} :: { [string]: HandlerEntry }
InteractionRegistry.Controls = {} :: { [string]: any }
InteractionRegistry.ClientRemotes = {} :: { [string]: { string } }
InteractionRegistry.ClientModules = {} :: { [string]: boolean }
InteractionRegistry.ClientState = {} :: { [string]: any }
InteractionRegistry.TestMode = false
InteractionRegistry.Ready = false

function InteractionRegistry.RegisterHandler(
	id: string,
	button: GuiButton?,
	fn: () -> (),
	category: string,
	tab: string?,
	subTab: string?,
	context: string?
)
	InteractionRegistry.Handlers[id] = {
		id = id,
		button = button,
		fn = fn,
		category = category,
		tab = tab,
		subTab = subTab,
		context = context,
	}
end

function InteractionRegistry.ClearTabHandlers(tab: string)
	for id, entry in pairs(InteractionRegistry.Handlers) do
		if entry.tab == tab then
			InteractionRegistry.Handlers[id] = nil
		end
	end
end

function InteractionRegistry.RegisterServerRemote(remote: RemoteEvent, owner: string)
	local existing = remote:GetAttribute("ServerListener")
	local listStr = if type(existing) == "string" and existing ~= "" then existing else ""
	if listStr == "" then
		remote:SetAttribute("ServerListener", owner)
	elseif not string.find(listStr, owner, 1, true) then
		remote:SetAttribute("ServerListener", listStr .. "," .. owner)
	end
	local count = tonumber(remote:GetAttribute("ServerListenerCount")) or 0
	remote:SetAttribute("ServerListenerCount", count + 1)
end

function InteractionRegistry.RegisterClientRemote(remote: RemoteEvent, owner: string)
	local name = remote.Name
	local list = InteractionRegistry.ClientRemotes[name]
	if not list then
		list = {}
		InteractionRegistry.ClientRemotes[name] = list
	end
	for _, existing in ipairs(list) do
		if existing == owner then
			return
		end
	end
	table.insert(list, owner)
end

function InteractionRegistry.RegisterClientModule(name: string)
	InteractionRegistry.ClientModules[name] = true
end

function InteractionRegistry.WaitForChildSafe(parent: Instance, childName: string, timeout: number?): Instance?
	local inst = parent:WaitForChild(childName, timeout or 15)
	if not inst then
		warn("[SolsticeFjord] Timed out waiting for " .. parent:GetFullName() .. "." .. childName)
	end
	return inst
end

return InteractionRegistry
