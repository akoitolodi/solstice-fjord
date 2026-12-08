--!strict
-- SelfTest.client.luau
-- Round 1 [SF-TEST] Interactive Audit Suite:
-- Auto-runs in Roblox Studio printing [SF-TEST] PASS/FAIL lines to Output,
-- and provides a tiny owner-only mobile "TEST" pill for live phone verification.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local OWNER_USER_ID = 8574470392
local localPlayer = Players.LocalPlayer
local isStudio = RunService:IsStudio()
local isOwner = (game.CreatorId > 0 and localPlayer.UserId == game.CreatorId) or (localPlayer.UserId == OWNER_USER_ID)
if not isStudio and not isOwner then
	return
end

local playerGui = localPlayer:WaitForChild("PlayerGui", 15) :: PlayerGui
local Modules = ReplicatedStorage:WaitForChild("Modules", 15)
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local InteractionRegistry = require(Modules:WaitForChild("InteractionRegistry"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 15)

export type TestResult = {
	passed: boolean,
	element: string,
	reason: string,
}

local lastResults: { TestResult } = {}
local runningTest = false

local testGui = Instance.new("ScreenGui")
testGui.Name = "SolsticeSelfTestGui"
testGui.ResetOnSpawn = false
testGui.DisplayOrder = 40
testGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
testGui.Enabled = isStudio
pcall(function()
	(testGui :: any).ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
end)
testGui.Parent = playerGui

local function addCorner(inst: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = inst
end

local function addStroke(inst: Instance, trans: number, col: Color3)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Transparency = trans
	s.Thickness = 1
	s.Parent = inst
end

local toggleBtn = Instance.new("TextButton")
toggleBtn.Name = "OwnerTestPill"
toggleBtn.Position = UDim2.fromOffset(12, 48)
toggleBtn.Size = UDim2.fromOffset(78, 26)
toggleBtn.BackgroundColor3 = Color3.fromRGB(22, 26, 36)
toggleBtn.BackgroundTransparency = 0.22
toggleBtn.Font = Enum.Font.GothamSemibold
toggleBtn.Text = "TEST v3"
toggleBtn.TextSize = 11
toggleBtn.TextColor3 = Color3.fromRGB(242, 182, 102)
toggleBtn.AutoButtonColor = true
toggleBtn.Active = true
toggleBtn.Visible = isStudio
toggleBtn.ZIndex = 30
addCorner(toggleBtn, 999)
addStroke(toggleBtn, 0.55, Color3.fromRGB(242, 182, 102))
toggleBtn.Parent = testGui

local panel = Instance.new("Frame")
panel.Name = "SelfTestPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(332, 310)
panel.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
panel.BackgroundTransparency = 0.08
panel.Active = true
panel.Visible = false
panel.ZIndex = 32
addCorner(panel, 16)
addStroke(panel, 0.65, Color3.fromRGB(230, 234, 242))
panel.Parent = testGui

local headerLbl = Instance.new("TextLabel")
headerLbl.BackgroundTransparency = 1
headerLbl.Position = UDim2.fromOffset(12, 10)
headerLbl.Size = UDim2.new(1, -138, 0, 26)
headerLbl.Font = Enum.Font.GothamSemibold
headerLbl.Text = "[SF-TEST] Ready"
headerLbl.TextSize = 13
headerLbl.TextColor3 = Color3.fromRGB(246, 244, 238)
headerLbl.TextXAlignment = Enum.TextXAlignment.Left
headerLbl.ZIndex = 33
headerLbl.Parent = panel

local rerunBtn = Instance.new("TextButton")
rerunBtn.Name = "TestRerunBtn"
rerunBtn.Position = UDim2.new(1, -118, 0, 8)
rerunBtn.Size = UDim2.fromOffset(64, 28)
rerunBtn.BackgroundColor3 = Color3.fromRGB(110, 210, 172)
rerunBtn.Font = Enum.Font.GothamSemibold
rerunBtn.Text = "Run"
rerunBtn.TextSize = 12
rerunBtn.TextColor3 = Color3.fromRGB(20, 22, 28)
rerunBtn.Active = true
rerunBtn.ZIndex = 34
addCorner(rerunBtn, 8)
rerunBtn.Parent = panel

local closePanelBtn = Instance.new("TextButton")
closePanelBtn.Name = "TestCloseBtn"
closePanelBtn.Position = UDim2.new(1, -46, 0, 8)
closePanelBtn.Size = UDim2.fromOffset(34, 28)
closePanelBtn.BackgroundColor3 = Color3.fromRGB(38, 44, 58)
closePanelBtn.Font = Enum.Font.GothamSemibold
closePanelBtn.Text = "X"
closePanelBtn.TextSize = 12
closePanelBtn.TextColor3 = Color3.fromRGB(244, 246, 250)
closePanelBtn.Active = true
closePanelBtn.ZIndex = 34
addCorner(closePanelBtn, 8)
closePanelBtn.Parent = panel

local logScroll = Instance.new("ScrollingFrame")
logScroll.Name = "TestLogList"
logScroll.Position = UDim2.fromOffset(10, 44)
logScroll.Size = UDim2.new(1, -20, 1, -54)
logScroll.BackgroundTransparency = 1
logScroll.BorderSizePixel = 0
logScroll.ScrollBarThickness = 4
logScroll.CanvasSize = UDim2.fromOffset(0, 0)
logScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
logScroll.ZIndex = 33
logScroll.Parent = panel

local function waitFrames(count: number)
	for _ = 1, count do
		RunService.RenderStepped:Wait()
	end
end

local function waitUntilReady()
	local started = os.clock()
	while (not InteractionRegistry.Ready or Workspace:GetAttribute("WorldReady") ~= true) and (os.clock() - started < 8.0) do
		task.wait(0.1)
	end
	waitFrames(2)
end

local function isGuiChainVisible(obj: GuiObject): (boolean, string)
	if not obj.Visible then
		return false, obj.Name .. ".Visible=false"
	end
	local cur: Instance? = obj.Parent
	while cur and cur ~= playerGui do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false, "Ancestor " .. cur.Name .. ".Visible=false"
		elseif cur:IsA("ScreenGui") and not cur.Enabled then
			return false, "ScreenGui " .. cur.Name .. ".Enabled=false"
		end
		cur = cur.Parent
	end
	return true, "ok"
end

local function scrollButtonIntoView(sheetBody: ScrollingFrame?, btn: GuiObject)
	if not sheetBody or not btn:IsDescendantOf(sheetBody) then
		return
	end
	waitFrames(1)
	local bodyTop = sheetBody.AbsolutePosition.Y
	local bodyH = sheetBody.AbsoluteSize.Y
	local btnTop = btn.AbsolutePosition.Y
	local btnH = btn.AbsoluteSize.Y
	if bodyH <= 0 then
		return
	end
	if btnTop >= bodyTop + 2 and (btnTop + btnH) <= (bodyTop + bodyH - 2) then
		return
	end
	local targetY = sheetBody.CanvasPosition.Y + (btnTop - bodyTop) - math.max(8, (bodyH - btnH) * 0.5)
	sheetBody.CanvasPosition = Vector2.new(0, math.max(0, targetY))
	waitFrames(2)
end

local function renderPanelResults(results: { TestResult })
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(844, 390)
	panel.Size = UDim2.fromOffset(math.clamp(math.floor(vp.X - 36), 320, 560), math.clamp(math.floor(vp.Y - 84), 250, 330))

	for _, ch in ipairs(logScroll:GetChildren()) do
		ch:Destroy()
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = logScroll

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = logScroll

	local passCount = 0
	local failCount = 0
	local ordered: { TestResult } = {}
	local causeCounts: { [string]: number } = {}
	for _, r in ipairs(results) do
		if r.passed then
			passCount += 1
		else
			failCount += 1
			table.insert(ordered, r)
			causeCounts[r.reason] = (causeCounts[r.reason] or 0) + 1
		end
	end
	for _, r in ipairs(results) do
		if r.passed then
			table.insert(ordered, r)
		end
	end

	headerLbl.Text = string.format("[SF-TEST] %d/%d PASS (%d FAIL)", passCount, #results, failCount)
	headerLbl.TextColor3 = if failCount == 0 then Color3.fromRGB(110, 210, 172) else Color3.fromRGB(255, 132, 118)
	toggleBtn.Text = if failCount == 0 then string.format("OK %d/%d", passCount, #results) else string.format("FAIL %d", failCount)
	toggleBtn.TextColor3 = if failCount == 0 then Color3.fromRGB(110, 210, 172) else Color3.fromRGB(255, 132, 118)

	local orderIdx = 0
	if failCount > 0 then
		local causeParts: { string } = {}
		for reasonStr, cnt in pairs(causeCounts) do
			table.insert(causeParts, string.format("%s (x%d)", reasonStr, cnt))
		end
		table.sort(causeParts)
		orderIdx += 1
		local summaryBanner = Instance.new("TextLabel")
		summaryBanner.BackgroundColor3 = Color3.fromRGB(74, 34, 38)
		summaryBanner.BackgroundTransparency = 0.15
		summaryBanner.Size = UDim2.new(1, -6, 0, 24)
		summaryBanner.AutomaticSize = Enum.AutomaticSize.Y
		summaryBanner.Font = Enum.Font.GothamSemibold
		summaryBanner.TextSize = 11
		summaryBanner.TextWrapped = true
		summaryBanner.TextXAlignment = Enum.TextXAlignment.Left
		summaryBanner.TextColor3 = Color3.fromRGB(255, 212, 198)
		summaryBanner.Text = "Top causes: " .. table.concat(causeParts, " · ")
		summaryBanner.LayoutOrder = orderIdx
		summaryBanner.ZIndex = 34
		addCorner(summaryBanner, 6)
		local sp = Instance.new("UIPadding")
		sp.PaddingLeft = UDim.new(0, 6)
		sp.PaddingRight = UDim.new(0, 6)
		sp.PaddingTop = UDim.new(0, 4)
		sp.PaddingBottom = UDim.new(0, 4)
		sp.Parent = summaryBanner
		summaryBanner.Parent = logScroll
	end

	for _, r in ipairs(ordered) do
		orderIdx += 1
		local row = Instance.new("TextLabel")
		row.BackgroundColor3 = if r.passed then Color3.fromRGB(24, 30, 40) else Color3.fromRGB(58, 28, 32)
		row.BackgroundTransparency = 0.25
		row.Size = UDim2.new(1, -6, 0, 22)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.Font = Enum.Font.Code
		row.TextSize = 11
		row.TextWrapped = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if r.passed then Color3.fromRGB(218, 242, 228) else Color3.fromRGB(255, 186, 178)
		row.Text = string.format("%s | %s | %s", if r.passed then "PASS" else "FAIL", r.element, r.reason)
		row.LayoutOrder = orderIdx
		row.ZIndex = 34
		addCorner(row, 6)
		local rp = Instance.new("UIPadding")
		rp.PaddingLeft = UDim.new(0, 6)
		rp.PaddingRight = UDim.new(0, 6)
		rp.PaddingTop = UDim.new(0, 3)
		rp.PaddingBottom = UDim.new(0, 3)
		rp.Parent = row
		row.Parent = logScroll
	end

	local rawAssetLog = Workspace:GetAttribute("SolsticeAssetLog")
	if type(rawAssetLog) == "string" and rawAssetLog ~= "" then
		local blankCount = 0
		for _, ln in ipairs(string.split(rawAssetLog, "\n")) do
			if string.find(ln, "FALLBACK", 1, true) then
				blankCount += 1
			elseif ln ~= "" then
				orderIdx += 1
				local isFail = string.find(ln, "FAIL", 1, true) ~= nil
				local aRow = Instance.new("TextLabel")
				aRow.BackgroundColor3 = if isFail then Color3.fromRGB(58, 28, 32) else Color3.fromRGB(28, 36, 46)
				aRow.BackgroundTransparency = 0.20
				aRow.Size = UDim2.new(1, -6, 0, 22)
				aRow.AutomaticSize = Enum.AutomaticSize.Y
				aRow.Font = Enum.Font.Code
				aRow.TextSize = 11
				aRow.TextWrapped = true
				aRow.TextXAlignment = Enum.TextXAlignment.Left
				aRow.TextColor3 = if isFail then Color3.fromRGB(255, 186, 178) else Color3.fromRGB(238, 214, 152)
				aRow.Text = ln
				aRow.LayoutOrder = orderIdx
				aRow.ZIndex = 34
				addCorner(aRow, 6)
				local ap = Instance.new("UIPadding")
				ap.PaddingLeft = UDim.new(0, 6)
				ap.PaddingRight = UDim.new(0, 6)
				ap.PaddingTop = UDim.new(0, 3)
				ap.PaddingBottom = UDim.new(0, 3)
				ap.Parent = aRow
				aRow.Parent = logScroll
			end
		end
		if blankCount > 0 then
			orderIdx += 1
			local bRow = Instance.new("TextLabel")
			bRow.BackgroundColor3 = Color3.fromRGB(26, 30, 38)
			bRow.BackgroundTransparency = 0.25
			bRow.Size = UDim2.new(1, -6, 0, 22)
			bRow.AutomaticSize = Enum.AutomaticSize.Y
			bRow.Font = Enum.Font.Code
			bRow.TextSize = 11
			bRow.TextWrapped = true
			bRow.TextXAlignment = Enum.TextXAlignment.Left
			bRow.TextColor3 = Color3.fromRGB(196, 204, 218)
			bRow.Text = string.format("[SF-ASSET] FALLBACK | %d blank slots using procedural fallback", blankCount)
			bRow.LayoutOrder = orderIdx
			bRow.ZIndex = 34
			addCorner(bRow, 6)
			local bp = Instance.new("UIPadding")
			bp.PaddingLeft = UDim.new(0, 6)
			bp.PaddingRight = UDim.new(0, 6)
			bp.PaddingTop = UDim.new(0, 3)
			bp.PaddingBottom = UDim.new(0, 3)
			bp.Parent = bRow
			bRow.Parent = logScroll
		end
	end
end

local function renderAssetLogOnly()
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(844, 390)
	panel.Size = UDim2.fromOffset(math.clamp(math.floor(vp.X - 36), 320, 560), math.clamp(math.floor(vp.Y - 84), 250, 330))

	for _, ch in ipairs(logScroll:GetChildren()) do
		ch:Destroy()
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = logScroll

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = logScroll

	headerLbl.Text = "[SF-ASSET] Server Asset Status"
	headerLbl.TextColor3 = Color3.fromRGB(242, 182, 102)

	local raw = Workspace:GetAttribute("SolsticeAssetLog")
	local lines = if type(raw) == "string" and raw ~= "" then string.split(raw, "\n") else { "[SF-ASSET] Pending | AssetLoader still running or no log set" }
	local orderIdx = 0
	for _, ln in ipairs(lines) do
		if ln ~= "" then
			orderIdx += 1
			local isFail = string.find(ln, "FAIL", 1, true) ~= nil
			local isOk = string.find(ln, "OK |", 1, true) ~= nil or string.find(ln, "HERO |", 1, true) ~= nil or string.find(ln, "SUMMARY |", 1, true) ~= nil
			local row = Instance.new("TextLabel")
			row.BackgroundColor3 = if isFail then Color3.fromRGB(58, 28, 32) elseif isOk then Color3.fromRGB(24, 34, 42) else Color3.fromRGB(26, 28, 34)
			row.BackgroundTransparency = 0.20
			row.Size = UDim2.new(1, -6, 0, 22)
			row.AutomaticSize = Enum.AutomaticSize.Y
			row.Font = Enum.Font.Code
			row.TextSize = 11
			row.TextWrapped = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = if isFail then Color3.fromRGB(255, 186, 178) elseif isOk then Color3.fromRGB(218, 242, 228) else Color3.fromRGB(190, 198, 210)
			row.Text = ln
			row.LayoutOrder = orderIdx
			row.ZIndex = 34
			addCorner(row, 6)
			local rp = Instance.new("UIPadding")
			rp.PaddingLeft = UDim.new(0, 6)
			rp.PaddingRight = UDim.new(0, 6)
			rp.PaddingTop = UDim.new(0, 3)
			rp.PaddingBottom = UDim.new(0, 3)
			rp.Parent = row
			row.Parent = logScroll
		end
	end
end

local function runFullAudit(): { TestResult }
	if runningTest then
		return lastResults
	end
	runningTest = true
	waitUntilReady()

	local results: { TestResult } = {}
	local function record(passed: boolean, element: string, reason: string)
		table.insert(results, { passed = passed, element = element, reason = reason })
		print(string.format("[SF-TEST] %s | %s | %s", if passed then "PASS" else "FAIL", element, reason))
	end

	local controls = InteractionRegistry.Controls
	if not controls or not controls.GetHudGui then
		record(false, "InteractionRegistry.Controls", "GlassHUD Controls not exported (HUD script errored)")
		testGui.Enabled = isStudio
		lastResults = results
		renderPanelResults(results)
		runningTest = false
		return results
	end

	-- Hide test overlay & arrival veil while running hit-tests, and reset transient UI state cleanly
	testGui.Enabled = false
	InteractionRegistry.TestMode = true
	local arrivalGui = controls.GetArrivalGui() :: ScreenGui
	local veil = controls.GetArrivalVeil() :: Frame
	local wasVeilVis = veil.Visible
	if wasVeilVis then
		veil.Visible = false
	end
	local sheetBody = controls.GetSheetBody() :: ScrollingFrame
	local utilityBar = controls.GetUtilityBar() :: Frame
	local photoBar = controls.GetPhotoBar() :: Frame
	local snap = controls.SnapshotProfile()

	controls.HideToast()
	controls.ExitPhotoMode()
	controls.CloseSheet()
	controls.ResetTestContext()
	for _ = 1, 12 do
		waitFrames(1)
		if not controls.IsPhotoMode() and utilityBar.Visible and not photoBar.Visible then
			break
		end
	end
	waitFrames(1)

	local function checkRegisteredButton(id: string)
		local entry = InteractionRegistry.Handlers[id]
		if not entry then
			record(false, id, "No handler registered")
			return
		end
		local btn = entry.button
		if not btn or not btn:IsDescendantOf(playerGui) then
			record(false, id, "Button nil or not mounted in PlayerGui")
			return
		end
		scrollButtonIntoView(sheetBody, btn)
		local visOk, visReason = isGuiChainVisible(btn)
		if not visOk then
			record(false, id, visReason)
			return
		end
		if not btn.Active then
			record(false, id, "Button.Active=false")
			return
		end
		local interactOk = true
		pcall(function()
			if (btn :: any).Interactable == false then
				interactOk = false
			end
		end)
		if not interactOk then
			record(false, id, "Button.Interactable=false")
			return
		end
		local sz = btn.AbsoluteSize
		if sz.X <= 0 or sz.Y <= 0 then
			record(false, id, string.format("Zero AbsoluteSize (%.0f, %.0f)", sz.X, sz.Y))
			return
		end
		local cx = btn.AbsolutePosition.X + sz.X * 0.5
		local cy = btn.AbsolutePosition.Y + sz.Y * 0.5
		local hits = playerGui:GetGuiObjectsAtPosition(cx, cy)
		local top = hits[1]
		if not top then
			record(false, id, string.format("GetGuiObjectsAtPosition empty at (%.0f, %.0f)", cx, cy))
			return
		end
		if top ~= btn and not top:IsDescendantOf(btn) then
			local pName = if top.Parent then top.Parent.Name else "?"
			record(false, id, string.format("Blocked: %s.%s (Z=%d, Act=%s)", pName, top.Name, top.ZIndex, tostring(top.Active)))
			return
		end
		local okCall, callErr = pcall(entry.fn)
		if not okCall then
			record(false, id, "Handler error: " .. tostring(callErr))
			return
		end
		record(true, id, string.format("topmost+handler ok (%dx%d)", math.round(sz.X), math.round(sz.Y)))
	end

	-- 1. Check mobile thumbstick/jump & topbar overlap safety
	local cam = Workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(844, 390)
	local biomePill = controls.GetBiomePill() :: Frame
	local bRight = biomePill.AbsolutePosition.X + biomePill.AbsoluteSize.X
	local uLeft = utilityBar.AbsolutePosition.X
	if bRight > uLeft - 2 then
		record(false, "Layout_TopBarOverlap", string.format("BiomePill right %.0f overlaps UtilityStrip left %.0f", bRight, uLeft))
	else
		record(true, "Layout_TopBarOverlap", string.format("Clear gap %.0fpx", uLeft - bRight))
	end

	-- 2. Static Top Bar buttons (Note: test PovBtn & MenuBtn & PhotoQuickBtn cleanly)
	controls.CloseSheet()
	waitFrames(2)
	checkRegisteredButton("PovBtn")
	checkRegisteredButton("MenuBtn")
	waitFrames(2)
	local sheetFrame = sheetBody.Parent :: Frame
	if not sheetFrame.Visible then
		controls.OpenSheet()
		waitFrames(2)
	end
	checkRegisteredButton("Tab_Seasons")
	checkRegisteredButton("Tab_Sky")
	checkRegisteredButton("Tab_Travel")
	checkRegisteredButton("Tab_Journal")
	checkRegisteredButton("Tab_Audio")
	checkRegisteredButton("CloseSheetBtn")

	-- 3. Seasons Tab
	controls.SelectTab("Seasons")
	waitFrames(2)
	for _, sid in ipairs({ "Spring", "Summer", "Autumn", "Winter", "Auto" }) do
		checkRegisteredButton("Season_" .. sid)
		controls.SelectTab("Seasons")
		waitFrames(1)
	end

	-- 4. Sky & Weather Tab
	controls.SelectTab("Sky")
	waitFrames(2)
	for _, pid in ipairs(GameConfig.AtmosphereOrder) do
		checkRegisteredButton("Sky_" .. pid)
		controls.SelectTab("Sky")
		waitFrames(1)
	end
	for _, wid in ipairs(GameConfig.WeatherOrder) do
		checkRegisteredButton("Weather_" .. wid)
		controls.SelectTab("Sky")
		waitFrames(1)
	end

	-- 5. Travel Tab (8 landmarks)
	controls.SelectTab("Travel")
	waitFrames(2)
	for _, lm in ipairs(WorldLayout.Landmarks) do
		checkRegisteredButton("Travel_Visit_" .. lm.id)
		controls.SelectTab("Travel")
		waitFrames(1)
	end

	-- 6. Journal Tab (Overview, Viewpoints, Fish, Postcards, CozyKit)
	controls.SelectJournalTab("Overview")
	waitFrames(2)
	checkRegisteredButton("Journal_Overview")
	controls.SelectJournalTab("Overview")
	waitFrames(1)
	checkRegisteredButton("Aurora_Toggle")
	checkRegisteredButton("Overview_VisitSummit")

	controls.SelectJournalTab("Viewpoints")
	waitFrames(2)
	checkRegisteredButton("Journal_Viewpoints")
	controls.SelectJournalTab("Viewpoints")
	waitFrames(1)
	for _, lm in ipairs(WorldLayout.Landmarks) do
		checkRegisteredButton("Viewpoint_Go_" .. lm.id)
		controls.SelectJournalTab("Viewpoints")
		waitFrames(1)
	end

	controls.SelectJournalTab("Fish")
	waitFrames(2)
	checkRegisteredButton("Journal_Fish")

	controls.SelectJournalTab("Postcards")
	waitFrames(2)
	checkRegisteredButton("Journal_Postcards")
	controls.SelectJournalTab("Postcards")
	waitFrames(1)
	for _, lm in ipairs(WorldLayout.Landmarks) do
		checkRegisteredButton("Postcard_Go_" .. lm.id)
		controls.SelectJournalTab("Postcards")
		waitFrames(1)
	end

	controls.SelectJournalTab("CozyKit")
	waitFrames(2)
	checkRegisteredButton("Journal_CozyKit")
	controls.SelectJournalTab("CozyKit")
	waitFrames(2)
	checkRegisteredButton("Cabin_GoCamp")
	checkRegisteredButton("Cabin_Decor_Rug")
	checkRegisteredButton("Cabin_Decor_FishTank")
	checkRegisteredButton("CozyKit_Holdable_TeaCup")
	checkRegisteredButton("CozyKit_Rod_CedarClassic")
	checkRegisteredButton("CozyKit_Kayak_WarmCedar")
	checkRegisteredButton("CozyKit_Emote_Wave")

	-- 7. Audio & Graphics Tab
	controls.SelectTab("Audio")
	waitFrames(2)
	for _, tierId in ipairs(GameConfig.GraphicsOrder) do
		checkRegisteredButton("Graphics_" .. tierId)
		controls.SelectTab("Audio")
		waitFrames(1)
	end
	for _, ch in ipairs(GameConfig.AudioChannels) do
		checkRegisteredButton("Audio_" .. ch.id .. "_Minus")
		checkRegisteredButton("Audio_" .. ch.id .. "_Plus")
	end
	checkRegisteredButton("Audio_MusicMute")
	controls.SelectTab("Audio")
	waitFrames(1)
	checkRegisteredButton("Audio_Mute")
	controls.SelectTab("Audio")
	waitFrames(1)
	controls.CloseSheet()
	waitFrames(2)

	-- 8. ContextActionPill across all 6 contexts + mobile Jump/Thumbstick clearance
	local contextPill = controls.GetContextPill() :: TextButton
	for _, ctxKind in ipairs({ "FishBite", "FishWait", "Gliding", "Kayak", "Sitting", "CanGlide" }) do
		controls.SetTestContext(ctxKind)
		waitFrames(2)
		local pPos = contextPill.AbsolutePosition
		local pSize = contextPill.AbsoluteSize
		local hitsThumb = (pPos.X < 150) and ((pPos.Y + pSize.Y) > (vp.Y - 170))
		local hitsJump = ((pPos.X + pSize.X) > (vp.X - 140)) and ((pPos.Y + pSize.Y) > (vp.Y - 160))
		if hitsThumb or hitsJump then
			record(false, "Context_" .. ctxKind .. "_MobileSafe", "Overlaps thumbstick or jump reserve zone")
		else
			record(true, "Context_" .. ctxKind .. "_MobileSafe", "Clear of thumbstick & jump zone")
		end
		checkRegisteredButton("ContextActionPill")
	end
	controls.ResetTestContext()
	waitFrames(2)

	-- 9. Photo Mode entry, Capsule controls & Hide / Tap-to-Restore
	checkRegisteredButton("PhotoQuickBtn")
	for _ = 1, 15 do
		waitFrames(1)
		if photoBar.Visible then
			break
		end
	end
	checkRegisteredButton("Photo_FovDown")
	checkRegisteredButton("Photo_FovUp")
	checkRegisteredButton("Photo_BlurDown")
	checkRegisteredButton("Photo_BlurUp")
	for _, fdef in ipairs(GameConfig.PhotoFilters) do
		checkRegisteredButton("Photo_Filter_" .. fdef.id)
	end
	checkRegisteredButton("Photo_SkyCycle")
	checkRegisteredButton("Photo_SeasonCycle")
	checkRegisteredButton("Photo_Snap")
	checkRegisteredButton("Photo_Hide")
	waitFrames(2)
	checkRegisteredButton("PhotoRestoreCatcher")
	waitFrames(2)
	checkRegisteredButton("Photo_Done")
	waitFrames(2)

	-- 10. RemoteEvent End-to-End Wiring Verification (Server + Client listeners)
	for _, rName in ipairs(GameConfig.RemoteNames) do
		local rem = if Remotes then Remotes:FindFirstChild(rName) else nil
		if not rem or not rem:IsA("RemoteEvent") then
			record(false, "Remote_" .. rName, "Missing in ReplicatedStorage.Remotes")
		else
			local srv = rem:GetAttribute("ServerListener")
			local cliList = InteractionRegistry.ClientRemotes[rName]
			local hasServer = type(srv) == "string" and srv ~= ""
			local hasClient = cliList ~= nil and #cliList > 0
			if hasServer and hasClient then
				record(true, "Remote_" .. rName, string.format("Server=%s, Client=%s", tostring(srv), table.concat(cliList, ",")))
			else
				record(false, "Remote_" .. rName, string.format("Server=%s, ClientCount=%d", tostring(srv), if cliList then #cliList else 0))
			end
		end
	end

	-- 11. Workspace ProximityPrompt Verification (Docks, Glider, Campfires, Fishing, Benches)
	local promptCount = 0
	local badPrompts = 0
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			promptCount += 1
			local parentOk = desc.Parent ~= nil and desc.Parent:IsA("BasePart")
			local textOk = desc.ActionText ~= "" and desc.ObjectText ~= ""
			local distOk = desc.MaxActivationDistance >= 4 and desc.MaxActivationDistance <= 20
			local losOk = desc.RequiresLineOfSight == false
			if not (parentOk and textOk and distOk and losOk) then
				badPrompts += 1
				record(
					false,
					"Prompt_" .. (if desc.Parent then desc.Parent.Name else desc.Name),
					string.format("parentPart=%s text=%s dist=%.1f los=%s", tostring(parentOk), tostring(textOk), desc.MaxActivationDistance, tostring(desc.RequiresLineOfSight))
				)
			end
		end
	end
	if promptCount >= 25 and badPrompts == 0 then
		record(true, "Workspace_ProximityPrompts", string.format("%d prompts active & valid", promptCount))
	elseif promptCount < 25 then
		record(false, "Workspace_ProximityPrompts", string.format("Expected >=25 prompts, found %d", promptCount))
	end

	-- 12. Client Module Liveness & Live Button Effect Verification
	for _, modName in ipairs({ "GlassHUD", "AtmosphereClient", "AmbientAudio", "AmbientLife", "CameraAndPhoto", "TraversalClient", "FishingClient", "CosmeticsAndCabin" }) do
		if InteractionRegistry.ClientModules[modName] == true then
			record(true, "ClientModule_" .. modName, "Initialized & running")
		else
			record(false, "ClientModule_" .. modName, "Did NOT initialize (check output for compile/runtime error)")
		end
	end

	controls.SelectTab("Seasons")
	waitFrames(1)
	if InteractionRegistry.Handlers["Season_Winter"] then
		pcall(InteractionRegistry.Handlers["Season_Winter"].fn)
	end
	controls.SelectTab("Sky")
	waitFrames(1)
	if InteractionRegistry.Handlers["Sky_StarryNight"] then
		pcall(InteractionRegistry.Handlers["Sky_StarryNight"].fn)
	end
	if InteractionRegistry.Handlers["Weather_GentleSnow"] then
		pcall(InteractionRegistry.Handlers["Weather_GentleSnow"].fn)
	end
	controls.SelectTab("Audio")
	waitFrames(1)
	if InteractionRegistry.Handlers["Graphics_UltraCinematic"] then
		pcall(InteractionRegistry.Handlers["Graphics_UltraCinematic"].fn)
	end
	waitFrames(3)

	local effectChecks = {
		{ name = "Effect_Season", got = InteractionRegistry.ClientState.season, want = "Winter" },
		{ name = "Effect_Atmosphere", got = InteractionRegistry.ClientState.atmosphere, want = "StarryNight" },
		{ name = "Effect_Weather", got = InteractionRegistry.ClientState.weather, want = "GentleSnow" },
		{ name = "Effect_Graphics", got = InteractionRegistry.ClientState.graphics, want = "UltraCinematic" },
	}
	for _, ec in ipairs(effectChecks) do
		if ec.got == ec.want then
			record(true, ec.name, "Applied -> " .. tostring(ec.got))
		else
			record(false, ec.name, string.format("Expected %s, got %s", ec.want, tostring(ec.got)))
		end
	end

	-- Restore state cleanly
	controls.RestoreProfile(snap)
	controls.CloseSheet()
	controls.ExitPhotoMode()
	controls.ResetTestContext()
	if arrivalGui and arrivalGui.Parent and wasVeilVis then
		veil.Visible = true
	end
	InteractionRegistry.TestMode = false
	testGui.Enabled = isStudio

	local passCount = 0
	local failCount = 0
	for _, r in ipairs(results) do
		if r.passed then
			passCount += 1
		else
			failCount += 1
		end
	end
	print(string.format("[SF-TEST] SUMMARY | %d/%d PASSED (%d FAILED)", passCount, #results, failCount))

	lastResults = results
	renderPanelResults(results)
	runningTest = false
	return results
end

toggleBtn.Activated:Connect(function()
	if panel.Visible then
		panel.Visible = false
		if not isStudio then
			testGui.Enabled = false
		end
		return
	end
	if #lastResults == 0 then
		task.spawn(function()
			runFullAudit()
			testGui.Enabled = true
			panel.Visible = true
		end)
	else
		renderPanelResults(lastResults)
		testGui.Enabled = true
		panel.Visible = true
	end
end)

rerunBtn.Activated:Connect(function()
	panel.Visible = false
	task.spawn(function()
		runFullAudit()
		testGui.Enabled = true
		panel.Visible = true
	end)
end)

closePanelBtn.Activated:Connect(function()
	panel.Visible = false
	if not isStudio then
		testGui.Enabled = false
	end
end)

local lastCmdAt = 0
local pendingChatTest = false
local function handleChatCommand(rawText: string)
	if not isOwner and not isStudio then
		return
	end
	if type(rawText) ~= "string" then
		return
	end
	local cmd = string.lower(string.match(rawText, "^%s*(.-)%s*$") or "")
	if cmd == "/sftest" or cmd == "sftest" then
		local now = os.clock()
		if (now - lastCmdAt) < 0.5 then
			return
		end
		lastCmdAt = now
		if runningTest or pendingChatTest then
			return
		end
		pendingChatTest = true
		task.spawn(function()
			waitUntilReady()
			testGui.Enabled = true
			runFullAudit()
			testGui.Enabled = true
			panel.Visible = true
			pendingChatTest = false
		end)
	elseif cmd == "/sfassets" or cmd == "sfassets" then
		local now = os.clock()
		if (now - lastCmdAt) < 0.5 then
			return
		end
		lastCmdAt = now
		renderAssetLogOnly()
		testGui.Enabled = true
		panel.Visible = true
	end
end

localPlayer.Chatted:Connect(handleChatCommand)
pcall(function()
	TextChatService.MessageReceived:Connect(function(msg: TextChatMessage)
		if msg.TextSource and msg.TextSource.UserId == localPlayer.UserId then
			handleChatCommand(msg.Text)
		end
	end)
end)

if isStudio then
	task.spawn(function()
		waitUntilReady()
		task.wait(1.5)
		runFullAudit()
	end)
end
