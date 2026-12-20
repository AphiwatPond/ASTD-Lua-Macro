--!strict
-- RobotController (Client)
-- วางไฟล์นี้เป็น LocalScript ใน StarterPlayer > StarterPlayerScripts
-- ต้องมี RobotAdminServer (Script) อยู่ใน ServerScriptService ด้วย
-- ฟีเจอร์ฝั่งเซิร์ฟเวอร์: ServerInvis / GodMode / Heal / GlobalHitAll / Bring / Freeze / Launch

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Stats = game:GetService("Stats")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
	error("Robot Controller must run from a LocalScript on the client.")
end

-- ใส่ UserId ของคุณและเพื่อนที่อนุญาตให้ใช้เมนู (ปล่อยว่าง {} = ทุกคนในเซิร์ฟเวอร์)
-- ต้องตรงกับ ALLOWED_USER_IDS ในไฟล์ RobotAdminServer
local ALLOWED_USER_IDS: { number } = {}
if #ALLOWED_USER_IDS > 0 and table.find(ALLOWED_USER_IDS, LocalPlayer.UserId) == nil then
	return
end

local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local AdminRemote: RemoteEvent? = nil
local lastRemoteWarn = 0
task.spawn(function()
	local found = ReplicatedStorage:WaitForChild("RobotAdminRemote", 8)
	if found and found:IsA("RemoteEvent") then
		AdminRemote = found
	end
end)

local oldGui = PlayerGui:FindFirstChild("RobotControlGUI")
if oldGui then
	oldGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RobotControlGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = PlayerGui

local EspFolder = Instance.new("Folder")
EspFolder.Name = "RobotESPStorage"
EspFolder.Parent = ScreenGui

local TracerFolder = Instance.new("Folder")
TracerFolder.Name = "RobotTracerStorage"
TracerFolder.Parent = ScreenGui

-- ชนิดข้อมูลหลัก
type Language = "TH" | "EN"
type ThemeName = "Ocean" | "Crimson" | "Matrix" | "Cyber"
type ActiveTab = "Move" | "Aim" | "ESP" | "Players" | "Admin" | "Tools" | "Bot" | "Monitor" | "Keybinds" | "Settings"
type WaypointKey = "A" | "B" | "C"
type KeybindAction = "ToggleUI" | "Fly" | "Speed" | "Noclip" | "Bot" | "Aim" | "ESP"
type AimTargetPart = "Head" | "HumanoidRootPart"
type Dictionary = { [string]: string }
type ThemePalette = {
	Accent: Color3,
	ActiveBtn: Color3,
	Border: Color3,
}
type EspEntry = {
	highlight: Highlight,
	billboard: BillboardGui,
	nameLabel: TextLabel,
	subLabel: TextLabel,
	hpBg: Frame,
	hpFill: Frame,
	tracer: Frame,
}
type RobotState = {
	Lang: Language,
	Theme: ThemeName,
	UiTransparency: number,
	FlyEnabled: boolean,
	FlySpeed: number,
	SpeedEnabled: boolean,
	WalkSpeed: number,
	DefaultWalkSpeed: number,
	JumpEnabled: boolean,
	JumpPower: number,
	InfJumpEnabled: boolean,
	InvisEnabled: boolean,
	NoclipEnabled: boolean,
	AntiAfkEnabled: boolean,
	AimEnabled: boolean,
	AimFov: number,
	AimShowFov: boolean,
	AimSmoothness: number,
	AimWallCheck: boolean,
	AimTargetPart: AimTargetPart,
	AimIncludeNPCs: boolean,
	AimHoldMode: boolean,
	CrosshairEnabled: boolean,
	HitAllEnabled: boolean,
	HitAllDamage: number,
	EspEnabled: boolean,
	EspHighlight: boolean,
	EspTracers: boolean,
	EspName: boolean,
	EspHealth: boolean,
	EspDistance: boolean,
	EspTeamColor: boolean,
	EspIncludeNPCs: boolean,
	ServerInvisEnabled: boolean,
	GodModeEnabled: boolean,
	SpectateUserId: number?,
	ClickTpEnabled: boolean,
	FullbrightEnabled: boolean,
	PotatoEnabled: boolean,
	PerfHudEnabled: boolean,
	BotEnabled: boolean,
	BotDelay: number,
	Waypoints: { [WaypointKey]: CFrame? },
	ActiveTab: ActiveTab,
}

local Themes: { [ThemeName]: ThemePalette } = {
	Ocean = {
		Accent = Color3.fromRGB(40, 91, 145),
		ActiveBtn = Color3.fromRGB(38, 139, 99),
		Border = Color3.fromRGB(49, 68, 95),
	},
	Crimson = {
		Accent = Color3.fromRGB(160, 45, 62),
		ActiveBtn = Color3.fromRGB(185, 58, 72),
		Border = Color3.fromRGB(110, 48, 58),
	},
	Matrix = {
		Accent = Color3.fromRGB(30, 122, 74),
		ActiveBtn = Color3.fromRGB(36, 155, 88),
		Border = Color3.fromRGB(45, 98, 68),
	},
	Cyber = {
		Accent = Color3.fromRGB(110, 62, 175),
		ActiveBtn = Color3.fromRGB(130, 72, 200),
		Border = Color3.fromRGB(85, 58, 130),
	},
}
local themeOrder: { ThemeName } = { "Ocean", "Crimson", "Matrix", "Cyber" }
local transparencySteps: { number } = { 0, 0.15, 0.35, 0.55 }

local LangText: { [Language]: Dictionary } = {
	EN = {
		Title = "ROBOT CONTROLLER v3.0",
		Mini = "ROBOT HUD",
		TabMove = "Move",
		TabAim = "Lock-On",
		TabEsp = "ESP",
		TabPlayers = "Players",
		TabAdmin = "Admin",
		TabTools = "Tools",
		TabBot = "Bot",
		TabMonitor = "Monitor",
		TabKeybinds = "Keybinds",
		TabSettings = "Settings",
		KeybindHint = "Select a key button, then press a keyboard key. ESC cancels.",
		KeybindReset = "Reset Default Keys",
		BindToggleUI = "Toggle Menu",
		BindFly = "Toggle Fly",
		BindSpeed = "Toggle Speed",
		BindNoclip = "Toggle Noclip",
		BindBot = "Toggle Bot",
		BindAim = "Toggle Lock-On",
		BindEsp = "Toggle ESP",
		PressKey = "PRESS A KEY...",
		BtnTp = "TP",
		BtnSpec = "Spec",
		BtnBring = "Bring",
		BtnFreeze = "Freeze",
		BtnLaunch = "Launch",
		MonitorSummary = "Live feature status",
		MonitorHint = "FPS / Ping HUD refreshes twice per second.",
		Fly = "Fly",
		FlyUp = "UP",
		FlyDown = "DOWN",
		Speed = "Speed",
		Jump = "JumpPower",
		InfJump = "Infinite Jump",
		Invis = "Local Invisible",
		Noclip = "Noclip",
		AntiAfk = "AFK Monitor",
		Aim = "Lock-On",
		HitAll = "Global Hit-All on Fire (Server)",
		HitAllDmgPlaceholder = "Hit-All Damage (e.g. 25)",
		HitAllBtn = "ALL",
		Crosshair = "Custom Crosshair",
		AimPart = "Target Part",
		AimPartHead = "Head",
		AimPartBody = "Body",
		AimMode = "Trigger Mode",
		AimModeHold = "On Fire (LMB / Touch)",
		AimModeAlways = "Always Lock",
		AimWallCheck = "Wall Check",
		AimShowFov = "Show FOV Circle",
		AimNpc = "Include NPCs / Dummies",
		AimApply = "Apply Lock-On & Hit-All",
		AimFovPlaceholder = "FOV Radius (40 - 400)",
		AimSmoothPlaceholder = "Smoothness (0.05 - 1.0)",
		AimHoldBtn = "LOCK",
		Esp = "Player ESP (Real-time)",
		EspHighlight = "Through-Wall Outline",
		EspTracers = "Tracer Lines",
		EspName = "Show Name",
		EspHealth = "Show Health Bar",
		EspDistance = "Show Distance",
		EspTeamColor = "Use Team Color",
		EspNpc = "Show NPCs / Dummies",
		PlayersRefresh = "Refresh Player List",
		StopSpec = "Stop Spectating",
		NoPlayers = "No other players in server.",
		ServerInvis = "Server Invisible (Real)",
		GodMode = "God Mode (Server)",
		HealNow = "Instant Heal (Server)",
		AdminHint = "Requires RobotAdminServer inside ServerScriptService.",
		ClickTp = "Click-to-TP",
		Fullbright = "Fullbright",
		ApplyFov = "Apply FOV",
		SaveWP = "Save",
		GoWP = "TP",
		StartBot = "Start Bot",
		BotDelay = "Bot Loop Delay (sec)",
		ApplyDelay = "Apply Delay",
		ApplySpeed = "Apply Movement Values",
		Potato = "Clay Graphics",
		PerfHud = "FPS & Ping HUD",
		Theme = "UI Theme",
		Transparency = "UI Transparency",
		DisableAll = "Disable All (Reset)",
		Ready = "Ready.",
		ON = "ON",
		OFF = "OFF",
		StatusIdle = "Bot: Idle",
		StatusRun = "Bot: Running...",
		FovPlaceholder = "FOV (70 - 120)",
		FlyPlaceholder = "Fly Speed (e.g. 60)",
		WalkPlaceholder = "WalkSpeed (e.g. 32)",
		JumpPlaceholder = "JumpPower (e.g. 85)",
		NoServerRemote = "RobotAdminServer is not installed in ServerScriptService.",
		KeyBound = "Key bound",
		BotNoCharacter = "No character found for Bot.",
		BotNoWaypoint = "Save at least 1 Waypoint before starting Bot.",
	},
	TH = {
		Title = "ควบคุมโรบอท v3.0",
		Mini = "เมนูโรบอท",
		TabMove = "เคลื่อนที่",
		TabAim = "ล็อกเป้า",
		TabEsp = "มองคน (ESP)",
		TabPlayers = "ผู้เล่น",
		TabAdmin = "แอดมิน",
		TabTools = "เครื่องมือ",
		TabBot = "บอท",
		TabMonitor = "มอนิเตอร์",
		TabKeybinds = "ปุ่มลัด",
		TabSettings = "ตั้งค่า",
		KeybindHint = "กดปุ่มด้านขวา แล้วกดปุ่มคีย์บอร์ดที่ต้องการ (ESC เพื่อยกเลิก)",
		KeybindReset = "คืนค่าปุ่มลัดเริ่มต้น",
		BindToggleUI = "เปิด / ซ่อนเมนู",
		BindFly = "เปิด / ปิดบิน",
		BindSpeed = "เปิด / ปิดวิ่งเร็ว",
		BindNoclip = "เปิด / ปิดทะลุกำแพง",
		BindBot = "เริ่ม / หยุดบอท",
		BindAim = "เปิด / ปิดล็อกเป้า",
		BindEsp = "เปิด / ปิดมองคน (ESP)",
		PressKey = "กดปุ่ม...",
		BtnTp = "วาร์ป",
		BtnSpec = "ส่อง",
		BtnBring = "ดึง",
		BtnFreeze = "แช่แข็ง",
		BtnLaunch = "ดีดฟ้า",
		MonitorSummary = "สถานะการทำงานปัจจุบัน",
		MonitorHint = "ค่า FPS / Ping อัปเดตทุกครึ่งวินาที",
		Fly = "บิน",
		FlyUp = "ขึ้น",
		FlyDown = "ลง",
		Speed = "วิ่งเร็ว",
		Jump = "กระโดดสูง",
		InfJump = "กระโดดกลางอากาศ",
		Invis = "ล่องหนเฉพาะหน้าจอ",
		Noclip = "ทะลุกำแพง",
		AntiAfk = "ตรวจจับ AFK",
		Aim = "ล็อกเป้า",
		HitAll = "ยิงโดนทุกคนทั้งแมพ (Server)",
		HitAllDmgPlaceholder = "ดาเมจยิงทั้งแมพ (เช่น 25)",
		HitAllBtn = "ยิงหมด",
		Crosshair = "เป้ากากบาทกลางจอ",
		AimPart = "จุดที่ล็อก",
		AimPartHead = "หัว (Head)",
		AimPartBody = "ลำตัว (Body)",
		AimMode = "โหมดการทำงาน",
		AimModeHold = "ตอนกดยิง (คลิกซ้าย / ปุ่ม)",
		AimModeAlways = "ล็อกอัตโนมัติ",
		AimWallCheck = "เช็กกำแพงบัง",
		AimShowFov = "แสดงวง FOV",
		AimNpc = "ล็อก NPC / หุ่นทดสอบด้วย",
		AimApply = "บันทึกค่าล็อกเป้า / ดาเมจ",
		AimFovPlaceholder = "รัศมีวง FOV (40 - 400)",
		AimSmoothPlaceholder = "ความไวกล้อง (0.05 - 1.0)",
		AimHoldBtn = "ล็อก",
		Esp = "มองคนเรียลไทม์ (ESP)",
		EspHighlight = "เรืองแสงทะลุกำแพง",
		EspTracers = "เส้นชี้เป้า (Tracer)",
		EspName = "แสดงชื่อ",
		EspHealth = "แสดงหลอดเลือด (HP)",
		EspDistance = "แสดงระยะห่าง",
		EspTeamColor = "สีตามทีม",
		EspNpc = "แสดง NPC / หุ่นทดสอบด้วย",
		PlayersRefresh = "รีเฟรชรายชื่อผู้เล่น",
		StopSpec = "หยุดส่องกล้อง (กลับตัวเรา)",
		NoPlayers = "ยังไม่มีผู้เล่นคนอื่นในห้อง",
		ServerInvis = "ล่องหนจริง (เพื่อนไม่เห็น)",
		GodMode = "โหมดอมตะ (Server)",
		HealNow = "ฮีลเลือดเต็มทันที",
		AdminHint = "ต้องวางไฟล์ RobotAdminServer ใน ServerScriptService ด้วย",
		ClickTp = "คลิกพื้นเพื่อวาร์ป (Click-TP)",
		Fullbright = "สว่างทั่วแมพ",
		ApplyFov = "ปรับมุมกล้อง (FOV)",
		SaveWP = "บันทึก",
		GoWP = "วาร์ป",
		StartBot = "เริ่มบอท",
		BotDelay = "หน่วงเวลาลูป (วิ)",
		ApplyDelay = "บันทึกเวลาหน่วง",
		ApplySpeed = "บันทึกค่าความเร็ว / กระโดด",
		Potato = "กราฟิกดินน้ำมัน",
		PerfHud = "แสดง FPS / เน็ต",
		Theme = "ธีมสีเมนู",
		Transparency = "ความโปร่งใสเมนู",
		DisableAll = "ปิดทั้งหมด (รีเซ็ต)",
		Ready = "พร้อมใช้งาน",
		ON = "เปิด",
		OFF = "ปิด",
		StatusIdle = "สถานะบอท: หยุด",
		StatusRun = "สถานะบอท: กำลังทำงาน...",
		FovPlaceholder = "มุมมอง FOV (70 - 120)",
		FlyPlaceholder = "ความเร็วบิน (เช่น 60)",
		WalkPlaceholder = "ความเร็ววิ่ง (เช่น 32)",
		JumpPlaceholder = "แรงกระโดด (เช่น 85)",
		NoServerRemote = "ยังไม่ได้วาง RobotAdminServer ใน ServerScriptService",
		KeyBound = "ตั้งปุ่มลัดแล้ว",
		BotNoCharacter = "ไม่พบตัวละครสำหรับบอท",
		BotNoWaypoint = "กรุณาบันทึก Waypoint อย่างน้อย 1 จุดก่อน",
	},
}

local State: RobotState = {
	Lang = "TH",
	Theme = "Ocean",
	UiTransparency = 0,
	FlyEnabled = false,
	FlySpeed = 60,
	SpeedEnabled = false,
	WalkSpeed = 32,
	DefaultWalkSpeed = 16,
	JumpEnabled = false,
	JumpPower = 85,
	InfJumpEnabled = false,
	InvisEnabled = false,
	NoclipEnabled = false,
	AntiAfkEnabled = false,
	AimEnabled = false,
	AimFov = 140,
	AimShowFov = true,
	AimSmoothness = 0.25,
	AimWallCheck = true,
	AimTargetPart = "Head",
	AimIncludeNPCs = true,
	AimHoldMode = true,
	CrosshairEnabled = false,
	HitAllEnabled = false,
	HitAllDamage = 25,
	EspEnabled = false,
	EspHighlight = true,
	EspTracers = true,
	EspName = true,
	EspHealth = true,
	EspDistance = true,
	EspTeamColor = true,
	EspIncludeNPCs = true,
	ServerInvisEnabled = false,
	GodModeEnabled = false,
	SpectateUserId = nil,
	ClickTpEnabled = false,
	FullbrightEnabled = false,
	PotatoEnabled = false,
	PerfHudEnabled = true,
	BotEnabled = false,
	BotDelay = 0.5,
	Waypoints = {},
	ActiveTab = "Move",
}

local DefaultKeybinds: { [KeybindAction]: Enum.KeyCode } = {
	ToggleUI = Enum.KeyCode.RightShift,
	Fly = Enum.KeyCode.F,
	Speed = Enum.KeyCode.G,
	Noclip = Enum.KeyCode.N,
	Bot = Enum.KeyCode.B,
	Aim = Enum.KeyCode.V,
	ESP = Enum.KeyCode.H,
}
local Keybinds: { [KeybindAction]: Enum.KeyCode } = table.clone(DefaultKeybinds)
local waitingForBind: KeybindAction? = nil
local suppressNotifications = false
-- กันมือถือ/เครื่องที่มีคีย์บอร์ดจริงไม่ให้ปุ่มทัชขึ้นทับ
local isTouchDevice = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function tr(key: string): string
	local dictionary: Dictionary = LangText[State.Lang]
	return dictionary[key] or key
end

local function getPalette(): ThemePalette
	return Themes[State.Theme]
end

local trackedConnections: { RBXScriptConnection } = {}
local function trackConn(conn: RBXScriptConnection): RBXScriptConnection
	table.insert(trackedConnections, conn)
	return conn
end

local function disconnectConnection(connection: RBXScriptConnection?): nil
	if not connection then return nil end
	if connection.Connected then
		connection:Disconnect()
	end
	for index = #trackedConnections, 1, -1 do
		if trackedConnections[index] == connection then
			table.remove(trackedConnections, index)
			break
		end
	end
	return nil
end

local cleanedUp = false
local botSessionId = 0

-- Toast Notification
local NotificationHolder = Instance.new("Frame")
NotificationHolder.Name = "NotificationHolder"
NotificationHolder.AnchorPoint = Vector2.new(1, 0)
NotificationHolder.Position = UDim2.new(1, -14, 0, 14)
NotificationHolder.Size = UDim2.new(0, 290, 0, 260)
NotificationHolder.BackgroundTransparency = 1
NotificationHolder.Parent = ScreenGui
NotificationHolder.ZIndex = 30

local NotificationScale = Instance.new("UIScale", NotificationHolder)
local NotificationLayout = Instance.new("UIListLayout", NotificationHolder)
NotificationLayout.Padding = UDim.new(0, 8)
NotificationLayout.SortOrder = Enum.SortOrder.LayoutOrder

local notificationCount = 0
local function showNotification(message: string, kind: string?)
	if cleanedUp or not ScreenGui.Parent then return end
	notificationCount += 1
	local accent = Color3.fromRGB(74, 155, 230)
	if kind == "success" then
		accent = Color3.fromRGB(65, 190, 130)
	elseif kind == "warning" then
		accent = Color3.fromRGB(230, 165, 65)
	end

	local wrap = Instance.new("Frame")
	wrap.LayoutOrder = notificationCount
	wrap.Size = UDim2.new(1, 0, 0, 48)
	wrap.BackgroundTransparency = 1
	wrap.ZIndex = 30
	wrap.Parent = NotificationHolder

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 1, 0)
	card.Position = UDim2.new(0, 24, 0, 0)
	card.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.ZIndex = 31
	card.Parent = wrap
	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 9)

	local stroke = Instance.new("UIStroke", card)
	stroke.Color = accent
	stroke.Thickness = 1.2
	stroke.Transparency = 1

	local accentBar = Instance.new("Frame")
	accentBar.Size = UDim2.new(0, 4, 1, -14)
	accentBar.Position = UDim2.new(0, 7, 0, 7)
	accentBar.BackgroundColor3 = accent
	accentBar.BorderSizePixel = 0
	accentBar.ZIndex = 32
	accentBar.Parent = card
	Instance.new("UICorner", accentBar).CornerRadius = UDim.new(1, 0)

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.new(0, 20, 0, 4)
	label.Size = UDim2.new(1, -28, 1, -8)
	label.Font = Enum.Font.Gotham
	label.Text = message
	label.TextColor3 = Color3.fromRGB(230, 237, 248)
	label.TextSize = 12
	label.TextTransparency = 1
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 32
	label.Parent = card

	TweenService:Create(card, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 0.08,
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 0.2 }):Play()

	task.delay(2.8, function()
		if not wrap.Parent then return end
		TweenService:Create(card, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0, 24, 0, 0),
			BackgroundTransparency = 1,
		}):Play()
		TweenService:Create(label, TweenInfo.new(0.2), { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 1 }):Play()
		task.delay(0.22, function()
			if wrap.Parent then wrap:Destroy() end
		end)
	end)
end

-- ตัวแปรสถานะการทำงาน
local flyBodyVelocity: BodyVelocity? = nil
local flyBodyGyro: BodyGyro? = nil
local flyConn: RBXScriptConnection? = nil
local flyTouchUp = false
local flyTouchDown = false

local aimFireHeld = false
local aimTouchHold = false
local hitAllTouchHold = false
local lastClientHitAll = 0
local aimStepBound = false

local cachedNpcs: { Model } = {}
local lastNpcScanTime = 0
local espEntries: { [Model]: EspEntry } = {}
local espConn: RBXScriptConnection? = nil

local noclipConn: RBXScriptConnection? = nil
local clayWorkspaceConn: RBXScriptConnection? = nil
local clayLightingConn: RBXScriptConnection? = nil
local invisDescendantConn: RBXScriptConnection? = nil
local antiAfkConn: RBXScriptConnection? = nil
local perfConn: RBXScriptConnection? = nil
local viewportConn: RBXScriptConnection? = nil
local charToolAddedConn: RBXScriptConnection? = nil
local spectateConn: RBXScriptConnection? = nil
local toolConns: { [Tool]: RBXScriptConnection } = {}

local savedWalkSpeed: number? = nil
local savedUseJumpPower: boolean? = nil
local savedJumpPower: number? = nil
local savedCanCollide: { [BasePart]: boolean } = {}
local savedTransparency: { [BasePart]: number } = {}
local savedDecals: { [Instance]: number } = {}
local savedVisualEnabled: { [Instance]: boolean } = {}
local defaultFov = (Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView) or 70

local savedParts: {
	[BasePart]: { Material: Enum.Material, Reflectance: number, CastShadow: boolean }
} = {}
local savedTextures: { [Texture]: number } = {}
local savedClayDecals: { [Decal]: number } = {}
local savedEffects: { [Instance]: boolean } = {}
local savedAtmospheres: { [Atmosphere]: number } = {}

local savedLighting = {
	GlobalShadows = Lighting.GlobalShadows,
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	FogEnd = Lighting.FogEnd,
	EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
}

-- ลากย้าย UI รองรับ Multi-touch (และชดเชย UIScale ให้ลากตามนิ้ว/เมาส์พอดี)
local function makeDraggable(handle: GuiObject, target: GuiObject, getScale: (() -> number)?): () -> boolean
	local dragging = false
	local moved = false
	local activeTouch: InputObject? = nil
	local dragStart: Vector3 = Vector3.zero
	local startPos: UDim2 = target.Position
	handle.Active = true

	trackConn(handle.InputBegan:Connect(function(input)
		if dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			activeTouch = if input.UserInputType == Enum.UserInputType.Touch then input else nil
			dragStart = input.Position
			startPos = target.Position
		end
	end))

	trackConn(UserInputService.InputEnded:Connect(function(input)
		if not dragging then return end
		if activeTouch ~= nil then
			if input ~= activeTouch then return end
		elseif input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		dragging = false
		activeTouch = nil
	end))

	trackConn(UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if activeTouch ~= nil then
			if input ~= activeTouch then return end
		elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local delta = input.Position - dragStart
		if delta.Magnitude > 7 then
			moved = true
		end
		local scale = 1
		if getScale then
			local ok, value = pcall(getScale)
			if ok and type(value) == "number" and value > 0.01 then
				scale = value
			end
		end
		target.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X / scale,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y / scale
		)
	end))

	return function(): boolean
		return moved
	end
end

-- วง FOV กลางจอ
local FovCircle = Instance.new("Frame")
FovCircle.Name = "LockOnFovCircle"
FovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FovCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
FovCircle.Size = UDim2.new(0, State.AimFov * 2, 0, State.AimFov * 2)
FovCircle.BackgroundTransparency = 1
FovCircle.Visible = false
FovCircle.ZIndex = 5
FovCircle.Parent = ScreenGui
Instance.new("UICorner", FovCircle).CornerRadius = UDim.new(1, 0)

local FovCircleStroke = Instance.new("UIStroke", FovCircle)
FovCircleStroke.Color = Color3.fromRGB(95, 195, 255)
FovCircleStroke.Thickness = 1.5
FovCircleStroke.Transparency = 0.25

-- Custom Crosshair (เป้ากากบาทกลางจอ)
local CrosshairHolder = Instance.new("Frame")
CrosshairHolder.Name = "CustomCrosshair"
CrosshairHolder.AnchorPoint = Vector2.new(0.5, 0.5)
CrosshairHolder.Position = UDim2.new(0.5, 0, 0.5, 0)
CrosshairHolder.Size = UDim2.new(0, 28, 0, 28)
CrosshairHolder.BackgroundTransparency = 1
CrosshairHolder.Visible = false
CrosshairHolder.ZIndex = 6
CrosshairHolder.Parent = ScreenGui

local crosshairParts: { Frame } = {}
local function addCrossBar(pos: UDim2, size: UDim2)
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = pos
	bar.Size = size
	bar.BackgroundColor3 = Color3.fromRGB(115, 235, 255)
	bar.BorderSizePixel = 0
	bar.ZIndex = 6
	bar.Parent = CrosshairHolder
	table.insert(crosshairParts, bar)
end
addCrossBar(UDim2.new(0.5, 0, 0.5, -8), UDim2.new(0, 2, 0, 7))
addCrossBar(UDim2.new(0.5, 0, 0.5, 8), UDim2.new(0, 2, 0, 7))
addCrossBar(UDim2.new(0.5, -8, 0.5, 0), UDim2.new(0, 7, 0, 2))
addCrossBar(UDim2.new(0.5, 8, 0.5, 0), UDim2.new(0, 7, 0, 2))
addCrossBar(UDim2.new(0.5, 0, 0.5, 0), UDim2.new(0, 2, 0, 2))

local function setCrosshairColor(color: Color3)
	for _, bar in ipairs(crosshairParts) do
		bar.BackgroundColor3 = color
	end
end

-- FPS & Ping HUD (ขยับลงมาไม่ให้ทับท็อปบาร์ Roblox)
local PerfLabel = Instance.new("TextLabel")
PerfLabel.Name = "PerfLabel"
PerfLabel.Size = UDim2.new(0, 182, 0, 28)
PerfLabel.Position = UDim2.new(0, 14, 0, 56)
PerfLabel.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
PerfLabel.BackgroundTransparency = 0.12
PerfLabel.Text = "FPS: -- | PING: -- ms"
PerfLabel.TextColor3 = Color3.fromRGB(120, 235, 175)
PerfLabel.Font = Enum.Font.Code
PerfLabel.TextSize = 12
PerfLabel.Active = true
PerfLabel.ZIndex = 10
PerfLabel.Parent = ScreenGui
Instance.new("UICorner", PerfLabel).CornerRadius = UDim.new(0, 7)
local PerfStroke = Instance.new("UIStroke", PerfLabel)
PerfStroke.Color = Color3.fromRGB(55, 75, 95)
PerfStroke.Thickness = 1
local PerfScale = Instance.new("UIScale", PerfLabel)
makeDraggable(PerfLabel, PerfLabel, function() return PerfScale.Scale end)

-- ปุ่มทัชสำหรับมือถือ (Fly Up/Down, Lock-On, Hit-All)
local MobileFlyControls = Instance.new("Frame")
MobileFlyControls.AnchorPoint = Vector2.new(1, 0.5)
MobileFlyControls.Position = UDim2.new(1, -16, 0.52, 0)
MobileFlyControls.Size = UDim2.new(0, 62, 0, 134)
MobileFlyControls.BackgroundTransparency = 1
MobileFlyControls.Visible = false
MobileFlyControls.ZIndex = 20
MobileFlyControls.Parent = ScreenGui

local function makeMobileHoldBtn(parent: Instance, pos: UDim2, size: UDim2, text: string): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = Color3.fromRGB(23, 38, 58)
	btn.BackgroundTransparency = 0.15
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(210, 235, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.AutoButtonColor = false
	btn.ZIndex = 21
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 12)
	local st = Instance.new("UIStroke", btn)
	st.Color = Color3.fromRGB(70, 135, 200)
	st.Thickness = 1.2
	return btn
end

local FlyUpBtn = makeMobileHoldBtn(MobileFlyControls, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 60), "▲\n" .. tr("FlyUp"))
local FlyDownBtn = makeMobileHoldBtn(MobileFlyControls, UDim2.new(0, 0, 0, 72), UDim2.new(1, 0, 0, 60), "▼\n" .. tr("FlyDown"))

-- วาง Aim / HitAll ไว้ซ้ายของปุ่มบิน ลูกศรจะได้ไม่ทับกัน
local MobileAimBtn = makeMobileHoldBtn(ScreenGui, UDim2.new(1, -92, 0.52, -36), UDim2.new(0, 64, 0, 64), "◎\n" .. tr("AimHoldBtn"))
MobileAimBtn.AnchorPoint = Vector2.new(1, 0.5)
MobileAimBtn.Visible = false

local MobileHitAllBtn = makeMobileHoldBtn(ScreenGui, UDim2.new(1, -92, 0.52, 36), UDim2.new(0, 64, 0, 56), "⚡\n" .. tr("HitAllBtn"))
MobileHitAllBtn.AnchorPoint = Vector2.new(1, 0.5)
MobileHitAllBtn.Visible = false

local function bindHoldButton(btn: TextButton, onChange: (boolean) -> ())
	local activeInput: InputObject? = nil
	trackConn(btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1 then
			activeInput = input
			btn.BackgroundColor3 = getPalette().ActiveBtn
			onChange(true)
		end
	end))
	trackConn(UserInputService.InputEnded:Connect(function(input)
		if activeInput and input == activeInput then
			activeInput = nil
			btn.BackgroundColor3 = Color3.fromRGB(23, 38, 58)
			onChange(false)
		end
	end))
end

bindHoldButton(FlyUpBtn, function(pressed) flyTouchUp = pressed end)
bindHoldButton(FlyDownBtn, function(pressed) flyTouchDown = pressed end)
bindHoldButton(MobileAimBtn, function(pressed) aimTouchHold = pressed end)

-- หน้าต่างหลัก
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.AnchorPoint = Vector2.new(0.5, 0.5)
MainFrame.Size = UDim2.new(0, 680, 0, 480)
MainFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 20, 30)
MainFrame.BorderSizePixel = 0
MainFrame.ZIndex = 10
MainFrame.Parent = ScreenGui
Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 14)

local MainScale = Instance.new("UIScale", MainFrame)
local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = getPalette().Border
MainStroke.Thickness = 1.2

-- TopBar
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 42)
TopBar.BackgroundColor3 = Color3.fromRGB(23, 31, 45)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame
Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 14)
makeDraggable(TopBar, MainFrame, function() return MainScale.Scale end)

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -160, 1, 0)
Title.Position = UDim2.new(0, 16, 0, 0)
Title.BackgroundTransparency = 1
Title.Text = tr("Title")
Title.TextColor3 = Color3.fromRGB(235, 242, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local LangBtn = Instance.new("TextButton")
LangBtn.Size = UDim2.new(0, 44, 0, 28)
LangBtn.Position = UDim2.new(1, -112, 0, 7)
LangBtn.BackgroundColor3 = getPalette().Accent
LangBtn.Text = State.Lang
LangBtn.TextColor3 = Color3.new(1, 1, 1)
LangBtn.Font = Enum.Font.GothamBold
LangBtn.TextSize = 11
LangBtn.Parent = TopBar
Instance.new("UICorner", LangBtn).CornerRadius = UDim.new(0, 7)

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, 28, 0, 28)
MinBtn.Position = UDim2.new(1, -64, 0, 7)
MinBtn.BackgroundColor3 = Color3.fromRGB(43, 53, 70)
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(220, 230, 245)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 16
MinBtn.Parent = TopBar
Instance.new("UICorner", MinBtn).CornerRadius = UDim.new(0, 7)

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -32, 0, 7)
CloseBtn.BackgroundColor3 = Color3.fromRGB(75, 40, 48)
CloseBtn.Text = "X"
CloseBtn.TextColor3 = Color3.fromRGB(255, 150, 155)
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 12
CloseBtn.Parent = TopBar
Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 7)

-- ปุ่มลอยตอนย่อหน้าต่าง
local MiniButton = Instance.new("TextButton")
MiniButton.AnchorPoint = Vector2.new(0.5, 0)
MiniButton.Size = UDim2.new(0, 128, 0, 38)
MiniButton.Position = UDim2.new(0.5, 0, 0, 14)
MiniButton.BackgroundColor3 = Color3.fromRGB(23, 38, 58)
MiniButton.Text = tr("Mini")
MiniButton.TextColor3 = Color3.fromRGB(125, 205, 255)
MiniButton.Font = Enum.Font.GothamBold
MiniButton.TextSize = 12
MiniButton.Visible = false
MiniButton.ZIndex = 10
MiniButton.Parent = ScreenGui
Instance.new("UICorner", MiniButton).CornerRadius = UDim.new(0, 9)
local MiniStroke = Instance.new("UIStroke", MiniButton)
MiniStroke.Color = Color3.fromRGB(63, 133, 190)
MiniStroke.Thickness = 1.2
local wasMiniDragged = makeDraggable(MiniButton, MiniButton)

-- Sidebar
local SideBar = Instance.new("ScrollingFrame")
SideBar.Position = UDim2.new(0, 12, 0, 54)
SideBar.Size = UDim2.new(0, 132, 1, -68)
SideBar.BackgroundColor3 = Color3.fromRGB(20, 27, 40)
SideBar.BorderSizePixel = 0
SideBar.ScrollBarThickness = 3
SideBar.AutomaticCanvasSize = Enum.AutomaticSize.Y
SideBar.CanvasSize = UDim2.new(0, 0, 0, 0)
SideBar.Parent = MainFrame
Instance.new("UICorner", SideBar).CornerRadius = UDim.new(0, 10)
local sidePad = Instance.new("UIPadding", SideBar)
sidePad.PaddingBottom = UDim.new(0, 8)

local NavCaption = Instance.new("TextLabel")
NavCaption.Size = UDim2.new(1, -16, 0, 24)
NavCaption.Position = UDim2.new(0, 8, 0, 6)
NavCaption.BackgroundTransparency = 1
NavCaption.Text = "WORKSPACE"
NavCaption.TextColor3 = Color3.fromRGB(105, 130, 165)
NavCaption.Font = Enum.Font.GothamBold
NavCaption.TextSize = 9
NavCaption.TextXAlignment = Enum.TextXAlignment.Left
NavCaption.Parent = SideBar

local function makeTabBtn(index: number, name: string): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -12, 0, 36)
	btn.Position = UDim2.new(0, 6, 0, 32 + (index - 1) * 41)
	btn.BackgroundColor3 = Color3.fromRGB(20, 27, 40)
	btn.Text = name
	btn.TextColor3 = Color3.fromRGB(160, 174, 196)
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 11
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.AutoButtonColor = false
	btn.Parent = SideBar
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	local padding = Instance.new("UIPadding", btn)
	padding.PaddingLeft = UDim.new(0, 10)
	return btn
end

local MoveTabBtn = makeTabBtn(1, tr("TabMove"))
local AimTabBtn = makeTabBtn(2, tr("TabAim"))
local EspTabBtn = makeTabBtn(3, tr("TabEsp"))
local PlayersTabBtn = makeTabBtn(4, tr("TabPlayers"))
local AdminTabBtn = makeTabBtn(5, tr("TabAdmin"))
local ToolsTabBtn = makeTabBtn(6, tr("TabTools"))
local BotTabBtn = makeTabBtn(7, tr("TabBot"))
local MonitorTabBtn = makeTabBtn(8, tr("TabMonitor"))
local KeybindsTabBtn = makeTabBtn(9, tr("TabKeybinds"))
local SettingsTabBtn = makeTabBtn(10, tr("TabSettings"))

local PageTitle = Instance.new("TextLabel")
PageTitle.Size = UDim2.new(1, -174, 0, 24)
PageTitle.Position = UDim2.new(0, 158, 0, 50)
PageTitle.BackgroundTransparency = 1
PageTitle.TextColor3 = Color3.fromRGB(232, 239, 250)
PageTitle.Font = Enum.Font.GothamBold
PageTitle.TextSize = 16
PageTitle.TextXAlignment = Enum.TextXAlignment.Left
PageTitle.Parent = MainFrame

local PageSubtitle = Instance.new("TextLabel")
PageSubtitle.Size = UDim2.new(1, -174, 0, 18)
PageSubtitle.Position = UDim2.new(0, 158, 0, 74)
PageSubtitle.BackgroundTransparency = 1
PageSubtitle.Text = "ROBOT CONTROL CENTER"
PageSubtitle.TextColor3 = Color3.fromRGB(110, 130, 158)
PageSubtitle.Font = Enum.Font.Gotham
PageSubtitle.TextSize = 10
PageSubtitle.TextXAlignment = Enum.TextXAlignment.Left
PageSubtitle.Parent = MainFrame

local function makePage(): ScrollingFrame
	local f = Instance.new("ScrollingFrame")
	f.Size = UDim2.new(1, -170, 1, -146)
	f.Position = UDim2.new(0, 158, 0, 98)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ScrollBarThickness = 4
	f.ScrollBarImageColor3 = Color3.fromRGB(70, 95, 130)
	f.AutomaticCanvasSize = Enum.AutomaticSize.Y
	f.CanvasSize = UDim2.new(0, 0, 0, 0)
	f.Visible = false
	f.Parent = MainFrame
	local pad = Instance.new("UIPadding", f)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 12)
	return f
end

local function makeActionBtn(parent: Instance, y: number, h: number, text: string): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, h)
	btn.Position = UDim2.new(0, 0, 0, y)
	btn.BackgroundColor3 = Color3.fromRGB(34, 44, 61)
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(235, 240, 250)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Parent = parent
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 9)
	return btn
end

local function makeBox(parent: Instance, pos: UDim2, size: UDim2, text: string, placeholder: string): TextBox
	local box = Instance.new("TextBox")
	box.Position = pos
	box.Size = size
	box.BackgroundColor3 = Color3.fromRGB(29, 37, 51)
	box.Text = text
	box.PlaceholderText = placeholder
	box.TextColor3 = Color3.new(1, 1, 1)
	box.Font = Enum.Font.Code
	box.TextSize = 12
	box.Parent = parent
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)
	return box
end

-- 1. Move Page
local MovePage = makePage()
MovePage.Visible = true
local FlyBtn = makeActionBtn(MovePage, 0, 40, "")
local SpeedBtn = makeActionBtn(MovePage, 46, 40, "")
local JumpBtn = makeActionBtn(MovePage, 92, 40, "")
local InfJumpBtn = makeActionBtn(MovePage, 138, 40, "")
local InvisBtn = makeActionBtn(MovePage, 184, 40, "")
local NoclipBtn = makeActionBtn(MovePage, 230, 40, "")
local AntiAfkBtn = makeActionBtn(MovePage, 276, 40, "")

-- 2. Aim / Lock-On + Global Hit-All Page
local AimPage = makePage()
local AimToggleBtn = makeActionBtn(AimPage, 0, 40, "")
local HitAllToggleBtn = makeActionBtn(AimPage, 46, 40, "")
local CrosshairBtn = makeActionBtn(AimPage, 92, 38, "")
local AimPartBtn = makeActionBtn(AimPage, 136, 38, "")
local AimModeBtn = makeActionBtn(AimPage, 180, 38, "")
local AimWallBtn = makeActionBtn(AimPage, 224, 38, "")
local AimFovCircleBtn = makeActionBtn(AimPage, 268, 38, "")
local AimNpcBtn = makeActionBtn(AimPage, 312, 38, "")

local AimFovBox = makeBox(AimPage, UDim2.new(0, 0, 0, 358), UDim2.new(0.32, 0, 0, 36), tostring(State.AimFov), tr("AimFovPlaceholder"))
local AimSmoothBox = makeBox(AimPage, UDim2.new(0.34, 0, 0, 358), UDim2.new(0.32, 0, 0, 36), tostring(State.AimSmoothness), tr("AimSmoothPlaceholder"))
local HitAllDmgBox = makeBox(AimPage, UDim2.new(0.68, 0, 0, 358), UDim2.new(0.32, 0, 0, 36), tostring(State.HitAllDamage), tr("HitAllDmgPlaceholder"))
local AimApplyBtn = makeActionBtn(AimPage, 402, 36, "")
AimApplyBtn.BackgroundColor3 = Color3.fromRGB(42, 128, 92)

-- 3. ESP Page
local EspPage = makePage()
local EspToggleBtn = makeActionBtn(EspPage, 0, 42, "")
local EspHighlightBtn = makeActionBtn(EspPage, 48, 38, "")
local EspTracersBtn = makeActionBtn(EspPage, 92, 38, "")
local EspNameBtn = makeActionBtn(EspPage, 136, 38, "")
local EspHealthBtn = makeActionBtn(EspPage, 180, 38, "")
local EspDistanceBtn = makeActionBtn(EspPage, 224, 38, "")
local EspTeamColorBtn = makeActionBtn(EspPage, 268, 38, "")
local EspNpcBtn = makeActionBtn(EspPage, 312, 38, "")

-- 4. Players Page (TP, Spectate, Bring, Freeze, Launch)
local PlayersPage = makePage()
local PlayersRefreshBtn = makeActionBtn(PlayersPage, 0, 34, "")
PlayersRefreshBtn.Size = UDim2.new(0.49, 0, 0, 34)
local StopSpecBtn = makeActionBtn(PlayersPage, 0, 34, "")
StopSpecBtn.Position = UDim2.new(0.51, 0, 0, 0)
StopSpecBtn.Size = UDim2.new(0.49, 0, 0, 34)
StopSpecBtn.BackgroundColor3 = Color3.fromRGB(95, 52, 62)

local PlayerListHolder = Instance.new("Frame")
PlayerListHolder.Position = UDim2.new(0, 0, 0, 42)
PlayerListHolder.Size = UDim2.new(1, 0, 0, 0)
PlayerListHolder.AutomaticSize = Enum.AutomaticSize.Y
PlayerListHolder.BackgroundTransparency = 1
PlayerListHolder.Parent = PlayersPage
local playerListLayout = Instance.new("UIListLayout", PlayerListHolder)
playerListLayout.Padding = UDim.new(0, 8)
playerListLayout.SortOrder = Enum.SortOrder.LayoutOrder

-- 5. Admin Page (Server-side powers)
local AdminPage = makePage()
local AdminHintLabel = Instance.new("TextLabel")
AdminHintLabel.Size = UDim2.new(1, 0, 0, 26)
AdminHintLabel.BackgroundTransparency = 1
AdminHintLabel.TextColor3 = Color3.fromRGB(145, 168, 195)
AdminHintLabel.Font = Enum.Font.Gotham
AdminHintLabel.TextSize = 11
AdminHintLabel.TextWrapped = true
AdminHintLabel.TextXAlignment = Enum.TextXAlignment.Left
AdminHintLabel.Parent = AdminPage

local ServerInvisBtn = makeActionBtn(AdminPage, 32, 42, "")
local GodModeBtn = makeActionBtn(AdminPage, 82, 42, "")
local HealNowBtn = makeActionBtn(AdminPage, 132, 42, "")
HealNowBtn.BackgroundColor3 = Color3.fromRGB(42, 128, 92)

-- 6. Tools Page
local ToolsPage = makePage()
local ClickTpBtn = makeActionBtn(ToolsPage, 0, 40, "")
local FullbrightBtn = makeActionBtn(ToolsPage, 46, 40, "")
local FovBox = makeBox(ToolsPage, UDim2.new(0, 0, 0, 94), UDim2.new(0.55, -4, 0, 38), tostring(math.round(defaultFov)), tr("FovPlaceholder"))
local FovApplyBtn = Instance.new("TextButton")
FovApplyBtn.Size = UDim2.new(0.45, -4, 0, 38)
FovApplyBtn.Position = UDim2.new(0.55, 4, 0, 94)
FovApplyBtn.BackgroundColor3 = Color3.fromRGB(42, 128, 92)
FovApplyBtn.TextColor3 = Color3.new(1, 1, 1)
FovApplyBtn.Font = Enum.Font.GothamBold
FovApplyBtn.TextSize = 12
FovApplyBtn.Parent = ToolsPage
Instance.new("UICorner", FovApplyBtn).CornerRadius = UDim.new(0, 8)

local wpSaveButtons: { [string]: TextButton } = {}
local wpGoButtons: { [string]: TextButton } = {}
for i, key in ipairs({ "A", "B", "C" }) do
	local y = 142 + (i - 1) * 44
	local saveBtn = Instance.new("TextButton")
	saveBtn.Size = UDim2.new(0.48, 0, 0, 36)
	saveBtn.Position = UDim2.new(0, 0, 0, y)
	saveBtn.BackgroundColor3 = Color3.fromRGB(43, 55, 75)
	saveBtn.TextColor3 = Color3.new(1, 1, 1)
	saveBtn.Font = Enum.Font.GothamBold
	saveBtn.TextSize = 12
	saveBtn.Parent = ToolsPage
	Instance.new("UICorner", saveBtn).CornerRadius = UDim.new(0, 8)

	local goBtn = Instance.new("TextButton")
	goBtn.Size = UDim2.new(0.48, 0, 0, 36)
	goBtn.Position = UDim2.new(0.52, 0, 0, y)
	goBtn.BackgroundColor3 = Color3.fromRGB(38, 79, 126)
	goBtn.TextColor3 = Color3.new(1, 1, 1)
	goBtn.Font = Enum.Font.GothamBold
	goBtn.TextSize = 12
	goBtn.Parent = ToolsPage
	Instance.new("UICorner", goBtn).CornerRadius = UDim.new(0, 8)

	wpSaveButtons[key] = saveBtn
	wpGoButtons[key] = goBtn
end

-- 7. Bot Page
local BotPage = makePage()
local BotStatusLabel = Instance.new("TextLabel")
BotStatusLabel.Size = UDim2.new(1, 0, 0, 26)
BotStatusLabel.BackgroundTransparency = 1
BotStatusLabel.TextColor3 = Color3.fromRGB(165, 180, 205)
BotStatusLabel.Font = Enum.Font.Code
BotStatusLabel.TextSize = 12
BotStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
BotStatusLabel.Parent = BotPage
local BotToggleBtn = makeActionBtn(BotPage, 32, 42, "")
local BotDelayLabel = Instance.new("TextLabel")
BotDelayLabel.Size = UDim2.new(1, 0, 0, 22)
BotDelayLabel.Position = UDim2.new(0, 0, 0, 86)
BotDelayLabel.BackgroundTransparency = 1
BotDelayLabel.TextColor3 = Color3.fromRGB(165, 180, 205)
BotDelayLabel.Font = Enum.Font.Gotham
BotDelayLabel.TextSize = 12
BotDelayLabel.TextXAlignment = Enum.TextXAlignment.Left
BotDelayLabel.Parent = BotPage
local BotDelayBox = makeBox(BotPage, UDim2.new(0, 0, 0, 112), UDim2.new(0.58, -4, 0, 38), tostring(State.BotDelay), "0.5")
local BotDelayApplyBtn = Instance.new("TextButton")
BotDelayApplyBtn.Size = UDim2.new(0.42, -4, 0, 38)
BotDelayApplyBtn.Position = UDim2.new(0.58, 4, 0, 112)
BotDelayApplyBtn.BackgroundColor3 = Color3.fromRGB(42, 128, 92)
BotDelayApplyBtn.TextColor3 = Color3.new(1, 1, 1)
BotDelayApplyBtn.Font = Enum.Font.GothamBold
BotDelayApplyBtn.TextSize = 12
BotDelayApplyBtn.Parent = BotPage
Instance.new("UICorner", BotDelayApplyBtn).CornerRadius = UDim.new(0, 8)

-- 8. Monitor Page
local MonitorPage = makePage()
local MonitorInfoLabel = Instance.new("TextLabel")
MonitorInfoLabel.Size = UDim2.new(1, 0, 0, 84)
MonitorInfoLabel.BackgroundColor3 = Color3.fromRGB(24, 34, 49)
MonitorInfoLabel.TextColor3 = Color3.fromRGB(205, 220, 240)
MonitorInfoLabel.Font = Enum.Font.Code
MonitorInfoLabel.TextSize = 12
MonitorInfoLabel.TextWrapped = true
MonitorInfoLabel.TextXAlignment = Enum.TextXAlignment.Left
MonitorInfoLabel.Parent = MonitorPage
Instance.new("UICorner", MonitorInfoLabel).CornerRadius = UDim.new(0, 9)
local monPad = Instance.new("UIPadding", MonitorInfoLabel)
monPad.PaddingLeft = UDim.new(0, 12)
monPad.PaddingRight = UDim.new(0, 12)
local MonitorHintLabel = Instance.new("TextLabel")
MonitorHintLabel.Size = UDim2.new(1, 0, 0, 24)
MonitorHintLabel.Position = UDim2.new(0, 0, 0, 90)
MonitorHintLabel.BackgroundTransparency = 1
MonitorHintLabel.TextColor3 = Color3.fromRGB(125, 145, 172)
MonitorHintLabel.Font = Enum.Font.Gotham
MonitorHintLabel.TextSize = 11
MonitorHintLabel.TextXAlignment = Enum.TextXAlignment.Left
MonitorHintLabel.Parent = MonitorPage
local PerfToggleBtn = makeActionBtn(MonitorPage, 120, 40, "")

-- 9. Keybinds Page
local KeybindsPage = makePage()
local KeybindHintLabel = Instance.new("TextLabel")
KeybindHintLabel.Size = UDim2.new(1, 0, 0, 34)
KeybindHintLabel.BackgroundTransparency = 1
KeybindHintLabel.TextColor3 = Color3.fromRGB(150, 170, 195)
KeybindHintLabel.Font = Enum.Font.Gotham
KeybindHintLabel.TextSize = 11
KeybindHintLabel.TextWrapped = true
KeybindHintLabel.TextXAlignment = Enum.TextXAlignment.Left
KeybindHintLabel.Parent = KeybindsPage

local keybindOrder: { KeybindAction } = { "ToggleUI", "Fly", "Speed", "Noclip", "Bot", "Aim", "ESP" }
local bindButtons: { [KeybindAction]: TextButton } = {}
local bindNameLabels: { [KeybindAction]: TextLabel } = {}
local bindTextKeys: { [KeybindAction]: string } = {
	ToggleUI = "BindToggleUI", Fly = "BindFly", Speed = "BindSpeed",
	Noclip = "BindNoclip", Bot = "BindBot", Aim = "BindAim", ESP = "BindEsp",
}
for index, actionId in ipairs(keybindOrder) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 40)
	row.Position = UDim2.new(0, 0, 0, 38 + (index - 1) * 46)
	row.BackgroundColor3 = Color3.fromRGB(24, 33, 47)
	row.BorderSizePixel = 0
	row.Parent = KeybindsPage
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 8)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, -138, 1, 0)
	nameLabel.Position = UDim2.new(0, 12, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.TextColor3 = Color3.fromRGB(214, 225, 241)
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.TextSize = 12
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	local bindButton = Instance.new("TextButton")
	bindButton.Size = UDim2.new(0, 112, 0, 28)
	bindButton.Position = UDim2.new(1, -122, 0.5, -14)
	bindButton.BackgroundColor3 = Color3.fromRGB(42, 70, 105)
	bindButton.TextColor3 = Color3.fromRGB(240, 245, 255)
	bindButton.Font = Enum.Font.GothamBold
	bindButton.TextSize = 11
	bindButton.Parent = row
	Instance.new("UICorner", bindButton).CornerRadius = UDim.new(0, 7)

	bindButtons[actionId] = bindButton
	bindNameLabels[actionId] = nameLabel
end
local KeybindsResetBtn = makeActionBtn(KeybindsPage, 364, 36, "")
KeybindsResetBtn.BackgroundColor3 = Color3.fromRGB(53, 67, 88)

-- 10. Settings Page
local SettingsPage = makePage()
local FlySpeedBox = makeBox(SettingsPage, UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 34), tostring(State.FlySpeed), tr("FlyPlaceholder"))
local WalkSpeedBox = makeBox(SettingsPage, UDim2.new(0, 0, 0, 42), UDim2.new(1, 0, 0, 34), tostring(State.WalkSpeed), tr("WalkPlaceholder"))
local JumpPowerBox = makeBox(SettingsPage, UDim2.new(0, 0, 0, 84), UDim2.new(1, 0, 0, 34), tostring(State.JumpPower), tr("JumpPlaceholder"))
local ApplyBtn = makeActionBtn(SettingsPage, 126, 36, "")
ApplyBtn.BackgroundColor3 = Color3.fromRGB(42, 128, 92)
local PotatoBtn = makeActionBtn(SettingsPage, 170, 38, "")
local ThemeBtn = makeActionBtn(SettingsPage, 214, 38, "")
local TransparencyBtn = makeActionBtn(SettingsPage, 258, 38, "")
local DisableAllBtn = makeActionBtn(SettingsPage, 306, 38, "")
DisableAllBtn.BackgroundColor3 = Color3.fromRGB(125, 48, 55)

-- Log Footer
local LogLabel = Instance.new("TextLabel")
LogLabel.Size = UDim2.new(1, -174, 0, 28)
LogLabel.Position = UDim2.new(0, 158, 1, -38)
LogLabel.BackgroundColor3 = Color3.fromRGB(20, 27, 39)
LogLabel.Text = "Log: " .. tr("Ready")
LogLabel.TextColor3 = Color3.fromRGB(135, 150, 175)
LogLabel.Font = Enum.Font.Code
LogLabel.TextSize = 11
LogLabel.TextXAlignment = Enum.TextXAlignment.Left
LogLabel.TextTruncate = Enum.TextTruncate.AtEnd
LogLabel.Parent = MainFrame
Instance.new("UICorner", LogLabel).CornerRadius = UDim.new(0, 6)
local logPad = Instance.new("UIPadding", LogLabel)
logPad.PaddingLeft = UDim.new(0, 10)
logPad.PaddingRight = UDim.new(0, 10)

-- Responsive Scale สำหรับมือถือ/คอม (หลบแถบท็อปบาร์ Roblox ด้านบน)
local function getTopbarInsetY(): number
	local ok, topLeft = pcall(function()
		return GuiService:GetGuiInset()
	end)
	if ok and typeof(topLeft) == "Vector2" then
		return math.max(0, topLeft.Y)
	end
	return 0
end

local function updateResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return end
	local topInset = getTopbarInsetY()
	local availableH = math.max(120, vp.Y - topInset - 10)
	local fitScale = math.min((vp.X - 20) / 680, availableH / 480)
	MainScale.Scale = math.clamp(fitScale, 0.38, 1)
	MainFrame.Position = UDim2.new(0.5, 0, 0, math.floor(topInset + (vp.Y - topInset) * 0.5))
	MiniButton.Position = UDim2.new(0.5, 0, 0, math.floor(topInset + 8))
	PerfLabel.Position = UDim2.new(0, 14, 0, math.floor(topInset + 6))
	NotificationHolder.Position = UDim2.new(1, -14, 0, math.floor(topInset + 8))
	local hudScale = if vp.X < 750 or vp.Y < 450 then 0.85 else 1
	NotificationScale.Scale = hudScale
	PerfScale.Scale = hudScale
end

local function bindCameraViewport()
	viewportConn = disconnectConnection(viewportConn)
	local cam = Workspace.CurrentCamera
	if cam then
		local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
		viewportConn = conn
		trackConn(conn)
		updateResponsiveScale()
	end
end
trackConn(Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport))
bindCameraViewport()

local function setLog(msg: string, kind: string?)
	if LogLabel and LogLabel.Parent then
		LogLabel.Text = "Log: " .. msg
	end
	if not suppressNotifications then
		showNotification(msg, kind)
	end
end

-- ส่งคำสั่งไป Server Script
local function fireAdmin(action: string, payload: any?): boolean
	if not AdminRemote or not AdminRemote.Parent then
		AdminRemote = nil
		local found = ReplicatedStorage:FindFirstChild("RobotAdminRemote")
		if found and found:IsA("RemoteEvent") then
			AdminRemote = found
		end
	end
	local remote = AdminRemote
	if not remote then
		local now = os.clock()
		if (now - lastRemoteWarn) > 3 then
			lastRemoteWarn = now
			setLog(tr("NoServerRemote"), "warning")
		end
		return false
	end
	local ok = pcall(function()
		remote:FireServer(action, payload)
	end)
	if not ok then
		AdminRemote = nil
		return false
	end
	return true
end

local function updateAimVisuals()
	FovCircle.Size = UDim2.new(0, State.AimFov * 2, 0, State.AimFov * 2)
	FovCircle.Visible = State.AimEnabled and State.AimShowFov
	CrosshairHolder.Visible = State.CrosshairEnabled
	MobileAimBtn.Visible = State.AimEnabled and isTouchDevice and State.AimHoldMode
	MobileHitAllBtn.Visible = State.HitAllEnabled and isTouchDevice
end

local function applyThemeAndTransparency()
	local pal = getPalette()
	MainStroke.Color = pal.Border
	LangBtn.BackgroundColor3 = pal.Accent
	MainFrame.BackgroundTransparency = State.UiTransparency
	SideBar.BackgroundTransparency = math.clamp(State.UiTransparency * 0.8, 0, 0.7)
	TopBar.BackgroundTransparency = math.clamp(State.UiTransparency * 0.6, 0, 0.6)
end

-- อัปเดต UI ทุกหน้า
local function switchTab(tab: ActiveTab)
	State.ActiveTab = tab
	MovePage.Visible = tab == "Move"
	AimPage.Visible = tab == "Aim"
	EspPage.Visible = tab == "ESP"
	PlayersPage.Visible = tab == "Players"
	AdminPage.Visible = tab == "Admin"
	ToolsPage.Visible = tab == "Tools"
	BotPage.Visible = tab == "Bot"
	MonitorPage.Visible = tab == "Monitor"
	KeybindsPage.Visible = tab == "Keybinds"
	SettingsPage.Visible = tab == "Settings"

	local tabMap: { [ActiveTab]: TextButton } = {
		Move = MoveTabBtn, Aim = AimTabBtn, ESP = EspTabBtn, Players = PlayersTabBtn,
		Admin = AdminTabBtn, Tools = ToolsTabBtn, Bot = BotTabBtn,
		Monitor = MonitorTabBtn, Keybinds = KeybindsTabBtn, Settings = SettingsTabBtn,
	}
	local titleMap: { [ActiveTab]: string } = {
		Move = tr("TabMove"), Aim = tr("TabAim"), ESP = tr("TabEsp"), Players = tr("TabPlayers"),
		Admin = tr("TabAdmin"), Tools = tr("TabTools"), Bot = tr("TabBot"),
		Monitor = tr("TabMonitor"), Keybinds = tr("TabKeybinds"), Settings = tr("TabSettings"),
	}
	PageTitle.Text = titleMap[tab]
	local pal = getPalette()
	local idleColor = Color3.fromRGB(20, 27, 40)
	for name, btn in pairs(tabMap) do
		local selected = name == tab
		btn.BackgroundColor3 = selected and pal.Accent or idleColor
		btn.TextColor3 = selected and Color3.fromRGB(245, 248, 255) or Color3.fromRGB(160, 174, 196)
	end
end

local function refreshLanguageUI()
	if not ScreenGui.Parent then return end
	applyThemeAndTransparency()

	local pal = getPalette()
	local activeColor = pal.ActiveBtn
	local idleColor = Color3.fromRGB(34, 44, 61)
	local onOff = function(v: boolean): string return v and tr("ON") or tr("OFF") end

	Title.Text = tr("Title")
	MiniButton.Text = tr("Mini")
	LangBtn.Text = State.Lang
	MoveTabBtn.Text = tr("TabMove")
	AimTabBtn.Text = tr("TabAim")
	EspTabBtn.Text = tr("TabEsp")
	PlayersTabBtn.Text = tr("TabPlayers")
	AdminTabBtn.Text = tr("TabAdmin")
	ToolsTabBtn.Text = tr("TabTools")
	BotTabBtn.Text = tr("TabBot")
	MonitorTabBtn.Text = tr("TabMonitor")
	KeybindsTabBtn.Text = tr("TabKeybinds")
	SettingsTabBtn.Text = tr("TabSettings")
	FlyUpBtn.Text = "▲\n" .. tr("FlyUp")
	FlyDownBtn.Text = "▼\n" .. tr("FlyDown")
	MobileAimBtn.Text = "◎\n" .. tr("AimHoldBtn")
	MobileHitAllBtn.Text = "⚡\n" .. tr("HitAllBtn")

	FlyBtn.Text = tr("Fly") .. ": " .. onOff(State.FlyEnabled) .. " (" .. tostring(State.FlySpeed) .. ")"
	FlyBtn.BackgroundColor3 = State.FlyEnabled and activeColor or idleColor
	SpeedBtn.Text = tr("Speed") .. ": " .. onOff(State.SpeedEnabled) .. " (" .. tostring(State.WalkSpeed) .. ")"
	SpeedBtn.BackgroundColor3 = State.SpeedEnabled and activeColor or idleColor
	JumpBtn.Text = tr("Jump") .. ": " .. onOff(State.JumpEnabled) .. " (" .. tostring(State.JumpPower) .. ")"
	JumpBtn.BackgroundColor3 = State.JumpEnabled and activeColor or idleColor
	InfJumpBtn.Text = tr("InfJump") .. ": " .. onOff(State.InfJumpEnabled)
	InfJumpBtn.BackgroundColor3 = State.InfJumpEnabled and activeColor or idleColor
	InvisBtn.Text = tr("Invis") .. ": " .. onOff(State.InvisEnabled)
	InvisBtn.BackgroundColor3 = State.InvisEnabled and activeColor or idleColor
	NoclipBtn.Text = tr("Noclip") .. ": " .. onOff(State.NoclipEnabled)
	NoclipBtn.BackgroundColor3 = State.NoclipEnabled and activeColor or idleColor
	AntiAfkBtn.Text = tr("AntiAfk") .. ": " .. onOff(State.AntiAfkEnabled)
	AntiAfkBtn.BackgroundColor3 = State.AntiAfkEnabled and activeColor or idleColor

	AimToggleBtn.Text = tr("Aim") .. ": " .. onOff(State.AimEnabled)
	AimToggleBtn.BackgroundColor3 = State.AimEnabled and activeColor or idleColor
	HitAllToggleBtn.Text = tr("HitAll") .. ": " .. onOff(State.HitAllEnabled) .. " (" .. tostring(State.HitAllDamage) .. ")"
	HitAllToggleBtn.BackgroundColor3 = State.HitAllEnabled and Color3.fromRGB(185, 58, 72) or idleColor
	CrosshairBtn.Text = tr("Crosshair") .. ": " .. onOff(State.CrosshairEnabled)
	CrosshairBtn.BackgroundColor3 = State.CrosshairEnabled and activeColor or idleColor
	AimPartBtn.Text = tr("AimPart") .. ": " .. (if State.AimTargetPart == "Head" then tr("AimPartHead") else tr("AimPartBody"))
	AimModeBtn.Text = tr("AimMode") .. ": " .. (if State.AimHoldMode then tr("AimModeHold") else tr("AimModeAlways"))
	AimWallBtn.Text = tr("AimWallCheck") .. ": " .. onOff(State.AimWallCheck)
	AimWallBtn.BackgroundColor3 = State.AimWallCheck and activeColor or idleColor
	AimFovCircleBtn.Text = tr("AimShowFov") .. ": " .. onOff(State.AimShowFov)
	AimFovCircleBtn.BackgroundColor3 = State.AimShowFov and activeColor or idleColor
	AimNpcBtn.Text = tr("AimNpc") .. ": " .. onOff(State.AimIncludeNPCs)
	AimNpcBtn.BackgroundColor3 = State.AimIncludeNPCs and activeColor or idleColor
	AimApplyBtn.Text = tr("AimApply")
	AimFovBox.PlaceholderText = tr("AimFovPlaceholder")
	AimSmoothBox.PlaceholderText = tr("AimSmoothPlaceholder")
	HitAllDmgBox.PlaceholderText = tr("HitAllDmgPlaceholder")

	EspToggleBtn.Text = tr("Esp") .. ": " .. onOff(State.EspEnabled)
	EspToggleBtn.BackgroundColor3 = State.EspEnabled and activeColor or idleColor
	EspHighlightBtn.Text = tr("EspHighlight") .. ": " .. onOff(State.EspHighlight)
	EspHighlightBtn.BackgroundColor3 = State.EspHighlight and activeColor or idleColor
	EspTracersBtn.Text = tr("EspTracers") .. ": " .. onOff(State.EspTracers)
	EspTracersBtn.BackgroundColor3 = State.EspTracers and activeColor or idleColor
	EspNameBtn.Text = tr("EspName") .. ": " .. onOff(State.EspName)
	EspNameBtn.BackgroundColor3 = State.EspName and activeColor or idleColor
	EspHealthBtn.Text = tr("EspHealth") .. ": " .. onOff(State.EspHealth)
	EspHealthBtn.BackgroundColor3 = State.EspHealth and activeColor or idleColor
	EspDistanceBtn.Text = tr("EspDistance") .. ": " .. onOff(State.EspDistance)
	EspDistanceBtn.BackgroundColor3 = State.EspDistance and activeColor or idleColor
	EspTeamColorBtn.Text = tr("EspTeamColor") .. ": " .. onOff(State.EspTeamColor)
	EspTeamColorBtn.BackgroundColor3 = State.EspTeamColor and activeColor or idleColor
	EspNpcBtn.Text = tr("EspNpc") .. ": " .. onOff(State.EspIncludeNPCs)
	EspNpcBtn.BackgroundColor3 = State.EspIncludeNPCs and activeColor or idleColor

	PlayersRefreshBtn.Text = tr("PlayersRefresh")
	StopSpecBtn.Text = tr("StopSpec")

	AdminHintLabel.Text = tr("AdminHint")
	ServerInvisBtn.Text = tr("ServerInvis") .. ": " .. onOff(State.ServerInvisEnabled)
	ServerInvisBtn.BackgroundColor3 = State.ServerInvisEnabled and activeColor or idleColor
	GodModeBtn.Text = tr("GodMode") .. ": " .. onOff(State.GodModeEnabled)
	GodModeBtn.BackgroundColor3 = State.GodModeEnabled and activeColor or idleColor
	HealNowBtn.Text = tr("HealNow")

	ClickTpBtn.Text = tr("ClickTp") .. ": " .. onOff(State.ClickTpEnabled)
	ClickTpBtn.BackgroundColor3 = State.ClickTpEnabled and activeColor or idleColor
	FullbrightBtn.Text = tr("Fullbright") .. ": " .. onOff(State.FullbrightEnabled)
	FullbrightBtn.BackgroundColor3 = State.FullbrightEnabled and activeColor or idleColor
	FovApplyBtn.Text = tr("ApplyFov")
	FovBox.PlaceholderText = tr("FovPlaceholder")
	for _, key in ipairs({ "A", "B", "C" }) do
		wpSaveButtons[key].Text = tr("SaveWP") .. " " .. key
		wpGoButtons[key].Text = tr("GoWP") .. " " .. key
	end

	BotToggleBtn.Text = tr("StartBot") .. ": " .. onOff(State.BotEnabled)
	BotToggleBtn.BackgroundColor3 = State.BotEnabled and activeColor or idleColor
	BotStatusLabel.Text = State.BotEnabled and tr("StatusRun") or tr("StatusIdle")
	BotDelayLabel.Text = tr("BotDelay")
	BotDelayApplyBtn.Text = tr("ApplyDelay")

	MonitorHintLabel.Text = tr("MonitorHint")
	PerfToggleBtn.Text = tr("PerfHud") .. ": " .. onOff(State.PerfHudEnabled)
	PerfToggleBtn.BackgroundColor3 = State.PerfHudEnabled and activeColor or idleColor
	MonitorInfoLabel.Text = tr("MonitorSummary")
		.. "\nFly: " .. onOff(State.FlyEnabled)
		.. " | Lock-On: " .. onOff(State.AimEnabled)
		.. " | Hit-All: " .. onOff(State.HitAllEnabled)
		.. "\nESP: " .. onOff(State.EspEnabled)
		.. " | God: " .. onOff(State.GodModeEnabled)
		.. " | SrvInvis: " .. onOff(State.ServerInvisEnabled)

	KeybindHintLabel.Text = tr("KeybindHint")
	for _, actionId in ipairs(keybindOrder) do
		bindNameLabels[actionId].Text = tr(bindTextKeys[actionId])
		bindButtons[actionId].Text = if waitingForBind == actionId
			then tr("PressKey")
			else tostring(Keybinds[actionId]):gsub("Enum.KeyCode%.", "")
	end
	KeybindsResetBtn.Text = tr("KeybindReset")

	ApplyBtn.Text = tr("ApplySpeed")
	PotatoBtn.Text = tr("Potato") .. ": " .. onOff(State.PotatoEnabled)
	PotatoBtn.BackgroundColor3 = State.PotatoEnabled and activeColor or idleColor
	ThemeBtn.Text = tr("Theme") .. ": " .. State.Theme
	TransparencyBtn.Text = tr("Transparency") .. ": " .. tostring(math.round(State.UiTransparency * 100)) .. "%"
	DisableAllBtn.Text = tr("DisableAll")
	FlySpeedBox.PlaceholderText = tr("FlyPlaceholder")
	WalkSpeedBox.PlaceholderText = tr("WalkPlaceholder")
	JumpPowerBox.PlaceholderText = tr("JumpPlaceholder")

	switchTab(State.ActiveTab)
end

-- Helpers ตัวละคร & NPC Cache
local function getCharacter(): Model?
	return LocalPlayer.Character
end

local function getHumanoid(character: Model?): Humanoid?
	if not character then return nil end
	local h = character:FindFirstChildOfClass("Humanoid")
	return if h and h:IsA("Humanoid") then h else nil
end

-- รอ Humanoid แบบมี timeout (ใช้ตอนผู้เล่นเป้าหมายเกิดใหม่/กำลังโหลดตัวละคร)
local function getOrWaitHumanoid(character: Model): Humanoid?
	local hum = getHumanoid(character)
	if hum then return hum end
	local waited = character:WaitForChild("Humanoid", 5)
	return if waited and waited:IsA("Humanoid") then waited else nil
end

local function getRootPart(character: Model?): BasePart?
	if not character then return nil end
	local r = character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- สแกนหา NPC ในทุก Model/Folder (จำกัดความลึกกันสแกนหนักเกินไป)
local NPC_SCAN_MAX_DEPTH = 8
local function scanNpcContainer(container: Instance, depth: number?)
	local currentDepth = depth or 0
	if currentDepth > NPC_SCAN_MAX_DEPTH then return end
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			if child ~= LocalPlayer.Character
				and Players:GetPlayerFromCharacter(child) == nil then
				table.insert(cachedNpcs, child)
			end
		elseif child:IsA("Folder") or child:IsA("Model") or child:IsA("Configuration") then
			scanNpcContainer(child, currentDepth + 1)
		end
	end
end

local function refreshNpcCache(force: boolean?)
	local now = os.clock()
	if not force and (now - lastNpcScanTime) < 1.0 then return end
	lastNpcScanTime = now
	table.clear(cachedNpcs)
	scanNpcContainer(Workspace)
end

-- Lighting Sync
local function syncLighting()
	if State.FullbrightEnabled or State.PotatoEnabled then
		Lighting.GlobalShadows = false
	else
		Lighting.GlobalShadows = savedLighting.GlobalShadows
	end
	if State.FullbrightEnabled then
		Lighting.Brightness = 3
		Lighting.Ambient = Color3.fromRGB(255, 255, 255)
		Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
		Lighting.FogEnd = 1000000
	else
		Lighting.Brightness = savedLighting.Brightness
		Lighting.Ambient = savedLighting.Ambient
		Lighting.OutdoorAmbient = savedLighting.OutdoorAmbient
		Lighting.FogEnd = savedLighting.FogEnd
	end
	pcall(function()
		if State.FullbrightEnabled or State.PotatoEnabled then
			Lighting.EnvironmentSpecularScale = 0
			Lighting.EnvironmentDiffuseScale = 0
		else
			Lighting.EnvironmentSpecularScale = savedLighting.EnvironmentSpecularScale
			Lighting.EnvironmentDiffuseScale = savedLighting.EnvironmentDiffuseScale
		end
	end)
end

-- =========================
-- Global Hit-All Trigger (ยิงเมื่อไหร่โดนทุกคนทั้งแมพ)
-- =========================
local function triggerGlobalHitAll()
	if cleanedUp or not State.HitAllEnabled then return end
	local now = os.clock()
	if (now - lastClientHitAll) < 0.15 then return end
	lastClientHitAll = now
	fireAdmin("GlobalHitAll", {
		Damage = State.HitAllDamage,
		IncludeNPCs = State.AimIncludeNPCs,
	})
end

bindHoldButton(MobileHitAllBtn, function(pressed)
	hitAllTouchHold = pressed
	if pressed then
		triggerGlobalHitAll()
	end
end)

-- ผูกกับปืน (Tool.Activated) อัตโนมัติทั้ง PC และมือถือ
local function clearToolConns()
	for _, conn in pairs(toolConns) do
		if conn.Connected then
			conn:Disconnect()
		end
	end
	table.clear(toolConns)
end

local function bindCharacterTools(character: Model)
	charToolAddedConn = disconnectConnection(charToolAddedConn)
	clearToolConns()

	local function hookTool(child: Instance)
		if child:IsA("Tool") then
			local existing = toolConns[child]
			if existing and existing.Connected then
				return
			end
			local c = child.Activated:Connect(function()
				if not cleanedUp and State.HitAllEnabled then
					triggerGlobalHitAll()
				end
			end)
			toolConns[child] = c
			trackConn(c)
		end
	end

	for _, child in ipairs(character:GetChildren()) do
		hookTool(child)
	end
	local addConn = character.ChildAdded:Connect(hookTool)
	charToolAddedConn = addConn
	trackConn(addConn)
end

-- =========================
-- ระบบ ESP + Tracer Lines
-- =========================
local MAX_ESP_HIGHLIGHTS = 25

local function destroyEspEntry(model: Model)
	local entry = espEntries[model]
	if not entry then return end
	if entry.highlight.Parent then entry.highlight:Destroy() end
	if entry.billboard.Parent then entry.billboard:Destroy() end
	if entry.tracer.Parent then entry.tracer:Destroy() end
	espEntries[model] = nil
end

local function clearAllEsp()
	espConn = disconnectConnection(espConn)
	for model in pairs(espEntries) do
		destroyEspEntry(model)
	end
	table.clear(espEntries)
end

local function createEspEntry(model: Model): EspEntry
	local highlight = Instance.new("Highlight")
	highlight.Adornee = model
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.FillTransparency = 0.68
	highlight.OutlineTransparency = 0.1
	highlight.Enabled = false
	highlight.Parent = EspFolder

	local billboard = Instance.new("BillboardGui")
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Size = UDim2.new(0, 165, 0, 46)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.MaxDistance = 3000
	billboard.Enabled = false
	billboard.Parent = EspFolder

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 16)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 13
	nameLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	nameLabel.TextStrokeTransparency = 0.25
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.Parent = billboard

	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.new(0.76, 0, 0, 5)
	hpBg.Position = UDim2.new(0.12, 0, 0, 19)
	hpBg.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = billboard
	Instance.new("UICorner", hpBg).CornerRadius = UDim.new(1, 0)
	local hpStroke = Instance.new("UIStroke", hpBg)
	hpStroke.Color = Color3.new(0, 0, 0)
	hpStroke.Thickness = 1
	hpStroke.Transparency = 0.35

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.new(1, 0, 1, 0)
	hpFill.BackgroundColor3 = Color3.fromRGB(65, 225, 130)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg
	Instance.new("UICorner", hpFill).CornerRadius = UDim.new(1, 0)

	local subLabel = Instance.new("TextLabel")
	subLabel.Size = UDim2.new(1, 0, 0, 15)
	subLabel.Position = UDim2.new(0, 0, 0, 26)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.Code
	subLabel.TextSize = 11
	subLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	subLabel.TextStrokeTransparency = 0.25
	subLabel.TextColor3 = Color3.fromRGB(225, 235, 248)
	subLabel.Parent = billboard

	local tracer = Instance.new("Frame")
	tracer.AnchorPoint = Vector2.new(0.5, 0.5)
	tracer.BorderSizePixel = 0
	tracer.BackgroundTransparency = 0.25
	tracer.Visible = false
	tracer.ZIndex = 4
	tracer.Parent = TracerFolder

	local entry: EspEntry = {
		highlight = highlight,
		billboard = billboard,
		nameLabel = nameLabel,
		subLabel = subLabel,
		hpBg = hpBg,
		hpFill = hpFill,
		tracer = tracer,
	}
	espEntries[model] = entry
	return entry
end

type EspTargetInfo = { name: string, color: Color3, humanoid: Humanoid, anchor: BasePart }

local function updateEspFrame()
	if cleanedUp or not State.EspEnabled then return end
	local cam = Workspace.CurrentCamera
	local localRoot = getRootPart(getCharacter())
	local originPos = if localRoot then localRoot.Position elseif cam then cam.CFrame.Position else Vector3.zero
	local viewportSize = if cam then cam.ViewportSize else ScreenGui.AbsoluteSize
	local tracerOrigin = Vector2.new(viewportSize.X * 0.5, viewportSize.Y)

	local activeTargets: { [Model]: EspTargetInfo } = {}

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local char = player.Character
			if char and char.Parent then
				local hum = getHumanoid(char)
				local anchor = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
				if hum and hum.Health > 0 and anchor and anchor:IsA("BasePart") then
					local color = Color3.fromRGB(255, 85, 105)
					if State.EspTeamColor and player.Team then
						color = player.TeamColor.Color
					end
					activeTargets[char] = { name = player.DisplayName, color = color, humanoid = hum, anchor = anchor }
				end
			end
		end
	end

	if State.EspIncludeNPCs then
		refreshNpcCache(false)
		for _, npcModel in ipairs(cachedNpcs) do
			if npcModel.Parent and not activeTargets[npcModel] then
				local hum = getHumanoid(npcModel)
				local anchor = npcModel:FindFirstChild("Head") or npcModel:FindFirstChild("HumanoidRootPart")
				if hum and hum.Health > 0 and anchor and anchor:IsA("BasePart") then
					activeTargets[npcModel] = { name = npcModel.Name, color = Color3.fromRGB(255, 195, 75), humanoid = hum, anchor = anchor }
				end
			end
		end
	end

	for model in pairs(espEntries) do
		if not activeTargets[model] then
			destroyEspEntry(model)
		end
	end

	local highlightUsed = 0
	local showTag = State.EspName or State.EspHealth or State.EspDistance

	for model, info in pairs(activeTargets) do
		local entry = espEntries[model] or createEspEntry(model)

		if State.EspHighlight and highlightUsed < MAX_ESP_HIGHLIGHTS then
			highlightUsed += 1
			entry.highlight.Adornee = model
			entry.highlight.FillColor = info.color
			entry.highlight.OutlineColor = info.color
			entry.highlight.Enabled = true
		else
			entry.highlight.Enabled = false
		end

		-- Tracer Line จากด้านล่างจอไปหาเป้าหมาย
		if State.EspTracers and cam then
			local screenPos = cam:WorldToScreenPoint(info.anchor.Position)
			if screenPos.Z > 0 then
				local targetPt = Vector2.new(screenPos.X, screenPos.Y)
				local diff = targetPt - tracerOrigin
				local len = diff.Magnitude
				local mid = (tracerOrigin + targetPt) * 0.5
				entry.tracer.Size = UDim2.fromOffset(len, 1.5)
				entry.tracer.Position = UDim2.fromOffset(mid.X, mid.Y)
				entry.tracer.Rotation = math.deg(math.atan2(diff.Y, diff.X))
				entry.tracer.BackgroundColor3 = info.color
				entry.tracer.Visible = true
			else
				entry.tracer.Visible = false
			end
		else
			entry.tracer.Visible = false
		end

		entry.billboard.Adornee = info.anchor
		entry.billboard.Enabled = showTag
		if showTag then
			entry.nameLabel.Visible = State.EspName
			if State.EspName then
				entry.nameLabel.Text = info.name
				entry.nameLabel.TextColor3 = info.color
			end

			local hp = math.max(0, info.humanoid.Health)
			local maxHp = math.max(1, info.humanoid.MaxHealth)
			local ratio = math.clamp(hp / maxHp, 0, 1)

			entry.hpBg.Visible = State.EspHealth
			if State.EspHealth then
				entry.hpFill.Size = UDim2.new(ratio, 0, 1, 0)
				entry.hpFill.BackgroundColor3 = if ratio > 0.55
					then Color3.fromRGB(65, 225, 130)
					elseif ratio > 0.25 then Color3.fromRGB(245, 195, 65)
					else Color3.fromRGB(245, 80, 85)
			end

			local showSub = State.EspHealth or State.EspDistance
			entry.subLabel.Visible = showSub
			if showSub then
				local dist = math.round((info.anchor.Position - originPos).Magnitude)
				if State.EspHealth and State.EspDistance then
					entry.subLabel.Text = string.format("%d/%d HP • %dm", math.round(hp), math.round(maxHp), dist)
				elseif State.EspHealth then
					entry.subLabel.Text = string.format("%d/%d HP", math.round(hp), math.round(maxHp))
				else
					entry.subLabel.Text = string.format("%dm", dist)
				end
			end
		end
	end
end

local function setEspEnabled(enabled: boolean)
	State.EspEnabled = enabled
	espConn = disconnectConnection(espConn)
	if enabled then
		if State.EspIncludeNPCs then refreshNpcCache(true) end
		updateEspFrame()
		local conn = RunService.RenderStepped:Connect(updateEspFrame)
		espConn = conn
		trackConn(conn)
		setLog("ESP เปิดแล้ว", "success")
	else
		clearAllEsp()
		setLog("ESP ปิดแล้ว")
	end
	refreshLanguageUI()
end

-- =========================
-- ระบบ Players Tab (TP / Spectate / Bring / Freeze / Launch)
-- =========================
local function clearSpectateConn()
	spectateConn = disconnectConnection(spectateConn)
end

local function stopSpectate(silent: boolean?)
	State.SpectateUserId = nil
	clearSpectateConn()
	local cam = Workspace.CurrentCamera
	local myHum = getHumanoid(getCharacter())
	if cam and myHum then
		cam.CameraSubject = myHum
	end
	if not silent then
		setLog("คืนกล้องกลับตัวเราแล้ว")
	end
end

local function spectatePlayer(target: Player)
	local cam = Workspace.CurrentCamera
	local hum = getHumanoid(target.Character)
	if not cam or not hum then
		setLog("ไม่พบตัวละครของ " .. target.DisplayName, "warning")
		return
	end
	if State.SpectateUserId == target.UserId then
		stopSpectate(false)
		return
	end
	State.SpectateUserId = target.UserId
	clearSpectateConn()
	cam.CameraSubject = hum
	local conn = target.CharacterAdded:Connect(function(newChar)
		task.spawn(function()
			local newHum = getOrWaitHumanoid(newChar)
			if State.SpectateUserId ~= target.UserId then return end
			if not newHum or newHum.Health <= 0 then return end
			local currentCam = Workspace.CurrentCamera
			if currentCam then
				currentCam.CameraSubject = newHum
			end
		end)
	end)
	spectateConn = conn
	trackConn(conn)
	setLog("กำลังส่องกล้อง: " .. target.DisplayName, "success")
end

local function teleportToPlayer(target: Player)
	local myChar = getCharacter()
	local myRoot = getRootPart(myChar)
	local targetRoot = getRootPart(target.Character)
	if not myChar or not myRoot or not targetRoot then
		setLog("วาร์ปไม่ได้ (ไม่พบตัวละคร)", "warning")
		return
	end
	myChar:PivotTo(targetRoot.CFrame * CFrame.new(0, 0, 3.5))
	myRoot.AssemblyLinearVelocity = Vector3.zero
	setLog("วาร์ปไปหา " .. target.DisplayName .. " แล้ว", "success")
end

local function rebuildPlayerList()
	for _, child in ipairs(PlayerListHolder:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end

	local count = 0
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= LocalPlayer then
			count += 1
			local row = Instance.new("Frame")
			row.LayoutOrder = count
			row.Size = UDim2.new(1, 0, 0, 74)
			row.BackgroundColor3 = Color3.fromRGB(24, 33, 47)
			row.BorderSizePixel = 0
			row.Parent = PlayerListHolder
			Instance.new("UICorner", row).CornerRadius = UDim.new(0, 9)

			local nameLabel = Instance.new("TextLabel")
			nameLabel.Size = UDim2.new(1, -16, 0, 22)
			nameLabel.Position = UDim2.new(0, 10, 0, 6)
			nameLabel.BackgroundTransparency = 1
			nameLabel.Text = other.DisplayName .. " (@" .. other.Name .. ")"
			nameLabel.TextColor3 = Color3.fromRGB(230, 240, 255)
			nameLabel.Font = Enum.Font.GothamBold
			nameLabel.TextSize = 12
			nameLabel.TextXAlignment = Enum.TextXAlignment.Left
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			nameLabel.Parent = row

			local function miniBtn(idx: number, label: string, col: Color3, cb: () -> ())
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(0.19, -4, 0, 30)
				b.Position = UDim2.new(0.01 + (idx - 1) * 0.196, 0, 0, 36)
				b.BackgroundColor3 = col
				b.Text = label
				b.TextColor3 = Color3.new(1, 1, 1)
				b.Font = Enum.Font.GothamBold
				b.TextSize = 11
				b.Parent = row
				Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
				b.Activated:Connect(function() cb() end)
			end

			miniBtn(1, tr("BtnTp"), Color3.fromRGB(40, 95, 155), function() teleportToPlayer(other) end)
			miniBtn(2, tr("BtnSpec"), Color3.fromRGB(58, 78, 118), function() spectatePlayer(other) end)
			miniBtn(3, tr("BtnBring"), Color3.fromRGB(38, 132, 95), function()
				if fireAdmin("Bring", other.UserId) then setLog("ดึง " .. other.DisplayName .. " มาแล้ว", "success") end
			end)
			miniBtn(4, tr("BtnFreeze"), Color3.fromRGB(165, 112, 42), function()
				if fireAdmin("Freeze", other.UserId) then setLog("สลับแช่แข็ง " .. other.DisplayName, "warning") end
			end)
			miniBtn(5, tr("BtnLaunch"), Color3.fromRGB(168, 52, 68), function()
				if fireAdmin("Launch", other.UserId) then setLog("ดีด " .. other.DisplayName .. " ขึ้นฟ้า!", "success") end
			end)
		end
	end

	if count == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 40)
		empty.BackgroundTransparency = 1
		empty.Text = tr("NoPlayers")
		empty.TextColor3 = Color3.fromRGB(140, 155, 180)
		empty.Font = Enum.Font.Gotham
		empty.TextSize = 12
		empty.Parent = PlayerListHolder
	end
end

trackConn(Players.PlayerAdded:Connect(rebuildPlayerList))
trackConn(Players.PlayerRemoving:Connect(function(plr)
	if State.SpectateUserId == plr.UserId then
		stopSpectate(true)
	end
	task.defer(rebuildPlayerList)
end))

-- =========================
-- ระบบ Lock-On (คลิกซ้ายล็อกเฉพาะในวง + ยิงโดนทั้งแมพ)
-- =========================
local AIM_BIND_NAME = "RobotLockOnCamera"

trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if cleanedUp or gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		aimFireHeld = true
		if State.HitAllEnabled then
			triggerGlobalHitAll()
		end
	end

	-- Click-to-TP (คลิกหรือแตะพื้นเพื่อวาร์ป)
	if State.ClickTpEnabled and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		local cam = Workspace.CurrentCamera
		local char = getCharacter()
		local root = getRootPart(char)
		if cam and char and root then
			local ray = cam:ScreenPointToRay(input.Position.X, input.Position.Y)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { char }
			params.IgnoreWater = true
			local res = Workspace:Raycast(ray.Origin, ray.Direction * 1500, params)
			if res then
				char:PivotTo(CFrame.new(res.Position + Vector3.new(0, 3.2, 0)))
				root.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end
end))

trackConn(UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		aimFireHeld = false
	end
end))

trackConn(UserInputService.WindowFocusReleased:Connect(function()
	aimFireHeld = false
	aimTouchHold = false
	hitAllTouchHold = false
end))

local function isPartVisible(cam: Camera, targetChar: Model, targetPart: BasePart): boolean
	local origin = cam.CFrame.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local localChar = getCharacter()
	params.FilterDescendantsInstances = if localChar then { localChar } else {}
	params.IgnoreWater = true
	local result = Workspace:Raycast(origin, targetPart.Position - origin, params)
	return not result or result.Instance:IsDescendantOf(targetChar)
end

local function findBestAimTarget(cam: Camera): BasePart?
	-- WorldToScreenPoint ใช้พิกัด viewport จึงเทียบกับกลาง viewport โดยตรง
	local center = cam.ViewportSize * 0.5
	if center.X <= 0 or center.Y <= 0 then
		center = ScreenGui.AbsoluteSize * 0.5
	end
	local bestPart: BasePart? = nil
	local bestDist = State.AimFov

	local function evaluateModel(model: Model?)
		if not model or not model.Parent or model == LocalPlayer.Character then return end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then return end
		local partInst = model:FindFirstChild(State.AimTargetPart) or model:FindFirstChild("HumanoidRootPart")
		if not partInst or not partInst:IsA("BasePart") then return end
		local screenPos, onScreen = cam:WorldToScreenPoint(partInst.Position)
		if not onScreen or screenPos.Z <= 0 then return end
		local dist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
		if dist > State.AimFov or dist >= bestDist then return end
		if State.AimWallCheck and not isPartVisible(cam, model, partInst) then return end
		bestDist = dist
		bestPart = partInst
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			evaluateModel(player.Character)
		end
	end
	if State.AimIncludeNPCs then
		for _, npcModel in ipairs(cachedNpcs) do
			evaluateModel(npcModel)
		end
	end
	return bestPart
end

local function stopAimLoopIfUnused()
	if not State.AimEnabled and not State.HitAllEnabled then
		if aimStepBound then
			pcall(function() RunService:UnbindFromRenderStep(AIM_BIND_NAME) end)
			aimStepBound = false
		end
	end
	if not State.AimEnabled then
		aimTouchHold = false
		FovCircleStroke.Color = Color3.fromRGB(95, 195, 255)
		setCrosshairColor(Color3.fromRGB(115, 235, 255))
	end
	updateAimVisuals()
end

local function ensureAimLoopRunning()
	if aimStepBound then
		updateAimVisuals()
		return
	end
	if State.AimIncludeNPCs then refreshNpcCache(true) end
	updateAimVisuals()

	RunService:BindToRenderStep(AIM_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		if cleanedUp then return end

		-- ยิงรัว Global Hit-All ขณะกดค้างยิง
		if State.HitAllEnabled and ((aimFireHeld and UserInputService:GetFocusedTextBox() == nil) or hitAllTouchHold) then
			triggerGlobalHitAll()
		end

		if not State.AimEnabled then return end
		local cam = Workspace.CurrentCamera
		if not cam then return end
		if State.AimIncludeNPCs then refreshNpcCache(false) end

		local shouldLock = true
		if State.AimHoldMode then
			shouldLock = ((UserInputService:GetFocusedTextBox() == nil) and aimFireHeld) or aimTouchHold
		end

		if not shouldLock then
			FovCircleStroke.Color = Color3.fromRGB(95, 195, 255)
			setCrosshairColor(Color3.fromRGB(115, 235, 255))
			return
		end

		local targetPart = findBestAimTarget(cam)
		if targetPart then
			FovCircleStroke.Color = Color3.fromRGB(70, 235, 145)
			setCrosshairColor(Color3.fromRGB(70, 235, 145))
			local desiredCFrame = CFrame.lookAt(cam.CFrame.Position, targetPart.Position)
			if State.AimSmoothness >= 0.99 then
				cam.CFrame = desiredCFrame
			else
				local alpha = 1 - math.pow(1 - State.AimSmoothness, math.clamp(dt * 60, 0.1, 4))
				cam.CFrame = cam.CFrame:Lerp(desiredCFrame, alpha)
			end
		else
			FovCircleStroke.Color = Color3.fromRGB(95, 195, 255)
			setCrosshairColor(Color3.fromRGB(115, 235, 255))
		end
	end)
	aimStepBound = true
end

local function setAimEnabled(enabled: boolean)
	State.AimEnabled = enabled
	if enabled then
		ensureAimLoopRunning()
		setLog("Lock-On เปิดแล้ว (คลิกซ้ายยิงเพื่อล็อกในวง)", "success")
	else
		stopAimLoopIfUnused()
		setLog("Lock-On ปิดแล้ว")
	end
	refreshLanguageUI()
end

local function setHitAllEnabled(enabled: boolean)
	State.HitAllEnabled = enabled
	if enabled then
		ensureAimLoopRunning()
		setLog("ยิงโดนทุกคนทั้งแมพเปิดแล้ว!", "success")
	else
		hitAllTouchHold = false
		stopAimLoopIfUnused()
		setLog("ปิดยิงโดนทุกคนทั้งแมพแล้ว")
	end
	refreshLanguageUI()
end

local function applyAimSettings()
	local fovVal = tonumber(AimFovBox.Text)
	local smoothVal = tonumber(AimSmoothBox.Text)
	local dmgVal = tonumber(HitAllDmgBox.Text)
	if not fovVal or not smoothVal or not dmgVal then
		setLog("กรุณากรอก FOV / Smoothness / Damage เป็นตัวเลข", "warning")
		return
	end
	State.AimFov = math.clamp(math.round(fovVal), 40, 400)
	State.AimSmoothness = math.clamp(smoothVal, 0.05, 1)
	State.HitAllDamage = math.clamp(math.round(dmgVal), 1, 10000)
	AimFovBox.Text = tostring(State.AimFov)
	AimSmoothBox.Text = tostring(State.AimSmoothness)
	HitAllDmgBox.Text = tostring(State.HitAllDamage)
	updateAimVisuals()
	refreshLanguageUI()
	setLog("บันทึกค่าล็อกเป้า & ดาเมจแล้ว", "success")
end

-- =========================
-- ระบบ Fly, Speed, JumpPower, Infinite Jump
-- =========================
local savedAutoRotate: boolean? = nil

local function stopFly()
	flyConn = disconnectConnection(flyConn)
	flyTouchUp = false
	flyTouchDown = false
	MobileFlyControls.Visible = false
	FlyUpBtn.BackgroundColor3 = Color3.fromRGB(23, 38, 58)
	FlyDownBtn.BackgroundColor3 = Color3.fromRGB(23, 38, 58)
	if flyBodyVelocity then flyBodyVelocity:Destroy(); flyBodyVelocity = nil end
	if flyBodyGyro then flyBodyGyro:Destroy(); flyBodyGyro = nil end
	local humanoid = getHumanoid(getCharacter())
	if humanoid then
		humanoid.PlatformStand = false
		if savedAutoRotate ~= nil then humanoid.AutoRotate = savedAutoRotate end
	end
	savedAutoRotate = nil
end

local function startFly(): boolean
	local character = getCharacter()
	local root = getRootPart(character)
	local humanoid = getHumanoid(character)
	if not root or not humanoid then
		setLog("ไม่พบตัวละครสำหรับเปิด Fly", "warning")
		return false
	end

	stopFly()
	savedAutoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true

	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e6, 1e6, 1e6)
	bv.P = 1e4
	bv.Velocity = Vector3.zero
	bv.Parent = root
	flyBodyVelocity = bv

	local bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
	bg.P = 1e4
	bg.CFrame = root.CFrame
	bg.Parent = root
	flyBodyGyro = bg

	State.FlyEnabled = true
	MobileFlyControls.Visible = isTouchDevice

	local conn = RunService.RenderStepped:Connect(function()
		if not State.FlyEnabled or bv.Parent ~= root or bg.Parent ~= root then return end
		local currentChar = getCharacter()
		local currentRoot = getRootPart(currentChar)
		local currentHum = getHumanoid(currentChar)
		local cam = Workspace.CurrentCamera
		if not currentRoot or currentRoot ~= root or not currentHum or not cam then return end

		local lookVec = cam.CFrame.LookVector
		local rightVec = cam.CFrame.RightVector
		local direction = Vector3.zero
		local typing = UserInputService:GetFocusedTextBox() ~= nil

		if not typing then
			if UserInputService:IsKeyDown(Enum.KeyCode.W) then direction += lookVec end
			if UserInputService:IsKeyDown(Enum.KeyCode.S) then direction -= lookVec end
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then direction += rightVec end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then direction -= rightVec end
		end
		if direction.Magnitude < 0.01 then
			local moveDir = currentHum.MoveDirection
			if moveDir.Magnitude > 0.01 then
				local flatLook = Vector3.new(lookVec.X, 0, lookVec.Z)
				flatLook = if flatLook.Magnitude > 0.001 then flatLook.Unit else Vector3.new(0, 0, -1)
				local flatRight = Vector3.new(rightVec.X, 0, rightVec.Z)
				flatRight = if flatRight.Magnitude > 0.001 then flatRight.Unit else Vector3.new(1, 0, 0)
				direction = (lookVec * moveDir:Dot(flatLook)) + (rightVec * moveDir:Dot(flatRight))
			end
		end
		local goUp = flyTouchUp or (not typing and UserInputService:IsKeyDown(Enum.KeyCode.Space))
		local goDown = flyTouchDown or (not typing and (UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)))
		if goUp then direction += Vector3.yAxis end
		if goDown then direction -= Vector3.yAxis end

		if direction.Magnitude > 0 then
			direction = direction.Unit * State.FlySpeed
		end
		bv.Velocity = direction
		bg.CFrame = cam.CFrame
	end)
	flyConn = conn
	trackConn(conn)
	return true
end

local function setFlyEnabled(enabled: boolean)
	if enabled then
		if startFly() then setLog("Fly เปิดแล้ว", "success") end
	else
		State.FlyEnabled = false
		stopFly()
		setLog("Fly ปิดแล้ว")
	end
	refreshLanguageUI()
end

local function setSpeedEnabled(enabled: boolean)
	local humanoid = getHumanoid(getCharacter())
	if enabled then
		if not humanoid then setLog("ไม่พบ Humanoid", "warning"); return end
		if savedWalkSpeed == nil then
			savedWalkSpeed = humanoid.WalkSpeed
			State.DefaultWalkSpeed = humanoid.WalkSpeed
		end
		State.SpeedEnabled = true
		humanoid.WalkSpeed = State.WalkSpeed
		setLog("WalkSpeed = " .. tostring(State.WalkSpeed), "success")
	else
		State.SpeedEnabled = false
		if humanoid and savedWalkSpeed ~= nil then humanoid.WalkSpeed = savedWalkSpeed end
		savedWalkSpeed = nil
		setLog("คืนค่า WalkSpeed แล้ว")
	end
	refreshLanguageUI()
end

local function setJumpEnabled(enabled: boolean)
	local humanoid = getHumanoid(getCharacter())
	if enabled then
		if not humanoid then setLog("ไม่พบ Humanoid", "warning"); return end
		if savedJumpPower == nil then
			savedUseJumpPower = humanoid.UseJumpPower
			savedJumpPower = humanoid.JumpPower
		end
		State.JumpEnabled = true
		humanoid.UseJumpPower = true
		humanoid.JumpPower = State.JumpPower
		setLog("JumpPower = " .. tostring(State.JumpPower), "success")
	else
		State.JumpEnabled = false
		if humanoid then
			if savedJumpPower ~= nil then humanoid.JumpPower = savedJumpPower end
			if savedUseJumpPower ~= nil then humanoid.UseJumpPower = savedUseJumpPower end
		end
		savedJumpPower = nil
		savedUseJumpPower = nil
		setLog("คืนค่าแรงกระโดดแล้ว")
	end
	refreshLanguageUI()
end

-- Infinite Jump (รองรับทั้ง Space บน PC และปุ่มกระโดดบนมือถือ)
trackConn(UserInputService.JumpRequest:Connect(function()
	if cleanedUp or not State.InfJumpEnabled then return end
	local hum = getHumanoid(getCharacter())
	if hum and hum.Health > 0 then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

-- =========================
-- Local Invisible, Noclip, AFK, Clay Graphics, FPS/Ping, Waypoints, Bot
-- =========================
local function readVisualEnabled(instance: Instance): boolean?
	if instance:IsA("ParticleEmitter") or instance:IsA("Trail") or instance:IsA("Beam")
		or instance:IsA("Fire") or instance:IsA("Smoke") or instance:IsA("Sparkles")
		or instance:IsA("Highlight") or instance:IsA("BillboardGui") or instance:IsA("SurfaceGui")
		or instance:IsA("PointLight") or instance:IsA("SpotLight") or instance:IsA("SurfaceLight") then
		return (instance :: any).Enabled
	end
	return nil
end

local function hideCharacterVisual(instance: Instance)
	if instance:IsA("BasePart") then
		if savedTransparency[instance] == nil then savedTransparency[instance] = instance.LocalTransparencyModifier end
		instance.LocalTransparencyModifier = 1
	elseif instance:IsA("Decal") then
		if savedDecals[instance] == nil then savedDecals[instance] = instance.Transparency end
		instance.Transparency = 1
	elseif instance:IsA("Texture") then
		if savedDecals[instance] == nil then savedDecals[instance] = instance.Transparency end
		instance.Transparency = 1
	else
		local wasEnabled = readVisualEnabled(instance)
		if wasEnabled ~= nil then
			if savedVisualEnabled[instance] == nil then savedVisualEnabled[instance] = wasEnabled end
			(instance :: any).Enabled = false
		end
	end
end

local function restoreInvisibility()
	invisDescendantConn = disconnectConnection(invisDescendantConn)
	for part, trans in pairs(savedTransparency) do
		if part.Parent then part.LocalTransparencyModifier = trans end
	end
	for inst, trans in pairs(savedDecals) do
		if inst.Parent then
			if inst:IsA("Decal") then inst.Transparency = trans
			elseif inst:IsA("Texture") then inst.Transparency = trans end
		end
	end
	for inst, was in pairs(savedVisualEnabled) do
		if inst.Parent then (inst :: any).Enabled = was end
	end
	table.clear(savedTransparency)
	table.clear(savedDecals)
	table.clear(savedVisualEnabled)
end

local function applyInvisibilityToCharacter(character: Model)
	invisDescendantConn = disconnectConnection(invisDescendantConn)
	for _, inst in ipairs(character:GetDescendants()) do hideCharacterVisual(inst) end
	local conn = character.DescendantAdded:Connect(hideCharacterVisual)
	invisDescendantConn = conn
	trackConn(conn)
end

local function setInvisEnabled(enabled: boolean)
	if enabled then
		local char = getCharacter()
		if not char then State.InvisEnabled = false; setLog("ไม่พบตัวละคร", "warning")
		else State.InvisEnabled = true; applyInvisibilityToCharacter(char); setLog("ล่องหนเฉพาะหน้าจอเปิดแล้ว", "warning") end
	else
		State.InvisEnabled = false
		restoreInvisibility()
		setLog("ปิดล่องหนเฉพาะหน้าจอแล้ว")
	end
	refreshLanguageUI()
end

local function applyNoclipToCharacter()
	local char = getCharacter()
	if not char then return end
	for _, inst in ipairs(char:GetDescendants()) do
		if inst:IsA("BasePart") then
			if savedCanCollide[inst] == nil then savedCanCollide[inst] = inst.CanCollide end
			inst.CanCollide = false
		end
	end
end

local function restoreNoclip()
	noclipConn = disconnectConnection(noclipConn)
	for part, col in pairs(savedCanCollide) do
		if part.Parent then part.CanCollide = col end
	end
	table.clear(savedCanCollide)
end

local function setNoclipEnabled(enabled: boolean)
	noclipConn = disconnectConnection(noclipConn)
	State.NoclipEnabled = enabled
	if enabled then
		applyNoclipToCharacter()
		local conn = RunService.Stepped:Connect(function()
			if State.NoclipEnabled then applyNoclipToCharacter() end
		end)
		noclipConn = conn
		trackConn(conn)
		setLog("Noclip เปิดแล้ว", "success")
	else
		restoreNoclip()
		setLog("Noclip ปิดแล้ว")
	end
	refreshLanguageUI()
end

local function setAntiAfkEnabled(enabled: boolean)
	antiAfkConn = disconnectConnection(antiAfkConn)
	State.AntiAfkEnabled = enabled
	if enabled then
		local conn = LocalPlayer.Idled:Connect(function() setLog("ตรวจพบสถานะ Idle", "warning") end)
		antiAfkConn = conn
		trackConn(conn)
		setLog("เปิดตัวตรวจจับ AFK แล้ว", "success")
	else
		setLog("ปิดตัวตรวจจับ AFK แล้ว")
	end
	refreshLanguageUI()
end

local function setFullbrightEnabled(enabled: boolean)
	State.FullbrightEnabled = enabled
	syncLighting()
	setLog(enabled and "Fullbright เปิดแล้ว" or "ปิด Fullbright แล้ว", enabled and "success" or nil)
	refreshLanguageUI()
end

local function applyClayToInstance(instance: Instance)
	local localChar = LocalPlayer.Character
	if localChar and instance:IsDescendantOf(localChar) then return end
	if instance:IsA("Terrain") then return end
	if instance:IsA("BasePart") then
		if savedParts[instance] == nil then
			savedParts[instance] = { Material = instance.Material, Reflectance = instance.Reflectance, CastShadow = instance.CastShadow }
		end
		pcall(function()
			instance.Material = Enum.Material.SmoothPlastic
			instance.Reflectance = 0
			instance.CastShadow = false
		end)
	elseif instance:IsA("Texture") then
		if savedTextures[instance] == nil then savedTextures[instance] = instance.Transparency end
		instance.Transparency = 1
	elseif instance:IsA("Decal") then
		if savedClayDecals[instance] == nil then savedClayDecals[instance] = instance.Transparency end
		instance.Transparency = 1
	elseif instance:IsA("Atmosphere") then
		if savedAtmospheres[instance] == nil then savedAtmospheres[instance] = instance.Density end
		pcall(function() instance.Density = 0 end)
	elseif instance:IsA("PostEffect") or instance:IsA("ParticleEmitter") or instance:IsA("Trail")
		or instance:IsA("Beam") or instance:IsA("Smoke") or instance:IsA("Fire") or instance:IsA("Sparkles") then
		local dyn = instance :: any
		if savedEffects[instance] == nil then savedEffects[instance] = dyn.Enabled end
		pcall(function() dyn.Enabled = false end)
	end
end

local function restoreClayGraphics()
	clayWorkspaceConn = disconnectConnection(clayWorkspaceConn)
	clayLightingConn = disconnectConnection(clayLightingConn)
	for part, props in pairs(savedParts) do
		if part.Parent then
			pcall(function()
				part.Material = props.Material
				part.Reflectance = props.Reflectance
				part.CastShadow = props.CastShadow
			end)
		end
	end
	for dec, t in pairs(savedClayDecals) do if dec.Parent then pcall(function() dec.Transparency = t end) end end
	for tex, t in pairs(savedTextures) do if tex.Parent then pcall(function() tex.Transparency = t end) end end
	for fx, en in pairs(savedEffects) do if fx.Parent then pcall(function() (fx :: any).Enabled = en end) end end
	for atm, d in pairs(savedAtmospheres) do if atm.Parent then pcall(function() atm.Density = d end) end end
	table.clear(savedParts); table.clear(savedClayDecals); table.clear(savedTextures)
	table.clear(savedEffects); table.clear(savedAtmospheres)
end

local function setPotatoEnabled(enabled: boolean)
	clayWorkspaceConn = disconnectConnection(clayWorkspaceConn)
	clayLightingConn = disconnectConnection(clayLightingConn)
	State.PotatoEnabled = enabled
	if enabled then
		for _, inst in ipairs(Workspace:GetDescendants()) do applyClayToInstance(inst) end
		for _, inst in ipairs(Lighting:GetDescendants()) do applyClayToInstance(inst) end
		local wsC = Workspace.DescendantAdded:Connect(applyClayToInstance)
		local ltC = Lighting.DescendantAdded:Connect(applyClayToInstance)
		clayWorkspaceConn = wsC; clayLightingConn = ltC
		trackConn(wsC); trackConn(ltC)
		syncLighting()
		setLog("Clay Graphics เปิดแล้ว", "success")
	else
		restoreClayGraphics()
		syncLighting()
		setLog("คืนค่ากราฟิกเดิมแล้ว")
	end
	refreshLanguageUI()
end

local function readPing(): string
	local ok, value = pcall(function()
		return math.round((Stats :: any).Network.ServerStatsItem["Data Ping"]:GetValue())
	end)
	return if ok and type(value) == "number" then tostring(value) else "--"
end

local function setPerfHudEnabled(enabled: boolean)
	State.PerfHudEnabled = enabled
	PerfLabel.Visible = enabled
	perfConn = disconnectConnection(perfConn)
	if enabled then
		local frames, elapsed = 0, 0
		local conn = RunService.RenderStepped:Connect(function(dt)
			frames += 1; elapsed += dt
			if elapsed >= 0.5 then
				PerfLabel.Text = string.format("FPS: %d | PING: %s ms", math.round(frames / elapsed), readPing())
				frames = 0; elapsed = 0
			end
		end)
		perfConn = conn
		trackConn(conn)
	end
	refreshLanguageUI()
end

local function applyFov()
	local value = tonumber(FovBox.Text)
	if not value or value < 70 or value > 120 then
		setLog("FOV ต้องอยู่ระหว่าง 70 - 120", "warning")
		return
	end
	local cam = Workspace.CurrentCamera
	if cam then cam.FieldOfView = value; setLog("FOV = " .. tostring(value), "success") end
end

local function resetFov()
	local cam = Workspace.CurrentCamera
	if cam then cam.FieldOfView = defaultFov end
	FovBox.Text = tostring(math.round(defaultFov))
end

local waypointOrder: { WaypointKey } = { "A", "B", "C" }
local function saveWaypoint(key: WaypointKey)
	local root = getRootPart(getCharacter())
	if not root then setLog("ไม่พบตัวละคร", "warning"); return end
	State.Waypoints[key] = root.CFrame
	setLog("บันทึกจุด " .. key .. " แล้ว", "success")
end

local function goToWaypoint(key: WaypointKey)
	local target = State.Waypoints[key]
	local char = getCharacter()
	local root = getRootPart(char)
	if not target or not char or not root then setLog("ยังไม่มีจุด " .. key, "warning"); return end
	char:PivotTo(target)
	root.AssemblyLinearVelocity = Vector3.zero
	setLog("วาร์ปไปจุด " .. key .. " แล้ว", "success")
end

local function applyBotDelay(silent: boolean?): boolean
	local value = tonumber(BotDelayBox.Text)
	if not value or value < 0.1 or value > 30 then
		if not silent then setLog("เวลาหน่วงต้องอยู่ระหว่าง 0.1 - 30 วิ", "warning") end
		BotDelayBox.Text = tostring(State.BotDelay)
		return false
	end
	State.BotDelay = value
	BotDelayBox.Text = tostring(value)
	if not silent then setLog("เวลาหน่วง = " .. tostring(value) .. " วิ", "success") end
	return true
end

local function stopBot()
	State.BotEnabled = false
	botSessionId += 1
	local hum = getHumanoid(getCharacter())
	local root = getRootPart(getCharacter())
	if hum and root then hum:MoveTo(root.Position) end
	refreshLanguageUI()
end

local function startBot()
	applyBotDelay(true)
	local hasWp = false
	for _, key in ipairs(waypointOrder) do if State.Waypoints[key] then hasWp = true; break end end
	if not hasWp then setLog(tr("BotNoWaypoint"), "warning"); return end
	if not getHumanoid(getCharacter()) then setLog(tr("BotNoCharacter"), "warning"); return end

	State.BotEnabled = true
	botSessionId += 1
	local thisSession = botSessionId
	refreshLanguageUI()
	setLog("Bot เริ่มทำงานแล้ว", "success")

	task.spawn(function()
		while not cleanedUp and State.BotEnabled and botSessionId == thisSession do
			for _, key in ipairs(waypointOrder) do
				if cleanedUp or not State.BotEnabled or botSessionId ~= thisSession then break end
				local target = State.Waypoints[key]
				if target then
					local hum = getHumanoid(getCharacter())
					local root = getRootPart(getCharacter())
					if hum and root then
						hum:MoveTo(target.Position)
						local t0 = os.clock()
						while State.BotEnabled and botSessionId == thisSession
							and root.Parent and (root.Position - target.Position).Magnitude > 3
							and os.clock() - t0 < 20 do
							task.wait(0.1)
						end
					end
					if not State.BotEnabled or botSessionId ~= thisSession then break end
					task.wait(State.BotDelay)
				end
			end
			task.wait(0.05)
		end
	end)
end

local function applyMovementSettings()
	local flyVal = tonumber(FlySpeedBox.Text)
	local walkVal = tonumber(WalkSpeedBox.Text)
	local jumpVal = tonumber(JumpPowerBox.Text)
	if not flyVal or not walkVal or not jumpVal then
		setLog("กรุณากรอกค่าเป็นตัวเลขทั้งหมด", "warning")
		return
	end
	State.FlySpeed = math.clamp(flyVal, 1, 250)
	State.WalkSpeed = math.clamp(walkVal, 1, 150)
	State.JumpPower = math.clamp(jumpVal, 20, 250)
	FlySpeedBox.Text = tostring(State.FlySpeed)
	WalkSpeedBox.Text = tostring(State.WalkSpeed)
	JumpPowerBox.Text = tostring(State.JumpPower)
	local hum = getHumanoid(getCharacter())
	if hum then
		if State.SpeedEnabled then hum.WalkSpeed = State.WalkSpeed end
		if State.JumpEnabled then hum.UseJumpPower = true; hum.JumpPower = State.JumpPower end
	end
	refreshLanguageUI()
	setLog("บันทึกค่าความเร็ว / กระโดดแล้ว", "success")
end

-- Server Admin Toggles
local function setServerInvisEnabled(enabled: boolean)
	if not fireAdmin("ServerInvis", enabled) then return end
	State.ServerInvisEnabled = enabled
	setLog(enabled and "ล่องหนจริงเปิดแล้ว (เพื่อนไม่เห็น)" or "ปิดล่องหนจริงแล้ว", enabled and "success" or nil)
	refreshLanguageUI()
end

local function setGodModeEnabled(enabled: boolean)
	if not fireAdmin("GodMode", enabled) then return end
	State.GodModeEnabled = enabled
	setLog(enabled and "โหมดอมตะเปิดแล้ว" or "ปิดโหมดอมตะแล้ว", enabled and "success" or nil)
	refreshLanguageUI()
end

-- ปิดทุกอย่าง & Cleanup
local function disableAllFeatures()
	suppressNotifications = true
	setFlyEnabled(false)
	setSpeedEnabled(false)
	setJumpEnabled(false)
	State.InfJumpEnabled = false
	setInvisEnabled(false)
	setNoclipEnabled(false)
	setAntiAfkEnabled(false)
	State.CrosshairEnabled = false
	State.ClickTpEnabled = false
	setHitAllEnabled(false)
	setAimEnabled(false)
	setEspEnabled(false)
	if State.ServerInvisEnabled then setServerInvisEnabled(false) end
	if State.GodModeEnabled then setGodModeEnabled(false) end
	stopSpectate(true)
	setFullbrightEnabled(false)
	setPotatoEnabled(false)
	setPerfHudEnabled(false)
	stopBot()
	resetFov()
	aimFireHeld = false
	aimTouchHold = false
	hitAllTouchHold = false
	updateAimVisuals()
	suppressNotifications = false
	refreshLanguageUI()
	setLog("ปิดระบบทั้งหมดแล้ว", "success")
end

local function cleanupAll()
	if cleanedUp then return end
	cleanedUp = true
	botSessionId += 1
	State.BotEnabled = false
	State.AimEnabled = false
	State.HitAllEnabled = false
	aimFireHeld = false
	aimTouchHold = false
	hitAllTouchHold = false
	stopAimLoopIfUnused()
	State.EspEnabled = false
	clearAllEsp()
	stopSpectate(true)
	if State.ServerInvisEnabled and AdminRemote then
		pcall(function()
			if AdminRemote then AdminRemote:FireServer("ServerInvis", false) end
		end)
	end
	if State.GodModeEnabled and AdminRemote then
		pcall(function()
			if AdminRemote then AdminRemote:FireServer("GodMode", false) end
		end)
	end
	State.FlyEnabled = false
	stopFly()
	setSpeedEnabled(false)
	setJumpEnabled(false)
	State.InfJumpEnabled = false
	State.InvisEnabled = false
	restoreInvisibility()
	State.NoclipEnabled = false
	restoreNoclip()
	State.AntiAfkEnabled = false
	restoreClayGraphics()
	State.FullbrightEnabled = false
	State.PotatoEnabled = false
	syncLighting()
	resetFov()
	clearToolConns()
	for _, c in ipairs(trackedConnections) do
		if c.Connected then c:Disconnect() end
	end
	table.clear(trackedConnections)
end

-- ผูกปุ่มทั้งหมด
trackConn(MoveTabBtn.Activated:Connect(function() switchTab("Move") end))
trackConn(AimTabBtn.Activated:Connect(function() switchTab("Aim") end))
trackConn(EspTabBtn.Activated:Connect(function() switchTab("ESP") end))
trackConn(PlayersTabBtn.Activated:Connect(function() rebuildPlayerList(); switchTab("Players") end))
trackConn(AdminTabBtn.Activated:Connect(function() switchTab("Admin") end))
trackConn(ToolsTabBtn.Activated:Connect(function() switchTab("Tools") end))
trackConn(BotTabBtn.Activated:Connect(function() switchTab("Bot") end))
trackConn(MonitorTabBtn.Activated:Connect(function() switchTab("Monitor") end))
trackConn(KeybindsTabBtn.Activated:Connect(function() switchTab("Keybinds") end))
trackConn(SettingsTabBtn.Activated:Connect(function() switchTab("Settings") end))

trackConn(LangBtn.Activated:Connect(function()
	State.Lang = if State.Lang == "TH" then "EN" else "TH"
	rebuildPlayerList()
	refreshLanguageUI()
end))
trackConn(MinBtn.Activated:Connect(function() MainFrame.Visible = false; MiniButton.Visible = true end))
trackConn(MiniButton.Activated:Connect(function()
	if wasMiniDragged() then return end
	MiniButton.Visible = false; MainFrame.Visible = true
end))
trackConn(CloseBtn.Activated:Connect(function() cleanupAll(); ScreenGui:Destroy() end))

-- Move
trackConn(FlyBtn.Activated:Connect(function() setFlyEnabled(not State.FlyEnabled) end))
trackConn(SpeedBtn.Activated:Connect(function() setSpeedEnabled(not State.SpeedEnabled) end))
trackConn(JumpBtn.Activated:Connect(function() setJumpEnabled(not State.JumpEnabled) end))
trackConn(InfJumpBtn.Activated:Connect(function() State.InfJumpEnabled = not State.InfJumpEnabled; refreshLanguageUI() end))
trackConn(InvisBtn.Activated:Connect(function() setInvisEnabled(not State.InvisEnabled) end))
trackConn(NoclipBtn.Activated:Connect(function() setNoclipEnabled(not State.NoclipEnabled) end))
trackConn(AntiAfkBtn.Activated:Connect(function() setAntiAfkEnabled(not State.AntiAfkEnabled) end))

-- Aim & Global Hit-All
trackConn(AimToggleBtn.Activated:Connect(function() setAimEnabled(not State.AimEnabled) end))
trackConn(HitAllToggleBtn.Activated:Connect(function() setHitAllEnabled(not State.HitAllEnabled) end))
trackConn(CrosshairBtn.Activated:Connect(function()
	State.CrosshairEnabled = not State.CrosshairEnabled
	updateAimVisuals(); refreshLanguageUI()
end))
trackConn(AimPartBtn.Activated:Connect(function()
	State.AimTargetPart = if State.AimTargetPart == "Head" then "HumanoidRootPart" else "Head"
	refreshLanguageUI()
end))
trackConn(AimModeBtn.Activated:Connect(function()
	State.AimHoldMode = not State.AimHoldMode
	updateAimVisuals(); refreshLanguageUI()
end))
trackConn(AimWallBtn.Activated:Connect(function() State.AimWallCheck = not State.AimWallCheck; refreshLanguageUI() end))
trackConn(AimFovCircleBtn.Activated:Connect(function()
	State.AimShowFov = not State.AimShowFov
	updateAimVisuals(); refreshLanguageUI()
end))
trackConn(AimNpcBtn.Activated:Connect(function()
	State.AimIncludeNPCs = not State.AimIncludeNPCs
	if State.AimIncludeNPCs then refreshNpcCache(true) end
	refreshLanguageUI()
end))
trackConn(AimApplyBtn.Activated:Connect(applyAimSettings))

-- ESP
trackConn(EspToggleBtn.Activated:Connect(function() setEspEnabled(not State.EspEnabled) end))
trackConn(EspHighlightBtn.Activated:Connect(function() State.EspHighlight = not State.EspHighlight; refreshLanguageUI() end))
trackConn(EspTracersBtn.Activated:Connect(function() State.EspTracers = not State.EspTracers; refreshLanguageUI() end))
trackConn(EspNameBtn.Activated:Connect(function() State.EspName = not State.EspName; refreshLanguageUI() end))
trackConn(EspHealthBtn.Activated:Connect(function() State.EspHealth = not State.EspHealth; refreshLanguageUI() end))
trackConn(EspDistanceBtn.Activated:Connect(function() State.EspDistance = not State.EspDistance; refreshLanguageUI() end))
trackConn(EspTeamColorBtn.Activated:Connect(function() State.EspTeamColor = not State.EspTeamColor; refreshLanguageUI() end))
trackConn(EspNpcBtn.Activated:Connect(function()
	State.EspIncludeNPCs = not State.EspIncludeNPCs
	if State.EspIncludeNPCs then refreshNpcCache(true) end
	refreshLanguageUI()
end))

-- Players & Admin
trackConn(PlayersRefreshBtn.Activated:Connect(rebuildPlayerList))
trackConn(StopSpecBtn.Activated:Connect(function() stopSpectate(false) end))
trackConn(ServerInvisBtn.Activated:Connect(function() setServerInvisEnabled(not State.ServerInvisEnabled) end))
trackConn(GodModeBtn.Activated:Connect(function() setGodModeEnabled(not State.GodModeEnabled) end))
trackConn(HealNowBtn.Activated:Connect(function()
	if fireAdmin("Heal") then setLog("ฮีลเลือดเต็มแล้ว!", "success") end
end))

-- Tools & Bot & Settings
trackConn(ClickTpBtn.Activated:Connect(function()
	State.ClickTpEnabled = not State.ClickTpEnabled
	setLog(State.ClickTpEnabled and "Click-to-TP เปิดแล้ว (คลิกพื้นเพื่อวาร์ป)" or "ปิด Click-to-TP แล้ว")
	refreshLanguageUI()
end))
trackConn(FullbrightBtn.Activated:Connect(function() setFullbrightEnabled(not State.FullbrightEnabled) end))
trackConn(FovApplyBtn.Activated:Connect(applyFov))
for _, key in ipairs(waypointOrder) do
	local k = key
	trackConn(wpSaveButtons[k].Activated:Connect(function() saveWaypoint(k) end))
	trackConn(wpGoButtons[k].Activated:Connect(function() goToWaypoint(k) end))
end
trackConn(BotToggleBtn.Activated:Connect(function()
	if State.BotEnabled then stopBot(); setLog("Bot หยุดแล้ว") else startBot() end
end))
trackConn(BotDelayApplyBtn.Activated:Connect(function() applyBotDelay(false) end))
trackConn(BotDelayBox.FocusLost:Connect(function() applyBotDelay(true) end))

trackConn(ApplyBtn.Activated:Connect(applyMovementSettings))
trackConn(PotatoBtn.Activated:Connect(function() setPotatoEnabled(not State.PotatoEnabled) end))
trackConn(PerfToggleBtn.Activated:Connect(function() setPerfHudEnabled(not State.PerfHudEnabled) end))
trackConn(ThemeBtn.Activated:Connect(function()
	local idx = table.find(themeOrder, State.Theme) or 1
	State.Theme = themeOrder[(idx % #themeOrder) + 1]
	refreshLanguageUI()
end))
trackConn(TransparencyBtn.Activated:Connect(function()
	local idx = table.find(transparencySteps, State.UiTransparency) or 1
	State.UiTransparency = transparencySteps[(idx % #transparencySteps) + 1]
	refreshLanguageUI()
end))
trackConn(DisableAllBtn.Activated:Connect(disableAllFeatures))

-- Keybinds
for _, actionId in ipairs(keybindOrder) do
	local act = actionId
	trackConn(bindButtons[act].Activated:Connect(function()
		waitingForBind = act
		refreshLanguageUI()
		setLog("กดปุ่มคีย์บอร์ดใหม่สำหรับ " .. tr(bindTextKeys[act]))
	end))
end
trackConn(KeybindsResetBtn.Activated:Connect(function()
	Keybinds = table.clone(DefaultKeybinds)
	waitingForBind = nil
	refreshLanguageUI()
	setLog("คืนค่าปุ่มลัดแล้ว", "success")
end))

trackConn(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if cleanedUp or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if waitingForBind then
		if input.KeyCode == Enum.KeyCode.Escape then
			waitingForBind = nil; refreshLanguageUI(); return
		end
		local sel = waitingForBind
		for other, key in pairs(Keybinds) do
			if other ~= sel and key == input.KeyCode then
				setLog("ปุ่มนี้ถูกใช้แล้วโดย " .. tr(bindTextKeys[other]), "warning")
				return
			end
		end
		Keybinds[sel] = input.KeyCode
		waitingForBind = nil
		refreshLanguageUI()
		local keyName = tostring(input.KeyCode):gsub("Enum.KeyCode%.", "")
		setLog(tr("KeyBound") .. ": " .. keyName .. " → " .. tr(bindTextKeys[sel]), "success")
		return
	end
	if gameProcessed or UserInputService:GetFocusedTextBox() then return end
	for act, key in pairs(Keybinds) do
		if input.KeyCode == key then
			if act == "ToggleUI" then MainFrame.Visible = not MainFrame.Visible; MiniButton.Visible = not MainFrame.Visible
			elseif act == "Fly" then setFlyEnabled(not State.FlyEnabled)
			elseif act == "Speed" then setSpeedEnabled(not State.SpeedEnabled)
			elseif act == "Noclip" then setNoclipEnabled(not State.NoclipEnabled)
			elseif act == "Aim" then setAimEnabled(not State.AimEnabled)
			elseif act == "ESP" then setEspEnabled(not State.EspEnabled)
			elseif act == "Bot" then if State.BotEnabled then stopBot() else startBot() end
			end
			return
		end
	end
end))

-- จัดการตอนเกิดใหม่
trackConn(LocalPlayer.CharacterRemoving:Connect(function()
	if State.FlyEnabled then State.FlyEnabled = false; stopFly() end
	if State.SpeedEnabled then State.SpeedEnabled = false; savedWalkSpeed = nil end
	if State.JumpEnabled then State.JumpEnabled = false; savedJumpPower = nil; savedUseJumpPower = nil end
	if State.InvisEnabled then restoreInvisibility() end
	if State.NoclipEnabled then State.NoclipEnabled = false; restoreNoclip() end
	if State.BotEnabled then stopBot() end
	clearToolConns()
	aimFireHeld = false
	aimTouchHold = false
	hitAllTouchHold = false
	refreshLanguageUI()
end))

trackConn(LocalPlayer.CharacterAdded:Connect(function(character)
	bindCharacterTools(character)
	-- ซ่อนทันทีตั้งแต่เฟรมแรกที่เกิดใหม่ (DescendantAdded จะจัดการชิ้นส่วนที่โหลดตามมาทีหลัง)
	if State.InvisEnabled then applyInvisibilityToCharacter(character) end
	task.defer(function()
		if cleanedUp or LocalPlayer.Character ~= character then return end
		if State.InvisEnabled then applyInvisibilityToCharacter(character) end
		if State.ServerInvisEnabled then fireAdmin("ServerInvis", true) end
		if State.GodModeEnabled then fireAdmin("GodMode", true) end
		if State.SpectateUserId then
			local target = Players:GetPlayerByUserId(State.SpectateUserId)
			local targetHum = if target then getHumanoid(target.Character) else nil
			local cam = Workspace.CurrentCamera
			if targetHum and cam then
				cam.CameraSubject = targetHum
			else
				stopSpectate(true)
			end
		end
		refreshLanguageUI()
	end)
end))

if LocalPlayer.Character then
	bindCharacterTools(LocalPlayer.Character)
end

-- เริ่มต้นระบบ
rebuildPlayerList()
refreshLanguageUI()
setPerfHudEnabled(State.PerfHudEnabled)
setLog(tr("Ready"))

trackConn(ScreenGui.Destroying:Connect(cleanupAll))
