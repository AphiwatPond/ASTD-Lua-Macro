--!strict
--[[
    Auto Repair System (Developer Test Tool)
    Placement: StarterPlayer > StarterPlayerScripts > AutoRepairClient (LocalScript)
    Description: ระบบทดสอบการซ่อมเครื่องจักรอัตโนมัติด้วย Pathfinding และ ProximityPrompt
]]

--==============================================================================
-- SERVICES
--==============================================================================
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

--==============================================================================
-- CONFIGURATION
--==============================================================================
local CONFIG = {
	MachinesFolderName = "Machines",
	ProgressAttribute = "Progress",
	RepairedAttribute = "IsRepaired",
	MaxProgress = 100,

	InteractionBuffer = 2, -- ระยะเผื่อจาก MaxActivationDistance ของ ProximityPrompt
	PathRecomputeInterval = 0.75,
	LoopTickRate = 0.25,

	Theme = {
		Background = Color3.fromRGB(18, 22, 26),
		Header = Color3.fromRGB(26, 32, 38),
		Panel = Color3.fromRGB(24, 29, 35),
		Border = Color3.fromRGB(52, 64, 76),
		AccentON = Color3.fromRGB(46, 204, 113),
		AccentOFF = Color3.fromRGB(231, 76, 60),
		AccentInfo = Color3.fromRGB(52, 152, 219),
		TextPrimary = Color3.fromRGB(236, 240, 241),
		TextMuted = Color3.fromRGB(149, 165, 166),
	},
}

--==============================================================================
-- STATE
--==============================================================================
local State = {
	IsEnabled = false,
	IsMinimized = false,
	CurrentTarget = nil :: Model?,
	ActivePrompt = nil :: ProximityPrompt?,
	StatusText = "STANDBY",
	LoopThread = nil :: thread?,
}

--==============================================================================
-- MODULE 1: MACHINE SCANNER & AUTO TARGET
--==============================================================================
local MachineScanner = {}

function MachineScanner.GetMachinesFolder(): Folder?
	local folder = workspace:FindFirstChild(CONFIG.MachinesFolderName)
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

function MachineScanner.GetMachineProgress(machine: Model): number
	local progress = machine:GetAttribute(CONFIG.ProgressAttribute)
	if typeof(progress) == "number" then
		return math.clamp(progress, 0, CONFIG.MaxProgress)
	end
	return 0
end

function MachineScanner.IsMachineRepaired(machine: Model): boolean
	local isRepaired = machine:GetAttribute(CONFIG.RepairedAttribute)
	if typeof(isRepaired) == "boolean" and isRepaired then
		return true
	end
	return MachineScanner.GetMachineProgress(machine) >= CONFIG.MaxProgress
end

function MachineScanner.GetMachinePosition(machine: Model): Vector3?
	if machine.PrimaryPart then
		return machine.PrimaryPart.Position
	end
	local mainPart = machine:FindFirstChild("MainPart")
	if mainPart and mainPart:IsA("BasePart") then
		return mainPart.Position
	end
	local anyPart = machine:FindFirstChildWhichIsA("BasePart", true)
	return if anyPart then anyPart.Position else nil
end

function MachineScanner.GetMachinePrompt(machine: Model): ProximityPrompt?
	return machine:FindFirstChildWhichIsA("ProximityPrompt", true)
end

function MachineScanner.GetSummary(): (number, number)
	local folder = MachineScanner.GetMachinesFolder()
	if not folder then
		return 0, 0
	end

	local completed = 0
	local total = 0
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") then
			total += 1
			if MachineScanner.IsMachineRepaired(child) then
				completed += 1
			end
		end
	end
	return completed, total
end

-- จัดลำดับเป้าหมาย: เลือกเครื่องที่ยังไม่เสร็จและอยู่ใกล้ตัวละครที่สุด
function MachineScanner.SelectBestTarget(originPos: Vector3): Model?
	local folder = MachineScanner.GetMachinesFolder()
	if not folder then
		return nil
	end

	local bestMachine: Model? = nil
	local shortestDistance = math.huge

	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Model") and not MachineScanner.IsMachineRepaired(child) then
			local pos = MachineScanner.GetMachinePosition(child)
			local prompt = MachineScanner.GetMachinePrompt(child)
			if pos and prompt and prompt.Enabled then
				local dist = (pos - originPos).Magnitude
				if dist < shortestDistance then
					shortestDistance = dist
					bestMachine = child
				end
			end
		end
	end

	return bestMachine
end

--==============================================================================
-- MODULE 2: DARK TACTICAL GUI & NOTIFICATIONS
--==============================================================================
local TacticalGUI = {}
local UIRefs = {} :: {
	ScreenGui: ScreenGui,
	MainFrame: Frame,
	BodyFrame: Frame,
	ToggleButton: TextButton,
	StatusBadge: TextLabel,
	TargetLabel: TextLabel,
	CompletedLabel: TextLabel,
	ProgressBarFill: Frame,
	ProgressPercentLabel: TextLabel,
	MinimizeButton: TextButton,
	NotifContainer: Frame,
}

local function addCorner(instance: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function addStroke(instance: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
end

function TacticalGUI.Notify(title: string, message: string, accentColor: Color3?)
	if not UIRefs.NotifContainer then
		return
	end

	local color = accentColor or CONFIG.Theme.AccentInfo

	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(1, 0, 0, 52)
	toast.BackgroundColor3 = CONFIG.Theme.Header
	toast.BackgroundTransparency = 0.08
	toast.ClipsDescendants = true
	toast.Parent = UIRefs.NotifContainer
	addCorner(toast, 6)
	addStroke(toast, CONFIG.Theme.Border, 1)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 4, 1, 0)
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	bar.Parent = toast

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -16, 0, 20)
	titleLabel.Position = UDim2.new(0, 12, 0, 5)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.Code
	titleLabel.TextSize = 13
	titleLabel.TextColor3 = color
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Text = string.upper(title)
	titleLabel.Parent = toast

	local msgLabel = Instance.new("TextLabel")
	msgLabel.Size = UDim2.new(1, -16, 0, 22)
	msgLabel.Position = UDim2.new(0, 12, 0, 24)
	msgLabel.BackgroundTransparency = 1
	msgLabel.Font = Enum.Font.Gotham
	msgLabel.TextSize = 12
	msgLabel.TextColor3 = CONFIG.Theme.TextPrimary
	msgLabel.TextXAlignment = Enum.TextXAlignment.Left
	msgLabel.TextTruncate = Enum.TextTruncate.AtEnd
	msgLabel.Text = message
	msgLabel.Parent = toast

	task.delay(3, function()
		if toast and toast.Parent then
			local tween = TweenService:Create(toast, TweenInfo.new(0.25), {
				Size = UDim2.new(1, 0, 0, 0),
				BackgroundTransparency = 1,
			})
			tween:Play()
			tween.Completed:Wait()
			toast:Destroy()
		end
	end)
end

function TacticalGUI.Build(onToggleCallback: () -> ())
	local existing = PlayerGui:FindFirstChild("AutoRepairTacticalUI")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "AutoRepairTacticalUI"
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = PlayerGui

	-- Main Window
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(0, 300, 0, 235)
	mainFrame.Position = UDim2.new(0, 24, 0, 24)
	mainFrame.BackgroundColor3 = CONFIG.Theme.Background
	mainFrame.ClipsDescendants = true
	mainFrame.Parent = screenGui
	addCorner(mainFrame, 8)
	addStroke(mainFrame, CONFIG.Theme.Border, 1.5)

	-- Header (Draggable Area)
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 36)
	header.BackgroundColor3 = CONFIG.Theme.Header
	header.BorderSizePixel = 0
	header.Parent = mainFrame

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Size = UDim2.new(1, -110, 1, 0)
	headerTitle.Position = UDim2.new(0, 12, 0, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = Enum.Font.Code
	headerTitle.TextSize = 14
	headerTitle.TextColor3 = CONFIG.Theme.TextPrimary
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.Text = "// AUTO REPAIR"
	headerTitle.Parent = header

	local statusBadge = Instance.new("TextLabel")
	statusBadge.Size = UDim2.new(0, 44, 0, 20)
	statusBadge.Position = UDim2.new(1, -82, 0.5, -10)
	statusBadge.BackgroundColor3 = CONFIG.Theme.AccentOFF
	statusBadge.Font = Enum.Font.Code
	statusBadge.TextSize = 12
	statusBadge.TextColor3 = Color3.new(1, 1, 1)
	statusBadge.Text = "OFF"
	statusBadge.Parent = header
	addCorner(statusBadge, 4)

	local minimizeBtn = Instance.new("TextButton")
	minimizeBtn.Size = UDim2.new(0, 24, 0, 24)
	minimizeBtn.Position = UDim2.new(1, -30, 0.5, -12)
	minimizeBtn.BackgroundColor3 = CONFIG.Theme.Panel
	minimizeBtn.Font = Enum.Font.Code
	minimizeBtn.TextSize = 16
	minimizeBtn.TextColor3 = CONFIG.Theme.TextPrimary
	minimizeBtn.Text = "-"
	minimizeBtn.Parent = header
	addCorner(minimizeBtn, 4)

	-- Body
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Size = UDim2.new(1, -20, 1, -46)
	body.Position = UDim2.new(0, 10, 0, 42)
	body.BackgroundTransparency = 1
	body.Parent = mainFrame

	-- Info Panel
	local infoPanel = Instance.new("Frame")
	infoPanel.Size = UDim2.new(1, 0, 0, 118)
	infoPanel.BackgroundColor3 = CONFIG.Theme.Panel
	infoPanel.Parent = body
	addCorner(infoPanel, 6)
	addStroke(infoPanel, CONFIG.Theme.Border, 1)

	local completedLabel = Instance.new("TextLabel")
	completedLabel.Size = UDim2.new(1, -16, 0, 22)
	completedLabel.Position = UDim2.new(0, 8, 0, 8)
	completedLabel.BackgroundTransparency = 1
	completedLabel.Font = Enum.Font.Code
	completedLabel.TextSize = 13
	completedLabel.TextColor3 = CONFIG.Theme.TextPrimary
	completedLabel.TextXAlignment = Enum.TextXAlignment.Left
	completedLabel.Text = "REPAIRED: 0 / 0"
	completedLabel.Parent = infoPanel

	local targetLabel = Instance.new("TextLabel")
	targetLabel.Size = UDim2.new(1, -16, 0, 22)
	targetLabel.Position = UDim2.new(0, 8, 0, 32)
	targetLabel.BackgroundTransparency = 1
	targetLabel.Font = Enum.Font.Code
	targetLabel.TextSize = 12
	targetLabel.TextColor3 = CONFIG.Theme.TextMuted
	targetLabel.TextXAlignment = Enum.TextXAlignment.Left
	targetLabel.TextTruncate = Enum.TextTruncate.AtEnd
	targetLabel.Text = "TARGET: NONE [STANDBY]"
	targetLabel.Parent = infoPanel

	local progressPercentLabel = Instance.new("TextLabel")
	progressPercentLabel.Size = UDim2.new(1, -16, 0, 18)
	progressPercentLabel.Position = UDim2.new(0, 8, 0, 62)
	progressPercentLabel.BackgroundTransparency = 1
	progressPercentLabel.Font = Enum.Font.Code
	progressPercentLabel.TextSize = 12
	progressPercentLabel.TextColor3 = CONFIG.Theme.TextPrimary
	progressPercentLabel.TextXAlignment = Enum.TextXAlignment.Left
	progressPercentLabel.Text = "PROGRESS: 0%"
	progressPercentLabel.Parent = infoPanel

	local progressBg = Instance.new("Frame")
	progressBg.Size = UDim2.new(1, -16, 0, 14)
	progressBg.Position = UDim2.new(0, 8, 0, 86)
	progressBg.BackgroundColor3 = CONFIG.Theme.Background
	progressBg.ClipsDescendants = true
	progressBg.Parent = infoPanel
	addCorner(progressBg, 4)
	addStroke(progressBg, CONFIG.Theme.Border, 1)

	local progressFill = Instance.new("Frame")
	progressFill.Size = UDim2.new(0, 0, 1, 0)
	progressFill.BackgroundColor3 = CONFIG.Theme.AccentON
	progressFill.BorderSizePixel = 0
	progressFill.Parent = progressBg
	addCorner(progressFill, 4)

	-- Toggle Button
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Size = UDim2.new(1, 0, 0, 42)
	toggleBtn.Position = UDim2.new(0, 0, 0, 132)
	toggleBtn.BackgroundColor3 = CONFIG.Theme.Header
	toggleBtn.Font = Enum.Font.Code
	toggleBtn.TextSize = 14
	toggleBtn.TextColor3 = CONFIG.Theme.TextPrimary
	toggleBtn.Text = "ENABLE AUTO REPAIR"
	toggleBtn.Parent = body
	addCorner(toggleBtn, 6)
	addStroke(toggleBtn, CONFIG.Theme.Border, 1.5)

	-- Notification Container (Bottom Right)
	local notifContainer = Instance.new("Frame")
	notifContainer.Name = "Notifications"
	notifContainer.Size = UDim2.new(0, 260, 0, 240)
	notifContainer.Position = UDim2.new(1, -280, 1, -260)
	notifContainer.BackgroundTransparency = 1
	notifContainer.Parent = screenGui

	local notifLayout = Instance.new("UIListLayout")
	notifLayout.SortOrder = Enum.SortOrder.LayoutOrder
	notifLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	notifLayout.Padding = UDim.new(0, 8)
	notifLayout.Parent = notifContainer

	-- Dragging Logic
	local dragging = false
	local dragStart = Vector2.zero
	local startPos = mainFrame.Position

	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainFrame.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			mainFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)

	-- Minimize Logic
	minimizeBtn.MouseButton1Click:Connect(function()
		State.IsMinimized = not State.IsMinimized
		local targetHeight = if State.IsMinimized then 36 else 235
		minimizeBtn.Text = if State.IsMinimized then "+" else "-"
		TweenService:Create(mainFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
			Size = UDim2.new(0, 300, 0, targetHeight),
		}):Play()
	end)

	-- Toggle Button Click
	toggleBtn.MouseButton1Click:Connect(onToggleCallback)

	UIRefs = {
		ScreenGui = screenGui,
		MainFrame = mainFrame,
		BodyFrame = body,
		ToggleButton = toggleBtn,
		StatusBadge = statusBadge,
		TargetLabel = targetLabel,
		CompletedLabel = completedLabel,
		ProgressBarFill = progressFill,
		ProgressPercentLabel = progressPercentLabel,
		MinimizeButton = minimizeBtn,
		NotifContainer = notifContainer,
	}
end

function TacticalGUI.Refresh()
	if not UIRefs.ScreenGui then
		return
	end

	local completed, total = MachineScanner.GetSummary()
	UIRefs.CompletedLabel.Text = string.format("REPAIRED: %d / %d", completed, total)

	if State.IsEnabled then
		UIRefs.StatusBadge.Text = "ON"
		UIRefs.StatusBadge.BackgroundColor3 = CONFIG.Theme.AccentON
		UIRefs.ToggleButton.Text = "DISABLE AUTO REPAIR"
	else
		UIRefs.StatusBadge.Text = "OFF"
		UIRefs.StatusBadge.BackgroundColor3 = CONFIG.Theme.AccentOFF
		UIRefs.ToggleButton.Text = "ENABLE AUTO REPAIR"
	end

	local targetName = if State.CurrentTarget then State.CurrentTarget.Name else "NONE"
	UIRefs.TargetLabel.Text = string.format("TARGET: %s [%s]", targetName, State.StatusText)

	local progress = if State.CurrentTarget then MachineScanner.GetMachineProgress(State.CurrentTarget) else 0
	local ratio = math.clamp(progress / CONFIG.MaxProgress, 0, 1)
	UIRefs.ProgressPercentLabel.Text = string.format("PROGRESS: %d%%", math.floor(progress))
	TweenService:Create(UIRefs.ProgressBarFill, TweenInfo.new(0.15), {
		Size = UDim2.new(ratio, 0, 1, 0),
	}):Play()
end

--==============================================================================
-- MODULE 3: MOVEMENT & REPAIR CONTROLLER
--==============================================================================
local RepairController = {}

local function getCharacterParts(): (Model?, Humanoid?, BasePart?)
	local character = LocalPlayer.Character
	if not character then
		return nil, nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and humanoid.Health > 0 and rootPart then
		return character, humanoid, rootPart
	end
	return nil, nil, nil
end

function RepairController.ReleasePrompt()
	if State.ActivePrompt then
		pcall(function()
			State.ActivePrompt:InputHoldEnd()
		end)
		State.ActivePrompt = nil
	end
end

function RepairController.MoveToward(humanoid: Humanoid, rootPart: BasePart, targetPos: Vector3)
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
	})

	local ok = pcall(function()
		path:ComputeAsync(rootPart.Position, targetPos)
	end)

	if ok and path.Status == Enum.PathStatus.Success then
		local waypoints = path:GetWaypoints()
		for i = 2, #waypoints do
			if not State.IsEnabled then
				return
			end
			local wp = waypoints[i]
			if wp.Action == Enum.PathWaypointAction.Jump then
				humanoid.Jump = true
			end
			humanoid:MoveTo(wp.Position)
			humanoid.MoveToFinished:Wait()

			-- หยุดเดินทันทีหากเข้าใกล้เป้าหมายมากพอแล้ว
			if (rootPart.Position - targetPos).Magnitude <= 6 then
				return
			end
		end
	else
		-- Fallback เดินตรงหาก Pathfinding คำนวณไม่ได้
		humanoid:MoveTo(targetPos)
	end
end

function RepairController.Step()
	local _, humanoid, rootPart = getCharacterParts()
	if not humanoid or not rootPart then
		State.StatusText = "WAITING FOR CHARACTER"
		RepairController.ReleasePrompt()
		return
	end

	-- ตรวจสอบเป้าหมายปัจจุบันว่าเสร็จหรือยัง
	if State.CurrentTarget then
		if not State.CurrentTarget.Parent or MachineScanner.IsMachineRepaired(State.CurrentTarget) then
			local finishedName = State.CurrentTarget.Name
			RepairController.ReleasePrompt()
			State.CurrentTarget = nil
			TacticalGUI.Notify("MACHINE COMPLETE", finishedName .. " ซ่อมเสร็จสมบูรณ์แล้ว", CONFIG.Theme.AccentON)
		end
	end

	-- เลือกเป้าหมายใหม่ถ้ายังไม่มี
	if not State.CurrentTarget then
		local nextTarget = MachineScanner.SelectBestTarget(rootPart.Position)
		if not nextTarget then
			State.StatusText = "ALL REPAIRED"
			RepairController.ReleasePrompt()
			return
		end
		State.CurrentTarget = nextTarget
		TacticalGUI.Notify("TARGET LOCKED", "กำลังมุ่งหน้าไปยัง " .. nextTarget.Name, CONFIG.Theme.AccentInfo)
	end

	local target = State.CurrentTarget
	if not target then
		return
	end

	local targetPos = MachineScanner.GetMachinePosition(target)
	local prompt = MachineScanner.GetMachinePrompt(target)
	if not targetPos or not prompt then
		State.CurrentTarget = nil
		return
	end

	local maxDist = math.max(prompt.MaxActivationDistance - CONFIG.InteractionBuffer, 4)
	local distance = (rootPart.Position - targetPos).Magnitude

	if distance > maxDist then
		State.StatusText = "MOVING"
		RepairController.ReleasePrompt()
		RepairController.MoveToward(humanoid, rootPart, targetPos)
	else
		State.StatusText = "REPAIRING"
		humanoid:MoveTo(rootPart.Position) -- หยุดเดินเมื่อถึงระยะซ่อม
		if State.ActivePrompt ~= prompt then
			RepairController.ReleasePrompt()
			State.ActivePrompt = prompt
			prompt:InputHoldBegin()
		end
	end
end

--==============================================================================
-- MAIN CONTROLLER
--==============================================================================
local function toggleAutoRepair()
	State.IsEnabled = not State.IsEnabled

	if State.IsEnabled then
		State.StatusText = "SCANNING"
		TacticalGUI.Notify("AUTO REPAIR ON", "เริ่มระบบค้นหาและซ่อมเครื่องจักรอัตโนมัติ", CONFIG.Theme.AccentON)

		State.LoopThread = task.spawn(function()
			while State.IsEnabled do
				RepairController.Step()
				task.wait(CONFIG.LoopTickRate)
			end
		end)
	else
		State.StatusText = "STANDBY"
		RepairController.ReleasePrompt()
		State.CurrentTarget = nil
		if State.LoopThread then
			task.cancel(State.LoopThread)
			State.LoopThread = nil
		end
		TacticalGUI.Notify("AUTO REPAIR OFF", "หยุดการทำงานของระบบซ่อมอัตโนมัติแล้ว", CONFIG.Theme.AccentOFF)
	end

	TacticalGUI.Refresh()
end

-- เริ่มต้นระบบ
TacticalGUI.Build(toggleAutoRepair)

-- อัปเดต UI แบบ Real-time
RunService.Heartbeat:Connect(function()
	TacticalGUI.Refresh()
end)

-- รีเซ็ต Prompt หากตัวละครตายหรือเกิดใหม่
LocalPlayer.CharacterAdded:Connect(function()
	RepairController.ReleasePrompt()
end)
