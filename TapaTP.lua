 local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local ContentProvider = game:GetService("ContentProvider")
local MarketplaceService = game:GetService("MarketplaceService")

local LP = Players.LocalPlayer
local PlayerGui = LP:WaitForChild("PlayerGui")
local Camera = workspace.CurrentCamera

--==================================================
-- CLEAN OLD UI
--==================================================

local old = PlayerGui:FindFirstChild("TapaTP")
if old then old:Destroy() end

local oldBlur = Lighting:FindFirstChild("TapaTPLoadingBlur")
if oldBlur then oldBlur:Destroy() end

--==================================================
-- VARIABLES
--==================================================

local espTargets = {}
local friendCache = {}
local savedCheckpoint = nil
local returningToCheckpoint = false

local dragging = false
local dragStart
local startPos
local moved = false

local spectatingPlayer = nil
local spectateHumanoid = nil
local originalCameraSubject = nil
local originalCameraType = nil

local Refresh

--==================================================
-- HELPERS
--==================================================

local function Tween(object, duration, properties, style)
	local tween = TweenService:Create(
		object,
		TweenInfo.new(duration, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		properties
	)
	tween:Play()
	return tween
end

local function GetRoot(character)
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function GetMyRoot()
	return GetRoot(LP.Character)
end

local function GetCamera()
	Camera = workspace.CurrentCamera
	return Camera
end

--==================================================
-- SCREEN GUI
--==================================================

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TapaTP"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999999
ScreenGui.Parent = PlayerGui

--==================================================
-- LOADING SCREEN
--==================================================

local LoadingFrame = Instance.new("Frame")
LoadingFrame.Name = "TapaTPLoading"
LoadingFrame.Size = UDim2.fromScale(1, 1)
LoadingFrame.BackgroundColor3 = Color3.fromRGB(8, 10, 18)
LoadingFrame.BackgroundTransparency = 0.28
LoadingFrame.BorderSizePixel = 0
LoadingFrame.ZIndex = 1000
LoadingFrame.Parent = ScreenGui

local LoadingBlur = Instance.new("BlurEffect")
LoadingBlur.Name = "TapaTPLoadingBlur"
LoadingBlur.Size = 16
LoadingBlur.Parent = Lighting

local LoadingImage = Instance.new("ImageLabel")
LoadingImage.Name = "Logo"
LoadingImage.AnchorPoint = Vector2.new(0.5, 0.5)
LoadingImage.Position = UDim2.fromScale(0.5, 0.43)
LoadingImage.Size = UDim2.fromOffset(220, 220)
LoadingImage.BackgroundTransparency = 1
LoadingImage.Image = "rbxassetid://75082714314437"
LoadingImage.ScaleType = Enum.ScaleType.Fit
LoadingImage.ZIndex = 1001
LoadingImage.Parent = LoadingFrame

local GameName = Instance.new("TextLabel")
GameName.Name = "GameName"
GameName.AnchorPoint = Vector2.new(1, 0)
GameName.Position = UDim2.new(1, -15, 0, 12)
GameName.Size = UDim2.fromOffset(180, 18)
GameName.BackgroundTransparency = 1
GameName.Text = "Loading game..."
GameName.TextColor3 = Color3.fromRGB(205, 205, 220)
GameName.TextSize = 9
GameName.Font = Enum.Font.GothamMedium
GameName.TextXAlignment = Enum.TextXAlignment.Right
GameName.TextTruncate = Enum.TextTruncate.AtEnd
GameName.ZIndex = 1002
GameName.Parent = LoadingFrame

task.spawn(function()
	local success, info = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if success and info and info.Name and GameName.Parent then
		GameName.Text = info.Name
	elseif GameName.Parent then
		GameName.Text = game.Name
	end
end)

local function MakeLoadingLabel(name, text, position, size, textSize, color, font)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextSize = textSize
	label.Font = font
	label.ZIndex = 1001
	label.Parent = LoadingFrame
	return label
end

MakeLoadingLabel("LoadingTitle", "TapaTP", UDim2.fromScale(0.5, 0.61), UDim2.fromOffset(220, 28), 20, Color3.new(1, 1, 1), Enum.Font.GothamBold)
MakeLoadingLabel("LoadingVersion", "VERSION 1.0", UDim2.fromScale(0.5, 0.638), UDim2.fromOffset(220, 16), 9, Color3.fromRGB(155, 145, 185), Enum.Font.GothamSemibold)

local LoadingStatus = MakeLoadingLabel("LoadingStatus", "Preparing...", UDim2.fromScale(0.5, 0.668), UDim2.fromOffset(220, 20), 12, Color3.fromRGB(190, 195, 210), Enum.Font.Gotham)
local LoadingPercent = MakeLoadingLabel("LoadingPercent", "0%", UDim2.fromScale(0.5, 0.725), UDim2.fromOffset(220, 18), 11, Color3.fromRGB(225, 215, 255), Enum.Font.GothamBold)

local ProgressTrack = Instance.new("Frame")
ProgressTrack.Name = "ProgressTrack"
ProgressTrack.AnchorPoint = Vector2.new(0.5, 0.5)
ProgressTrack.Position = UDim2.fromScale(0.5, 0.765)
ProgressTrack.Size = UDim2.fromOffset(190, 8)
ProgressTrack.BackgroundTransparency = 1
ProgressTrack.ZIndex = 1001
ProgressTrack.Parent = LoadingFrame

local SegmentLayout = Instance.new("UIListLayout")
SegmentLayout.FillDirection = Enum.FillDirection.Horizontal
SegmentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
SegmentLayout.VerticalAlignment = Enum.VerticalAlignment.Center
SegmentLayout.Padding = UDim.new(0, 3)
SegmentLayout.Parent = ProgressTrack

local segments = {}
for i = 1, 20 do
	local segment = Instance.new("Frame")
	segment.Name = "Segment" .. i
	segment.Size = UDim2.new(0, 7, 0, 6)
	segment.BackgroundColor3 = Color3.fromRGB(65, 60, 80)
	segment.BorderSizePixel = 0
	segment.ZIndex = 1002
	segment.Parent = ProgressTrack

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = segment
	segments[i] = segment
end

local function SetLoadingProgress(value, status)
	value = math.clamp(value, 0, 100)
	LoadingPercent.Text = math.floor(value + 0.5) .. "%"
	LoadingStatus.Text = status or "Loading..."

	local active = math.floor(value / 5 + 0.5)
	for i, segment in ipairs(segments) do
		local isActive = i <= active
		Tween(segment, 0.18, {
			BackgroundColor3 = isActive and Color3.fromRGB(190, 155, 255) or Color3.fromRGB(65, 60, 80),
			Size = isActive and UDim2.new(0, 7, 0, 7) or UDim2.new(0, 7, 0, 5)
		})
	end
end

--==================================================
-- TOASTS
--==================================================

local function ShowToast(message, duration)
	local toast = Instance.new("Frame")
	toast.Name = "ActivationToast"
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.Position = UDim2.new(0.5, 0, 1, -105)
	toast.Size = UDim2.fromOffset(210, 32)
	toast.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
	toast.BackgroundTransparency = 1
	toast.BorderSizePixel = 0
	toast.ZIndex = 50
	toast.Parent = ScreenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = toast

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 1
	stroke.Parent = toast

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = message
	label.TextColor3 = Color3.fromRGB(245, 245, 250)
	label.TextSize = 10
	label.Font = Enum.Font.GothamSemibold
	label.TextTransparency = 1
	label.ZIndex = 51
	label.Parent = toast

	Tween(toast, 0.25, {BackgroundTransparency = 0.16})
	Tween(stroke, 0.25, {Transparency = 0.72})
	Tween(label, 0.25, {TextTransparency = 0})

	task.delay(duration or 2.5, function()
		if toast.Parent then
			Tween(toast, 0.25, {BackgroundTransparency = 1})
			Tween(label, 0.25, {TextTransparency = 1})
			Tween(stroke, 0.25, {Transparency = 1})
			task.wait(0.3)
			if toast.Parent then toast:Destroy() end
		end
	end)
end

--==================================================
-- OPEN BUTTON
--==================================================

local OpenBtn = Instance.new("ImageButton")
OpenBtn.Name = "OpenButton"
OpenBtn.Size = UDim2.fromOffset(45, 45)
OpenBtn.Position = UDim2.fromOffset(50, 70)
OpenBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
OpenBtn.BackgroundTransparency = 0.08
OpenBtn.Image = "rbxassetid://87648147778397"
OpenBtn.ScaleType = Enum.ScaleType.Fit
OpenBtn.AutoButtonColor = false
OpenBtn.Visible = false
OpenBtn.Active = true
OpenBtn.ZIndex = 20
OpenBtn.Parent = ScreenGui

local OpenCorner = Instance.new("UICorner")
OpenCorner.CornerRadius = UDim.new(0, 15)
OpenCorner.Parent = OpenBtn

local OpenStroke = Instance.new("UIStroke")
OpenStroke.Color = Color3.new(1, 1, 1)
OpenStroke.Transparency = 0.65
OpenStroke.Parent = OpenBtn

--==================================================
-- MAIN FRAME
--==================================================

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(205, 286)
MainFrame.Position = UDim2.fromOffset(45, 123)
MainFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 23)
MainFrame.BackgroundTransparency = 0.12
MainFrame.Visible = false
MainFrame.Active = true
MainFrame.ZIndex = 10
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 17)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.new(1, 1, 1)
MainStroke.Transparency = 0.72
MainStroke.Parent = MainFrame

local MainGradient = Instance.new("UIGradient")
MainGradient.Rotation = 135
MainGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(75, 75, 85)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(30, 30, 36)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 10, 14))
})
MainGradient.Parent = MainFrame

--==================================================
-- TITLE + SERVER INFO
--==================================================

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -18, 0, 24)
Title.Position = UDim2.fromOffset(10, 7)
Title.BackgroundTransparency = 1
Title.Text = "TapaTP"
Title.TextColor3 = Color3.new(1, 1, 1)
Title.TextSize = 15
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.ZIndex = 11
Title.Parent = MainFrame

local ServerInfo = Instance.new("TextLabel")
ServerInfo.Name = "ServerInfo"
ServerInfo.AnchorPoint = Vector2.new(1, 0)
ServerInfo.Position = UDim2.new(1, -9, 0, 9)
ServerInfo.Size = UDim2.fromOffset(82, 16)
ServerInfo.BackgroundTransparency = 1
ServerInfo.TextColor3 = Color3.fromRGB(190, 180, 220)
ServerInfo.TextSize = 8
ServerInfo.Font = Enum.Font.GothamSemibold
ServerInfo.TextXAlignment = Enum.TextXAlignment.Right
ServerInfo.ZIndex = 11
ServerInfo.Parent = MainFrame

local function UpdateServerInfo()
	local count = #Players:GetPlayers()
	local serverType = game.PrivateServerId ~= "" and "PRIVATE" or "PUBLIC"
	ServerInfo.Text = string.format("%d/%d • %s", count, Players.MaxPlayers, serverType)
end

local Subtitle = Instance.new("TextLabel")
Subtitle.Size = UDim2.new(1, -18, 0, 17)
Subtitle.Position = UDim2.fromOffset(10, 30)
Subtitle.BackgroundTransparency = 1
Subtitle.Text = "Tahan foto = Spectate  •  Nama = TP"
Subtitle.TextColor3 = Color3.fromRGB(165, 165, 175)
Subtitle.TextSize = 8
Subtitle.Font = Enum.Font.Gotham
Subtitle.TextXAlignment = Enum.TextXAlignment.Left
Subtitle.ZIndex = 11
Subtitle.Parent = MainFrame

--==================================================
-- CHECKPOINT BUTTONS
--==================================================

local function MakeCheckpointButton(name, text, position, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0.5, -12, 0, 21)
	button.Position = position
	button.BackgroundColor3 = color
	button.BackgroundTransparency = 0.08
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextSize = 8
	button.Font = Enum.Font.GothamBold
	button.AutoButtonColor = false
	button.ZIndex = 12
	button.Parent = MainFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = button
	return button
end

local SetCPButton = MakeCheckpointButton("SetCheckpoint", "SET CP", UDim2.fromOffset(8, 49), Color3.fromRGB(80, 65, 130))
local ReturnButton = MakeCheckpointButton("ReturnCheckpoint", "RETURN", UDim2.new(0.5, 4, 0, 49), Color3.fromRGB(45, 95, 135))

local function SaveCheckpoint()
	local root = GetMyRoot()
	if not root then return end

	savedCheckpoint = root.CFrame
	SetCPButton.Text = "CP SAVED"

	task.delay(1.5, function()
		if SetCPButton.Parent then SetCPButton.Text = "SET CP" end
	end)
end

local function ReturnToCheckpoint(character)
	if not savedCheckpoint or returningToCheckpoint then return end

	returningToCheckpoint = true
	character = character or LP.Character

	task.spawn(function()
		local root = character and character:WaitForChild("HumanoidRootPart", 10)
		if root and savedCheckpoint and LP.Character == character then
			task.wait(0.35)
			if LP.Character == character then root.CFrame = savedCheckpoint end
		end
		returningToCheckpoint = false
	end)
end

SetCPButton.MouseButton1Click:Connect(SaveCheckpoint)
ReturnButton.MouseButton1Click:Connect(function()
	ReturnToCheckpoint(LP.Character)
end)

LP.CharacterAdded:Connect(function(character)
	if savedCheckpoint then ReturnToCheckpoint(character) end
end)

--==================================================
-- SEARCH + SORT
--==================================================

local SearchBox = Instance.new("TextBox")
SearchBox.Name = "PlayerSearch"
SearchBox.Size = UDim2.new(1, -83, 0, 21)
SearchBox.Position = UDim2.fromOffset(8, 75)
SearchBox.BackgroundColor3 = Color3.fromRGB(7, 7, 11)
SearchBox.BackgroundTransparency = 0.28
SearchBox.BorderSizePixel = 0
SearchBox.PlaceholderText = "Cari nama pemain..."
SearchBox.PlaceholderColor3 = Color3.fromRGB(135, 135, 145)
SearchBox.Text = ""
SearchBox.TextColor3 = Color3.new(1, 1, 1)
SearchBox.TextSize = 9
SearchBox.Font = Enum.Font.Gotham
SearchBox.ClearTextOnFocus = false
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ZIndex = 12
SearchBox.Parent = MainFrame

local SearchCorner = Instance.new("UICorner")
SearchCorner.CornerRadius = UDim.new(0, 7)
SearchCorner.Parent = SearchBox

local SearchPadding = Instance.new("UIPadding")
SearchPadding.PaddingLeft = UDim.new(0, 7)
SearchPadding.Parent = SearchBox

local sortModes = {"Nama", "Jarak", "HP"}
local sortIndex = 1

local SortButton = Instance.new("TextButton")
SortButton.Name = "SortButton"
SortButton.Size = UDim2.fromOffset(66, 21)
SortButton.Position = UDim2.new(1, -74, 0, 75)
SortButton.BackgroundColor3 = Color3.fromRGB(7, 7, 11)
SortButton.BackgroundTransparency = 0.28
SortButton.BorderSizePixel = 0
SortButton.Text = "Urut: Nama"
SortButton.TextColor3 = Color3.fromRGB(225, 225, 235)
SortButton.TextSize = 8
SortButton.Font = Enum.Font.GothamSemibold
SortButton.AutoButtonColor = false
SortButton.ZIndex = 12
SortButton.Parent = MainFrame

local SortCorner = Instance.new("UICorner")
SortCorner.CornerRadius = UDim.new(0, 7)
SortCorner.Parent = SortButton

--==================================================
-- PLAYER LIST
--==================================================

local Scroll = Instance.new("ScrollingFrame")
Scroll.Name = "PlayerList"
Scroll.Size = UDim2.new(1, -16, 1, -109)
Scroll.Position = UDim2.fromOffset(8, 103)
Scroll.BackgroundColor3 = Color3.fromRGB(7, 7, 11)
Scroll.BackgroundTransparency = 0.3
Scroll.BorderSizePixel = 0
Scroll.ScrollBarThickness = 2
Scroll.ScrollBarImageTransparency = 0.25
Scroll.CanvasSize = UDim2.fromOffset(0, 0)
Scroll.ZIndex = 11
Scroll.Parent = MainFrame

local ScrollCorner = Instance.new("UICorner")
ScrollCorner.CornerRadius = UDim.new(0, 11)
ScrollCorner.Parent = Scroll

local Layout = Instance.new("UIListLayout")
Layout.Padding = UDim.new(0, 4)
Layout.SortOrder = Enum.SortOrder.LayoutOrder
Layout.Parent = Scroll

--==================================================
-- FRIEND CHECK
--==================================================

local function CheckFriendStatus(player)
	if not player or player == LP then return false, false end
	local ok, result = pcall(function()
		return LP:IsFriendsWith(player.UserId)
	end)
	if ok and typeof(result) == "boolean" then return true, result end
	return false, nil
end

local function IsFriend(player)
	if not player or player == LP then return false end
	local uid = player.UserId
	if friendCache[uid] ~= nil then return friendCache[uid] end
	local ok, result = CheckFriendStatus(player)
	if ok then
		friendCache[uid] = result
		return result
	end
	return false
end

--==================================================
-- SPECTATE
--==================================================

local function StopSpectate()
	local camera = GetCamera()
	if camera then
		camera.CameraType = originalCameraType or Enum.CameraType.Custom

		local subject = originalCameraSubject
		if not subject or not subject.Parent then
			local character = LP.Character
			subject = character and character:FindFirstChildOfClass("Humanoid")
		end

		if subject then camera.CameraSubject = subject end
	end

	spectatingPlayer = nil
	spectateHumanoid = nil
	originalCameraSubject = nil
	originalCameraType = nil
end

local function StartSpectate(player)
	if not player or player == LP then return end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end

	local camera = GetCamera()
	if not camera then return end

	if not spectatingPlayer then
		originalCameraSubject = camera.CameraSubject
		originalCameraType = camera.CameraType
	end

	spectatingPlayer = player
	spectateHumanoid = humanoid
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = humanoid
end

-- Stop spectating automatically if the target leaves, respawns, or dies.
Players.PlayerRemoving:Connect(function(player)
	if spectatingPlayer == player then StopSpectate() end
end)

LP.CharacterAdded:Connect(function()
	if spectatingPlayer then
		task.defer(StopSpectate)
	end
end)

--==================================================
-- ESP
--==================================================

local function ClearESPVisual(player)
	local data = espTargets[player]
	if not data then return end

	for _, key in ipairs({"healthConnection", "maxHealthConnection"}) do
		if data[key] then
			data[key]:Disconnect()
			data[key] = nil
		end
	end

	if data.highlight then data.highlight:Destroy(); data.highlight = nil end
	if data.billboard then data.billboard:Destroy(); data.billboard = nil end
end

local function RemoveESP(player)
	if not player then return end
	ClearESPVisual(player)

	local data = espTargets[player]
	if data and data.characterConnection then data.characterConnection:Disconnect() end
	espTargets[player] = nil
end

local function ApplyESP(player)
	if not player then return end

	local data = espTargets[player]
	if not data then
		data = {}
		espTargets[player] = data
		data.characterConnection = player.CharacterAdded:Connect(function()
			task.wait(0.35)
			if espTargets[player] then ApplyESP(player) end
		end)
	end

	ClearESPVisual(player)

	local character = player.Character
	if not character then return end

	local root = character:WaitForChild("HumanoidRootPart", 5)
	local humanoid = character:WaitForChild("Humanoid", 5)
	if not root or player.Character ~= character or not espTargets[player] then return end

	local highlight = Instance.new("Highlight")
	highlight.Name = "TapaESP"
	highlight.Adornee = character
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillTransparency = 0.78
	highlight.OutlineTransparency = 0
	highlight.Parent = character
	data.highlight = highlight

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TapaESPName"
	billboard.Adornee = root
	billboard.Size = UDim2.fromOffset(170, 34)
	billboard.StudsOffset = Vector3.new(0, 3.1, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = character
	data.billboard = billboard

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextStrokeTransparency = 0.35
	label.TextSize = 10
	label.Font = Enum.Font.GothamBold
	label.Parent = billboard

	local function UpdateESPHealth()
		if not humanoid or humanoid.MaxHealth <= 0 then
			label.Text = player.DisplayName .. "\n@" .. player.Name .. " • HP: --"
			highlight.FillColor = Color3.fromRGB(170, 170, 170)
			highlight.OutlineColor = Color3.fromRGB(170, 170, 170)
			label.TextColor3 = Color3.fromRGB(220, 220, 220)
			return
		end

		local ratio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		local color
		if ratio > 0.6 then
			color = Color3.fromRGB(80, 230, 130)
		elseif ratio > 0.3 then
			color = Color3.fromRGB(255, 190, 70)
		else
			color = Color3.fromRGB(255, 85, 85)
		end

		label.Text = player.DisplayName .. "\n@" .. player.Name
			.. " • HP: " .. math.floor(humanoid.Health + 0.5)
			.. "/" .. math.floor(humanoid.MaxHealth + 0.5)
		label.TextColor3 = color
		highlight.FillColor = color
		highlight.OutlineColor = color
	end

	UpdateESPHealth()
	if humanoid then
		data.healthConnection = humanoid.HealthChanged:Connect(UpdateESPHealth)
		data.maxHealthConnection = humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(UpdateESPHealth)
	end
end

--==================================================
-- TELEPORT
--==================================================

local function TeleportTo(player)
	if not player then return end

	local myCharacter = LP.Character
	local targetCharacter = player.Character
	if not myCharacter or not targetCharacter then return end

	local myRoot = GetRoot(myCharacter)
	local targetRoot = GetRoot(targetCharacter)
	if not myRoot or not targetRoot then return end

	myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 3, 0)
end

--==================================================
-- PLAYER INFO
--==================================================

local function GetCharacterPosition(character)
	local root = GetRoot(character)
	if root then return root.Position end

	local ok, pivot = pcall(function()
		return character and character:GetPivot()
	end)
	if ok and pivot then return pivot.Position end
	return nil
end

local function GetPlayerDistance(player)
	local a = GetCharacterPosition(LP.Character)
	local b = GetCharacterPosition(player.Character)
	if not a or not b then return nil end
	return (a - b).Magnitude
end

local function GetPlayerHealth(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.Health or -1
end

local function CreateSectionHeader(text, order)
	local header = Instance.new("TextLabel")
	header.Name = "Section_" .. text
	header.LayoutOrder = order
	header.Size = UDim2.new(1, -6, 0, 16)
	header.BackgroundTransparency = 1
	header.Text = text
	header.TextColor3 = Color3.fromRGB(180, 180, 195)
	header.TextSize = 8
	header.Font = Enum.Font.GothamSemibold
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.ZIndex = 12
	header.Parent = Scroll

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.Parent = header
end

--==================================================
-- PLAYER ROW + HOLD AVATAR TO SPECTATE
--==================================================

local function CreatePlayerRow(player, order)
	local Row = Instance.new("Frame")
	Row.Name = "Player_" .. player.Name
	Row.LayoutOrder = order
	Row.Size = UDim2.new(1, -6, 0, 43)
	Row.BackgroundColor3 = Color3.fromRGB(45, 45, 53)
	Row.BackgroundTransparency = 0.28
	Row.BorderSizePixel = 0
	Row.ZIndex = 12
	Row.Parent = Scroll

	local rowCorner = Instance.new("UICorner")
	rowCorner.CornerRadius = UDim.new(0, 10)
	rowCorner.Parent = Row

	local Avatar = Instance.new("ImageButton")
	Avatar.Name = "PlayerAvatar"
	Avatar.Size = UDim2.fromOffset(25, 25)
	Avatar.Position = UDim2.fromOffset(6, 7)
	Avatar.BackgroundColor3 = Color3.fromRGB(65, 65, 75)
	Avatar.BackgroundTransparency = 0.15
	Avatar.BorderSizePixel = 0
	Avatar.Image = ""
	Avatar.AutoButtonColor = false
	Avatar.Active = true
	Avatar.ZIndex = 14
	Avatar.Parent = Row

	local avatarCorner = Instance.new("UICorner")
	avatarCorner.CornerRadius = UDim.new(1, 0)
	avatarCorner.Parent = Avatar

	local StatusDot = Instance.new("Frame")
	StatusDot.Name = "StatusDot"
	StatusDot.Size = UDim2.fromOffset(8, 8)
	StatusDot.Position = UDim2.fromOffset(25, 25)
	StatusDot.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
	StatusDot.BorderSizePixel = 0
	StatusDot.ZIndex = 16
	StatusDot.Parent = Row

	local statusCorner = Instance.new("UICorner")
	statusCorner.CornerRadius = UDim.new(1, 0)
	statusCorner.Parent = StatusDot

	task.spawn(function()
		local ok, image = pcall(function()
			return Players:GetUserThumbnailAsync(
				player.UserId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
		end)
		if ok and Avatar.Parent then Avatar.Image = image end
	end)

	-- Hold avatar to spectate; release to return to your own camera.
	local avatarPressInput = nil
	local avatarHoldStarted = false

	Avatar.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end

		avatarPressInput = input
		avatarHoldStarted = true
		StartSpectate(player)
	end)

	Avatar.InputEnded:Connect(function(input)
		if input == avatarPressInput
			or input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1 then
			avatarPressInput = nil
			if avatarHoldStarted and spectatingPlayer == player then
				StopSpectate()
			end
			avatarHoldStarted = false
		end
	end)

	local PlayerButton = Instance.new("TextButton")
	PlayerButton.Name = "PlayerButton"
	PlayerButton.Size = UDim2.new(1, -78, 0, 31)
	PlayerButton.Position = UDim2.fromOffset(31, 0)
	PlayerButton.BackgroundTransparency = 1
	PlayerButton.TextColor3 = Color3.fromRGB(245, 245, 245)
	PlayerButton.TextSize = 9
	PlayerButton.Font = Enum.Font.GothamMedium
	PlayerButton.TextXAlignment = Enum.TextXAlignment.Left
	PlayerButton.TextYAlignment = Enum.TextYAlignment.Center
	PlayerButton.AutoButtonColor = false
	PlayerButton.ZIndex = 13
	PlayerButton.Parent = Row

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 9)
	padding.Parent = PlayerButton

	local DistanceLabel = Instance.new("TextLabel")
	DistanceLabel.Name = "DistanceLabel"
	DistanceLabel.Size = UDim2.new(1, -78, 0, 10)
	DistanceLabel.Position = UDim2.fromOffset(40, 29)
	DistanceLabel.BackgroundTransparency = 1
	DistanceLabel.Text = "Distance: --"
	DistanceLabel.TextColor3 = Color3.fromRGB(155, 190, 225)
	DistanceLabel.TextSize = 7
	DistanceLabel.Font = Enum.Font.Gotham
	DistanceLabel.TextXAlignment = Enum.TextXAlignment.Left
	DistanceLabel.ZIndex = 14
	DistanceLabel.Parent = Row

	local HealthTrack = Instance.new("Frame")
	HealthTrack.Name = "HealthTrack"
	HealthTrack.Size = UDim2.new(1, -12, 0, 3)
	HealthTrack.Position = UDim2.new(0, 6, 1, -5)
	HealthTrack.BackgroundColor3 = Color3.fromRGB(65, 65, 72)
	HealthTrack.BorderSizePixel = 0
	HealthTrack.ZIndex = 14
	HealthTrack.Parent = Row

	local HealthFill = Instance.new("Frame")
	HealthFill.Name = "HealthFill"
	HealthFill.Size = UDim2.fromScale(0, 1)
	HealthFill.BackgroundColor3 = Color3.fromRGB(80, 230, 130)
	HealthFill.BorderSizePixel = 0
	HealthFill.ZIndex = 15
	HealthFill.Parent = HealthTrack

	local function UpdateHealthBar(humanoid)
		if not humanoid or humanoid.MaxHealth <= 0 then
			HealthFill.Size = UDim2.fromScale(0, 1)
			return
		end

		local ratio = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
		HealthFill.Size = UDim2.fromScale(ratio, 1)
		if ratio > 0.6 then
			HealthFill.BackgroundColor3 = Color3.fromRGB(80, 230, 130)
		elseif ratio > 0.3 then
			HealthFill.BackgroundColor3 = Color3.fromRGB(255, 190, 70)
		else
			HealthFill.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
		end
	end

	local function UpdatePlayerInfo()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			StatusDot.BackgroundColor3 = humanoid.Health > 0 and Color3.fromRGB(80, 220, 125) or Color3.fromRGB(255, 85, 85)
			PlayerButton.Text = player.DisplayName .. "\n@" .. player.Name
				.. " • HP " .. math.floor(humanoid.Health + 0.5)
				.. "/" .. math.floor(humanoid.MaxHealth + 0.5)
			UpdateHealthBar(humanoid)
		else
			StatusDot.BackgroundColor3 = Color3.fromRGB(255, 85, 85)
			PlayerButton.Text = player.DisplayName .. "\n@" .. player.Name .. " • HP: --"
			UpdateHealthBar(nil)
		end
	end

	local function UpdateDistance()
		local distance = GetPlayerDistance(player)
		if distance then
			DistanceLabel.Text = "Distance: " .. math.floor(distance + 0.5) .. " studs"
		else
			DistanceLabel.Text = "Distance: waiting for position"
		end
	end

	UpdatePlayerInfo()
	UpdateDistance()

	local distanceAlive = true
	task.spawn(function()
		while distanceAlive and Row.Parent do
			UpdateDistance()
			task.wait(0.5)
		end
	end)

	local healthConnection
	local maxHealthConnection
	local characterConnection

	local function WatchCharacter(character)
		if healthConnection then healthConnection:Disconnect() end
		if maxHealthConnection then maxHealthConnection:Disconnect() end

		local humanoid = character:WaitForChild("Humanoid", 5)
		if not humanoid or not Row.Parent then
			UpdatePlayerInfo()
			return
		end

		UpdatePlayerInfo()
		healthConnection = humanoid.HealthChanged:Connect(UpdatePlayerInfo)
		maxHealthConnection = humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(UpdatePlayerInfo)
	end

	if player.Character then task.spawn(WatchCharacter, player.Character) end
	characterConnection = player.CharacterAdded:Connect(WatchCharacter)

	Row.Destroying:Connect(function()
		distanceAlive = false
		if healthConnection then healthConnection:Disconnect() end
		if maxHealthConnection then maxHealthConnection:Disconnect() end
		if characterConnection then characterConnection:Disconnect() end
		if spectatingPlayer == player then StopSpectate() end
	end)

	PlayerButton.MouseButton1Click:Connect(function()
		TeleportTo(player)
	end)

	local ESPButton = Instance.new("TextButton")
	ESPButton.Name = "ESPButton"
	ESPButton.Size = UDim2.fromOffset(22, 22)
	ESPButton.Position = UDim2.new(1, -29, 0.5, -11)
	ESPButton.BackgroundColor3 = Color3.fromRGB(35, 35, 42)
	ESPButton.Text = ""
	ESPButton.AutoButtonColor = false
	ESPButton.ZIndex = 15
	ESPButton.Parent = Row

	local espCorner = Instance.new("UICorner")
	espCorner.CornerRadius = UDim.new(1, 0)
	espCorner.Parent = ESPButton

	local espStroke = Instance.new("UIStroke")
	espStroke.Color = Color3.new(1, 1, 1)
	espStroke.Transparency = 0.55
	espStroke.Parent = ESPButton

	local Dot = Instance.new("Frame")
	Dot.Name = "Dot"
	Dot.Size = UDim2.fromOffset(7, 7)
	Dot.Position = UDim2.new(0.5, -3.5, 0.5, -3.5)
	Dot.BackgroundColor3 = Color3.fromRGB(100, 100, 110)
	Dot.BorderSizePixel = 0
	Dot.ZIndex = 16
	Dot.Parent = ESPButton

	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = Dot

	local function UpdateESPButton()
		if espTargets[player] then
			ESPButton.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			Dot.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
		else
			ESPButton.BackgroundColor3 = Color3.fromRGB(35, 35, 42)
			Dot.BackgroundColor3 = Color3.fromRGB(100, 100, 110)
		end
	end

	UpdateESPButton()
	ESPButton.MouseButton1Click:Connect(function()
		if espTargets[player] then
			RemoveESP(player)
		else
			ApplyESP(player)
		end
		Refresh()
	end)
end

--==================================================
-- SORT + REFRESH
--==================================================

local function SortPlayers(list)
	table.sort(list, function(a, b)
		if sortModes[sortIndex] == "Jarak" then
			local da = GetPlayerDistance(a) or math.huge
			local db = GetPlayerDistance(b) or math.huge
			if da == db then return string.lower(a.Name) < string.lower(b.Name) end
			return da < db
		elseif sortModes[sortIndex] == "HP" then
			local ha = GetPlayerHealth(a)
			local hb = GetPlayerHealth(b)
			if ha == hb then return string.lower(a.Name) < string.lower(b.Name) end
			return ha > hb
		end
		return string.lower(a.Name) < string.lower(b.Name)
	end)
end

Refresh = function()
	for _, child in ipairs(Scroll:GetChildren()) do
		if child:IsA("Frame")
			or (child:IsA("TextLabel") and child.Name:match("^Section_"))
			or child.Name == "EmptyState" then
			child:Destroy()
		end
	end

	local query = string.lower(SearchBox.Text)
	local friendsList = {}
	local othersList = {}
	local hasAnyFriend = false

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LP and IsFriend(player) then
			hasAnyFriend = true
			break
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LP then
			local matches = query == ""
				or string.find(string.lower(player.Name), query, 1, true)
				or string.find(string.lower(player.DisplayName), query, 1, true)

			if matches then
				if IsFriend(player) then
					table.insert(friendsList, player)
				else
					table.insert(othersList, player)
				end
			end
		end
	end

	SortPlayers(friendsList)
	SortPlayers(othersList)

	local order = 0
	local shown = 0

	if hasAnyFriend then
		if #friendsList > 0 then
			order += 1
			CreateSectionHeader("FRIENDS", order)
			for _, player in ipairs(friendsList) do
				order += 1
				CreatePlayerRow(player, order)
				shown += 1
			end
		end

		if #othersList > 0 then
			order += 1
			CreateSectionHeader("OTHER PLAYERS", order)
			for _, player in ipairs(othersList) do
				order += 1
				CreatePlayerRow(player, order)
				shown += 1
			end
		end
	else
		for _, player in ipairs(othersList) do
			order += 1
			CreatePlayerRow(player, order)
			shown += 1
		end
	end

	if shown == 0 then
		local empty = Instance.new("TextLabel")
		empty.Name = "EmptyState"
		empty.Size = UDim2.new(1, -8, 0, 30)
		empty.Position = UDim2.fromOffset(4, 5)
		empty.BackgroundTransparency = 1
		empty.Text = query == "" and "No Players Found" or "Player not found"
		empty.TextColor3 = Color3.fromRGB(155, 155, 165)
		empty.TextSize = 9
		empty.Font = Enum.Font.Gotham
		empty.ZIndex = 12
		empty.Parent = Scroll
	end

	Scroll.CanvasSize = UDim2.fromOffset(0, Layout.AbsoluteContentSize.Y + 6)
end

SearchBox:GetPropertyChangedSignal("Text"):Connect(Refresh)
SortButton.MouseButton1Click:Connect(function()
	sortIndex += 1
	if sortIndex > #sortModes then sortIndex = 1 end
	SortButton.Text = "Urut: " .. sortModes[sortIndex]
	Refresh()
end)

--==================================================
-- OPEN / CLOSE + AUTO UI POSITION
--==================================================

local function UpdateMainFramePosition()
	local camera = GetCamera()
	if not camera then return end

	local viewport = camera.ViewportSize
	local buttonPos = OpenBtn.AbsolutePosition
	local buttonSize = OpenBtn.AbsoluteSize
	local centerX = buttonPos.X + buttonSize.X / 2
	local gap = 8

	local frameWidth = MainFrame.AbsoluteSize.X
	local frameHeight = MainFrame.AbsoluteSize.Y
	local rightX = buttonPos.X + buttonSize.X + gap
	local leftX = buttonPos.X - frameWidth - gap

	local x = centerX >= viewport.X * 0.65 and leftX or rightX
	if x < 5 or x + frameWidth > viewport.X - 5 then
		local otherSide = x == rightX and leftX or rightX
		if otherSide >= 5 and otherSide + frameWidth <= viewport.X - 5 then
			x = otherSide
		end
	end

	local y = buttonPos.Y + buttonSize.Y / 2 - frameHeight / 2
	x = math.clamp(x, 5, math.max(5, viewport.X - frameWidth - 5))
	y = math.clamp(y, 5, math.max(5, viewport.Y - frameHeight - 5))
	MainFrame.Position = UDim2.fromOffset(x, y)
end

OpenBtn.MouseButton1Click:Connect(function()
	if moved then return end
	MainFrame.Visible = not MainFrame.Visible
	if MainFrame.Visible then
		UpdateMainFramePosition()
		Refresh()
	end
end)

--==================================================
-- DRAG SYSTEM
--==================================================

OpenBtn.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch
		and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end

	dragging = true
	moved = false
	dragStart = input.Position
	startPos = OpenBtn.Position

	local connection
	connection = input.Changed:Connect(function()
		if input.UserInputState == Enum.UserInputState.End then
			dragging = false
			if connection then connection:Disconnect() end
			if MainFrame.Visible then UpdateMainFramePosition() end
		end
	end)
end)

UIS.InputChanged:Connect(function(input)
	if not dragging then return end
	if input.UserInputType ~= Enum.UserInputType.Touch
		and input.UserInputType ~= Enum.UserInputType.MouseMovement then
		return
	end

	local delta = input.Position - dragStart
	if math.abs(delta.X) < 8 and math.abs(delta.Y) < 8 then return end
	moved = true

	local camera = GetCamera()
	if not camera then return end

	local viewport = camera.ViewportSize
	local buttonSize = OpenBtn.AbsoluteSize
	local x = math.clamp(startPos.X.Offset + delta.X, 0, viewport.X - buttonSize.X)
	local y = math.clamp(startPos.Y.Offset + delta.Y, 0, viewport.Y - buttonSize.Y)

	OpenBtn.Position = UDim2.fromOffset(x, y)
	if MainFrame.Visible then UpdateMainFramePosition() end
end)

--==================================================
-- PLAYER EVENTS
--==================================================

Players.PlayerAdded:Connect(function(player)
	UpdateServerInfo()
	task.spawn(function()
		IsFriend(player)
		if MainFrame.Visible then Refresh() end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	UpdateServerInfo()
	if espTargets[player] then RemoveESP(player) end
	friendCache[player.UserId] = nil
	if spectatingPlayer == player then StopSpectate() end
	Refresh()
end)

--==================================================
-- FRIEND AUTO RECHECK
--==================================================

task.spawn(function()
	while task.wait(12) do
		local changed = false
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LP then
				local ok, result = CheckFriendStatus(player)
				if ok then
					local oldResult = friendCache[player.UserId]
					friendCache[player.UserId] = result
					if oldResult ~= result then changed = true end
				end
			end
		end
		if changed and MainFrame.Visible then Refresh() end
	end
end)

--==================================================
-- INITIAL LOADING: EXACT 6-SECOND PROGRESS
--==================================================
task.spawn(function()
	local started = os.clock()
	local duration = 6

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({LoadingImage})
		end)

		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LP then IsFriend(player) end
		end

		UpdateServerInfo()
		Refresh()
	end)

	local stages = {
		{0, "Preparing interface..."},
		{20, "Loading player data..."},
		{40, "Checking player list..."},
		{60, "Preparing ESP system..."},
		{80, "Finishing setup..."},
		{100, "Complete"}
	}

	while true do
		local elapsed = os.clock() - started
		local progress = math.clamp((elapsed / duration) * 100, 0, 100)
		local status = stages[1][2]

		for _, stage in ipairs(stages) do
			if progress >= stage[1] then status = stage[2] end
		end

		SetLoadingProgress(progress, status)
		if elapsed >= duration then break end
		task.wait(0.05)
	end

	SetLoadingProgress(100, "Complete")
	task.wait(0.5)

	local fadeInfo = TweenInfo.new(1.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	for _, item in ipairs(LoadingFrame:GetDescendants()) do
		if item:IsA("TextLabel") then
			TweenService:Create(item, fadeInfo, {
				TextTransparency = 1,
				BackgroundTransparency = 1
			}):Play()
		elseif item:IsA("ImageLabel") then
			TweenService:Create(item, fadeInfo, {
				ImageTransparency = 1,
				BackgroundTransparency = 1
			}):Play()
		elseif item:IsA("Frame") then
			TweenService:Create(item, fadeInfo, {
				BackgroundTransparency = 1
			}):Play()
		elseif item:IsA("UIStroke") then
			TweenService:Create(item, fadeInfo, {Transparency = 1}):Play()
		end
	end

	TweenService:Create(LoadingFrame, fadeInfo, {BackgroundTransparency = 1}):Play()
	TweenService:Create(LoadingBlur, fadeInfo, {Size = 0}):Play()

	task.wait(1.9)
	if LoadingFrame.Parent then LoadingFrame:Destroy() end
	if LoadingBlur.Parent then LoadingBlur:Destroy() end

	OpenBtn.Visible = true
	OpenBtn.ImageTransparency = 1
	OpenBtn.BackgroundTransparency = 1

	Tween(OpenBtn, 0.45, {
		ImageTransparency = 0,
		BackgroundTransparency = 0.08
	})

	ShowToast("TapaTP Successfully Activated", 2.5)
	task.wait(2.7)
	ShowToast("Credits: Created by Hoidir", 2.5)
end)
