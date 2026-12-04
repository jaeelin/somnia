local somnia = {}

somnia.Version = "1.1.0"
somnia.Name = "somnia"

local function GetService(Name)
	local Service = game:GetService(Name)
	if typeof(cloneref) == "function" then
		local Success, Reference = pcall(cloneref, Service)
		if Success and Reference then
			return Reference
		end
	end
	return Service
end

local Services = {
	Players = GetService("Players"),
	RunService = GetService("RunService"),
	UserInputService = GetService("UserInputService"),
	TweenService = GetService("TweenService"),
	HttpService = GetService("HttpService"),
	GuiService = GetService("GuiService"),
	TextService = GetService("TextService"),
	Stats = GetService("Stats"),
}

local LocalPlayer = Services.Players.LocalPlayer

local function ResolveEnvironment()
	if typeof(getgenv) == "function" then
		local Success, Result = pcall(getgenv)
		if Success and typeof(Result) == "table" then
			return Result
		end
	end
	if typeof(shared) == "table" then
		return shared
	end
	return {}
end

local Environment = ResolveEnvironment()

local Util = {}

function Util.Clamp(Value, Minimum, Maximum)
	if Maximum < Minimum then
		Maximum = Minimum
	end
	if Value ~= Value or Value < Minimum then
		return Minimum
	elseif Value > Maximum then
		return Maximum
	end
	return Value
end

function Util.Find(List, Value)
	for Index = 1, #List do
		if List[Index] == Value then
			return Index
		end
	end
	return nil
end

function Util.Copy(List)
	local Result = {}
	for Index = 1, #List do
		Result[Index] = List[Index]
	end
	return Result
end

function Util.Shallow(Map)
	local Result = {}
	for Key, Value in next, Map do
		Result[Key] = Value
	end
	return Result
end

function Util.Options(Value)
	local Kind = typeof(Value)
	if Kind == "table" then
		return Value
	elseif Kind == "string" or Kind == "number" then
		return { Name = tostring(Value), Text = tostring(Value) }
	end
	return {}
end

function Util.Spawn(Callback, ...)
	if typeof(Callback) ~= "function" then
		return
	end
	task.spawn(function(...)
		local Success, Message = xpcall(Callback, debug.traceback, ...)
		if not Success then
			warn("[somnia] " .. tostring(Message))
		end
	end, ...)
end

function Util.Call(Callback, ...)
	if typeof(Callback) ~= "function" then
		return nil
	end
	local Results = table.pack(xpcall(Callback, debug.traceback, ...))
	if not Results[1] then
		warn("[somnia] " .. tostring(Results[2]))
		return nil
	end
	return table.unpack(Results, 2, Results.n)
end

function Util.Channel(Value)
	return math.floor(Util.Clamp(Value, 0, 1) * 255 + 0.5)
end

function Util.ToHex(Color)
	return string.format("%02X%02X%02X", Util.Channel(Color.R), Util.Channel(Color.G), Util.Channel(Color.B))
end

function Util.FromHex(Text)
	if typeof(Text) ~= "string" then
		return nil
	end
	local Digits = string.gsub(Text, "[^%x]", "")
	if #Digits == 3 then
		Digits = string.gsub(Digits, "%x", "%0%0")
	end
	if #Digits ~= 6 then
		return nil
	end
	return Color3.fromRGB(
		tonumber(string.sub(Digits, 1, 2), 16),
		tonumber(string.sub(Digits, 3, 4), 16),
		tonumber(string.sub(Digits, 5, 6), 16)
	)
end

function Util.Luminance(Color)
	return Color.R * 0.2126 + Color.G * 0.7152 + Color.B * 0.0722
end

function Util.ParseColor(Value)
	local Kind = typeof(Value)
	if Kind == "Color3" then
		return Value, nil
	elseif Kind == "string" then
		return Util.FromHex(Value), nil
	elseif Kind == "table" then
		local Color = Value.Color
		if Color == nil then
			Color = Value[1]
		end
		local Alpha = Value.Alpha
		if Alpha == nil then
			Alpha = Value[2]
		end
		if typeof(Color) == "string" then
			Color = Util.FromHex(Color)
		end
		if typeof(Color) ~= "Color3" then
			Color = nil
		end
		return Color, tonumber(Alpha)
	end
	return nil, nil
end

function Util.IsPointer(InputObject)
	local Type = InputObject.UserInputType
	return Type == Enum.UserInputType.MouseButton1 or Type == Enum.UserInputType.Touch
end

local PositionalInputs = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
	[Enum.UserInputType.Touch] = true,
}

Util.MouseOffset = nil

function Util.Calibrate(InputObject)
	if InputObject and InputObject.UserInputType == Enum.UserInputType.MouseMovement then
		local Location = Services.UserInputService:GetMouseLocation()
		local Position = InputObject.Position
		Util.MouseOffset = Vector2.new(Location.X - Position.X, Location.Y - Position.Y)
	end
end

function Util.Pointer(InputObject)
	if InputObject and PositionalInputs[InputObject.UserInputType] then
		local Position = InputObject.Position
		return Vector2.new(Position.X, Position.Y)
	end
	local Location = Services.UserInputService:GetMouseLocation()
	local Offset = Util.MouseOffset
	if not Offset then
		local Success, Inset = pcall(function()
			return Services.GuiService:GetGuiInset()
		end)
		Offset = Success and Inset or Vector2.new(0, 0)
	end
	return Vector2.new(Location.X - Offset.X, Location.Y - Offset.Y)
end

function Util.ToLayer(Layer, Point)
	local Origin = Layer.AbsolutePosition
	return Vector2.new(Point.X - Origin.X, Point.Y - Origin.Y)
end

function Util.InsideRect(Rect, Point)
	return Rect ~= nil and Point.X >= Rect.Min.X and Point.Y >= Rect.Min.Y and Point.X <= Rect.Max.X and Point.Y <= Rect.Max.Y
end

function Util.Inside(Object, Point)
	if not Object or not Object.Parent then
		return false
	end
	local Position = Object.AbsolutePosition
	local Size = Object.AbsoluteSize
	return Point.X >= Position.X and Point.Y >= Position.Y and Point.X <= Position.X + Size.X and Point.Y <= Position.Y + Size.Y
end

local MeasureCache = {}

function Util.Measure(Text, Size, FontItem)
	Text = tostring(Text)
	local Key = FontItem.Name .. "|" .. tostring(Size) .. "|" .. Text
	local Width = MeasureCache[Key]
	if Width then
		return Width
	end
	local Success, Bounds = pcall(function()
		return Services.TextService:GetTextSize(Text, Size, FontItem, Vector2.new(4096, 512))
	end)
	Width = Success and Bounds.X or #Text * Size * 0.55
	MeasureCache[Key] = Width
	return Width
end

function Util.Ping()
	local Success, Value = pcall(function()
		return Services.Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	if Success and typeof(Value) == "number" then
		return math.floor(Value + 0.5)
	end
	local Fallback, Seconds = pcall(function()
		return LocalPlayer:GetNetworkPing()
	end)
	if Fallback and typeof(Seconds) == "number" then
		return math.floor(Seconds * 1000 + 0.5)
	end
	return 0
end

function Util.Duration(Seconds)
	local Total = math.max(0, math.floor(Seconds))
	return string.format("%02d:%02d:%02d", math.floor(Total / 3600), math.floor(Total / 60) % 60, Total % 60)
end

function Util.Clock()
	local Now = os.date("*t")
	local Hour = Now.hour % 12
	if Hour == 0 then
		Hour = 12
	end
	return string.format("%d:%02d:%02d", Hour, Now.min, Now.sec), Now.hour < 12 and "AM" or "PM"
end

function Util.SafeName(Text)
	local Clean = string.gsub(tostring(Text or ""), "[^%w%-_ ]", "")
	Clean = string.gsub(Clean, "^%s+", "")
	Clean = string.gsub(Clean, "%s+$", "")
	return Clean
end

local function ResolveFont(Name, Fallback)
	local Success, Item = pcall(function()
		return Enum.Font[Name]
	end)
	if Success and Item then
		return Item
	end
	return Enum.Font[Fallback]
end

local Typography = {}

local function DefineFont(Key, Name, Fallback)
	local Item = ResolveFont(Name, Fallback)
	local Success, Face = pcall(Font.fromEnum, Item)
	if not Success or not Face then
		Item = Enum.Font[Fallback]
		Face = Font.fromEnum(Item)
	end
	Typography[Key] = { Enum = Item, Face = Face }
end

DefineFont("Regular", "BuilderSans", "Gotham")
DefineFont("Medium", "BuilderSansMedium", "GothamMedium")
DefineFont("Bold", "BuilderSansBold", "GothamBold")
DefineFont("Mono", "RobotoMono", "Code")

local Metrics = {
	Header = 44,
	Footer = 26,
	Row = 28,
	Field = 22,
	Bar = 24,
	Inset = 8,
	Radius = 3,
	Corner = 6,
	Gutter = 20,
	SectionGap = 22,
	RowGap = 2,
	Padding = 16,
	PageTop = 14,
	PageBottom = 18,
	SectionHeader = 26,
	MinWidth = 560,
	MinHeight = 380,
	Width = 760,
	Height = 500,
	Compact = 600,
}

local Motion = {
	Fast = 0.12,
	Base = 0.18,
	Slow = 0.26,
	Scale = 1,
}

local ClassDefaults = {
	Frame = { BackgroundTransparency = 1, BorderSizePixel = 0 },
	TextLabel = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Typography.Regular.Face,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
	},
	TextButton = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = Typography.Regular.Face,
		TextSize = 13,
		Text = "",
		Selectable = false,
	},
	TextBox = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = Typography.Regular.Face,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	},
	ScrollingFrame = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageTransparency = 0.35,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		Selectable = false,
	},
}

local function Create(ClassName, Properties, Children)
	local Object = Instance.new(ClassName)
	local Defaults = ClassDefaults[ClassName]
	if Defaults then
		for Key, Value in next, Defaults do
			Object[Key] = Value
		end
	end
	local Parent
	if Properties then
		for Key, Value in next, Properties do
			if Key == "Parent" then
				Parent = Value
			else
				Object[Key] = Value
			end
		end
	end
	if Children then
		for Index = 1, #Children do
			Children[Index].Parent = Object
		end
	end
	if Parent then
		Object.Parent = Parent
	end
	return Object
end

local function Corner(Radius)
	return Create("UICorner", { CornerRadius = UDim.new(0, Radius) })
end

local function Padding(Top, Right, Bottom, Left)
	return Create("UIPadding", {
		PaddingTop = UDim.new(0, Top or 0),
		PaddingRight = UDim.new(0, Right or Top or 0),
		PaddingBottom = UDim.new(0, Bottom or Top or 0),
		PaddingLeft = UDim.new(0, Left or Right or Top or 0),
	})
end

local function Layout(Properties)
	local Object = Create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Vertical,
		Padding = UDim.new(0, 0),
	})
	if Properties then
		for Key, Value in next, Properties do
			Object[Key] = Value
		end
	end
	return Object
end

local function Outline(Thickness)
	return Create("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Thickness = Thickness or 1,
	})
end

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ Slots = {} }, Signal)
end

function Signal.Connect(Self, Handler)
	local Slots = Self.Slots
	local Connection = { Connected = true }
	function Connection.Disconnect()
		if Connection.Connected then
			Connection.Connected = false
			Slots[Connection] = nil
		end
	end
	Slots[Connection] = Handler
	return Connection
end

function Signal.Fire(Self, ...)
	local Snapshot = {}
	for Connection in next, Self.Slots do
		Snapshot[#Snapshot + 1] = Connection
	end
	for Index = 1, #Snapshot do
		local Handler = Self.Slots[Snapshot[Index]]
		if Handler then
			local Success, Message = xpcall(Handler, debug.traceback, ...)
			if not Success then
				warn("[somnia] " .. tostring(Message))
			end
		end
	end
end

function Signal.Destroy(Self)
	for Connection in next, Self.Slots do
		Connection.Connected = false
	end
	Self.Slots = {}
end

local Maid = {}
Maid.__index = Maid

function Maid.new()
	return setmetatable({ Tasks = {} }, Maid)
end

function Maid.Give(Self, Task)
	if Task ~= nil then
		Self.Tasks[Task] = true
	end
	return Task
end

function Maid.Drop(Self, Task)
	if Task ~= nil then
		Self.Tasks[Task] = nil
	end
end

function Maid.Dispose(Task)
	local Kind = typeof(Task)
	if Kind == "RBXScriptConnection" then
		Task:Disconnect()
	elseif Kind == "Instance" then
		pcall(Task.Destroy, Task)
	elseif Kind == "function" then
		Util.Call(Task)
	elseif Kind == "thread" then
		pcall(task.cancel, Task)
	elseif Kind == "table" then
		if typeof(Task.Disconnect) == "function" then
			Task:Disconnect()
		elseif typeof(Task.Destroy) == "function" then
			Task:Destroy()
		elseif typeof(Task.Clean) == "function" then
			Task:Clean()
		end
	end
end

function Maid.Clean(Self)
	local Tasks = Self.Tasks
	Self.Tasks = {}
	for Task in next, Tasks do
		Maid.Dispose(Task)
	end
end

local ActiveTweens = {}
local TweenInfoCache = {}

local function CancelTween(Object, Property)
	local Map = ActiveTweens[Object]
	if not Map then
		return
	end
	local Handle = Map[Property]
	if Handle then
		Map[Property] = nil
		if next(Map) == nil then
			ActiveTweens[Object] = nil
		end
		pcall(Handle.Cancel, Handle)
	end
end

local function Animate(Object, Duration, Properties, Style, Direction)
	for Property in next, Properties do
		CancelTween(Object, Property)
	end
	Duration = (Duration or 0) * Motion.Scale
	if Duration <= 0 then
		for Property, Value in next, Properties do
			Object[Property] = Value
		end
		return nil
	end
	Style = Style or Enum.EasingStyle.Quint
	Direction = Direction or Enum.EasingDirection.Out
	local Key = tostring(Duration) .. Style.Name .. Direction.Name
	local Info = TweenInfoCache[Key]
	if not Info then
		Info = TweenInfo.new(Duration, Style, Direction)
		TweenInfoCache[Key] = Info
	end
	local Handle = Services.TweenService:Create(Object, Info, Properties)
	local Map = ActiveTweens[Object]
	if not Map then
		Map = {}
		ActiveTweens[Object] = Map
	end
	for Property in next, Properties do
		Map[Property] = Handle
	end
	Handle.Completed:Connect(function()
		local Current = ActiveTweens[Object]
		if Current then
			for Property in next, Properties do
				if Current[Property] == Handle then
					Current[Property] = nil
				end
			end
			if next(Current) == nil then
				ActiveTweens[Object] = nil
			end
		end
	end)
	Handle:Play()
	return Handle
end

local Fader = {}

function Fader.Capture(Root)
	local Records = {}
	local function Visit(Object)
		if Object:IsA("GuiObject") then
			if Object.BackgroundTransparency < 1 then
				Records[#Records + 1] = { Object, "BackgroundTransparency", Object.BackgroundTransparency }
			end
			if Object:IsA("TextLabel") or Object:IsA("TextButton") or Object:IsA("TextBox") then
				if Object.TextTransparency < 1 then
					Records[#Records + 1] = { Object, "TextTransparency", Object.TextTransparency }
				end
			end
		elseif Object:IsA("UIStroke") then
			if Object.Transparency < 1 then
				Records[#Records + 1] = { Object, "Transparency", Object.Transparency }
			end
		end
	end
	Visit(Root)
	local Descendants = Root:GetDescendants()
	for Index = 1, #Descendants do
		Visit(Descendants[Index])
	end
	return Records
end

function Fader.Apply(Records, Hidden, Duration)
	for Index = 1, #Records do
		local Record = Records[Index]
		Animate(Record[1], Duration or 0, { [Record[2]] = Hidden and 1 or Record[3] }, Enum.EasingStyle.Quad)
	end
end

local Keys = {}

local DigitNames = { "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }

local VirtualKeys = {
	[0x01] = "MouseButton1",
	[0x02] = "MouseButton2",
	[0x04] = "MouseButton3",
	[0x08] = "Backspace",
	[0x09] = "Tab",
	[0x0D] = "Return",
	[0x10] = "LeftShift",
	[0x11] = "LeftControl",
	[0x12] = "LeftAlt",
	[0x13] = "Pause",
	[0x14] = "CapsLock",
	[0x1B] = "Escape",
	[0x20] = "Space",
	[0x21] = "PageUp",
	[0x22] = "PageDown",
	[0x23] = "End",
	[0x24] = "Home",
	[0x25] = "Left",
	[0x26] = "Up",
	[0x27] = "Right",
	[0x28] = "Down",
	[0x2C] = "Print",
	[0x2D] = "Insert",
	[0x2E] = "Delete",
	[0x5B] = "LeftSuper",
	[0x5C] = "RightSuper",
	[0x6A] = "KeypadMultiply",
	[0x6B] = "KeypadPlus",
	[0x6D] = "KeypadMinus",
	[0x6E] = "KeypadPeriod",
	[0x6F] = "KeypadDivide",
	[0x90] = "NumLock",
	[0x91] = "ScrollLock",
	[0xA0] = "LeftShift",
	[0xA1] = "RightShift",
	[0xA2] = "LeftControl",
	[0xA3] = "RightControl",
	[0xA4] = "LeftAlt",
	[0xA5] = "RightAlt",
	[0xBA] = "Semicolon",
	[0xBB] = "Equals",
	[0xBC] = "Comma",
	[0xBD] = "Minus",
	[0xBE] = "Period",
	[0xBF] = "Slash",
	[0xC0] = "Backquote",
	[0xDB] = "LeftBracket",
	[0xDC] = "BackSlash",
	[0xDD] = "RightBracket",
	[0xDE] = "Quote",
}

for Index = 0, 9 do
	VirtualKeys[0x30 + Index] = DigitNames[Index + 1]
	VirtualKeys[0x60 + Index] = "Keypad" .. DigitNames[Index + 1]
end

for Index = 0, 25 do
	VirtualKeys[0x41 + Index] = string.char(65 + Index)
end

for Index = 1, 12 do
	VirtualKeys[0x6F + Index] = "F" .. Index
end

local ReverseVirtualKeys = {}

for Code = 0, 255 do
	local Name = VirtualKeys[Code]
	if Name then
		ReverseVirtualKeys[Name] = Code
	end
end

local KeyAliases = {
	MB1 = "MouseButton1",
	MB2 = "MouseButton2",
	MB3 = "MouseButton3",
	M1 = "MouseButton1",
	M2 = "MouseButton2",
	M3 = "MouseButton3",
	LMB = "MouseButton1",
	RMB = "MouseButton2",
	MMB = "MouseButton3",
	Enter = "Return",
	Esc = "Escape",
	Ctrl = "LeftControl",
	Shift = "LeftShift",
	Alt = "LeftAlt",
}

local KeyLabels = {
	LeftShift = "LShift",
	RightShift = "RShift",
	LeftControl = "LCtrl",
	RightControl = "RCtrl",
	LeftAlt = "LAlt",
	RightAlt = "RAlt",
	LeftSuper = "LWin",
	RightSuper = "RWin",
	Return = "Enter",
	Backspace = "Bksp",
	Escape = "Esc",
	CapsLock = "Caps",
	PageUp = "PgUp",
	PageDown = "PgDn",
	Insert = "Ins",
	Delete = "Del",
	Backquote = "`",
	Minus = "-",
	Equals = "=",
	LeftBracket = "[",
	RightBracket = "]",
	BackSlash = "\\",
	Semicolon = ";",
	Quote = "'",
	Comma = ",",
	Period = ".",
	Slash = "/",
	MouseButton1 = "M1",
	MouseButton2 = "M2",
	MouseButton3 = "M3",
	KeypadMultiply = "Num*",
	KeypadPlus = "Num+",
	KeypadMinus = "Num-",
	KeypadPeriod = "Num.",
	KeypadDivide = "Num/",
	KeypadEnter = "NumEnter",
}

for Index = 0, 9 do
	KeyLabels[DigitNames[Index + 1]] = tostring(Index)
	KeyLabels["Keypad" .. DigitNames[Index + 1]] = "Num" .. Index
end

local MouseKeys = {
	MouseButton1 = true,
	MouseButton2 = true,
	MouseButton3 = true,
}

function Keys.FromName(Name)
	Name = KeyAliases[Name] or Name
	if MouseKeys[Name] then
		return Enum.UserInputType[Name]
	end
	local Success, Item = pcall(function()
		return Enum.KeyCode[Name]
	end)
	if Success and Item and Item ~= Enum.KeyCode.Unknown then
		return Item
	end
	if #Name == 1 then
		if string.match(Name, "%a") then
			return Enum.KeyCode[string.upper(Name)]
		elseif string.match(Name, "%d") then
			return Enum.KeyCode[DigitNames[tonumber(Name) + 1]]
		end
	end
	return nil
end

function Keys.Normalize(Value)
	local Kind = typeof(Value)
	if Kind == "EnumItem" then
		if Value.EnumType == Enum.KeyCode then
			if Value == Enum.KeyCode.Unknown then
				return nil
			end
			return Value
		elseif Value.EnumType == Enum.UserInputType and MouseKeys[Value.Name] then
			return Value
		end
		return nil
	elseif Kind == "number" then
		local Name = VirtualKeys[math.floor(Value)]
		if Name then
			return Keys.FromName(Name)
		end
		return nil
	elseif Kind == "string" then
		if Value == "" or Value == "None" then
			return nil
		end
		return Keys.FromName(Value)
	end
	return nil
end

function Keys.Matches(Key, InputObject)
	if not Key then
		return false
	end
	if Key.EnumType == Enum.KeyCode then
		return InputObject.KeyCode == Key
	end
	return InputObject.UserInputType == Key
end

function Keys.IsKeyboard(Key)
	return Key ~= nil and Key.EnumType == Enum.KeyCode
end

function Keys.Label(Key)
	if not Key then
		return "none"
	end
	return KeyLabels[Key.Name] or Key.Name
end

function Keys.VirtualKey(Key)
	if not Key then
		return nil
	end
	return ReverseVirtualKeys[Key.Name]
end

local function RGB(Red, Green, Blue)
	return Color3.fromRGB(Red, Green, Blue)
end

local ThemeLibrary = {
	Graphite = {
		Mode = "Dark",
		Colors = {
			Background = RGB(14, 15, 17),
			Panel = RGB(21, 22, 25),
			Field = RGB(29, 31, 35),
			FieldHover = RGB(37, 39, 44),
			Hover = RGB(22, 23, 26),
			Line = RGB(32, 34, 38),
			LineStrong = RGB(50, 53, 59),
			Text = RGB(233, 235, 238),
			TextDim = RGB(155, 160, 169),
			TextFaint = RGB(98, 103, 112),
			Accent = RGB(186, 230, 104),
			AccentText = RGB(17, 19, 12),
			Positive = RGB(102, 212, 148),
			Warning = RGB(239, 189, 92),
			Negative = RGB(241, 105, 105),
		},
	},
	Onyx = {
		Mode = "Dark",
		Colors = {
			Background = RGB(8, 8, 9),
			Panel = RGB(15, 15, 17),
			Field = RGB(23, 23, 26),
			FieldHover = RGB(31, 31, 35),
			Hover = RGB(16, 16, 18),
			Line = RGB(27, 27, 30),
			LineStrong = RGB(44, 44, 49),
			Text = RGB(238, 238, 240),
			TextDim = RGB(150, 150, 157),
			TextFaint = RGB(92, 92, 99),
			Accent = RGB(238, 238, 240),
			AccentText = RGB(10, 10, 11),
		},
	},
	Slate = {
		Mode = "Dark",
		Colors = {
			Background = RGB(12, 16, 22),
			Panel = RGB(18, 23, 31),
			Field = RGB(25, 31, 41),
			FieldHover = RGB(32, 40, 52),
			Hover = RGB(18, 23, 30),
			Line = RGB(28, 35, 46),
			LineStrong = RGB(44, 54, 69),
			Text = RGB(226, 233, 243),
			TextDim = RGB(143, 156, 175),
			TextFaint = RGB(87, 99, 117),
			Accent = RGB(102, 172, 255),
			AccentText = RGB(8, 14, 24),
		},
	},
	Paper = {
		Mode = "Light",
		Colors = {
			Background = RGB(248, 248, 246),
			Panel = RGB(255, 255, 255),
			Field = RGB(237, 237, 234),
			FieldHover = RGB(227, 227, 223),
			Hover = RGB(241, 241, 238),
			Line = RGB(228, 228, 224),
			LineStrong = RGB(205, 205, 200),
			Text = RGB(23, 23, 26),
			TextDim = RGB(90, 90, 97),
			TextFaint = RGB(146, 146, 151),
			Accent = RGB(40, 98, 232),
			AccentText = RGB(255, 255, 255),
			Positive = RGB(22, 150, 90),
			Warning = RGB(196, 128, 20),
			Negative = RGB(210, 60, 60),
		},
	},
	Dune = {
		Mode = "Light",
		Colors = {
			Background = RGB(245, 241, 234),
			Panel = RGB(251, 248, 243),
			Field = RGB(233, 227, 217),
			FieldHover = RGB(223, 216, 204),
			Hover = RGB(239, 234, 226),
			Line = RGB(225, 218, 207),
			LineStrong = RGB(201, 192, 178),
			Text = RGB(38, 32, 26),
			TextDim = RGB(108, 97, 85),
			TextFaint = RGB(158, 147, 133),
			Accent = RGB(194, 96, 50),
			AccentText = RGB(255, 250, 245),
			Positive = RGB(46, 140, 86),
			Warning = RGB(186, 120, 24),
			Negative = RGB(196, 62, 52),
		},
	},
}

local function DerivePalette(Mode, Background, Text, Accent, Extra)
	local Colors = {
		Background = Background,
		Panel = Mode == "Light" and Background:Lerp(RGB(255, 255, 255), 0.6) or Background:Lerp(Text, 0.04),
		Field = Background:Lerp(Text, 0.07),
		Hover = Background:Lerp(Text, 0.03),
		Line = Background:Lerp(Text, 0.09),
		LineStrong = Background:Lerp(Text, 0.18),
		Text = Text,
		TextDim = Text:Lerp(Background, 0.36),
		TextFaint = Text:Lerp(Background, 0.6),
		Accent = Accent,
		AccentText = Util.Luminance(Accent) > 0.55 and RGB(14, 15, 17) or RGB(255, 255, 255),
	}
	Colors.FieldHover = Colors.Field:Lerp(Text, 0.07)
	if Extra then
		for Key, Value in next, Extra do
			Colors[Key] = Value
		end
	end
	return { Mode = Mode, Colors = Colors }
end

ThemeLibrary.Midnight = DerivePalette("Dark", RGB(13, 14, 26), RGB(228, 230, 245), RGB(139, 124, 255))
ThemeLibrary.Ember = DerivePalette("Dark", RGB(18, 14, 12), RGB(240, 232, 226), RGB(255, 146, 84), { Warning = RGB(250, 204, 92) })
ThemeLibrary.Moss = DerivePalette("Dark", RGB(12, 17, 14), RGB(226, 238, 229), RGB(122, 214, 150))
ThemeLibrary.Plum = DerivePalette("Dark", RGB(19, 13, 20), RGB(240, 228, 240), RGB(226, 124, 214))
ThemeLibrary.Abyss = DerivePalette("Dark", RGB(8, 15, 18), RGB(222, 238, 240), RGB(64, 214, 200))
ThemeLibrary.Signal = DerivePalette("Dark", RGB(16, 16, 18), RGB(236, 236, 240), RGB(245, 86, 98), { Negative = RGB(255, 140, 92) })
ThemeLibrary.Mist = DerivePalette("Light", RGB(240, 244, 246), RGB(22, 30, 36), RGB(14, 132, 140))
ThemeLibrary.Sage = DerivePalette("Light", RGB(241, 244, 238), RGB(28, 36, 28), RGB(62, 140, 84))
ThemeLibrary.Blossom = DerivePalette("Light", RGB(249, 242, 245), RGB(40, 24, 32), RGB(214, 72, 128))

local ThemeOrder = { "Graphite", "Onyx", "Slate", "Midnight", "Ember", "Moss", "Plum", "Abyss", "Signal", "Paper", "Dune", "Mist", "Sage", "Blossom" }

local ThemeColorKeys = { "Background", "Panel", "Field", "Text", "Accent" }

local ThemeEngine = {}
ThemeEngine.__index = ThemeEngine

function ThemeEngine.new(Name, Accent)
	local Self = setmetatable({}, ThemeEngine)
	Self.Bindings = {}
	Self.Changed = Signal.new()
	Self.Name = ThemeLibrary[Name] and Name or "Graphite"
	Self.Accent = typeof(Accent) == "Color3" and Accent or nil
	Self.Overrides = {}
	Self.LastByMode = { Dark = "Graphite", Light = "Paper" }
	Self:Compute()
	return Self
end

function ThemeEngine.Derive(Self, Tokens)
	local Overrides = Self.Overrides
	local Background = Overrides.Background or Tokens.Background
	local Text = Overrides.Text or Tokens.Text
	Tokens.Background = Background
	Tokens.Text = Text
	local BaseChanged = Overrides.Background ~= nil or Overrides.Text ~= nil
	if BaseChanged then
		if Self.Mode == "Light" then
			Tokens.Panel = Background:Lerp(RGB(255, 255, 255), 0.6)
		else
			Tokens.Panel = Background:Lerp(Text, 0.04)
		end
		Tokens.Field = Background:Lerp(Text, 0.07)
		Tokens.Hover = Background:Lerp(Text, 0.03)
		Tokens.Line = Background:Lerp(Text, 0.09)
		Tokens.LineStrong = Background:Lerp(Text, 0.18)
		Tokens.TextDim = Text:Lerp(Background, 0.36)
		Tokens.TextFaint = Text:Lerp(Background, 0.6)
	end
	if Overrides.Panel then
		Tokens.Panel = Overrides.Panel
	end
	if Overrides.Field then
		Tokens.Field = Overrides.Field
	end
	if BaseChanged or Overrides.Field then
		Tokens.FieldHover = Tokens.Field:Lerp(Text, 0.07)
	end
end

function ThemeEngine.Compute(Self)
	local Tokens = {}
	for Key, Value in next, ThemeLibrary.Graphite.Colors do
		Tokens[Key] = Value
	end
	local Definition = ThemeLibrary[Self.Name]
	if Definition.Mode == "Light" then
		for Key, Value in next, ThemeLibrary.Paper.Colors do
			Tokens[Key] = Value
		end
	end
	for Key, Value in next, Definition.Colors do
		Tokens[Key] = Value
	end
	Self.Mode = Definition.Mode
	Self:Derive(Tokens)
	if Self.Accent then
		Tokens.Accent = Self.Accent
		Tokens.AccentText = Util.Luminance(Self.Accent) > 0.55 and RGB(14, 15, 17) or RGB(255, 255, 255)
	end
	Self.Tokens = Tokens
	Self.LastByMode[Definition.Mode] = Self.Name
end

function ThemeEngine.Get(Self, Token)
	return Self.Tokens[Token]
end

function ThemeEngine.Bind(Self, Object, Map)
	local Binding = Self.Bindings[Object]
	if not Binding then
		Binding = {}
		Self.Bindings[Object] = Binding
	end
	for Property, Token in next, Map do
		Binding[Property] = Token
		CancelTween(Object, Property)
		Object[Property] = Self.Tokens[Token]
	end
	return Object
end

function ThemeEngine.Set(Self, Object, Property, Token, Duration)
	local Binding = Self.Bindings[Object]
	if not Binding then
		Binding = {}
		Self.Bindings[Object] = Binding
	end
	if Binding[Property] == Token and not (ActiveTweens[Object] and ActiveTweens[Object][Property]) and Object[Property] == Self.Tokens[Token] then
		return
	end
	Binding[Property] = Token
	Animate(Object, Duration or 0, { [Property] = Self.Tokens[Token] }, Enum.EasingStyle.Quad)
end

function ThemeEngine.Unbind(Self, Root)
	Self.Bindings[Root] = nil
	local Descendants = Root:GetDescendants()
	for Index = 1, #Descendants do
		Self.Bindings[Descendants[Index]] = nil
	end
end

function ThemeEngine.Apply(Self)
	local Stale = {}
	for Object, Binding in next, Self.Bindings do
		if Object.Parent == nil then
			Stale[#Stale + 1] = Object
		else
			for Property, Token in next, Binding do
				CancelTween(Object, Property)
				Object[Property] = Self.Tokens[Token]
			end
		end
	end
	for Index = 1, #Stale do
		Self.Bindings[Stale[Index]] = nil
	end
	Self.Changed:Fire(Self)
end

function ThemeEngine.SetTheme(Self, Name, KeepOverrides)
	if not ThemeLibrary[Name] then
		return false
	end
	Self.Name = Name
	if not KeepOverrides then
		Self.Overrides = {}
	end
	Self:Compute()
	Self:Apply()
	return true
end

function ThemeEngine.SetOverride(Self, Token, Color)
	if Token == "Accent" then
		return Self:SetAccent(Color)
	end
	if not Util.Find(ThemeColorKeys, Token) then
		return false
	end
	Self.Overrides[Token] = typeof(Color) == "Color3" and Color or nil
	Self:Compute()
	Self:Apply()
	return true
end

function ThemeEngine.ExportOverrides(Self)
	local Result = {}
	for Key, Value in next, Self.Overrides do
		Result[Key] = Util.ToHex(Value)
	end
	return Result
end

function ThemeEngine.ImportOverrides(Self, Data)
	Self.Overrides = {}
	if typeof(Data) == "table" then
		for Index = 1, #ThemeColorKeys do
			local Key = ThemeColorKeys[Index]
			if Key ~= "Accent" and typeof(Data[Key]) == "string" then
				Self.Overrides[Key] = Util.FromHex(Data[Key])
			end
		end
	end
end

function ThemeEngine.SetAccent(Self, Color)
	Self.Accent = typeof(Color) == "Color3" and Color or nil
	Self:Compute()
	Self:Apply()
	return true
end

local Store = {}
Store.__index = Store

function Store.new()
	return setmetatable({ Widgets = {}, Paths = {}, Memory = {} }, Store)
end

function Store.Register(Self, Widget)
	if Widget.Flag then
		local Existing = Self.Widgets[Widget.Flag]
		if Existing and Existing ~= Widget then
			warn("[somnia] duplicate flag '" .. Widget.Flag .. "', the newest control now owns it")
		end
		Self.Widgets[Widget.Flag] = Widget
	end
	if Widget.Paths then
		for Index = 1, #Widget.Paths do
			Self.Paths[Widget.Paths[Index]] = Widget
		end
	end
end

function Store.Unregister(Self, Widget)
	if Widget.Flag and Self.Widgets[Widget.Flag] == Widget then
		Self.Widgets[Widget.Flag] = nil
		if Widget.Serialize then
			Self.Memory[Widget.Flag] = Widget:Serialize()
		end
	end
	if Widget.Paths then
		for Index = 1, #Widget.Paths do
			if Self.Paths[Widget.Paths[Index]] == Widget then
				Self.Paths[Widget.Paths[Index]] = nil
			end
		end
	end
end

function Store.Resolve(Self, ...)
	local Count = select("#", ...)
	local First = ...
	if typeof(First) == "table" and First.IsWidget then
		return First
	end
	if Count <= 1 then
		if First == nil then
			return nil
		end
		local Key = tostring(First)
		return Self.Widgets[Key] or Self.Paths[Key]
	end
	local Parts = {}
	for Index = 1, Count do
		Parts[Index] = tostring((select(Index, ...)))
	end
	return Self.Paths[table.concat(Parts, "/")]
end

function Store.Recall(Self, Flag)
	if not Flag then
		return nil
	end
	local Value = Self.Memory[Flag]
	Self.Memory[Flag] = nil
	return Value
end

local InputHub = {}
InputHub.__index = InputHub

function InputHub.new(Cleaner)
	local Self = setmetatable({}, InputHub)
	Self.Bindings = {}
	Self.Drag = nil
	Self.Captor = nil
	Self.PointerDown = Signal.new()
	Self.KeyDown = Signal.new()
	local UserInputService = Services.UserInputService
	Cleaner:Give(UserInputService.InputBegan:Connect(function(InputObject, Processed)
		Self:Began(InputObject, Processed)
	end))
	Cleaner:Give(UserInputService.InputEnded:Connect(function(InputObject)
		Self:Ended(InputObject)
	end))
	Cleaner:Give(UserInputService.InputChanged:Connect(function(InputObject)
		Self:Changed(InputObject)
	end))
	Cleaner:Give(UserInputService.WindowFocusReleased:Connect(function()
		Self:ReleaseAll()
	end))
	Cleaner:Give(Self.PointerDown)
	Cleaner:Give(Self.KeyDown)
	return Self
end

function InputHub.Typing()
	return Services.UserInputService:GetFocusedTextBox() ~= nil
end

function InputHub.Snapshot(Self)
	local List = {}
	for Item in next, Self.Bindings do
		List[#List + 1] = Item
	end
	return List
end

function InputHub.Began(Self, InputObject, Processed)
	local Type = InputObject.UserInputType
	local IsKeyboard = Type == Enum.UserInputType.Keyboard or string.find(Type.Name, "Gamepad", 1, true) ~= nil
	local IsMouse = Type == Enum.UserInputType.MouseButton1 or Type == Enum.UserInputType.MouseButton2 or Type == Enum.UserInputType.MouseButton3
	if Self.Captor and (IsKeyboard or IsMouse) then
		local Consumed = Util.Call(Self.Captor, InputObject)
		if Consumed ~= false then
			return
		end
	end
	if Util.IsPointer(InputObject) then
		Self.PointerDown:Fire(Util.Pointer(InputObject), InputObject)
	end
	local Typing = InputHub.Typing()
	if IsKeyboard then
		Self.KeyDown:Fire(InputObject.KeyCode, Typing, Processed)
	end
	if not IsKeyboard and not IsMouse then
		return
	end
	local List = Self:Snapshot()
	for Index = 1, #List do
		local Item = List[Index]
		if Self.Bindings[Item] and Item.Key and not Item.Held and Keys.Matches(Item.Key, InputObject) then
			local Allowed
			if Keys.IsKeyboard(Item.Key) then
				Allowed = not Typing
			else
				Allowed = not Processed
			end
			if Allowed then
				Item.Held = true
				Item:Press()
			end
		end
	end
end

function InputHub.Ended(Self, InputObject)
	local Drag = Self.Drag
	if Drag then
		local Type = InputObject.UserInputType
		if InputObject == Drag.Input or (Type == Enum.UserInputType.MouseButton1 and Drag.Input.UserInputType == Enum.UserInputType.MouseButton1) then
			Self:EndDrag()
		end
	end
	local List = Self:Snapshot()
	for Index = 1, #List do
		local Item = List[Index]
		if Item.Held and Item.Key and Keys.Matches(Item.Key, InputObject) then
			Item.Held = false
			Item:Release()
		end
	end
end

function InputHub.Changed(Self, InputObject)
	Util.Calibrate(InputObject)
	local Drag = Self.Drag
	if not Drag then
		return
	end
	local Type = InputObject.UserInputType
	if InputObject == Drag.Input or (Type == Enum.UserInputType.MouseMovement and Drag.Input.UserInputType ~= Enum.UserInputType.Touch) then
		Util.Call(Drag.Move, Util.Pointer(InputObject), InputObject)
	end
end

function InputHub.BeginDrag(Self, InputObject, Move, Finish)
	if Self.Drag then
		Self:EndDrag()
	end
	Self.Drag = { Input = InputObject, Move = Move, Finish = Finish }
end

function InputHub.EndDrag(Self)
	local Drag = Self.Drag
	Self.Drag = nil
	if Drag and Drag.Finish then
		Util.Call(Drag.Finish)
	end
end

function InputHub.Capture(Self, Handler)
	Self.Captor = Handler
end

function InputHub.Release(Self, Handler)
	if Handler == nil or Self.Captor == Handler then
		Self.Captor = nil
	end
end

function InputHub.ReleaseAll(Self)
	Self:EndDrag()
	local List = Self:Snapshot()
	for Index = 1, #List do
		local Item = List[Index]
		if Item.Held then
			Item.Held = false
			Item:Release()
		end
	end
end

function InputHub.Destroy(Self)
	Self.Drag = nil
	Self.Captor = nil
	local List = Self:Snapshot()
	for Index = 1, #List do
		List[Index]:Destroy()
	end
	Self.Bindings = {}
end

local BindingModes = { "Toggle", "Hold", "Always", "Click" }

local Binding = {}
Binding.__index = Binding

function Binding.new(Hub, Key, Mode)
	local Self = setmetatable({}, Binding)
	Self.Hub = Hub
	Self.Key = Keys.Normalize(Key)
	Self.Mode = Util.Find(BindingModes, Mode) and Mode or "Toggle"
	Self.Active = Self.Mode == "Always"
	Self.Held = false
	Self.Presses = 0
	Self.LastPress = 0
	Self.Pulse = 0
	Self.Changed = Signal.new()
	Self.Pressed = Signal.new()
	Self.Released = Signal.new()
	Self.Updated = Signal.new()
	Hub.Bindings[Self] = true
	return Self
end

function Binding.SetActive(Self, State, Silent)
	State = State == true
	if Self.Active == State then
		return
	end
	Self.Active = State
	if not Silent then
		Self.Changed:Fire(State)
	end
	Self.Updated:Fire()
end

function Binding.Press(Self)
	Self.Presses = Self.Presses + 1
	Self.LastPress = os.clock()
	Self.Pressed:Fire()
	local Mode = Self.Mode
	if Mode == "Toggle" then
		Self:SetActive(not Self.Active)
	elseif Mode == "Hold" then
		Self:SetActive(true)
	elseif Mode == "Click" then
		Self.Pulse = Self.Pulse + 1
		local Token = Self.Pulse
		Self:SetActive(true)
		task.delay(0.1, function()
			if Self.Pulse == Token and Self.Mode == "Click" and not Self.Destroyed then
				Self:SetActive(false)
			end
		end)
	end
end

function Binding.Release(Self)
	Self.Released:Fire()
	if Self.Mode == "Hold" then
		Self:SetActive(false)
	end
end

function Binding.SetMode(Self, Mode)
	if not Util.Find(BindingModes, Mode) then
		return false
	end
	if Self.Mode == Mode then
		return true
	end
	Self.Mode = Mode
	if Mode == "Always" then
		Self:SetActive(true)
	elseif Mode == "Hold" then
		Self:SetActive(Self.Held)
	elseif Mode == "Click" then
		Self:SetActive(false)
	end
	Self.Updated:Fire()
	return true
end

function Binding.SetKey(Self, Key)
	local Normalized = Keys.Normalize(Key)
	Self.Key = Normalized
	if Self.Held then
		Self.Held = false
		if Self.Mode == "Hold" then
			Self:SetActive(false)
		end
	end
	Self.Updated:Fire()
	return Normalized
end

function Binding.Destroy(Self)
	if Self.Destroyed then
		return
	end
	Self.Destroyed = true
	Self.Hub.Bindings[Self] = nil
	Self.Changed:Destroy()
	Self.Pressed:Destroy()
	Self.Released:Destroy()
	Self.Updated:Destroy()
end

local Ticker = {}
Ticker.__index = Ticker

function Ticker.new()
	return setmetatable({ Jobs = {}, Count = 0, Fps = 60, Frames = 0, Window = 0, Connection = nil }, Ticker)
end

function Ticker.Add(Self, Key, Interval, Job)
	if not Self.Jobs[Key] then
		Self.Count = Self.Count + 1
	end
	Self.Jobs[Key] = { Interval = Interval, Job = Job, Elapsed = Interval }
	Self:Refresh()
end

function Ticker.Remove(Self, Key)
	if Self.Jobs[Key] then
		Self.Jobs[Key] = nil
		Self.Count = Self.Count - 1
		Self:Refresh()
	end
end

function Ticker.Refresh(Self)
	if Self.Count > 0 and not Self.Connection then
		Self.Frames = 0
		Self.Window = 0
		Self.Connection = Services.RunService.Heartbeat:Connect(function(Delta)
			Self:Step(Delta)
		end)
	elseif Self.Count <= 0 and Self.Connection then
		Self.Connection:Disconnect()
		Self.Connection = nil
	end
end

function Ticker.Step(Self, Delta)
	Self.Frames = Self.Frames + 1
	Self.Window = Self.Window + Delta
	if Self.Window >= 0.5 then
		Self.Fps = math.floor(Self.Frames / Self.Window + 0.5)
		Self.Frames = 0
		Self.Window = 0
	end
	local Due = {}
	for Key, Entry in next, Self.Jobs do
		Entry.Elapsed = Entry.Elapsed + Delta
		if Entry.Elapsed >= Entry.Interval then
			Entry.Elapsed = 0
			Due[#Due + 1] = Entry.Job
		end
	end
	for Index = 1, #Due do
		Util.Call(Due[Index])
	end
end

function Ticker.Destroy(Self)
	Self.Jobs = {}
	Self.Count = 0
	Self:Refresh()
end

local Popups = {}
Popups.__index = Popups

function Popups.new(Runtime)
	local Self = setmetatable({ Runtime = Runtime, Current = nil }, Popups)
	Runtime.Maid:Give(Runtime.Input.PointerDown:Connect(function(Point)
		Self:Pointer(Point)
	end))
	Runtime.Maid:Give(Runtime.Input.KeyDown:Connect(function(KeyCode)
		if KeyCode == Enum.KeyCode.Escape and Self.Current then
			Self:Close("Escape")
		end
	end))
	return Self
end

function Popups.IsOpen(Self, Owner)
	return Self.Current ~= nil and (Owner == nil or Self.Current.Owner == Owner)
end

function Popups.Open(Self, Spec)
	Self:Close("Replaced")
	local Runtime = Self.Runtime
	local Frame = Spec.Frame
	Spec.Scaler = Frame:FindFirstChildOfClass("UIScale") or Create("UIScale", { Parent = Frame })
	Frame.Parent = Runtime.Layers.Popups
	Frame.Visible = true
	Self.Current = Spec
	if Spec.Anchor then
		Spec.Connection = Spec.Anchor:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
			Self:Place()
		end)
	end
	Frame.Size = UDim2.fromOffset(Spec.Width, 0)
	Self:Place()
	if Self.Current == Spec then
		Animate(Frame, Motion.Base, { Size = UDim2.fromOffset(Spec.Width, Spec.Height) })
	end
	return Spec
end

function Popups.Place(Self)
	local Spec = Self.Current
	if not Spec then
		return
	end
	local Runtime = Self.Runtime
	local Scale = Runtime.Scale
	Spec.Scaler.Scale = Scale
	local Anchor = Spec.Anchor
	if not Anchor then
		return
	end
	if Spec.Clip then
		local Center = Anchor.AbsolutePosition + Anchor.AbsoluteSize / 2
		if not Util.Inside(Spec.Clip, Center) then
			Self:Close("Hidden")
			return
		end
	end
	local Layer = Runtime.Layers.Popups
	local Origin = Layer.AbsolutePosition
	local Screen = Layer.AbsoluteSize
	if Screen.X <= 0 or Screen.Y <= 0 then
		return
	end
	local Position = Util.ToLayer(Layer, Anchor.AbsolutePosition)
	local Size = Anchor.AbsoluteSize
	local Width = Spec.Width * Scale
	local Height = Spec.Height * Scale
	local Gap = 4 * Scale
	local X = Position.X
	if Spec.Align == "Right" then
		X = Position.X + Size.X - Width
	end
	X = math.floor(Util.Clamp(X, 8, Screen.X - Width - 8) + 0.5)
	local Below = Position.Y + Size.Y + Gap
	local Frame = Spec.Frame
	local Top
	if Below + Height > Screen.Y - 8 and Position.Y - Gap - Height >= 8 then
		Top = math.floor(Position.Y - Gap + 0.5)
		Frame.AnchorPoint = Vector2.new(0, 1)
		Frame.Position = UDim2.fromOffset(X, Top)
		Top = Top - Height
	else
		Top = math.floor(Util.Clamp(Below, 8, math.max(8, Screen.Y - Height - 8)) + 0.5)
		Frame.AnchorPoint = Vector2.new(0, 0)
		Frame.Position = UDim2.fromOffset(X, Top)
	end
	Spec.Rect = {
		Min = Vector2.new(Origin.X + X, Origin.Y + Top),
		Max = Vector2.new(Origin.X + X + Width, Origin.Y + Top + Height),
	}
end

function Popups.Covers(Self, Point, Object)
	local Spec = Self.Current
	if not Spec or not Point then
		return false
	end
	if Object and (Object == Spec.Frame or Object:IsDescendantOf(Spec.Frame)) then
		return false
	end
	return Util.InsideRect(Spec.Rect, Point) or Util.Inside(Spec.Frame, Point)
end

function Popups.Resize(Self, Height)
	local Spec = Self.Current
	if not Spec then
		return
	end
	Spec.Height = Height
	Animate(Spec.Frame, Motion.Fast, { Size = UDim2.fromOffset(Spec.Width, Height) })
	Self:Place()
end

function Popups.Close(Self, Reason)
	local Spec = Self.Current
	if not Spec then
		return
	end
	Self.Current = nil
	if Spec.Connection then
		Spec.Connection:Disconnect()
	end
	local Frame = Spec.Frame
	local Focused = Services.UserInputService:GetFocusedTextBox()
	if Focused and Focused:IsDescendantOf(Frame) then
		Focused:ReleaseFocus()
	end
	Util.Call(Spec.OnClose, Reason)
	local Runtime = Self.Runtime
	Animate(Frame, Motion.Fast, { Size = UDim2.fromOffset(Spec.Width, 0) }, Enum.EasingStyle.Quad)
	task.delay(Motion.Fast * Motion.Scale + 0.03, function()
		if Self.Current and Self.Current.Frame == Frame then
			return
		end
		if Spec.Persistent then
			Frame.Visible = false
		elseif Frame.Parent then
			Runtime.Theme:Unbind(Frame)
			Frame:Destroy()
		end
	end)
end

function Popups.Pointer(Self, Point)
	local Spec = Self.Current
	if not Spec then
		return
	end
	if Util.InsideRect(Spec.Rect, Point) or Util.Inside(Spec.Frame, Point) then
		return
	end
	if Spec.Anchor and Util.Inside(Spec.Anchor, Point) then
		return
	end
	if Spec.Keep then
		for Index = 1, #Spec.Keep do
			if Util.Inside(Spec.Keep[Index], Point) then
				return
			end
		end
	end
	Self:Close("Outside")
end

local function PopupFrame(Runtime, Name)
	local Frame = Create("Frame", {
		Name = Name,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Size = UDim2.fromOffset(0, 0),
	}, { Corner(4) })
	local Border = Outline()
	Border.Parent = Frame
	Runtime.Theme:Bind(Frame, { BackgroundColor3 = "Panel" })
	Runtime.Theme:Bind(Border, { Color = "LineStrong" })
	return Frame
end

local WidgetBase = {}
WidgetBase.__index = WidgetBase

function WidgetBase.Get(Self)
	return Self.Value
end

function WidgetBase.OnChanged(Self, Handler)
	return Self.Changed:Connect(Handler)
end

function WidgetBase.Emit(Self, ...)
	Self.Changed:Fire(...)
	Util.Spawn(Self.Options.Callback, ...)
end

function WidgetBase.SetName(Self, Name)
	Self.Name = tostring(Name)
	if Self.Label then
		Self.Label.Text = Self.Name
	end
	if Self.Rename then
		Util.Call(Self.Rename, Self)
	end
	return Self
end

function WidgetBase.SetTip(Self, Text)
	Self.Tip = Text ~= nil and tostring(Text) or nil
	if Self.Runtime.HoveredWidget == Self then
		Self.Runtime:ShowTip(Self)
	end
	return Self
end

function WidgetBase.SetVisible(Self, State)
	Self.Visible = State ~= false
	if Self.Root then
		Self.Root.Visible = Self.Visible
	end
	return Self
end

function WidgetBase.Reset(Self)
	if Self.Default ~= nil and Self.Set then
		Self:Set(Self.Default)
	end
	return Self
end

function WidgetBase.ClipFrame(Self)
	return Self.Section.Scroll or Self.Tab.Page
end

function WidgetBase.Highlight(Self)
	local Root = Self.Root
	if not Root then
		return
	end
	local Theme = Self.Runtime.Theme
	Theme:Set(Root, "BackgroundColor3", "Accent")
	Root.BackgroundTransparency = 0.78
	Animate(Root, 1.1, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	task.delay(1.15, function()
		if not Self.Removed then
			Theme:Set(Root, "BackgroundColor3", "Hover")
		end
	end)
end

function WidgetBase.Remove(Self)
	if Self.Removed then
		return
	end
	Self.Removed = true
	local Runtime = Self.Runtime
	if Runtime.Popups:IsOpen(Self) or (Self.Binding and Runtime.Popups:IsOpen(Self.Binding)) then
		Runtime.Popups:Close("Removed")
	end
	if Runtime.ColorPicker and Runtime.ColorPicker.Target == Self then
		Runtime.Popups:Close("Removed")
	end
	if Self.Cleanup then
		Util.Call(Self.Cleanup, Self)
	end
	Self.Maid:Clean()
	Runtime.Store:Unregister(Self)
	local Widgets = Self.Page.Widgets
	local Index = Util.Find(Widgets, Self)
	if Index then
		table.remove(Widgets, Index)
	end
	if Runtime.HoveredWidget == Self then
		Runtime:HideTip(Self)
	end
	if Self.Root then
		Runtime.Theme:Unbind(Self.Root)
		Self.Root:Destroy()
	end
	Self.Changed:Destroy()
end

WidgetBase.Destroy = WidgetBase.Remove

local BadgeStyles = {
	Blatant = { Text = "!", Color = "Negative", Label = "Blatant", Tint = true },
	Beta = { Text = "B", Color = "Warning", Label = "Beta" },
	New = { Text = "N", Color = "Accent", Label = "New" },
}

local function ResolveBadge(Value)
	if Value == nil or Value == false then
		return nil
	end
	if Value == true then
		return BadgeStyles.Blatant
	end
	if typeof(Value) == "string" then
		if BadgeStyles[Value] then
			return BadgeStyles[Value]
		end
		local Lower = string.lower(Value)
		for Name, Style in next, BadgeStyles do
			if string.lower(Name) == Lower then
				return Style
			end
		end
		return { Text = string.upper(string.sub(Value, 1, 1)), Color = "Accent", Label = Value }
	end
	if typeof(Value) == "table" then
		return {
			Text = tostring(Value.Text or "!"),
			Color = tostring(Value.Color or "Negative"),
			Label = tostring(Value.Label or Value.Name or "Badge"),
			Tint = Value.Tint == true,
		}
	end
	return nil
end

local function NewWidget(Page, Type, Options, Fallback)
	local Section = Page.Section
	local Tab = Section.Tab
	local Widget = setmetatable({}, WidgetBase)
	Widget.IsWidget = true
	Widget.Type = Type
	Widget.Options = Options
	Widget.Runtime = Page.Runtime
	Widget.Page = Page
	Widget.Section = Section
	Widget.Tab = Tab
	Widget.Name = tostring(Options.Name or Options.Text or Fallback)
	Widget.Flag = Options.Flag ~= nil and tostring(Options.Flag) or nil
	Widget.Tip = Options.Tip ~= nil and tostring(Options.Tip) or nil
	Widget.BadgeSpec = ResolveBadge(Options.Badge) or (Options.Blatant == true and BadgeStyles.Blatant or nil)
	Widget.Maid = Maid.new()
	Widget.Changed = Signal.new()
	Widget.Visible = true
	Widget.Searchable = true
	Widget.Paths = { Tab.Name .. "/" .. Section.Name .. "/" .. Widget.Name }
	if Page.Named then
		Widget.Paths[2] = Tab.Name .. "/" .. Section.Name .. "/" .. Page.Name .. "/" .. Widget.Name
	end
	return Widget
end

local function Adopt(Widget)
	local Page = Widget.Page
	Page.Widgets[#Page.Widgets + 1] = Widget
	Widget.Runtime.Store:Register(Widget)
	local Recalled = Widget.Runtime.Store:Recall(Widget.Flag)
	if Recalled ~= nil and Widget.Set then
		Widget:Set(Recalled, not Widget.Runtime.Store.Loud)
	end
	return Widget
end

local function BuildRow(Widget, Height, Clickable)
	local Runtime = Widget.Runtime
	local Row = Create(Clickable and "TextButton" or "Frame", {
		Name = Widget.Type,
		Size = UDim2.new(1, 0, 0, Height),
		BackgroundTransparency = 1,
		LayoutOrder = Widget.Page:NextOrder(),
	}, { Corner(Metrics.Radius) })
	Runtime.Theme:Bind(Row, { BackgroundColor3 = "Hover" })
	Row.Parent = Widget.Page.Holder
	Widget.Root = Row
	return Row
end

local function HookHover(Widget, Target, Surface, OnChange)
	local Runtime = Widget.Runtime
	Widget.Maid:Give(Target.MouseEnter:Connect(function()
		Widget.Hovered = true
		if Surface then
			Animate(Surface, Motion.Fast, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		end
		Runtime:ShowTip(Widget)
		if OnChange then
			OnChange(true)
		end
	end))
	Widget.Maid:Give(Target.MouseLeave:Connect(function()
		Widget.Hovered = false
		if Surface then
			Animate(Surface, Motion.Fast, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		end
		Runtime:HideTip(Widget)
		if OnChange then
			OnChange(false)
		end
	end))
end

local function AttachBadge(Widget, Label, FontItem)
	local Spec = Widget.BadgeSpec
	if not Spec or Widget.Badge then
		return
	end
	local Runtime = Widget.Runtime
	local Centered = Label.TextXAlignment == Enum.TextXAlignment.Center
	local MarkWidth = math.floor(Util.Measure(Spec.Text, Label.TextSize, Typography.Bold.Enum)) + 2
	local Reserve = MarkWidth + 4
	Create("UIPadding", {
		PaddingLeft = UDim.new(0, Centered and Reserve or 0),
		PaddingRight = UDim.new(0, Reserve),
		Parent = Label,
	})
	local Mark = Create("TextLabel", {
		Name = "Badge",
		Size = UDim2.new(0, MarkWidth, Label.Size.Y.Scale, Label.Size.Y.Offset),
		Text = Spec.Text,
		FontFace = Typography.Bold.Face,
		TextSize = Label.TextSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = Label.ZIndex,
		Parent = Label.Parent,
	})
	Runtime.Theme:Bind(Mark, { TextColor3 = Spec.Color })
	local function Place()
		local Width = Label.AbsoluteSize.X / Runtime:ContentScale()
		local Inner = math.max(0, Width - Reserve - (Centered and Reserve or 0))
		local TextWidth = math.min(Util.Measure(Label.Text, Label.TextSize, FontItem or Typography.Regular.Enum), Inner)
		local Start = Label.Position.X.Offset + (Centered and (Reserve + (Inner - TextWidth) / 2) or 0)
		Mark.Position = UDim2.new(Label.Position.X.Scale, math.floor(Start + TextWidth + 4 + 0.5), Label.Position.Y.Scale, Label.Position.Y.Offset)
		Mark.Size = UDim2.new(0, MarkWidth, Label.Size.Y.Scale, Label.Size.Y.Offset)
	end
	Widget.Maid:Give(Label:GetPropertyChangedSignal("AbsoluteSize"):Connect(Place))
	Widget.Maid:Give(Label:GetPropertyChangedSignal("Text"):Connect(Place))
	Place()
	Widget.Badge = Mark
end

local function RowLabel(Widget, Parent, X, Reserved)
	local Label = Create("TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(X, 0),
		Size = UDim2.new(1, -(X + (Reserved or Metrics.Inset)), 1, 0),
		Text = Widget.Name,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Parent,
	})
	Widget.Runtime.Theme:Bind(Label, { TextColor3 = "TextDim" })
	Widget.Label = Label
	AttachBadge(Widget, Label)
	return Label
end

local function OpenModeMenu(Widget, Anchor, BindingObject, Allowed)
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	if Runtime.Popups:IsOpen(BindingObject) then
		Runtime.Popups:Close("Toggle")
		return
	end
	local Modes = typeof(Allowed) == "table" and Allowed or BindingModes
	local Frame = PopupFrame(Runtime, "ModeMenu")
	local Holder = Create("Frame", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 0, 0),
		Parent = Frame,
	}, { Layout() })
	local Count = 0
	for Index = 1, #Modes do
		local Mode = Modes[Index]
		if Util.Find(BindingModes, Mode) then
			Count = Count + 1
			local Current = BindingObject.Mode == Mode
			local Option = Create("TextButton", {
				Name = Mode,
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundTransparency = 1,
				LayoutOrder = Count,
				Parent = Holder,
			}, { Corner(Metrics.Radius) })
			Theme:Bind(Option, { BackgroundColor3 = "Hover" })
			local Marker = Create("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 2, 0.5, 0),
				Size = UDim2.fromOffset(2, 12),
				BackgroundTransparency = Current and 0 or 1,
				Parent = Option,
			}, { Corner(1) })
			Theme:Bind(Marker, { BackgroundColor3 = "Accent" })
			local Text = Create("TextLabel", {
				Position = UDim2.fromOffset(12, 0),
				Size = UDim2.new(1, -20, 1, 0),
				Text = Mode,
				TextSize = 12,
				Parent = Option,
			})
			Theme:Bind(Text, { TextColor3 = Current and "Text" or "TextDim" })
			Option.MouseEnter:Connect(function()
				Animate(Option, Motion.Fast, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
			end)
			Option.MouseLeave:Connect(function()
				Animate(Option, Motion.Fast, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			end)
			Option.Activated:Connect(function()
				local Changed = BindingObject.Mode ~= Mode
				BindingObject:SetMode(Mode)
				if Changed and Widget.OnModeChange then
					Widget.OnModeChange(Mode)
				end
				Runtime.Popups:Close("Picked")
			end)
		end
	end
	Holder.Size = UDim2.new(1, -8, 0, Count * 24)
	Runtime.Popups:Open({
		Frame = Frame,
		Anchor = Anchor,
		Width = 116,
		Height = Count * 24 + 8,
		Owner = BindingObject,
		Align = "Right",
		Clip = Widget:ClipFrame(),
	})
end

local function BuildKeyChip(Widget, Row, BindingObject, Spec, ShowMode)
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Chip = Create("TextButton", {
		Name = "Key",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -Metrics.Inset, 0.5, 0),
		Size = UDim2.fromOffset(36, 20),
		BackgroundTransparency = 0,
		FontFace = Typography.Mono.Face,
		TextSize = 11,
		Parent = Row,
	}, { Corner(Metrics.Radius) })
	local ChipStroke = Outline()
	ChipStroke.Transparency = 1
	ChipStroke.Parent = Chip
	Theme:Bind(Chip, { BackgroundColor3 = "Field", TextColor3 = "TextDim" })
	Theme:Bind(ChipStroke, { Color = "Accent" })
	local ModeLabel = Create("TextLabel", {
		Name = "Mode",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(40, 20),
		FontFace = Typography.Mono.Face,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = Row,
	})
	Theme:Bind(ModeLabel, { TextColor3 = "TextFaint" })
	local State = { Capturing = false, Reserved = 52, CancelledAt = 0 }
	local Captor

	local function Refresh()
		if Widget.Removed then
			return
		end
		local Text = State.Capturing and "..." or Keys.Label(BindingObject.Key)
		Chip.Text = Text
		local Width = math.max(36, math.floor(Util.Measure(Text, 11, Typography.Mono.Enum) + 16))
		Chip.Size = UDim2.fromOffset(Width, 20)
		local Showing = ShowMode or BindingObject.Mode ~= "Toggle"
		ModeLabel.Visible = Showing
		ModeLabel.Text = string.lower(BindingObject.Mode)
		local ModeWidth = Showing and math.floor(Util.Measure(ModeLabel.Text, 10, Typography.Mono.Enum)) + 4 or 0
		ModeLabel.Size = UDim2.fromOffset(ModeWidth, 20)
		ModeLabel.Position = UDim2.new(1, -(Metrics.Inset + Width + 6), 0.5, 0)
		Theme:Set(ModeLabel, "TextColor3", BindingObject.Active and "Accent" or "TextFaint", Motion.Fast)
		Theme:Set(Chip, "TextColor3", State.Capturing and "Accent" or (BindingObject.Active and "Text" or "TextDim"), Motion.Fast)
		State.Reserved = Width + (Showing and (ModeWidth + 6) or 0) + Metrics.Inset * 2
		if Widget.Relayout then
			Widget:Relayout()
		end
	end

	local function Finish(Key, Cancelled)
		State.Capturing = false
		State.CancelledAt = os.clock()
		Runtime.Input:Release(Captor)
		Animate(ChipStroke, Motion.Fast, { Transparency = 1 }, Enum.EasingStyle.Quad)
		if not Cancelled then
			local Bound = BindingObject:SetKey(Key)
			if Widget.OnRebind then
				Widget.OnRebind(Bound)
			end
		end
		Refresh()
	end

	Captor = function(InputObject)
		local Type = InputObject.UserInputType
		if Type == Enum.UserInputType.MouseButton1 then
			if Spec.AllowMouse1 then
				Finish(Enum.UserInputType.MouseButton1, false)
				return true
			end
			Finish(nil, true)
			return false
		end
		local Key
		if Type == Enum.UserInputType.MouseButton2 or Type == Enum.UserInputType.MouseButton3 then
			Key = Type
		else
			local Code = InputObject.KeyCode
			if Code == Enum.KeyCode.Unknown then
				return true
			elseif Code == Enum.KeyCode.Escape then
				Finish(nil, true)
				return true
			elseif Code == Enum.KeyCode.Backspace or Code == Enum.KeyCode.Delete then
				Finish(nil, Spec.AllowUnbind == false)
				return true
			end
			Key = Code
		end
		if typeof(Spec.Blacklist) == "table" and Util.Find(Spec.Blacklist, Key) then
			Finish(nil, true)
			return true
		end
		Finish(Key, false)
		return true
	end

	local function Begin()
		if State.Capturing or Runtime.Input.Captor or os.clock() - State.CancelledAt < 0.25 then
			return
		end
		Runtime.Popups:Close("Capture")
		State.Capturing = true
		Runtime.Input:Capture(Captor)
		Animate(ChipStroke, Motion.Fast, { Transparency = 0.15 }, Enum.EasingStyle.Quad)
		Refresh()
	end

	Widget.Maid:Give(Chip.Activated:Connect(Begin))
	Widget.Maid:Give(Chip.MouseButton2Click:Connect(function()
		if not State.Capturing then
			OpenModeMenu(Widget, Chip, BindingObject, Spec.Modes)
		end
	end))
	Widget.Maid:Give(Chip.MouseEnter:Connect(function()
		Theme:Set(Chip, "BackgroundColor3", "FieldHover", Motion.Fast)
	end))
	Widget.Maid:Give(Chip.MouseLeave:Connect(function()
		Theme:Set(Chip, "BackgroundColor3", "Field", Motion.Fast)
	end))
	Widget.Maid:Give(BindingObject.Updated:Connect(Refresh))
	Widget.Maid:Give(function()
		if State.Capturing then
			Runtime.Input:Release(Captor)
		end
	end)
	State.Begin = Begin
	State.Refresh = Refresh
	Refresh()
	return Chip, State
end

local Components = {}

function Components.Toggle(Page, Options)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, "Toggle", Options, "Toggle")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Initial = Options.Default
	if Initial == nil then
		Initial = Options.Value
	end
	Widget.Default = Initial == true
	Widget.Value = Widget.Default
	Widget.Description = Options.Description ~= nil and tostring(Options.Description) or nil

	local Row = BuildRow(Widget, Metrics.Row, true)
	local Box = Create("Frame", {
		Name = "Box",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, Metrics.Inset, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundTransparency = 0,
		Parent = Row,
	}, { Corner(3) })
	local BoxStroke = Outline()
	BoxStroke.Parent = Box
	local Fill = Create("Frame", {
		Name = "Fill",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 0,
		Parent = Box,
	}, { Corner(2) })
	local OnToken = Widget.BadgeSpec and Widget.BadgeSpec.Tint and Widget.BadgeSpec.Color or "Accent"
	Theme:Bind(Box, { BackgroundColor3 = "Field" })
	Theme:Bind(BoxStroke, { Color = "LineStrong" })
	Theme:Bind(Fill, { BackgroundColor3 = OnToken })
	local LabelX = Metrics.Inset + 22
	local Label = RowLabel(Widget, Row, LabelX, Metrics.Inset)
	local ChipState

	local function Render(Duration)
		local On = Widget.Value
		Animate(Fill, Duration, { Size = On and UDim2.fromOffset(8, 8) or UDim2.fromOffset(0, 0) })
		Theme:Set(BoxStroke, "Color", On and OnToken or "LineStrong", Duration)
		Theme:Set(Label, "TextColor3", (On or Widget.Hovered) and "Text" or "TextDim", Duration)
	end

	function Widget.Relayout()
		local Reserved = ChipState and ChipState.Reserved or Metrics.Inset
		Label.Size = UDim2.new(1, -(LabelX + Reserved), 1, 0)
	end

	function Widget.Set(Self, Value, Silent)
		if typeof(Value) == "table" then
			local BindingObject = Widget.Binding
			if BindingObject then
				if Value.Mode ~= nil then
					BindingObject:SetMode(tostring(Value.Mode))
				end
				if Value.Key ~= nil then
					BindingObject:SetKey(Value.Key)
				end
			end
			Value = Value.Value
		end
		Value = Value == true
		if Widget.Binding and Widget.Binding.Active ~= Value then
			Widget.Binding:SetActive(Value, true)
		end
		if Widget.Value == Value then
			return Widget
		end
		Widget.Value = Value
		Render(Motion.Base)
		if Widget.Module then
			Widget.Module:SetEnabled(Value)
		end
		if Widget.Binding then
			Widget.Binding:SetActive(Value, true)
		end
		if not Silent then
			Widget:Emit(Value)
		end
		return Widget
	end

	function Widget.Toggle()
		return Widget:Set(not Widget.Value)
	end

	function Widget.Serialize()
		local BindingObject = Widget.Binding
		if BindingObject then
			return {
				Value = Widget.Value,
				Key = BindingObject.Key and BindingObject.Key.Name or "None",
				Mode = BindingObject.Mode,
			}
		end
		return Widget.Value
	end

	function Widget.SetDescription(Self, Text)
		Widget.Description = Text ~= nil and tostring(Text) or nil
		if Widget.Module then
			Widget.Module:SetDescription(Widget.Description)
		end
		return Widget
	end

	if Options.Keybind ~= nil and Options.Keybind ~= false then
		local Spec = typeof(Options.Keybind) == "table" and Options.Keybind or { Default = Options.Keybind }
		local BindingObject = Binding.new(Runtime.Input, Spec.Default or Spec.Key, Spec.Mode)
		Widget.Binding = BindingObject
		Widget.Maid:Give(BindingObject)
		local Chip
		Chip, ChipState = BuildKeyChip(Widget, Row, BindingObject, Spec, false)
		Widget.OnRebind = function(Key)
			Util.Spawn(Spec.OnBind, Key)
		end
		Widget.OnModeChange = function(Mode)
			Util.Spawn(Spec.OnModeChanged, Mode)
		end
		Widget.Maid:Give(BindingObject.Changed:Connect(function(Active)
			Widget:Set(Active)
		end))
		if BindingObject.Mode == "Always" then
			Widget.Value = true
		end
		BindingObject:SetActive(Widget.Value, true)
		if Spec.Overlay ~= false then
			Runtime.Hotkeys:Track(BindingObject, Widget)
		end
		function Widget.SetKey(Self, Key)
			local Bound = BindingObject:SetKey(Key)
			Util.Spawn(Spec.OnBind, Bound)
			return Widget
		end
		function Widget.GetKey()
			return BindingObject.Key
		end
		function Widget.SetMode(Self, Mode)
			BindingObject:SetMode(Mode)
			return Widget
		end
		function Widget.GetMode()
			return BindingObject.Mode
		end
		function Widget.IsActive()
			return BindingObject.Active
		end
		Widget.Relayout()
	end

	if Options.ArrayList ~= false and Options.ShowInList ~= false then
		Widget.Module = Runtime.ArrayList:Register(Widget.Name, {
			Description = Widget.Description,
			Binding = Widget.Binding,
			Badge = Widget.BadgeSpec,
		})
		Widget.Module:SetEnabled(Widget.Value)
		Widget.Maid:Give(Widget.Module)
	end

	Widget.Rename = function()
		if Widget.Module then
			Widget.Module:SetName(Widget.Name)
		end
		Runtime.Hotkeys:Refresh()
	end

	Widget.Maid:Give(Row.Activated:Connect(function()
		Widget:Set(not Widget.Value)
	end))
	HookHover(Widget, Row, Row, function()
		Render(Motion.Fast)
	end)
	Render(0)
	return Adopt(Widget)
end

function Components.Keybind(Page, Options)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, "Keybind", Options, "Keybind")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Row = BuildRow(Widget, Metrics.Row, false)
	local Label = RowLabel(Widget, Row, Metrics.Inset, Metrics.Inset)
	local Owned = Options.Binding == nil
	local BindingObject = Options.Binding or Binding.new(Runtime.Input, Options.Default or Options.Key, Options.Mode)
	Widget.Binding = BindingObject
	Widget.Value = BindingObject.Active
	Widget.Default = { Key = BindingObject.Key and BindingObject.Key.Name or "None", Mode = BindingObject.Mode }
	if Owned then
		Widget.Maid:Give(BindingObject)
	end
	local Chip, ChipState = BuildKeyChip(Widget, Row, BindingObject, Options, Options.ShowMode ~= false)
	Widget.Chip = Chip

	function Widget.Relayout()
		Label.Size = UDim2.new(1, -(Metrics.Inset + ChipState.Reserved), 1, 0)
	end
	Widget.Relayout()

	Widget.OnRebind = function(Key)
		Util.Spawn(Options.OnBind, Key)
	end
	Widget.OnModeChange = function(Mode)
		Util.Spawn(Options.OnModeChanged, Mode)
	end
	Widget.Maid:Give(BindingObject.Changed:Connect(function(Active)
		Widget.Value = Active
		Widget:Emit(Active, BindingObject.Key)
	end))
	Widget.Maid:Give(BindingObject.Updated:Connect(function()
		Widget.Value = BindingObject.Active
	end))
	Widget.Maid:Give(BindingObject.Pressed:Connect(function()
		Util.Spawn(Options.OnPress, BindingObject.Key)
	end))
	Widget.Maid:Give(BindingObject.Released:Connect(function()
		Util.Spawn(Options.OnRelease, BindingObject.Key)
	end))
	if Options.Overlay ~= false then
		Runtime.Hotkeys:Track(BindingObject, Widget)
	end

	function Widget.Get()
		return BindingObject.Active
	end

	function Widget.IsActive()
		return BindingObject.Active
	end

	function Widget.GetKey()
		return BindingObject.Key
	end

	function Widget.GetVirtualKey()
		return Keys.VirtualKey(BindingObject.Key)
	end

	function Widget.GetMode()
		return BindingObject.Mode
	end

	function Widget.GetPresses()
		return BindingObject.Presses
	end

	function Widget.SetKey(Self, Key, Silent)
		if Options.AllowUnbind == false and Keys.Normalize(Key) == nil then
			return Widget
		end
		local Bound = BindingObject:SetKey(Key)
		if not Silent then
			Widget.OnRebind(Bound)
		end
		return Widget
	end

	Widget.Bind = Widget.SetKey

	function Widget.Unbind(Self, Silent)
		return Widget:SetKey(nil, Silent)
	end

	function Widget.SetMode(Self, Mode)
		local Changed = BindingObject.Mode ~= Mode
		if BindingObject:SetMode(Mode) and Changed then
			Widget.OnModeChange(Mode)
		end
		return Widget
	end

	function Widget.Rebind()
		ChipState.Begin()
		return Widget
	end

	function Widget.Set(Self, Value, Silent)
		if typeof(Value) == "table" and (Value.Key ~= nil or Value.Mode ~= nil) then
			if Value.Mode ~= nil then
				Widget:SetMode(tostring(Value.Mode))
			end
			if Value.Key ~= nil then
				Widget:SetKey(Value.Key, Silent)
			end
		elseif typeof(Value) == "boolean" then
			BindingObject:SetActive(Value, Silent)
		else
			Widget:SetKey(Value, Silent)
		end
		return Widget
	end

	function Widget.Serialize()
		return { Key = BindingObject.Key and BindingObject.Key.Name or "None", Mode = BindingObject.Mode }
	end

	Widget.Rename = function()
		Runtime.Hotkeys:Refresh()
	end

	HookHover(Widget, Row, Row, function(Hovered)
		Theme:Set(Label, "TextColor3", Hovered and "Text" or "TextDim", Motion.Fast)
	end)
	return Adopt(Widget)
end

local function BuildSlider(Page, Options, IsFloat)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, IsFloat and "SliderFloat" or "SliderInt", Options, "Slider")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Minimum = tonumber(Options.Min or Options.Minimum) or 0
	local Maximum = tonumber(Options.Max or Options.Maximum) or (IsFloat and 1 or 100)
	if Maximum < Minimum then
		Minimum, Maximum = Maximum, Minimum
	end
	local Decimals = 0
	local Step
	if IsFloat then
		Decimals = math.floor(Util.Clamp(tonumber(Options.Decimals) or 2, 0, 6))
		Step = tonumber(Options.Step)
		if not Step or Step <= 0 then
			Step = 10 ^ -Decimals
		end
	else
		Step = math.max(1, math.floor(tonumber(Options.Step) or 1))
	end

	local function Normalize(Value)
		Value = tonumber(Value) or Minimum
		Value = Util.Clamp(Value, Minimum, Maximum)
		Value = Minimum + math.floor((Value - Minimum) / Step + 0.5) * Step
		Value = Util.Clamp(Value, Minimum, Maximum)
		if IsFloat then
			local Factor = 10 ^ Decimals
			Value = math.floor(Value * Factor + 0.5) / Factor
		else
			Value = math.floor(Value + 0.5)
		end
		if Value == 0 then
			Value = 0
		end
		return Value
	end

	local function Plain(Value)
		if IsFloat then
			return string.format("%." .. Decimals .. "f", Value)
		end
		return tostring(math.floor(Value))
	end

	local function Format(Value)
		if typeof(Options.Format) == "function" then
			local Result = Util.Call(Options.Format, Value)
			if Result ~= nil then
				return tostring(Result)
			end
		end
		return tostring(Options.Prefix or "") .. Plain(Value) .. tostring(Options.Suffix or "")
	end

	Widget.Default = Normalize(Options.Default or Options.Value or Minimum)
	Widget.Value = Widget.Default
	Widget.Minimum = Minimum
	Widget.Maximum = Maximum

	local Row = BuildRow(Widget, Metrics.Row, false)
	local Bar = Create("Frame", {
		Name = "Bar",
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.new(1, 0, 0, Metrics.Bar),
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Parent = Row,
	}, { Corner(Metrics.Radius) })
	local Fill = Create("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundTransparency = 0.82,
		Parent = Bar,
	}, { Corner(Metrics.Radius) })
	local Edge = Create("Frame", {
		Name = "Edge",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundTransparency = 0,
		Parent = Bar,
	})
	local Label = Create("TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(Metrics.Inset, 0),
		Size = UDim2.new(1, -Metrics.Inset * 2, 1, 0),
		Text = Widget.Name,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Bar,
	})
	Widget.Label = Label
	AttachBadge(Widget, Label)
	local ValueText = Create("TextLabel", {
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Metrics.Inset, 0, 0),
		Size = UDim2.new(0, 60, 1, 0),
		FontFace = Typography.Mono.Face,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = Bar,
	})
	local Hit = Create("TextButton", {
		Name = "Hit",
		Size = UDim2.fromScale(1, 1),
		Parent = Bar,
	})
	local Editor = Create("TextBox", {
		Name = "Editor",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		FontFace = Typography.Mono.Face,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = Bar,
	}, { Corner(Metrics.Radius) })
	Theme:Bind(Bar, { BackgroundColor3 = "Field" })
	Theme:Bind(Fill, { BackgroundColor3 = "Accent" })
	Theme:Bind(Edge, { BackgroundColor3 = "Accent" })
	Theme:Bind(Label, { TextColor3 = "TextDim" })
	Theme:Bind(ValueText, { TextColor3 = "Text" })
	Theme:Bind(Editor, { BackgroundColor3 = "FieldHover", TextColor3 = "Text" })

	local Dragging = false
	local LastPress = 0
	local PressValue = Widget.Value
	local Precise

	local function Range()
		return math.max(Maximum - Minimum, 1e-9)
	end

	local function Render(Duration)
		local Fraction = Util.Clamp((Widget.Value - Minimum) / Range(), 0, 1)
		Animate(Fill, Duration, { Size = UDim2.fromScale(Fraction, 1) })
		Animate(Edge, Duration, { Position = UDim2.new(Fraction, 0, 0, 0) })
		local Text = Format(Widget.Value)
		ValueText.Text = Text
		local Width = math.floor(Util.Measure(Text, 12, Typography.Mono.Enum)) + 4
		ValueText.Size = UDim2.new(0, Width, 1, 0)
		Label.Size = UDim2.new(1, -(Metrics.Inset * 3 + Width), 1, 0)
	end

	local function Emphasis()
		local Active = Dragging or Widget.Hovered
		Theme:Set(Label, "TextColor3", Active and "Text" or "TextDim", Motion.Fast)
		Theme:Set(Bar, "BackgroundColor3", Active and "FieldHover" or "Field", Motion.Fast)
	end

	function Widget.Set(Self, Value, Silent)
		local Normalized = Normalize(Value)
		if Normalized == Widget.Value then
			return Widget
		end
		Widget.Value = Normalized
		Render(Dragging and 0 or Motion.Fast)
		if not Silent then
			Widget:Emit(Normalized)
		end
		return Widget
	end

	function Widget.Serialize()
		return Widget.Value
	end

	function Widget.SetRange(Self, NewMinimum, NewMaximum)
		NewMinimum = tonumber(NewMinimum) or Minimum
		NewMaximum = tonumber(NewMaximum) or Maximum
		if NewMaximum < NewMinimum then
			NewMinimum, NewMaximum = NewMaximum, NewMinimum
		end
		Minimum = NewMinimum
		Maximum = NewMaximum
		Widget.Minimum = Minimum
		Widget.Maximum = Maximum
		local Normalized = Normalize(Widget.Value)
		if Normalized ~= Widget.Value then
			Widget:Set(Normalized)
		else
			Render(Motion.Fast)
		end
		return Widget
	end

	function Widget.SetMin(Self, Value)
		return Widget:SetRange(Value, Maximum)
	end

	function Widget.SetMax(Self, Value)
		return Widget:SetRange(Minimum, Value)
	end

	function Widget.GetRange()
		return Minimum, Maximum
	end

	function Widget.Increment(Self, Amount)
		return Widget:Set(Widget.Value + (tonumber(Amount) or 1) * Step)
	end

	local function Release()
		Util.Spawn(Options.OnRelease, Widget.Value)
	end

	local function OpenEditor()
		Editor.Text = Plain(Widget.Value)
		Editor.Visible = true
		Editor:CaptureFocus()
	end

	Widget.Edit = OpenEditor

	Widget.Maid:Give(Editor.FocusLost:Connect(function()
		local Number = tonumber((string.gsub(Editor.Text, "[^%d%.%-eE]", "")))
		Editor.Visible = false
		if Number then
			Widget:Set(Number)
			Release()
		end
	end))

	Widget.Maid:Give(Hit.InputBegan:Connect(function(InputObject)
		if not Util.IsPointer(InputObject) or Runtime:Obstructed(Util.Pointer(InputObject), Hit) then
			return
		end
		local Now = os.clock()
		if Now - LastPress < 0.32 then
			LastPress = 0
			Widget:Set(PressValue)
			OpenEditor()
			return
		end
		LastPress = Now
		PressValue = Widget.Value
		Dragging = true
		Widget.Dragging = true
		Precise = nil
		Emphasis()
		local function Move(Point)
			local Width = Bar.AbsoluteSize.X
			if Width <= 0 then
				return
			end
			local UserInputService = Services.UserInputService
			local Fraction
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) then
				if not Precise then
					Precise = { X = Point.X, Fraction = (Widget.Value - Minimum) / Range() }
				end
				Fraction = Precise.Fraction + (Point.X - Precise.X) / Width * 0.1
			else
				Precise = nil
				Fraction = (Point.X - Bar.AbsolutePosition.X) / Width
			end
			Widget:Set(Minimum + Util.Clamp(Fraction, 0, 1) * Range())
		end
		Move(Util.Pointer(InputObject))
		Runtime.Input:BeginDrag(InputObject, Move, function()
			Dragging = false
			Widget.Dragging = false
			Emphasis()
			Release()
		end)
	end))

	HookHover(Widget, Hit, nil, Emphasis)
	Render(0)
	return Adopt(Widget)
end

function Components.SliderInt(Page, Options)
	return BuildSlider(Page, Options, false)
end

function Components.SliderFloat(Page, Options)
	return BuildSlider(Page, Options, true)
end

function Components.Slider(Page, Options)
	Options = Util.Options(Options)
	local Step = tonumber(Options.Step)
	local Float = Options.Float == true or Options.Decimals ~= nil or (Step ~= nil and Step % 1 ~= 0)
	return BuildSlider(Page, Options, Float)
end

function Components.Combo(Page, Options)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, "Combo", Options, "Combo")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Multi = Options.Multi == true
	local RowHeight = 24
	local Items = {}
	local Selected = {}
	local Popup
	Widget.Multi = Multi

	local function AddItem(Item, Position)
		if Item == nil then
			return false
		end
		Item = tostring(Item)
		if Util.Find(Items, Item) then
			return false
		end
		if Position then
			table.insert(Items, Util.Clamp(math.floor(tonumber(Position) or (#Items + 1)), 1, #Items + 1), Item)
		else
			Items[#Items + 1] = Item
		end
		return true
	end

	local Source = Options.Options or Options.Values or Options.Items
	if typeof(Source) == "table" then
		for Index = 1, #Source do
			AddItem(Source[Index])
		end
	end

	local Row = BuildRow(Widget, Metrics.Row, false)
	local Label = RowLabel(Widget, Row, Metrics.Inset, 0)
	Label.Size = UDim2.new(0.45, -Metrics.Inset, 1, 0)
	local Selector = Create("TextButton", {
		Name = "Selector",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -3, 0.5, 0),
		Size = UDim2.new(0.55, -3, 0, Metrics.Field),
		BackgroundTransparency = 0,
		Parent = Row,
	}, { Corner(Metrics.Radius) })
	local ValueText = Create("TextLabel", {
		Name = "Value",
		Position = UDim2.fromOffset(Metrics.Inset, 0),
		Size = UDim2.new(1, -(Metrics.Inset + 22), 1, 0),
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Selector,
	})
	local Chevron = Create("TextLabel", {
		Name = "Chevron",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		Text = "›",
		FontFace = Typography.Medium.Face,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Center,
		Rotation = 90,
		Parent = Selector,
	})
	Theme:Bind(Selector, { BackgroundColor3 = "Field" })
	Theme:Bind(ValueText, { TextColor3 = "Text" })
	Theme:Bind(Chevron, { TextColor3 = "TextFaint" })

	local function Compute()
		if Multi then
			local List = {}
			for Index = 1, #Items do
				if Selected[Items[Index]] then
					List[#List + 1] = Items[Index]
				end
			end
			return List
		end
		for Index = 1, #Items do
			if Selected[Items[Index]] then
				return Items[Index]
			end
		end
		return nil
	end

	local function Count(Set)
		local Total = 0
		for Key in next, Set do
			Total = Total + 1
		end
		return Total
	end

	local function Display()
		local Value = Widget.Value
		local Text
		if Multi then
			if #Value == 1 or #Value == 2 then
				Text = table.concat(Value, ", ")
			elseif #Value > 2 then
				Text = Value[1] .. ", " .. Value[2] .. " +" .. tostring(#Value - 2)
			end
		else
			Text = Value
		end
		ValueText.Text = Text or tostring(Options.Placeholder or "None")
		Theme:Set(ValueText, "TextColor3", Text and "Text" or "TextFaint")
	end

	local function RefreshRows(Duration)
		if not Popup then
			return
		end
		for Item, Entry in next, Popup.Rows do
			local On = Selected[Item] == true
			Theme:Set(Entry.Label, "TextColor3", On and "Text" or "TextDim", Duration)
			if Entry.CheckFill then
				Theme:Set(Entry.CheckStroke, "Color", On and "Accent" or "LineStrong", Duration)
				Animate(Entry.CheckFill, Duration, { Size = On and UDim2.fromOffset(6, 6) or UDim2.fromOffset(0, 0) })
			else
				Animate(Entry.Marker, Duration, { BackgroundTransparency = On and 0 or 1 }, Enum.EasingStyle.Quad)
			end
		end
	end

	local function Resolve(Selection)
		local Result = {}
		if Selection == nil or Selection == false then
			return Result
		end
		local function Take(Item)
			if typeof(Item) == "number" then
				Item = Items[math.floor(Item)]
			end
			if Item == nil then
				return
			end
			Item = tostring(Item)
			if Util.Find(Items, Item) and (Multi or next(Result) == nil) then
				Result[Item] = true
			end
		end
		if typeof(Selection) == "table" then
			if #Selection > 0 then
				for Index = 1, #Selection do
					Take(Selection[Index])
				end
			else
				for Key, Value in next, Selection do
					if Value == true then
						Take(Key)
					end
				end
			end
		else
			Take(Selection)
		end
		return Result
	end

	local function Same(First, Second)
		for Key in next, First do
			if not Second[Key] then
				return false
			end
		end
		for Key in next, Second do
			if not First[Key] then
				return false
			end
		end
		return true
	end

	local function Commit(Result, Silent)
		for Key in next, Result do
			if not Util.Find(Items, Key) then
				Result[Key] = nil
			end
		end
		local Maximum = tonumber(Options.MaxSelected)
		if Multi and Maximum then
			local Kept = 0
			for Index = 1, #Items do
				local Item = Items[Index]
				if Result[Item] then
					Kept = Kept + 1
					if Kept > Maximum then
						Result[Item] = nil
					end
				end
			end
		end
		if Options.Required and next(Result) == nil and #Items > 0 then
			Result[Items[1]] = true
		end
		local Changed = not Same(Result, Selected)
		Selected = Result
		Widget.Value = Compute()
		Display()
		RefreshRows(Motion.Fast)
		if Changed and not Silent then
			if Multi then
				local Set = {}
				for Key in next, Selected do
					Set[Key] = true
				end
				Widget:Emit(Util.Copy(Widget.Value), Set)
			else
				Widget:Emit(Widget.Value, Widget:GetSelectedIndex())
			end
		end
		return Changed
	end

	local function CopySelected()
		local Result = {}
		for Key in next, Selected do
			Result[Key] = true
		end
		return Result
	end

	local function Choose(Item)
		local Was = Selected[Item] == true
		if Multi then
			local Result = CopySelected()
			if Was then
				if Options.Required and Count(Result) <= 1 then
					return
				end
				Result[Item] = nil
			else
				local Maximum = tonumber(Options.MaxSelected)
				if Maximum and Count(Result) >= Maximum then
					return
				end
				Result[Item] = true
			end
			Commit(Result)
		else
			if Was then
				if Options.AllowNone and not Options.Required then
					Commit({})
				end
			else
				Commit({ [Item] = true })
			end
			Runtime.Popups:Close("Picked")
		end
	end

	local function Searchable()
		return Options.Search == true or (Options.Search ~= false and #Items > 10)
	end

	local function PopupHeight()
		local Visible = 0
		for Item, Entry in next, Popup.Rows do
			if Entry.Button.Visible then
				Visible = Visible + 1
			end
		end
		Popup.Empty.Visible = Visible == 0
		Popup.Empty.Text = #Items == 0 and "No options" or "No matches"
		local Shown = math.max(Visible, 1)
		local ListHeight = math.min(Shown, 8) * RowHeight
		local InnerWidth = Popup.Width - 8
		local RowWidth = InnerWidth - (Shown > 8 and 6 or 0)
		Popup.List.Size = UDim2.fromOffset(InnerWidth, ListHeight)
		Popup.List.CanvasSize = UDim2.fromOffset(0, Shown * RowHeight)
		Popup.Empty.Size = UDim2.fromOffset(RowWidth, RowHeight)
		for Item, Entry in next, Popup.Rows do
			Entry.Button.Size = UDim2.fromOffset(RowWidth, RowHeight)
		end
		return ListHeight + 8 + Popup.SearchHeight
	end

	local function ApplyFilter()
		if not Popup then
			return
		end
		local Term = Popup.Search and string.lower(Popup.Search.Text) or ""
		for Item, Entry in next, Popup.Rows do
			Entry.Button.Visible = Term == "" or string.find(string.lower(Item), Term, 1, true) ~= nil
		end
		if Term ~= Popup.Term then
			Popup.Term = Term
			Popup.List.CanvasPosition = Vector2.new(0, 0)
		end
		local Height = PopupHeight()
		if Runtime.Popups:IsOpen(Widget) then
			Runtime.Popups:Resize(Height)
		end
	end

	local function BuildRows()
		for Item, Entry in next, Popup.Rows do
			Theme:Unbind(Entry.Button)
			Entry.Button:Destroy()
		end
		Popup.Rows = {}
		for Index = 1, #Items do
			local Item = Items[Index]
			local Button = Create("TextButton", {
				Name = "Option",
				Size = UDim2.fromOffset(Popup.Width - 8, RowHeight),
				BackgroundTransparency = 1,
				LayoutOrder = Index,
				Parent = Popup.List,
			}, { Corner(Metrics.Radius) })
			Theme:Bind(Button, { BackgroundColor3 = "Hover" })
			local Entry = { Button = Button }
			local TextX = 12
			if Multi then
				local Check = Create("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 8, 0.5, 0),
					Size = UDim2.fromOffset(12, 12),
					Parent = Button,
				}, { Corner(3) })
				local CheckStroke = Outline()
				CheckStroke.Parent = Check
				local CheckFill = Create("Frame", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(0, 0),
					BackgroundTransparency = 0,
					Parent = Check,
				}, { Corner(2) })
				Theme:Bind(CheckStroke, { Color = "LineStrong" })
				Theme:Bind(CheckFill, { BackgroundColor3 = "Accent" })
				Entry.CheckStroke = CheckStroke
				Entry.CheckFill = CheckFill
				TextX = 28
			else
				local Marker = Create("Frame", {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 2, 0.5, 0),
					Size = UDim2.fromOffset(2, 12),
					BackgroundTransparency = 1,
					Parent = Button,
				}, { Corner(1) })
				Theme:Bind(Marker, { BackgroundColor3 = "Accent" })
				Entry.Marker = Marker
			end
			local Text = Create("TextLabel", {
				Position = UDim2.fromOffset(TextX, 0),
				Size = UDim2.new(1, -(TextX + 8), 1, 0),
				Text = Item,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = Button,
			})
			Theme:Bind(Text, { TextColor3 = "TextDim" })
			Entry.Label = Text
			Button.MouseEnter:Connect(function()
				Animate(Button, Motion.Fast, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
			end)
			Button.MouseLeave:Connect(function()
				Animate(Button, Motion.Fast, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			end)
			Button.Activated:Connect(function()
				Choose(Item)
			end)
			Popup.Rows[Item] = Entry
		end
		RefreshRows(0)
	end

	local function Close()
		if Runtime.Popups:IsOpen(Widget) then
			Runtime.Popups:Close("Toggle")
		end
	end

	local function Open()
		local Width = math.max(math.floor(Selector.AbsoluteSize.X / Runtime:ContentScale() + 0.5), 150)
		local Frame = PopupFrame(Runtime, "ComboList")
		local SearchHeight = 0
		local SearchBox
		if Searchable() then
			SearchHeight = 30
			local SearchFrame = Create("Frame", {
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.new(1, -8, 0, 24),
				BackgroundTransparency = 0,
				Parent = Frame,
			}, { Corner(Metrics.Radius) })
			Theme:Bind(SearchFrame, { BackgroundColor3 = "Field" })
			SearchBox = Create("TextBox", {
				Position = UDim2.fromOffset(Metrics.Inset, 0),
				Size = UDim2.new(1, -Metrics.Inset * 2, 1, 0),
				PlaceholderText = "Filter",
				TextSize = 12,
				Parent = SearchFrame,
			})
			Theme:Bind(SearchBox, { TextColor3 = "Text", PlaceholderColor3 = "TextFaint" })
		end
		local List = Create("ScrollingFrame", {
			Name = "List",
			Position = UDim2.fromOffset(4, 4 + SearchHeight),
			Size = UDim2.fromOffset(Width - 8, RowHeight),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			Parent = Frame,
		}, { Layout() })
		Theme:Bind(List, { ScrollBarImageColor3 = "LineStrong" })
		local Empty = Create("TextLabel", {
			Size = UDim2.fromOffset(Width - 8, RowHeight),
			Text = "No options",
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Center,
			Visible = false,
			LayoutOrder = 0,
			Parent = List,
		})
		Theme:Bind(Empty, { TextColor3 = "TextFaint" })
		Popup = { Frame = Frame, List = List, Search = SearchBox, SearchHeight = SearchHeight, Rows = {}, Empty = Empty, Width = Width, Term = "" }
		BuildRows()
		ApplyFilter()
		local Owned = Popup
		Runtime.Popups:Open({
			Frame = Frame,
			Anchor = Selector,
			Width = Width,
			Height = PopupHeight(),
			Owner = Widget,
			Clip = Widget:ClipFrame(),
			OnClose = function()
				if Popup == Owned then
					Popup = nil
				end
				Animate(Chevron, Motion.Fast, { Rotation = 90 })
				Theme:Set(Selector, "BackgroundColor3", Widget.Hovered and "FieldHover" or "Field", Motion.Fast)
			end,
		})
		Animate(Chevron, Motion.Base, { Rotation = -90 })
		if SearchBox then
			SearchBox:GetPropertyChangedSignal("Text"):Connect(ApplyFilter)
			task.defer(function()
				if Popup == Owned and SearchBox.Parent then
					SearchBox:CaptureFocus()
				end
			end)
		end
	end

	local function Rebuilt(Silent)
		if Popup then
			BuildRows()
			ApplyFilter()
		end
		Commit(CopySelected(), Silent)
	end

	function Widget.Set(Self, Value, Silent)
		Commit(Resolve(Value), Silent)
		return Widget
	end

	Widget.Select = Widget.Set

	function Widget.Get()
		if Multi then
			return Util.Copy(Widget.Value)
		end
		return Widget.Value
	end

	Widget.GetSelected = Widget.Get

	function Widget.GetSelectedIndex()
		if Multi then
			local List = {}
			for Index = 1, #Items do
				if Selected[Items[Index]] then
					List[#List + 1] = Index
				end
			end
			return List
		end
		for Index = 1, #Items do
			if Selected[Items[Index]] then
				return Index
			end
		end
		return nil
	end

	function Widget.IsSelected(Self, Item)
		if typeof(Item) == "number" then
			Item = Items[math.floor(Item)]
		end
		return Item ~= nil and Selected[tostring(Item)] == true
	end

	function Widget.GetOptions()
		return Util.Copy(Items)
	end

	function Widget.IsOption(Self, Item)
		return Item ~= nil and Util.Find(Items, tostring(Item)) ~= nil
	end

	function Widget.AddOption(Self, Item, Position)
		local Added = AddItem(Item, Position)
		if Added then
			Rebuilt()
		end
		return Added
	end

	function Widget.InsertOptions(Self, List, Position)
		if typeof(List) ~= "table" then
			return Widget
		end
		local Offset = 0
		for Index = 1, #List do
			if AddItem(List[Index], Position and (Position + Offset) or nil) then
				Offset = Offset + 1
			end
		end
		Rebuilt()
		return Widget
	end

	function Widget.RemoveOption(Self, Item)
		if typeof(Item) == "number" then
			Item = Items[math.floor(Item)]
		end
		if Item == nil then
			return false
		end
		Item = tostring(Item)
		local Index = Util.Find(Items, Item)
		if not Index then
			return false
		end
		table.remove(Items, Index)
		Rebuilt()
		return true
	end

	function Widget.RemoveOptions(Self, List)
		if typeof(List) ~= "table" then
			return Widget
		end
		local Names = {}
		for Index = 1, #List do
			local Item = List[Index]
			if typeof(Item) == "number" then
				Item = Items[math.floor(Item)]
			end
			if Item ~= nil then
				Names[#Names + 1] = tostring(Item)
			end
		end
		for Index = 1, #Names do
			local Position = Util.Find(Items, Names[Index])
			if Position then
				table.remove(Items, Position)
			end
		end
		Rebuilt()
		return Widget
	end

	function Widget.ClearOptions()
		Items = {}
		Rebuilt()
		return Widget
	end

	function Widget.SetOptions(Self, List)
		Items = {}
		if typeof(List) == "table" then
			for Index = 1, #List do
				AddItem(List[Index])
			end
		end
		Rebuilt()
		return Widget
	end

	function Widget.Open()
		if not Runtime.Popups:IsOpen(Widget) then
			Open()
		end
		return Widget
	end

	function Widget.Close()
		Close()
		return Widget
	end

	function Widget.Serialize()
		if Multi then
			return Util.Copy(Widget.Value)
		end
		return Widget.Value or false
	end

	Widget.Maid:Give(Selector.Activated:Connect(function()
		if Runtime.Popups:IsOpen(Widget) then
			Close()
		else
			Open()
		end
	end))
	HookHover(Widget, Row, Row, function(Hovered)
		Theme:Set(Label, "TextColor3", Hovered and "Text" or "TextDim", Motion.Fast)
		if not Runtime.Popups:IsOpen(Widget) then
			Theme:Set(Selector, "BackgroundColor3", Hovered and "FieldHover" or "Field", Motion.Fast)
		end
	end)

	Commit(Resolve(Options.Default ~= nil and Options.Default or Options.Value), true)
	Widget.Default = Widget:Serialize()
	return Adopt(Widget)
end

Components.Dropdown = Components.Combo

function Components.Button(Page, Options)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, "Button", Options, "Button")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Style = Options.Style or (Options.Primary and "Primary") or (Options.Danger and "Danger") or "Default"
	local Row = BuildRow(Widget, Metrics.Row, false)
	local Surface = Create("TextButton", {
		Name = "Surface",
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, 0, 1, -2),
		BackgroundTransparency = 0,
		Parent = Row,
	}, { Corner(Metrics.Radius) })
	local Label = Create("TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(Metrics.Inset, 0),
		Size = UDim2.new(1, -Metrics.Inset * 2, 1, 0),
		Text = Widget.Name,
		FontFace = Typography.Medium.Face,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Surface,
	})
	Widget.Label = Label
	AttachBadge(Widget, Label, Typography.Medium.Enum)
	local Armed = 0
	local ArmedToken = 0

	local function Render(Duration)
		local Background = Style == "Primary" and "Accent" or (Widget.Hovered and "FieldHover" or "Field")
		local Foreground = Style == "Primary" and "AccentText" or (Style == "Danger" and "Negative" or "Text")
		if Armed > 0 then
			Foreground = Style == "Primary" and "AccentText" or "Warning"
		end
		Theme:Set(Surface, "BackgroundColor3", Background, Duration)
		Theme:Set(Label, "TextColor3", Foreground, Duration)
		if Style == "Primary" then
			Animate(Surface, Duration, { BackgroundTransparency = Widget.Hovered and 0.12 or 0 }, Enum.EasingStyle.Quad)
		end
	end

	local function Fire()
		Theme:Set(Surface, "BackgroundColor3", Style == "Primary" and "Accent" or "LineStrong", 0)
		Render(Motion.Slow)
		Widget.Changed:Fire()
		Util.Spawn(Options.Callback)
	end

	local function Disarm()
		Armed = 0
		Label.Text = Widget.Name
		Render(Motion.Fast)
	end

	function Widget.Press()
		Fire()
		return Widget
	end

	function Widget.SetStyle(Self, NewStyle)
		Style = NewStyle or "Default"
		Render(Motion.Fast)
		return Widget
	end

	Widget.Rename = function()
		if Armed == 0 then
			Label.Text = Widget.Name
		end
	end

	Widget.Maid:Give(Surface.Activated:Connect(function()
		if Options.Confirm and Armed == 0 then
			Armed = 1
			ArmedToken = ArmedToken + 1
			local Token = ArmedToken
			Label.Text = typeof(Options.Confirm) == "string" and Options.Confirm or "Press again to confirm"
			Render(Motion.Fast)
			task.delay(2.5, function()
				if ArmedToken == Token and Armed > 0 and not Widget.Removed then
					Disarm()
				end
			end)
			return
		end
		if Armed > 0 then
			ArmedToken = ArmedToken + 1
			Disarm()
		end
		Fire()
	end))
	HookHover(Widget, Surface, nil, function()
		Render(Motion.Fast)
	end)
	Render(0)
	return Adopt(Widget)
end

local function BuildColorPopover(Runtime)
	local Theme = Runtime.Theme
	local Picker = { Hue = 0, Saturation = 0, Value = 1, Alpha = 1, Target = nil, Slot = 1 }
	local Width = 232
	local Height = 248
	local Frame = PopupFrame(Runtime, "ColorPicker")
	Frame.Visible = false
	Frame.Parent = Runtime.Layers.Popups
	Picker.Frame = Frame

	local Title = Create("TextLabel", {
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.new(1, -20, 0, 22),
		FontFace = Typography.Medium.Face,
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Frame,
	})
	Theme:Bind(Title, { TextColor3 = "TextDim" })

	local SegmentHolder = Create("Frame", {
		Position = UDim2.fromOffset(10, 8),
		Size = UDim2.new(1, -20, 0, 22),
		BackgroundTransparency = 0,
		Visible = false,
		Parent = Frame,
	}, { Corner(Metrics.Radius) })
	Theme:Bind(SegmentHolder, { BackgroundColor3 = "Field" })
	local Segments = {}
	for Index = 1, 2 do
		local Segment = Create("TextButton", {
			Position = UDim2.new((Index - 1) * 0.5, Index == 1 and 2 or 1, 0, 2),
			Size = UDim2.new(0.5, -3, 1, -4),
			BackgroundTransparency = 1,
			Parent = SegmentHolder,
		}, { Corner(2) })
		local Dot = Create("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(8, 8),
			BackgroundTransparency = 0,
			Parent = Segment,
		}, { Corner(4) })
		local DotStroke = Outline()
		DotStroke.Parent = Dot
		local Text = Create("TextLabel", {
			Position = UDim2.fromOffset(22, 0),
			Size = UDim2.new(1, -28, 1, 0),
			TextSize = 12,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Parent = Segment,
		})
		Theme:Bind(Segment, { BackgroundColor3 = "Panel" })
		Theme:Bind(DotStroke, { Color = "LineStrong" })
		Theme:Bind(Text, { TextColor3 = "TextDim" })
		Segments[Index] = { Button = Segment, Dot = Dot, Text = Text }
	end

	local Field = Create("Frame", {
		Name = "Field",
		Position = UDim2.fromOffset(10, 38),
		Size = UDim2.new(1, -42, 0, 118),
		BackgroundTransparency = 0,
		Parent = Frame,
	}, { Corner(Metrics.Radius) })
	Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = Field,
	}, {
		Corner(Metrics.Radius),
		Create("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		}),
	})
	Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(0, 0, 0),
		Parent = Field,
	}, {
		Corner(Metrics.Radius),
		Create("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
		}),
	})
	local FieldCursor = Create("Frame", {
		Name = "Cursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(10, 10),
		Parent = Field,
	}, { Corner(5), Create("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }) })
	local FieldHit = Create("TextButton", { Size = UDim2.fromScale(1, 1), Parent = Field })

	local HueKeypoints = {}
	for Index = 0, 6 do
		HueKeypoints[#HueKeypoints + 1] = ColorSequenceKeypoint.new(Index / 6, Color3.fromHSV((Index / 6) % 1, 1, 1))
	end
	local HueBar = Create("Frame", {
		Name = "Hue",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 38),
		Size = UDim2.fromOffset(14, 118),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = Frame,
	}, { Corner(Metrics.Radius), Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(HueKeypoints) }) })
	local HueCursor = Create("Frame", {
		Name = "Cursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(1, 4, 0, 4),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = HueBar,
	}, { Corner(2), Create("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.55 }) })
	local HueHit = Create("TextButton", { Size = UDim2.fromScale(1, 1), Parent = HueBar })

	local AlphaBar = Create("Frame", {
		Name = "Alpha",
		Position = UDim2.fromOffset(10, 164),
		Size = UDim2.new(1, -20, 0, 12),
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Parent = Frame,
	}, { Corner(Metrics.Radius) })
	Theme:Bind(AlphaBar, { BackgroundColor3 = "FieldHover" })
	for Column = 0, 39 do
		for RowIndex = 0, 1 do
			if (Column + RowIndex) % 2 == 0 then
				local Square = Create("Frame", {
					Position = UDim2.fromOffset(Column * 6, RowIndex * 6),
					Size = UDim2.fromOffset(6, 6),
					BackgroundTransparency = 0,
					Parent = AlphaBar,
				})
				Theme:Bind(Square, { BackgroundColor3 = "LineStrong" })
			end
		end
	end
	local AlphaOverlay = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		Parent = AlphaBar,
	}, { Create("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }) }) })
	local AlphaCursor = Create("Frame", {
		Name = "Cursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0, 4, 1, 4),
		BackgroundTransparency = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = AlphaBar,
	}, { Corner(2), Create("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.55 }) })
	local AlphaHit = Create("TextButton", { Size = UDim2.fromScale(1, 1), Parent = AlphaBar })

	local Preview = Create("Frame", {
		Position = UDim2.fromOffset(10, 186),
		Size = UDim2.fromOffset(22, 22),
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Parent = Frame,
	})
	Theme:Bind(Preview, { BackgroundColor3 = "FieldHover" })
	for Index = 0, 1 do
		local Square = Create("Frame", {
			Position = UDim2.fromOffset(Index * 11, Index * 11),
			Size = UDim2.fromOffset(11, 11),
			BackgroundTransparency = 0,
			Parent = Preview,
		})
		Theme:Bind(Square, { BackgroundColor3 = "LineStrong" })
	end
	local PreviewFill = Create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		Parent = Preview,
	})
	local PreviewStroke = Outline()
	PreviewStroke.Parent = Preview
	Theme:Bind(PreviewStroke, { Color = "LineStrong" })

	local function FieldBox(Position, Size)
		local Holder = Create("Frame", {
			Position = Position,
			Size = Size,
			BackgroundTransparency = 0,
			Parent = Frame,
		}, { Corner(Metrics.Radius) })
		local Box = Create("TextBox", {
			Position = UDim2.fromOffset(Metrics.Inset, 0),
			Size = UDim2.new(1, -Metrics.Inset * 2, 1, 0),
			FontFace = Typography.Mono.Face,
			TextSize = 12,
			ClipsDescendants = true,
			Parent = Holder,
		})
		Theme:Bind(Holder, { BackgroundColor3 = "Field" })
		Theme:Bind(Box, { TextColor3 = "Text" })
		return Box
	end

	local HexBox = FieldBox(UDim2.fromOffset(38, 186), UDim2.new(1, -106, 0, 22))
	local AlphaBox = FieldBox(UDim2.new(1, -62, 0, 186), UDim2.fromOffset(52, 22))
	AlphaBox.TextXAlignment = Enum.TextXAlignment.Right

	local Actions = {}
	local ActionNames = { "Copy", "Paste", "Reset" }
	local ActionX = 10
	for Index = 1, #ActionNames do
		local Name = ActionNames[Index]
		local TextWidth = math.floor(Util.Measure(Name, 12, Typography.Regular.Enum)) + 12
		local Button = Create("TextButton", {
			Position = UDim2.fromOffset(ActionX, 216),
			Size = UDim2.fromOffset(TextWidth, 22),
			Text = Name,
			TextSize = 12,
			BackgroundTransparency = 1,
			Parent = Frame,
		}, { Corner(Metrics.Radius) })
		Theme:Bind(Button, { TextColor3 = "TextFaint", BackgroundColor3 = "Field" })
		Button.MouseEnter:Connect(function()
			Theme:Set(Button, "TextColor3", "Text", Motion.Fast)
			Animate(Button, Motion.Fast, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
		end)
		Button.MouseLeave:Connect(function()
			Theme:Set(Button, "TextColor3", "TextFaint", Motion.Fast)
			Animate(Button, Motion.Fast, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		end)
		Actions[Name] = Button
		ActionX = ActionX + TextWidth + 4
	end

	local function CurrentColor()
		return Color3.fromHSV(Picker.Hue, Picker.Saturation, Picker.Value)
	end

	local function Sync()
		local Color = CurrentColor()
		local Target = Picker.Target
		local AlphaEnabled = Target == nil or Target.AlphaEnabled
		Field.BackgroundColor3 = Color3.fromHSV(Picker.Hue, 1, 1)
		FieldCursor.Position = UDim2.fromScale(Picker.Saturation, 1 - Picker.Value)
		HueCursor.Position = UDim2.new(0.5, 0, Picker.Hue, 0)
		AlphaOverlay.BackgroundColor3 = Color
		AlphaCursor.Position = UDim2.new(Picker.Alpha, 0, 0.5, 0)
		AlphaBar.Visible = AlphaEnabled
		AlphaBox.Parent.Visible = AlphaEnabled
		PreviewFill.BackgroundColor3 = Color
		PreviewFill.BackgroundTransparency = 1 - Picker.Alpha
		if not HexBox:IsFocused() then
			HexBox.Text = "#" .. Util.ToHex(Color)
		end
		if not AlphaBox:IsFocused() then
			AlphaBox.Text = tostring(math.floor(Picker.Alpha * 100 + 0.5)) .. "%"
		end
		if Target and Target.Dual then
			for Index = 1, 2 do
				local Segment = Segments[Index]
				local Slot = Target.Slots[Index]
				local Active = Picker.Slot == Index
				Segment.Dot.BackgroundColor3 = Slot.Color
				Segment.Text.Text = Slot.Name
				Theme:Set(Segment.Button, "BackgroundColor3", "Panel")
				Animate(Segment.Button, Motion.Fast, { BackgroundTransparency = Active and 0 or 1 }, Enum.EasingStyle.Quad)
				Theme:Set(Segment.Text, "TextColor3", Active and "Text" or "TextDim", Motion.Fast)
			end
		end
	end

	local function Apply()
		if Picker.Target then
			Picker.Target:SetSlot(Picker.Slot, CurrentColor(), Picker.Alpha)
		end
		Sync()
	end

	local function Load(Color, Alpha)
		local Hue, Saturation, Value = Color:ToHSV()
		if Saturation > 0.001 and Value > 0.001 then
			Picker.Hue = Hue
		end
		Picker.Saturation = Saturation
		Picker.Value = Value
		if Alpha ~= nil then
			Picker.Alpha = Util.Clamp(Alpha, 0, 1)
		end
	end

	local function BindDrag(Hit, Handler)
		Hit.InputBegan:Connect(function(InputObject)
			if not Util.IsPointer(InputObject) then
				return
			end
			Handler(Util.Pointer(InputObject))
			Runtime.Input:BeginDrag(InputObject, Handler, nil)
		end)
	end

	BindDrag(FieldHit, function(Point)
		local Position = Field.AbsolutePosition
		local Size = Field.AbsoluteSize
		if Size.X <= 0 or Size.Y <= 0 then
			return
		end
		Picker.Saturation = Util.Clamp((Point.X - Position.X) / Size.X, 0, 1)
		Picker.Value = 1 - Util.Clamp((Point.Y - Position.Y) / Size.Y, 0, 1)
		Apply()
	end)

	BindDrag(HueHit, function(Point)
		local Position = HueBar.AbsolutePosition
		local Size = HueBar.AbsoluteSize
		if Size.Y <= 0 then
			return
		end
		Picker.Hue = Util.Clamp((Point.Y - Position.Y) / Size.Y, 0, 0.999)
		Apply()
	end)

	BindDrag(AlphaHit, function(Point)
		local Position = AlphaBar.AbsolutePosition
		local Size = AlphaBar.AbsoluteSize
		if Size.X <= 0 then
			return
		end
		Picker.Alpha = Util.Clamp((Point.X - Position.X) / Size.X, 0, 1)
		Apply()
	end)

	HexBox.FocusLost:Connect(function()
		local Color = Util.FromHex(HexBox.Text)
		if Color then
			Load(Color, nil)
			Apply()
		else
			Sync()
		end
	end)

	AlphaBox.FocusLost:Connect(function()
		local Text = AlphaBox.Text
		local Number = tonumber((string.gsub(Text, "[^%d%.]", "")))
		if Number then
			if string.find(Text, "%", 1, true) or Number > 1 then
				Number = Number / 100
			end
			Picker.Alpha = Util.Clamp(Number, 0, 1)
			Apply()
		else
			Sync()
		end
	end)

	Actions.Copy.Activated:Connect(function()
		local Color = CurrentColor()
		Runtime.Clipboard = { Color = Color, Alpha = Picker.Alpha }
		if typeof(setclipboard) == "function" then
			pcall(setclipboard, "#" .. Util.ToHex(Color))
		end
		Runtime:Notify({ Title = "Color copied", Text = "#" .. Util.ToHex(Color), Duration = 2 })
	end)

	Actions.Paste.Activated:Connect(function()
		local Clip = Runtime.Clipboard
		if Clip then
			Load(Clip.Color, Clip.Alpha)
			Apply()
		end
	end)

	Actions.Reset.Activated:Connect(function()
		local Target = Picker.Target
		if Target then
			local Default = Target.DefaultSlots[Picker.Slot]
			if Default then
				Load(Default.Color, Default.Alpha)
				Apply()
			end
		end
	end)

	for Index = 1, 2 do
		Segments[Index].Button.Activated:Connect(function()
			Picker.Select(Index)
		end)
	end

	function Picker.Select(Slot)
		local Target = Picker.Target
		if not Target or not Target.Slots[Slot] then
			return
		end
		Picker.Slot = Slot
		local Data = Target.Slots[Slot]
		Load(Data.Color, Data.Alpha)
		Sync()
	end

	function Picker.Open(Target, Slot, Anchor)
		local Popups = Runtime.Popups
		local IsOpen = Popups:IsOpen(Picker)
		if IsOpen and Picker.Target == Target and Picker.Slot == Slot then
			Popups:Close("Toggle")
			return
		end
		if IsOpen and Picker.Target == Target then
			Picker.Select(Slot)
			return
		end
		Picker.Target = Target
		Picker.Original = Target:Serialize()
		Title.Visible = not Target.Dual
		SegmentHolder.Visible = Target.Dual == true
		Title.Text = Target.Name
		Picker.Select(Slot)
		Popups:Open({
			Frame = Frame,
			Anchor = Anchor,
			Width = Width,
			Height = Height,
			Owner = Picker,
			Persistent = true,
			Align = "Right",
			Clip = Target:ClipFrame(),
			Keep = Target.KeepFrames,
			OnClose = function(Reason)
				if Reason == "Escape" and Picker.Target and Picker.Original then
					Picker.Target:Set(Picker.Original)
				end
				Picker.Target = nil
				Picker.Original = nil
			end,
		})
	end

	function Picker.Refresh()
		if Picker.Target and Runtime.Popups:IsOpen(Picker) then
			local Data = Picker.Target.Slots[Picker.Slot]
			Load(Data.Color, Data.Alpha)
			Sync()
		end
	end

	Sync()
	return Picker
end

local function BuildColorWidget(Page, Options, Dual)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, Dual and "ColorPicker2" or "ColorPicker", Options, "Color")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	Widget.Dual = Dual
	Widget.AlphaEnabled = Options.NoAlpha ~= true

	local function Normalize(Value, FallbackColor, FallbackAlpha)
		local Color, Alpha = Util.ParseColor(Value)
		return Color or FallbackColor, Util.Clamp(Alpha or FallbackAlpha, 0, 1)
	end

	local White = Color3.new(1, 1, 1)
	local Slots = {}
	if Dual then
		local ColorA, AlphaA = Normalize(Options.DefaultA or Options.Primary or Options.Default, White, tonumber(Options.AlphaA or Options.Alpha) or 1)
		local ColorB, AlphaB = Normalize(Options.DefaultB or Options.Secondary, ColorA, tonumber(Options.AlphaB or Options.Alpha) or 1)
		Slots[1] = { Color = ColorA, Alpha = AlphaA, Name = tostring(Options.LabelA or "Primary") }
		Slots[2] = { Color = ColorB, Alpha = AlphaB, Name = tostring(Options.LabelB or "Secondary") }
	else
		local Color, Alpha = Normalize(Options.Default or Options.Color, White, tonumber(Options.Alpha) or 1)
		Slots[1] = { Color = Color, Alpha = Alpha, Name = Widget.Name }
	end
	if not Widget.AlphaEnabled then
		for Index = 1, #Slots do
			Slots[Index].Alpha = 1
		end
	end
	Widget.Slots = Slots
	Widget.DefaultSlots = {}
	for Index = 1, #Slots do
		Widget.DefaultSlots[Index] = { Color = Slots[Index].Color, Alpha = Slots[Index].Alpha }
	end
	Widget.Value = Slots[1].Color

	local Row = BuildRow(Widget, Metrics.Row, true)
	local SwatchWidth = 28
	local Reserved = Metrics.Inset * 2 + #Slots * (SwatchWidth + 4)
	local Label = RowLabel(Widget, Row, Metrics.Inset, Reserved)
	Widget.Swatches = {}
	local Fills = {}
	for Index = 1, #Slots do
		local Swatch = Create("TextButton", {
			Name = "Swatch",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -(Metrics.Inset + (#Slots - Index) * (SwatchWidth + 4)), 0.5, 0),
			Size = UDim2.fromOffset(SwatchWidth, 14),
			BackgroundTransparency = 0,
			ClipsDescendants = true,
			Parent = Row,
		})
		Theme:Bind(Swatch, { BackgroundColor3 = "FieldHover" })
		for Column = 0, 3 do
			for RowIndex = 0, 1 do
				if (Column + RowIndex) % 2 == 0 then
					local Square = Create("Frame", {
						Position = UDim2.fromOffset(Column * 7, RowIndex * 7),
						Size = UDim2.fromOffset(7, 7),
						BackgroundTransparency = 0,
						Parent = Swatch,
					})
					Theme:Bind(Square, { BackgroundColor3 = "LineStrong" })
				end
			end
		end
		local Fill = Create("Frame", {
			Name = "Fill",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 0,
			Parent = Swatch,
		})
		local SwatchStroke = Outline()
		SwatchStroke.Parent = Swatch
		Theme:Bind(SwatchStroke, { Color = "LineStrong" })
		Fills[Index] = Fill
		Widget.Swatches[Index] = Swatch
		Widget.Maid:Give(Swatch.Activated:Connect(function()
			Runtime:OpenColorPicker(Widget, Index, Swatch)
		end))
	end

	local function Render()
		for Index = 1, #Slots do
			Fills[Index].BackgroundColor3 = Slots[Index].Color
			Fills[Index].BackgroundTransparency = 1 - Slots[Index].Alpha
		end
	end

	local function EmitColors()
		if Dual then
			Widget:Emit(Slots[1].Color, Slots[1].Alpha, Slots[2].Color, Slots[2].Alpha)
		else
			Widget:Emit(Slots[1].Color, Slots[1].Alpha)
		end
	end

	local function Assign(Index, Color, Alpha)
		local Slot = Slots[Index]
		if not Slot then
			return false
		end
		local NewColor = typeof(Color) == "Color3" and Color or Slot.Color
		local NewAlpha = 1
		if Widget.AlphaEnabled then
			NewAlpha = Util.Clamp(tonumber(Alpha) or Slot.Alpha, 0, 1)
		end
		if Util.ToHex(NewColor) == Util.ToHex(Slot.Color) and math.abs(NewAlpha - Slot.Alpha) < 1e-4 then
			return false
		end
		Slot.Color = NewColor
		Slot.Alpha = NewAlpha
		return true
	end

	local function Finish(Changed, Silent)
		if not Changed then
			return
		end
		Widget.Value = Slots[1].Color
		Render()
		if Runtime.ColorPicker and Runtime.ColorPicker.Target == Widget and not Runtime.ColorPicker.Applying then
			Runtime.ColorPicker.Refresh()
		end
		if not Silent then
			EmitColors()
		end
	end

	function Widget.SetSlot(Self, Index, Color, Alpha, Silent)
		local Picker = Runtime.ColorPicker
		if Picker and Picker.Target == Widget then
			Picker.Applying = true
		end
		Finish(Assign(Index, Color, Alpha), Silent)
		if Picker then
			Picker.Applying = false
		end
		return Widget
	end

	function Widget.GetSlot(Self, Index)
		local Slot = Slots[Index or 1]
		if Slot then
			return Slot.Color, Slot.Alpha
		end
		return nil
	end

	function Widget.Get()
		if Dual then
			return Slots[1].Color, Slots[1].Alpha, Slots[2].Color, Slots[2].Alpha
		end
		return Slots[1].Color, Slots[1].Alpha
	end

	function Widget.GetColor(Self, Index)
		return Slots[Index or 1].Color
	end

	function Widget.GetAlpha(Self, Index)
		return Slots[Index or 1].Alpha
	end

	function Widget.SetColor(Self, Color, Index)
		local Parsed = Util.ParseColor(Color)
		return Widget:SetSlot(Index or 1, Parsed, nil)
	end

	function Widget.SetAlpha(Self, Alpha, Index)
		return Widget:SetSlot(Index or 1, nil, Alpha)
	end

	function Widget.Set(Self, Value, Silent)
		local Changed = false
		local IsPair = Dual and typeof(Value) == "table" and (
			typeof(Value[2]) == "table" or typeof(Value[2]) == "Color3" or typeof(Value[2]) == "string"
				or Value.A ~= nil or Value.B ~= nil or Value.Primary ~= nil or Value.Secondary ~= nil
		)
		if IsPair then
			local Entries = { Value[1] or Value.A or Value.Primary, Value[2] or Value.B or Value.Secondary }
			for Index = 1, 2 do
				if Entries[Index] ~= nil then
					local Color, Alpha = Util.ParseColor(Entries[Index])
					if Assign(Index, Color, Alpha) then
						Changed = true
					end
				end
			end
		else
			local Color, Alpha = Util.ParseColor(Value)
			Changed = Assign(1, Color, Alpha)
		end
		Finish(Changed, Silent)
		return Widget
	end

	function Widget.Serialize()
		if Dual then
			return {
				{ Color = Util.ToHex(Slots[1].Color), Alpha = Slots[1].Alpha },
				{ Color = Util.ToHex(Slots[2].Color), Alpha = Slots[2].Alpha },
			}
		end
		return { Color = Util.ToHex(Slots[1].Color), Alpha = Slots[1].Alpha }
	end

	function Widget.Open(Self, Index)
		Runtime:OpenColorPicker(Widget, Index or 1, Widget.Swatches[Index or 1])
		return Widget
	end

	Widget.KeepFrames = { Row }
	for Index = 1, #Widget.Swatches do
		Widget.KeepFrames[#Widget.KeepFrames + 1] = Widget.Swatches[Index]
	end
	Widget.Default = Widget:Serialize()
	Widget.Maid:Give(Row.Activated:Connect(function()
		Runtime:OpenColorPicker(Widget, 1, Widget.Swatches[1])
	end))
	HookHover(Widget, Row, Row, function(Hovered)
		Theme:Set(Label, "TextColor3", Hovered and "Text" or "TextDim", Motion.Fast)
	end)
	Render()
	return Adopt(Widget)
end

function Components.ColorPicker(Page, Options)
	return BuildColorWidget(Page, Options, false)
end

function Components.ColorPicker2(Page, Options)
	return BuildColorWidget(Page, Options, true)
end

local InputFilters = {
	Numeric = function(Text)
		local Negative = string.sub(Text, 1, 1) == "-"
		local Digits = string.gsub(Text, "[^%d%.]", "")
		local Whole, Rest = string.match(Digits, "^(%d*)(.*)$")
		local Fraction = ""
		if string.sub(Rest, 1, 1) == "." then
			Fraction = "." .. string.gsub(string.sub(Rest, 2), "%.", "")
		end
		return (Negative and "-" or "") .. Whole .. Fraction
	end,
	Integer = function(Text)
		local Negative = string.sub(Text, 1, 1) == "-"
		return (Negative and "-" or "") .. string.gsub(Text, "%D", "")
	end,
	Alpha = function(Text)
		return (string.gsub(Text, "[^%a ]", ""))
	end,
	AlphaNumeric = function(Text)
		return (string.gsub(Text, "[^%w]", ""))
	end,
	Hex = function(Text)
		return (string.gsub(Text, "[^%x#]", ""))
	end,
}

function Components.InputText(Page, Options)
	Options = Util.Options(Options)
	local Widget = NewWidget(Page, "InputText", Options, "Input")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Mode = Options.Filter or Options.AcceptedCharacters
	if Options.Numeric then
		Mode = "Numeric"
	end
	local BaseFilter = typeof(Mode) == "function" and Mode or InputFilters[Mode]
	local Limit = tonumber(Options.MaxLength or Options.CharacterLimit)

	local function Filter(Text)
		Text = tostring(Text or "")
		if BaseFilter then
			local Result = Util.Call(BaseFilter, Text)
			if typeof(Result) == "string" then
				Text = Result
			end
		end
		if Limit then
			Text = string.sub(Text, 1, math.floor(Limit))
		end
		return Text
	end

	local HasLabel = Options.Name ~= nil and tostring(Options.Name) ~= ""
	local Row = BuildRow(Widget, Metrics.Row, false)
	local Label
	if HasLabel then
		Label = RowLabel(Widget, Row, Metrics.Inset, 0)
		Label.Size = UDim2.new(0.45, -Metrics.Inset, 1, 0)
	end
	local FieldFrame = Create("Frame", {
		Name = "Field",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -3, 0.5, 0),
		Size = HasLabel and UDim2.new(0.55, -3, 0, Metrics.Field) or UDim2.new(1, -6, 0, Metrics.Field),
		BackgroundTransparency = 0,
		Parent = Row,
	}, { Corner(Metrics.Radius) })
	local FieldStroke = Outline()
	FieldStroke.Transparency = 1
	FieldStroke.Parent = FieldFrame
	local Box = Create("TextBox", {
		Name = "Box",
		Position = UDim2.fromOffset(Metrics.Inset, 0),
		Size = UDim2.new(1, -Metrics.Inset * 2, 1, 0),
		TextSize = 12,
		ClipsDescendants = true,
		PlaceholderText = tostring(Options.Placeholder or ""),
		Parent = FieldFrame,
	})
	Theme:Bind(FieldFrame, { BackgroundColor3 = "Field" })
	Theme:Bind(FieldStroke, { Color = "Accent" })
	Theme:Bind(Box, { TextColor3 = "Text", PlaceholderColor3 = "TextFaint" })
	Widget.Box = Box

	Widget.Value = Filter(Options.Default or Options.Value or "")
	Widget.Default = Widget.Value
	Box.Text = Widget.Value
	local FocusText = Widget.Value

	Widget.Maid:Give(Box:GetPropertyChangedSignal("Text"):Connect(function()
		local Filtered = Filter(Box.Text)
		if Filtered ~= Box.Text then
			Box.Text = Filtered
			return
		end
		if Filtered == Widget.Value then
			return
		end
		Widget.Value = Filtered
		Util.Spawn(Options.OnChanged, Filtered)
	end))

	Widget.Maid:Give(Box.Focused:Connect(function()
		FocusText = Widget.Value
		Animate(FieldStroke, Motion.Fast, { Transparency = 0.2 }, Enum.EasingStyle.Quad)
		Theme:Set(FieldFrame, "BackgroundColor3", "FieldHover", Motion.Fast)
	end))

	Widget.Maid:Give(Box.FocusLost:Connect(function(EnterPressed, Cause)
		Animate(FieldStroke, Motion.Fast, { Transparency = 1 }, Enum.EasingStyle.Quad)
		Theme:Set(FieldFrame, "BackgroundColor3", Widget.Hovered and "FieldHover" or "Field", Motion.Fast)
		if Cause and typeof(Cause) == "Instance" and Cause.KeyCode == Enum.KeyCode.Escape and Options.RevertOnEscape ~= false then
			if Widget.Value ~= FocusText then
				Widget.Value = FocusText
				Box.Text = FocusText
				Util.Spawn(Options.OnChanged, FocusText)
			end
			return
		end
		Widget:Emit(Widget.Value, EnterPressed == true)
		if EnterPressed and Options.ClearOnSubmit then
			Widget:Set("", true)
		end
	end))

	function Widget.Set(Self, Value, Silent)
		local Text = Filter(Value)
		Widget.Value = Text
		Box.Text = Text
		if not Silent then
			Widget:Emit(Text, false)
		end
		return Widget
	end

	function Widget.SetPlaceholder(Self, Text)
		Box.PlaceholderText = tostring(Text or "")
		return Widget
	end

	function Widget.Focus()
		Box:CaptureFocus()
		return Widget
	end

	function Widget.Clear(Self, Silent)
		return Widget:Set("", Silent)
	end

	function Widget.Serialize()
		return Widget.Value
	end

	HookHover(Widget, Row, Row, function(Hovered)
		if Label then
			Theme:Set(Label, "TextColor3", Hovered and "Text" or "TextDim", Motion.Fast)
		end
		if not Box:IsFocused() then
			Theme:Set(FieldFrame, "BackgroundColor3", Hovered and "FieldHover" or "Field", Motion.Fast)
		end
	end)
	return Adopt(Widget)
end

Components.Input = Components.InputText

local function BuildTextWidget(Page, Options, Kind)
	Options = Util.Options(Options)
	local Text = tostring(Options.Text or Options.Name or "")
	local Widget = NewWidget(Page, Kind, Options, Kind)
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	Widget.Searchable = false
	local IsTip = Kind == "Tip"
	local Row = Create("Frame", {
		Name = Kind,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = Page:NextOrder(),
		Parent = Page.Holder,
	}, { Padding(IsTip and 3 or 4, Metrics.Inset, IsTip and 3 or 4, IsTip and Metrics.Inset + 10 or Metrics.Inset) })
	Widget.Root = Row
	if IsTip then
		local Bar = Create("Frame", {
			Name = "Bar",
			Position = UDim2.fromOffset(-10, 1),
			Size = UDim2.fromOffset(2, 13),
			BackgroundTransparency = 0.35,
			Parent = Row,
		}, { Corner(1) })
		Theme:Bind(Bar, { BackgroundColor3 = "Accent" })
	end
	local Label = Create("TextLabel", {
		Name = "Text",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = Text,
		TextSize = tonumber(Options.Size) or (IsTip and 12 or 13),
		FontFace = Options.Bold and Typography.Medium.Face or Typography.Regular.Face,
		TextWrapped = true,
		RichText = Options.RichText == true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextXAlignment = Options.Center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left,
		Parent = Row,
	})
	Widget.TextLabel = Label
	Widget.Value = Text

	function Widget.SetColor(Self, Color)
		if typeof(Color) == "Color3" then
			Theme.Bindings[Label] = nil
			CancelTween(Label, "TextColor3")
			Label.TextColor3 = Color
		else
			Theme:Set(Label, "TextColor3", Color or (IsTip and "TextDim" or "TextDim"), Motion.Fast)
		end
		return Widget
	end

	function Widget.SetText(Self, Value)
		Widget.Value = tostring(Value or "")
		Label.Text = Widget.Value
		return Widget
	end

	function Widget.GetText()
		return Widget.Value
	end

	function Widget.Set(Self, Value)
		return Widget:SetText(Value)
	end

	Theme:Bind(Label, { TextColor3 = "TextDim" })
	if Options.Color ~= nil then
		Widget:SetColor(Options.Color)
	end
	return Adopt(Widget)
end

function Components.Text(Page, Options)
	return BuildTextWidget(Page, Options, "Text")
end

Components.Label = Components.Text

function Components.Tip(Page, Options)
	return BuildTextWidget(Page, Options, "Tip")
end

function Components.Spacing(Page, Options)
	local Height = 8
	if typeof(Options) == "number" then
		Height = Options
		Options = {}
	else
		Options = Util.Options(Options)
		Height = tonumber(Options.Height or Options.Size) or 8
	end
	local Widget = NewWidget(Page, "Spacing", Options, "Spacing")
	Widget.Searchable = false
	Widget.Root = Create("Frame", {
		Name = "Spacing",
		Size = UDim2.new(1, 0, 0, Height),
		LayoutOrder = Page:NextOrder(),
		Parent = Page.Holder,
	})
	function Widget.SetHeight(Self, Value)
		Widget.Root.Size = UDim2.new(1, 0, 0, tonumber(Value) or Height)
		return Widget
	end
	return Adopt(Widget)
end

function Components.Buttons(Page, Options)
	Options = Util.Options(Options)
	local Entries = Options.Buttons or Options
	local Widget = NewWidget(Page, "Buttons", Options, "Buttons")
	local Runtime = Widget.Runtime
	local Theme = Runtime.Theme
	local Row = BuildRow(Widget, Metrics.Row, false)
	local Count = 0
	for Index = 1, #Entries do
		if typeof(Entries[Index]) == "table" then
			Count = Count + 1
		end
	end
	Widget.Name = ""
	Widget.Items = {}
	local Names = {}
	local Gap = 4
	local Slot = 0
	for Index = 1, #Entries do
		local Entry = Entries[Index]
		if typeof(Entry) == "table" then
			Slot = Slot + 1
			local Style = Entry.Style or (Entry.Primary and "Primary") or (Entry.Danger and "Danger") or "Default"
			local Name = tostring(Entry.Name or Entry.Text or ("Button " .. Slot))
			Names[#Names + 1] = Name
			local Surface = Create("TextButton", {
				Name = "Surface",
				Position = UDim2.new((Slot - 1) / Count, Slot == 1 and 0 or Gap / 2, 0, 1),
				Size = UDim2.new(1 / Count, -Gap + (Slot == 1 and Gap / 2 or 0) + (Slot == Count and Gap / 2 or 0), 1, -2),
				BackgroundTransparency = 0,
				Parent = Row,
			}, { Corner(Metrics.Radius) })
			local Label = Create("TextLabel", {
				Position = UDim2.fromOffset(6, 0),
				Size = UDim2.new(1, -12, 1, 0),
				Text = Name,
				FontFace = Typography.Medium.Face,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = Surface,
			})
			local Item = { Surface = Surface, Label = Label, Name = Name, Style = Style, Hovered = false, Armed = false, Token = 0, Callback = Entry.Callback, Confirm = Entry.Confirm }
			local function Render(Duration)
				local Background = Item.Style == "Primary" and "Accent" or (Item.Hovered and "FieldHover" or "Field")
				local Foreground = Item.Style == "Primary" and "AccentText" or (Item.Style == "Danger" and "Negative" or "Text")
				if Item.Armed and Item.Style ~= "Primary" then
					Foreground = "Warning"
				end
				Theme:Set(Surface, "BackgroundColor3", Background, Duration)
				Theme:Set(Label, "TextColor3", Foreground, Duration)
				if Item.Style == "Primary" then
					Animate(Surface, Duration, { BackgroundTransparency = Item.Hovered and 0.12 or 0 }, Enum.EasingStyle.Quad)
				end
			end
			local function Fire()
				Theme:Set(Surface, "BackgroundColor3", Item.Style == "Primary" and "Accent" or "LineStrong", 0)
				Render(Motion.Slow)
				Widget.Changed:Fire(Item.Name, Slot)
				Util.Spawn(Item.Callback)
			end
			Item.Render = Render
			Item.Fire = Fire
			Widget.Maid:Give(Surface.Activated:Connect(function()
				if Item.Confirm and not Item.Armed then
					Item.Armed = true
					Item.Token = Item.Token + 1
					local Token = Item.Token
					Label.Text = typeof(Item.Confirm) == "string" and Item.Confirm or "Confirm?"
					Render(Motion.Fast)
					task.delay(2.5, function()
						if Item.Token == Token and Item.Armed and not Widget.Removed then
							Item.Armed = false
							Label.Text = Item.Name
							Render(Motion.Fast)
						end
					end)
					return
				end
				if Item.Armed then
					Item.Armed = false
					Item.Token = Item.Token + 1
					Label.Text = Item.Name
				end
				Fire()
			end))
			Widget.Maid:Give(Surface.MouseEnter:Connect(function()
				Item.Hovered = true
				Widget.Hovered = true
				Render(Motion.Fast)
				Widget.Tip = Entry.Tip ~= nil and tostring(Entry.Tip) or Widget.Options.Tip
				Runtime:ShowTip(Widget)
			end))
			Widget.Maid:Give(Surface.MouseLeave:Connect(function()
				Item.Hovered = false
				Widget.Hovered = false
				Render(Motion.Fast)
				Runtime:HideTip(Widget)
			end))
			Render(0)
			Widget.Items[Slot] = Item
		end
	end
	Widget.Name = table.concat(Names, " / ")
	Widget.Paths = {}
	for Index = 1, #Names do
		Widget.Paths[Index] = Widget.Tab.Name .. "/" .. Widget.Section.Name .. "/" .. Names[Index]
	end

	function Widget.Press(Self, Index)
		local Item = Widget.Items[tonumber(Index) or 1]
		if Item then
			Item.Fire()
		end
		return Widget
	end

	function Widget.SetLabel(Self, Index, Name)
		local Item = Widget.Items[tonumber(Index) or 1]
		if Item then
			Item.Name = tostring(Name)
			Item.Label.Text = Item.Name
		end
		return Widget
	end

	function Widget.SetStyle(Self, Index, Style)
		local Item = Widget.Items[tonumber(Index) or 1]
		if Item then
			Item.Style = Style or "Default"
			Item.Render(Motion.Fast)
		end
		return Widget
	end

	return Adopt(Widget)
end

local ContainerMethods = {}
ContainerMethods.__index = ContainerMethods

for Name, Builder in next, Components do
	ContainerMethods[Name] = function(Self, Options)
		return Builder(Self, Options)
	end
end

function ContainerMethods.NextOrder(Self)
	Self.Order = Self.Order + 1
	return Self.Order
end

local function NewPage(Section, Name, Named)
	local Runtime = Section.Runtime
	local Holder = Create("Frame", {
		Name = "Page",
		Size = Section:PageSize(),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = Section.Body,
	})
	local PageLayout = Layout({ Padding = UDim.new(0, Metrics.RowGap) })
	PageLayout.Parent = Holder
	local Page = setmetatable({
		Runtime = Runtime,
		Section = Section,
		Name = Name,
		Named = Named,
		Holder = Holder,
		Layout = PageLayout,
		Order = 0,
		Widgets = {},
	}, ContainerMethods)
	Runtime.Maid:Give(PageLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		if Section.ActivePage == Page then
			Section:UpdateScroll()
		end
	end))
	return Page
end

local SectionMethods = {}
SectionMethods.__index = SectionMethods

for Name, Builder in next, Components do
	SectionMethods[Name] = function(Self, Options)
		return Builder(Self.Pages[1], Options)
	end
end

function SectionMethods.PageSize(Self)
	if Self.Scroll then
		if Self.Width then
			return UDim2.new(0, math.max(0, Self.Width - 6), 0, 0)
		end
		return UDim2.new(1, -6, 0, 0)
	end
	return UDim2.new(1, 0, 0, 0)
end

function SectionMethods.SetWidth(Self, Width)
	if Self.Removed or not Width then
		return Self
	end
	Self.Width = Width
	if Self.Scroll then
		local Size = Self:PageSize()
		for Index = 1, #Self.Pages do
			Self.Pages[Index].Holder.Size = Size
		end
		Self:UpdateScroll()
	end
	return Self
end

function SectionMethods.UpdateScroll(Self)
	if not Self.Scroll or not Self.ActivePage or Self.Removed then
		return
	end
	local Content = Self.ActivePage.Layout.AbsoluteContentSize.Y / Self.Runtime:ContentScale()
	Self.Scroll.Size = UDim2.new(1, 0, 0, math.floor(math.min(Content, Self.MaxHeight) + 0.5))
	Self.Scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(Content))
end

function SectionMethods.PlaceMarker(Self, Animated)
	local Page = Self.ActivePage
	if not Page or not Page.Tab then
		Self.Marker.Visible = false
		return
	end
	Self.Marker.Visible = true
	Animate(Self.Marker, Animated and Motion.Base or 0, {
		Position = UDim2.new(0, Page.TabX, 1, 0),
		Size = UDim2.fromOffset(Page.TabWidth, 1),
	})
end

function SectionMethods.LayoutPages(Self)
	local Theme = Self.Runtime.Theme
	local Named = #Self.Pages > 1 or (Self.Pages[1] ~= nil and Self.Pages[1].Named)
	if not Named then
		Self.PageBar.Visible = false
		Self.Title.Size = UDim2.new(1, -Metrics.Inset * 2, 1, -1)
		return
	end
	local X = 0
	for Index = 1, #Self.Pages do
		local Page = Self.Pages[Index]
		local Width = math.floor(Util.Measure(Page.Name, 12, Typography.Regular.Enum)) + 2
		if not Page.Tab then
			local Button = Create("TextButton", {
				Name = "PageTab",
				TextSize = 12,
				Text = Page.Name,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = Self.PageBar,
			})
			Theme:Bind(Button, { TextColor3 = Self.ActivePage == Page and "Text" or "TextFaint" })
			Button.Activated:Connect(function()
				Self:SelectPage(Page)
			end)
			Button.MouseEnter:Connect(function()
				if Self.ActivePage ~= Page then
					Theme:Set(Button, "TextColor3", "TextDim", Motion.Fast)
				end
			end)
			Button.MouseLeave:Connect(function()
				if Self.ActivePage ~= Page then
					Theme:Set(Button, "TextColor3", "TextFaint", Motion.Fast)
				end
			end)
			Page.Tab = Button
		end
		Page.Tab.Text = Page.Name
		Page.Tab.Position = UDim2.fromOffset(X, 0)
		Page.Tab.Size = UDim2.new(0, Width, 1, -1)
		Page.TabX = X
		Page.TabWidth = Width
		X = X + Width + 12
	end
	local Total = math.max(0, X - 12)
	Self.PageBar.Visible = true
	Self.PageBar.Size = UDim2.new(0, Total, 1, 0)
	Self.Title.Size = UDim2.new(1, -(Metrics.Inset * 2 + Total + 12), 1, -1)
	Self:PlaceMarker(false)
end

function SectionMethods.GetPage(Self, Reference)
	if typeof(Reference) == "number" then
		return Self.Pages[math.floor(Reference)]
	elseif typeof(Reference) == "table" then
		if Util.Find(Self.Pages, Reference) then
			return Reference
		end
		return nil
	end
	local Name = tostring(Reference)
	for Index = 1, #Self.Pages do
		if Self.Pages[Index].Name == Name then
			return Self.Pages[Index]
		end
	end
	return nil
end

function SectionMethods.AddPage(Self, Name)
	Name = tostring(Name or ("Page " .. (#Self.Pages + 1)))
	local Existing = Self:GetPage(Name)
	if Existing then
		return Existing
	end
	local First = Self.Pages[1]
	if #Self.Pages == 1 and not First.Named then
		if #First.Widgets == 0 then
			First.Name = Name
			First.Named = true
			Self:LayoutPages()
			return First
		end
		First.Name = "General"
		First.Named = true
	end
	local Page = NewPage(Self, Name, true)
	Self.Pages[#Self.Pages + 1] = Page
	Self:LayoutPages()
	return Page
end

function SectionMethods.Page(Self, Name)
	return Self:GetPage(Name) or Self:AddPage(Name)
end

function SectionMethods.SelectPage(Self, Reference, Instant)
	local Page = Self:GetPage(Reference)
	if not Page or Self.ActivePage == Page then
		return Self
	end
	local Previous = Self.ActivePage
	local Theme = Self.Runtime.Theme
	Self.ActivePage = Page
	for Index = 1, #Self.Pages do
		local Item = Self.Pages[Index]
		Item.Holder.Visible = Item == Page
		if Item.Tab then
			Theme:Set(Item.Tab, "TextColor3", Item == Page and "Text" or "TextFaint", Motion.Fast)
		end
	end
	if Previous and not Instant then
		local Direction = Util.Find(Self.Pages, Page) > (Util.Find(Self.Pages, Previous) or 0) and 1 or -1
		Page.Holder.Position = UDim2.fromOffset(Direction * 12, 0)
		Animate(Page.Holder, Motion.Slow, { Position = UDim2.fromOffset(0, 0) })
	else
		Page.Holder.Position = UDim2.fromOffset(0, 0)
	end
	Self:PlaceMarker(not Instant)
	Self:UpdateScroll()
	if Previous then
		Self.Runtime.Popups:Close("Page")
	end
	return Self
end

function SectionMethods.SetName(Self, Name)
	Self.Name = tostring(Name)
	Self.Title.Text = string.upper(Self.Name)
	return Self
end

function SectionMethods.SetVisible(Self, State)
	Self.Frame.Visible = State ~= false
	return Self
end

function SectionMethods.Widgets(Self)
	local List = {}
	for Index = 1, #Self.Pages do
		local Widgets = Self.Pages[Index].Widgets
		for Inner = 1, #Widgets do
			List[#List + 1] = Widgets[Inner]
		end
	end
	return List
end

function SectionMethods.Weight(Self)
	local Total = 2
	for Index = 1, #Self.Pages do
		Total = Total + #Self.Pages[Index].Widgets
	end
	if Self.MaxHeight then
		Total = math.min(Total, 2 + math.floor(Self.MaxHeight / 30))
	end
	return Total
end

function SectionMethods.Remove(Self)
	if Self.Removed then
		return
	end
	local Widgets = Self:Widgets()
	for Index = 1, #Widgets do
		Widgets[Index]:Remove()
	end
	Self.Removed = true
	local Sections = Self.Tab.Sections
	local Position = Util.Find(Sections, Self)
	if Position then
		table.remove(Sections, Position)
	end
	Self.Runtime.Theme:Unbind(Self.Frame)
	Self.Frame:Destroy()
end

SectionMethods.Destroy = SectionMethods.Remove

local TabMethods = {}
TabMethods.__index = TabMethods

function TabMethods.NextOrder(Self)
	Self.Order = Self.Order + 1
	return Self.Order
end

function TabMethods.ColumnWeight(Self, Side)
	local Total = 0
	for Index = 1, #Self.Sections do
		local Section = Self.Sections[Index]
		if Section.Side == Side then
			Total = Total + Section:Weight()
		end
	end
	return Total
end

function TabMethods.AddSection(Self, Name, Options)
	if typeof(Name) == "table" then
		Options = Name
		Name = Options.Name
	end
	Options = Util.Options(Options)
	Name = tostring(Name or "Section")
	local Runtime = Self.Runtime
	local Theme = Runtime.Theme
	local Side = Options.Side
	if Side ~= "Left" and Side ~= "Right" then
		Side = Self:ColumnWeight("Right") < Self:ColumnWeight("Left") and "Right" or "Left"
	end
	local Frame = Create("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = Self:NextOrder(),
		Parent = Self.Columns[Side],
	}, { Layout({ Padding = UDim.new(0, 6) }) })
	local Header = Create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, Metrics.SectionHeader),
		LayoutOrder = 1,
		Parent = Frame,
	})
	local Title = Create("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(Metrics.Inset, 0),
		Size = UDim2.new(1, -Metrics.Inset * 2, 1, -1),
		Text = string.upper(Name),
		FontFace = Typography.Bold.Face,
		TextSize = 11,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Header,
	})
	local Rule = Create("Frame", {
		Name = "Rule",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0,
		Parent = Header,
	})
	local PageBar = Create("Frame", {
		Name = "Pages",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Metrics.Inset, 0, 0),
		Size = UDim2.new(0, 0, 1, 0),
		Visible = false,
		Parent = Header,
	})
	local Marker = Create("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(0, 1),
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 2,
		Parent = PageBar,
	})
	Theme:Bind(Title, { TextColor3 = "TextFaint" })
	Theme:Bind(Rule, { BackgroundColor3 = "Line" })
	Theme:Bind(Marker, { BackgroundColor3 = "Accent" })
	local MaxHeight = tonumber(Options.MaxHeight)
	local Body
	if MaxHeight then
		Body = Create("ScrollingFrame", {
			Name = "Body",
			Size = UDim2.new(1, 0, 0, MaxHeight),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			LayoutOrder = 2,
			ClipsDescendants = true,
			Parent = Frame,
		})
		Theme:Bind(Body, { ScrollBarImageColor3 = "LineStrong" })
	else
		Body = Create("Frame", {
			Name = "Body",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			ClipsDescendants = true,
			LayoutOrder = 2,
			Parent = Frame,
		})
	end
	local Section = setmetatable({
		IsSection = true,
		Runtime = Runtime,
		Tab = Self,
		Name = Name,
		Side = Side,
		Frame = Frame,
		Header = Header,
		Title = Title,
		PageBar = PageBar,
		Marker = Marker,
		Body = Body,
		Scroll = MaxHeight and Body or nil,
		MaxHeight = MaxHeight,
		Width = Runtime.Window.ColumnWidth,
		Pages = {},
	}, SectionMethods)
	Self.Sections[#Self.Sections + 1] = Section
	local PageNames = Options.Pages or Options.Tabs
	if typeof(PageNames) == "table" and #PageNames > 0 then
		for Index = 1, #PageNames do
			local Page = NewPage(Section, tostring(PageNames[Index]), true)
			Section.Pages[#Section.Pages + 1] = Page
		end
	else
		Section.Pages[1] = NewPage(Section, "Main", false)
	end
	Section:SelectPage(1, true)
	Section:LayoutPages()
	Self:UpdateCanvas()
	return Section
end

TabMethods.Section = TabMethods.AddSection

function TabMethods.GetSection(Self, Name)
	for Index = 1, #Self.Sections do
		if Self.Sections[Index].Name == Name then
			return Self.Sections[Index]
		end
	end
	return nil
end

function TabMethods.Select(Self)
	Self.Runtime:SelectTab(Self)
	return Self
end

function TabMethods.SetName(Self, Name)
	Self.Name = tostring(Name)
	Self.Button.Text = Self.Name
	Self.Runtime.Window:LayoutTabs()
	Self.Runtime.Window:SetStatus()
	return Self
end

function TabMethods.Layout(Self, ContentWidth, ColumnWidth, Compact)
	if Self.Removed then
		return Self
	end
	Self.ColumnLayout.FillDirection = Compact and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
	Self.ColumnLayout.Padding = UDim.new(0, Compact and Metrics.SectionGap or Metrics.Gutter)
	Self.Columns.Holder.Size = UDim2.new(0, ContentWidth, 0, 0)
	local Size = UDim2.new(0, ColumnWidth, 0, 0)
	Self.Columns.Left.Size = Size
	Self.Columns.Right.Size = Size
	for Index = 1, #Self.Sections do
		Self.Sections[Index]:SetWidth(ColumnWidth)
	end
	Self:UpdateCanvas()
	return Self
end

function TabMethods.UpdateCanvas(Self)
	if Self.Removed then
		return
	end
	local Height = Self.Columns.Holder.AbsoluteSize.Y / Self.Runtime:ContentScale()
	Self.Page.CanvasSize = UDim2.fromOffset(0, math.ceil(Metrics.PageTop + Height + Metrics.PageBottom))
end

function TabMethods.SetCompact(Self)
	local Window = Self.Runtime.Window
	return Self:Layout(Window.ContentWidth, Window.ColumnWidth, Window.Compact)
end

function TabMethods.Remove(Self)
	if Self.Removed then
		return
	end
	local Runtime = Self.Runtime
	local Sections = Util.Copy(Self.Sections)
	for Index = 1, #Sections do
		Sections[Index]:Remove()
	end
	Self.Removed = true
	local Position = Util.Find(Runtime.Tabs, Self)
	if Position then
		table.remove(Runtime.Tabs, Position)
	end
	Runtime.Theme:Unbind(Self.Page)
	Runtime.Theme:Unbind(Self.Button)
	Self.Page:Destroy()
	Self.Button:Destroy()
	if Runtime.ActiveTab == Self then
		Runtime.ActiveTab = nil
		local Fallback = Runtime.Tabs[math.min(Position or 1, #Runtime.Tabs)]
		if Fallback then
			Runtime:SelectTab(Fallback, true)
		end
	end
	Runtime.Window:LayoutTabs()
	Runtime.Window:SetStatus()
end

TabMethods.Destroy = TabMethods.Remove

local WindowMethods = {}
WindowMethods.__index = WindowMethods

local function GlyphButton(Runtime, Parent, Glyph, X)
	local Button = Create("TextButton", {
		Name = Glyph,
		Position = UDim2.fromOffset(X, 0),
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
		Text = Glyph,
		TextSize = 15,
		FontFace = Typography.Medium.Face,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = Parent,
	}, { Corner(Metrics.Radius) })
	Runtime.Theme:Bind(Button, { BackgroundColor3 = "Field", TextColor3 = "TextFaint" })
	return Button
end

local function BuildWindow(Runtime)
	local Options = Runtime.Options
	local Theme = Runtime.Theme
	local Size = Options.Size
	local Width, Height = Metrics.Width, Metrics.Height
	if typeof(Size) == "Vector2" then
		Width, Height = Size.X, Size.Y
	elseif typeof(Size) == "UDim2" then
		Width, Height = Size.X.Offset, Size.Y.Offset
	end
	local Window = setmetatable({
		Runtime = Runtime,
		Size = Vector2.new(math.max(Metrics.MinWidth, Width), math.max(Metrics.MinHeight, Height)),
		Position = Vector2.new(0, 0),
		Visible = true,
		Compact = false,
		Token = 0,
		TabsWidth = 0,
		TabsAvailable = 0,
		ContentWidth = Metrics.Width - Metrics.Padding * 2,
		ColumnWidth = math.floor((Metrics.Width - Metrics.Padding * 2 - Metrics.Gutter) / 2),
	}, WindowMethods)

	local Holder = Create("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Window.Size.X, Window.Size.Y),
		ZIndex = 2,
		Parent = Runtime.Gui,
	})
	local Scaler = Create("UIScale", { Parent = Holder })
	local Surface = Create("Frame", {
		Name = "Surface",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		Parent = Holder,
	}, { Corner(Metrics.Corner) })
	local Border = Outline()
	Border.Parent = Surface
	Theme:Bind(Surface, { BackgroundColor3 = "Background" })
	Theme:Bind(Border, { Color = "LineStrong" })

	local Header = Create("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, Metrics.Header),
		Parent = Surface,
	})
	local Mark = Create("Frame", {
		Name = "Mark",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(21, Metrics.Header / 2),
		Size = UDim2.fromOffset(7, 7),
		Rotation = 45,
		BackgroundTransparency = 0,
		Parent = Header,
	}, { Corner(1) })
	local Title = Create("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(0, 100, 1, 0),
		Text = tostring(Options.Title or "somnia"),
		FontFace = Typography.Bold.Face,
		TextSize = 14,
		Parent = Header,
	})
	local Subtitle = Create("TextLabel", {
		Name = "Subtitle",
		Size = UDim2.new(0, 100, 1, 0),
		Text = tostring(Options.Subtitle or ""),
		TextSize = 12,
		Parent = Header,
	})
	local Divider = Create("Frame", {
		Name = "Divider",
		Size = UDim2.fromOffset(1, 16),
		BackgroundTransparency = 0,
		Parent = Header,
	})
	local TabStrip = Create("ScrollingFrame", {
		Name = "Tabs",
		Size = UDim2.new(0, 100, 1, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollingEnabled = false,
		ScrollBarThickness = 0,
		CanvasSize = UDim2.new(),
		Parent = Header,
	})
	local Indicator = Create("Frame", {
		Name = "Indicator",
		Position = UDim2.fromOffset(0, Metrics.Header - 2),
		Size = UDim2.fromOffset(0, 2),
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 2,
		Parent = TabStrip,
	}, { Corner(1) })
	local Search = Create("Frame", {
		Name = "Search",
		Size = UDim2.fromOffset(180, 26),
		BackgroundTransparency = 0,
		Parent = Header,
	}, { Corner(Metrics.Radius) })
	local SearchStroke = Outline()
	SearchStroke.Transparency = 1
	SearchStroke.Parent = Search
	local SearchBox = Create("TextBox", {
		Name = "Query",
		Position = UDim2.fromOffset(Metrics.Inset + 2, 0),
		Size = UDim2.new(1, -56, 1, 0),
		PlaceholderText = "Search",
		TextSize = 12,
		ClipsDescendants = true,
		Parent = Search,
	})
	local SearchHint = Create("TextLabel", {
		Name = "Hint",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Metrics.Inset, 0, 0),
		Size = UDim2.new(0, 40, 1, 0),
		Text = "ctrl f",
		FontFace = Typography.Mono.Face,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = Search,
	})
	local Controls = Create("Frame", {
		Name = "Controls",
		Size = UDim2.fromOffset(54, 26),
		Parent = Header,
	})
	local Minimize = GlyphButton(Runtime, Controls, "–", 0)
	local Close = GlyphButton(Runtime, Controls, "×", 28)
	local HeaderLine = Create("Frame", {
		Name = "HeaderLine",
		Position = UDim2.fromOffset(0, Metrics.Header),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0,
		Parent = Surface,
	})
	local Body = Create("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(0, Metrics.Header + 1),
		Size = UDim2.new(1, 0, 1, -(Metrics.Header + Metrics.Footer + 2)),
		ClipsDescendants = true,
		Parent = Surface,
	})
	local FooterLine = Create("Frame", {
		Name = "FooterLine",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -Metrics.Footer),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0,
		Parent = Surface,
	})
	local Footer = Create("Frame", {
		Name = "Footer",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, Metrics.Footer),
		Parent = Surface,
	})
	local StatusName = Create("TextLabel", {
		Name = "StatusName",
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(0, 100, 1, 0),
		FontFace = Typography.Medium.Face,
		TextSize = 12,
		Parent = Footer,
	})
	local StatusText = Create("TextLabel", {
		Name = "StatusText",
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -260, 1, 0),
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Footer,
	})
	local Hint = Create("TextLabel", {
		Name = "Hint",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -28, 0, 0),
		Size = UDim2.new(0, 220, 1, 0),
		FontFace = Typography.Mono.Face,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = Footer,
	})
	local Grip = Create("TextButton", {
		Name = "Grip",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -4, 1, -4),
		Size = UDim2.fromOffset(16, 16),
		Parent = Footer,
	})
	local GripDots = {}
	local DotPositions = { { 11, 5 }, { 11, 11 }, { 5, 11 } }
	for Index = 1, #DotPositions do
		local Dot = Create("Frame", {
			Position = UDim2.fromOffset(DotPositions[Index][1], DotPositions[Index][2]),
			Size = UDim2.fromOffset(2, 2),
			BackgroundTransparency = 0,
			Parent = Grip,
		})
		Theme:Bind(Dot, { BackgroundColor3 = "TextFaint" })
		GripDots[Index] = Dot
	end
	local DialogLayer = Create("Frame", {
		Name = "Dialogs",
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Parent = Surface,
	})

	Theme:Bind(Mark, { BackgroundColor3 = "Accent" })
	Theme:Bind(Title, { TextColor3 = "Text" })
	Theme:Bind(Subtitle, { TextColor3 = "TextFaint" })
	Theme:Bind(Divider, { BackgroundColor3 = "Line" })
	Theme:Bind(Indicator, { BackgroundColor3 = "Accent" })
	Theme:Bind(Search, { BackgroundColor3 = "Field" })
	Theme:Bind(SearchStroke, { Color = "Accent" })
	Theme:Bind(SearchBox, { TextColor3 = "Text", PlaceholderColor3 = "TextFaint" })
	Theme:Bind(SearchHint, { TextColor3 = "TextFaint" })
	Theme:Bind(HeaderLine, { BackgroundColor3 = "Line" })
	Theme:Bind(FooterLine, { BackgroundColor3 = "Line" })
	Theme:Bind(StatusName, { TextColor3 = "Text" })
	Theme:Bind(StatusText, { TextColor3 = "TextFaint" })
	Theme:Bind(Hint, { TextColor3 = "TextFaint" })

	Window.Holder = Holder
	Window.Scaler = Scaler
	Window.Surface = Surface
	Window.Header = Header
	Window.Title = Title
	Window.Subtitle = Subtitle
	Window.Divider = Divider
	Window.TabStrip = TabStrip
	Window.Indicator = Indicator
	Window.Search = Search
	Window.SearchStroke = SearchStroke
	Window.SearchBox = SearchBox
	Window.SearchHint = SearchHint
	Window.Controls = Controls
	Window.MinimizeButton = Minimize
	Window.CloseButton = Close
	Window.Body = Body
	Window.Footer = Footer
	Window.StatusName = StatusName
	Window.StatusText = StatusText
	Window.Hint = Hint
	Window.Grip = Grip
	Window.DialogLayer = DialogLayer

	local function HoverGlyph(Button, Danger)
		Button.MouseEnter:Connect(function()
			Animate(Button, Motion.Fast, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
			Theme:Set(Button, "TextColor3", Danger and "Negative" or "Text", Motion.Fast)
		end)
		Button.MouseLeave:Connect(function()
			Animate(Button, Motion.Fast, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			Theme:Set(Button, "TextColor3", "TextFaint", Motion.Fast)
		end)
	end
	HoverGlyph(Minimize, false)
	HoverGlyph(Close, true)

	Minimize.Activated:Connect(function()
		Runtime:SetVisible(false)
		Runtime:Notify({
			Title = "Interface hidden",
			Text = "Press " .. Keys.Label(Runtime.MenuBinding.Key) .. " to bring it back.",
			Duration = 3,
		})
	end)

	Close.Activated:Connect(function()
		Runtime:Dialog({
			Title = "Close interface?",
			Text = "This unloads every control, overlay and keybind. Unsaved settings are lost.",
			Buttons = {
				{ Text = "Cancel" },
				{ Text = "Unload", Style = "Danger", Callback = function()
					Runtime:Unload()
				end },
			},
		})
	end)

	Header.InputBegan:Connect(function(InputObject)
		if not Util.IsPointer(InputObject) or Window:OverInteractive(Util.Pointer(InputObject)) then
			return
		end
		local Start = Util.Pointer(InputObject)
		local Origin = Window.Position
		Runtime.Input:BeginDrag(InputObject, function(Point)
			Window:SetPosition(Origin.X + Point.X - Start.X, Origin.Y + Point.Y - Start.Y)
		end, function()
			Runtime:SaveSession()
		end)
	end)

	TabStrip.InputChanged:Connect(function(InputObject)
		if InputObject.UserInputType ~= Enum.UserInputType.MouseWheel then
			return
		end
		local View = TabStrip.AbsoluteSize.X / Runtime:ContentScale()
		local Limit = math.max(0, Window.TabsWidth - View)
		if Limit <= 0 then
			return
		end
		local Target = Util.Clamp(TabStrip.CanvasPosition.X - InputObject.Position.Z * 48, 0, Limit)
		Animate(TabStrip, Motion.Fast, { CanvasPosition = Vector2.new(Target, 0) })
	end)

	Grip.MouseEnter:Connect(function()
		for Index = 1, #GripDots do
			Theme:Set(GripDots[Index], "BackgroundColor3", "Accent", Motion.Fast)
		end
	end)
	Grip.MouseLeave:Connect(function()
		for Index = 1, #GripDots do
			Theme:Set(GripDots[Index], "BackgroundColor3", "TextFaint", Motion.Fast)
		end
	end)
	Grip.InputBegan:Connect(function(InputObject)
		if not Util.IsPointer(InputObject) then
			return
		end
		local Start = Util.Pointer(InputObject)
		local StartSize = Window.Size
		local Scale = Runtime.Scale
		local TopLeft = Window.Position - StartSize * Scale / 2
		Runtime.Resizing = true
		Runtime.Input:BeginDrag(InputObject, function(Point)
			local Screen = Runtime.Gui.AbsoluteSize
			local MaxWidth = math.max(Metrics.MinWidth, (Screen.X - TopLeft.X - 8) / Scale)
			local MaxHeight = math.max(Metrics.MinHeight, (Screen.Y - TopLeft.Y - 8) / Scale)
			local NewWidth = Util.Clamp(StartSize.X + (Point.X - Start.X) / Scale, Metrics.MinWidth, MaxWidth)
			local NewHeight = Util.Clamp(StartSize.Y + (Point.Y - Start.Y) / Scale, Metrics.MinHeight, MaxHeight)
			local NewSize = Vector2.new(math.floor(NewWidth), math.floor(NewHeight))
			Window:Resize(NewSize)
			Window:SetPosition(TopLeft.X + NewSize.X * Scale / 2, TopLeft.Y + NewSize.Y * Scale / 2)
		end, function()
			Runtime.Resizing = false
			Runtime:UpdateScale()
			Runtime:SaveSession()
		end)
	end)

	return Window
end

function WindowMethods.OverInteractive(Self, Point)
	if Util.Inside(Self.Search, Point) or Util.Inside(Self.Controls, Point) then
		return true
	end
	local Strip = Self.TabStrip
	if Util.Inside(Strip, Point) then
		local Right = Strip.AbsolutePosition.X + (Self.TabsWidth - Strip.CanvasPosition.X) * Self.Runtime:ContentScale()
		if Point.X <= Right then
			return true
		end
	end
	return false
end

function WindowMethods.LayoutHeader(Self)
	local Width = Self.Size.X
	local HeaderHeight = Metrics.Header
	local TitleWidth = math.floor(Util.Measure(Self.Title.Text, 14, Typography.Bold.Enum)) + 2
	Self.Title.Size = UDim2.new(0, TitleWidth, 1, 0)
	local BrandEnd = 34 + TitleWidth
	if Self.Subtitle.Text ~= "" then
		local SubtitleWidth = math.floor(Util.Measure(Self.Subtitle.Text, 12, Typography.Regular.Enum)) + 2
		Self.Subtitle.Visible = true
		Self.Subtitle.Position = UDim2.fromOffset(BrandEnd + 8, 1)
		Self.Subtitle.Size = UDim2.new(0, SubtitleWidth, 1, 0)
		BrandEnd = BrandEnd + 8 + SubtitleWidth
	else
		Self.Subtitle.Visible = false
	end
	Self.Divider.Position = UDim2.fromOffset(BrandEnd + 14, (HeaderHeight - 16) / 2)
	local TabsX = BrandEnd + 23
	local ControlsWidth = 54
	local SearchWidth = math.floor(Util.Clamp(Width * 0.24, 128, 200))
	local ControlsX = Width - 10 - ControlsWidth
	local SearchX = ControlsX - 10 - SearchWidth
	Self.Controls.Position = UDim2.fromOffset(ControlsX, (HeaderHeight - 26) / 2)
	Self.Search.Position = UDim2.fromOffset(SearchX, (HeaderHeight - 26) / 2)
	Self.Search.Size = UDim2.fromOffset(SearchWidth, 26)
	Self.SearchHint.Visible = SearchWidth >= 150
	Self.SearchBox.Size = UDim2.new(1, Self.SearchHint.Visible and -56 or -(Metrics.Inset * 2 + 2), 1, 0)
	Self.TabsAvailable = math.max(0, SearchX - 12 - TabsX)
	Self.TabStrip.Position = UDim2.fromOffset(TabsX, 0)
	Self.TabStrip.Size = UDim2.new(0, Self.TabsAvailable, 1, 0)
end

function WindowMethods.LayoutTabs(Self)
	local Runtime = Self.Runtime
	local Tabs = Runtime.Tabs
	local Widths = {}
	local TextTotal = 0
	for Index = 1, #Tabs do
		Widths[Index] = math.floor(Util.Measure(Tabs[Index].Name, 13, Typography.Regular.Enum)) + 2
		TextTotal = TextTotal + Widths[Index]
	end
	local Pad = 24
	if #Tabs > 0 and Self.TabsAvailable > 0 then
		Pad = Util.Clamp(math.floor((Self.TabsAvailable - TextTotal) / #Tabs), 12, 24)
	end
	local X = 0
	for Index = 1, #Tabs do
		local Tab = Tabs[Index]
		local ButtonWidth = Widths[Index] + Pad
		Tab.Button.Position = UDim2.fromOffset(X, 0)
		Tab.Button.Size = UDim2.fromOffset(ButtonWidth, Metrics.Header)
		Tab.LayoutX = X
		Tab.LayoutWidth = ButtonWidth
		Tab.TextWidth = Widths[Index]
		Tab.TextOffset = math.floor(Pad / 2)
		X = X + ButtonWidth
	end
	Self.TabsWidth = X
	Self.TabStrip.CanvasSize = UDim2.fromOffset(X, 0)
	local Limit = math.max(0, X - Self.TabsAvailable)
	if Self.TabStrip.CanvasPosition.X > Limit then
		Self.TabStrip.CanvasPosition = Vector2.new(Limit, 0)
	end
	Self:PlaceIndicator(false)
end

function WindowMethods.LayoutContent(Self)
	local ContentWidth = Self.Size.X - Metrics.Padding * 2
	local Compact = Self.Size.X < Metrics.Compact
	local ColumnWidth = Compact and ContentWidth or math.floor((ContentWidth - Metrics.Gutter) / 2)
	Self.Compact = Compact
	Self.ContentWidth = ContentWidth
	Self.ColumnWidth = ColumnWidth
	local Tabs = Self.Runtime.Tabs
	for Index = 1, #Tabs do
		Tabs[Index]:Layout(ContentWidth, ColumnWidth, Compact)
	end
end

function WindowMethods.PlaceIndicator(Self, Animated)
	local Tab = Self.Runtime.ActiveTab
	if not Tab or not Tab.LayoutX then
		Self.Indicator.Visible = false
		return
	end
	Self.Indicator.Visible = true
	Animate(Self.Indicator, Animated and Motion.Slow or 0, {
		Position = UDim2.fromOffset(Tab.LayoutX + (Tab.TextOffset or 12), Metrics.Header - 2),
		Size = UDim2.fromOffset(Tab.TextWidth, 2),
	})
	local Strip = Self.TabStrip
	local ViewWidth = Self.TabsAvailable > 0 and Self.TabsAvailable or Strip.AbsoluteSize.X / Self.Runtime:ContentScale()
	local Canvas = Strip.CanvasPosition.X
	if Tab.LayoutX < Canvas then
		Strip.CanvasPosition = Vector2.new(Tab.LayoutX, 0)
	elseif ViewWidth > 0 and Tab.LayoutX + Tab.LayoutWidth > Canvas + ViewWidth then
		Strip.CanvasPosition = Vector2.new(Tab.LayoutX + Tab.LayoutWidth - ViewWidth, 0)
	end
end

function WindowMethods.Resize(Self, NewSize)
	Self.Size = Vector2.new(math.max(Metrics.MinWidth, math.floor(NewSize.X)), math.max(Metrics.MinHeight, math.floor(NewSize.Y)))
	Self.Holder.Size = UDim2.fromOffset(Self.Size.X, Self.Size.Y)
	Self:LayoutHeader()
	Self:LayoutTabs()
	Self:LayoutContent()
	Self.Runtime.Popups:Place()
end

function WindowMethods.SetPosition(Self, X, Y)
	local Runtime = Self.Runtime
	local Screen = Runtime.Gui.AbsoluteSize
	local Scale = Runtime.Scale
	local HalfWidth = Self.Size.X * Scale / 2
	local HalfHeight = Self.Size.Y * Scale / 2
	if Screen.X > 0 and Screen.Y > 0 then
		if HalfWidth * 2 <= Screen.X then
			X = Util.Clamp(X, HalfWidth, Screen.X - HalfWidth)
		else
			X = Screen.X / 2
		end
		if HalfHeight * 2 <= Screen.Y then
			Y = Util.Clamp(Y, HalfHeight, Screen.Y - HalfHeight)
		else
			Y = HalfHeight
		end
	end
	if Screen.X > 0 and Screen.Y > 0 then
		Runtime.Positioned = true
	end
	Self.Position = Vector2.new(math.floor(X + 0.5), math.floor(Y + 0.5))
	Self.Holder.Position = UDim2.fromOffset(Self.Position.X, Self.Position.Y)
end

function WindowMethods.Center(Self)
	local Screen = Self.Runtime.Gui.AbsoluteSize
	Self:SetPosition(Screen.X / 2, Screen.Y / 2)
end

function WindowMethods.SetVisible(Self, State, Instant)
	State = State ~= false
	if Self.Visible == State then
		return
	end
	Self.Visible = State
	Self.Token = Self.Token + 1
	local Token = Self.Token
	local Runtime = Self.Runtime
	local Scale = Runtime.Scale
	if State then
		Self.Holder.Visible = true
		Animate(Self.Scaler, 0, { Scale = Scale * 0.965 })
		Animate(Self.Scaler, Instant and 0 or Motion.Base, { Scale = Scale })
	else
		Animate(Self.Scaler, Instant and 0 or Motion.Fast, { Scale = Scale * 0.965 }, Enum.EasingStyle.Quad)
		task.delay(Instant and 0 or Motion.Fast * Motion.Scale, function()
			if Self.Token == Token and not Self.Visible and not Runtime.Unloaded then
				Self.Holder.Visible = false
				Animate(Self.Scaler, 0, { Scale = Runtime.Scale })
			end
		end)
	end
end

function WindowMethods.SetStatus(Self, Name, Text)
	local Runtime = Self.Runtime
	if Name == nil then
		local Tab = Runtime.ActiveTab
		Name = Tab and Tab.Name or ""
		if Runtime.StatusText then
			Text = Runtime.StatusText
		elseif Tab then
			local Count = 0
			for Index = 1, #Tab.Sections do
				local Widgets = Tab.Sections[Index]:Widgets()
				for Inner = 1, #Widgets do
					if Widgets[Inner].Searchable then
						Count = Count + 1
					end
				end
			end
			Text = Count .. (Count == 1 and " control" or " controls") .. "  ·  " .. #Tab.Sections .. (#Tab.Sections == 1 and " section" or " sections")
		else
			Text = ""
		end
	end
	Name = tostring(Name)
	Text = tostring(Text or "")
	Self.StatusName.Text = Name
	local NameWidth = Name ~= "" and math.floor(Util.Measure(Name, 12, Typography.Medium.Enum)) + 2 or 0
	Self.StatusName.Size = UDim2.new(0, NameWidth, 1, 0)
	Self.StatusText.Position = UDim2.fromOffset(16 + NameWidth + (NameWidth > 0 and 8 or 0), 0)
	Self.StatusText.Size = UDim2.new(1, -(16 + NameWidth + 8 + 240), 1, 0)
	Self.StatusText.Text = Text
end

function WindowMethods.UpdateHint(Self)
	local Runtime = Self.Runtime
	Self.Hint.Text = Keys.Label(Runtime.MenuBinding.Key) .. " hide  ·  " .. tostring(Runtime.Ticker.Fps) .. " fps"
end

local function SearchScore(Query, Name, Context)
	local Lower = string.lower(Name)
	if Lower == Query then
		return 100
	end
	if string.sub(Lower, 1, #Query) == Query then
		return 80
	end
	if string.find(Lower, " " .. Query, 1, true) then
		return 64
	end
	if string.find(Lower, Query, 1, true) then
		return 48
	end
	if Context and string.find(string.lower(Context), Query, 1, true) then
		return 20
	end
	return 0
end

local function CollectSearch(Runtime, Query)
	Query = string.lower(string.gsub(tostring(Query or ""), "^%s*(.-)%s*$", "%1"))
	local Results = {}
	if Query == "" then
		return Results
	end
	local Order = 0
	for TabIndex = 1, #Runtime.Tabs do
		local Tab = Runtime.Tabs[TabIndex]
		Order = Order + 1
		local TabScore = SearchScore(Query, Tab.Name, nil)
		if TabScore >= 48 then
			Results[#Results + 1] = { Kind = "Tab", Target = Tab, Name = Tab.Name, Path = "Tab", Score = TabScore - 6, Order = Order }
		end
		for SectionIndex = 1, #Tab.Sections do
			local Section = Tab.Sections[SectionIndex]
			Order = Order + 1
			local SectionScore = SearchScore(Query, Section.Name, nil)
			if SectionScore >= 48 then
				Results[#Results + 1] = { Kind = "Section", Target = Section, Name = Section.Name, Path = "Section  ·  " .. Tab.Name, Score = SectionScore - 3, Order = Order }
			end
			for PageIndex = 1, #Section.Pages do
				local Page = Section.Pages[PageIndex]
				for WidgetIndex = 1, #Page.Widgets do
					local Widget = Page.Widgets[WidgetIndex]
					if Widget.Searchable and Widget.Visible then
						Order = Order + 1
						local Context = Tab.Name .. " " .. Section.Name .. " " .. (Widget.Tip or "") .. " " .. (Widget.Description or "") .. " " .. (Widget.BadgeSpec and Widget.BadgeSpec.Label or "")
						local Score = SearchScore(Query, Widget.Name, Context)
						if Score > 0 then
							local Path = Tab.Name .. "  ›  " .. Section.Name
							if Page.Named then
								Path = Path .. "  ›  " .. Page.Name
							end
							Results[#Results + 1] = { Kind = Widget.Type, Target = Widget, Name = Widget.Name, Path = Path, Score = Score, Order = Order, Badge = Widget.BadgeSpec }
						end
					end
				end
			end
		end
	end
	table.sort(Results, function(First, Second)
		if First.Score ~= Second.Score then
			return First.Score > Second.Score
		end
		return First.Order < Second.Order
	end)
	local Limited = {}
	for Index = 1, math.min(#Results, 8) do
		Limited[Index] = Results[Index]
	end
	return Limited
end

local SearchKinds = {
	SliderInt = "slider",
	SliderFloat = "slider",
	ColorPicker = "color",
	ColorPicker2 = "colors",
	InputText = "input",
	Combo = "combo",
}

local function BuildSearch(Runtime)
	local Window = Runtime.Window
	local Theme = Runtime.Theme
	local SearchBox = Window.SearchBox
	local State = { Results = {}, Rows = {}, Highlight = 1, Popup = nil }
	local RowHeight = 36

	local function Paint()
		for Index = 1, #State.Rows do
			local Row = State.Rows[Index]
			local Active = Index == State.Highlight
			Animate(Row.Button, Motion.Fast, { BackgroundTransparency = Active and 0 or 1 }, Enum.EasingStyle.Quad)
			Animate(Row.Marker, Motion.Fast, { BackgroundTransparency = Active and 0 or 1 }, Enum.EasingStyle.Quad)
		end
	end

	local function Close()
		if Runtime.Popups:IsOpen(State) then
			Runtime.Popups:Close("Search")
		end
	end

	local function Choose(Index)
		local Result = State.Results[Index or State.Highlight]
		if not Result then
			return
		end
		Close()
		SearchBox.Text = ""
		SearchBox:ReleaseFocus()
		Runtime:Navigate(Result.Target)
	end

	local function Build()
		local Results = CollectSearch(Runtime, SearchBox.Text)
		State.Results = Results
		State.Highlight = 1
		if #Results == 0 and SearchBox.Text == "" then
			Close()
			return
		end
		local Popup = State.Popup
		if not (Popup and Runtime.Popups:IsOpen(State)) then
			Popup = PopupFrame(Runtime, "SearchResults")
			local List = Create("Frame", {
				Position = UDim2.fromOffset(4, 4),
				Size = UDim2.new(1, -8, 1, -8),
				Parent = Popup,
			}, { Layout() })
			State.Popup = Popup
			State.List = List
		end
		for Index = 1, #State.Rows do
			Theme:Unbind(State.Rows[Index].Button)
			State.Rows[Index].Button:Destroy()
		end
		State.Rows = {}
		if State.Empty then
			Theme:Unbind(State.Empty)
			State.Empty:Destroy()
			State.Empty = nil
		end
		if #Results == 0 then
			local Empty = Create("TextLabel", {
				Size = UDim2.new(1, 0, 0, RowHeight),
				Text = "No matching controls",
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = State.List,
			})
			Theme:Bind(Empty, { TextColor3 = "TextFaint" })
			State.Empty = Empty
		end
		for Index = 1, #Results do
			local Result = Results[Index]
			local Button = Create("TextButton", {
				Name = "Result",
				Size = UDim2.new(1, 0, 0, RowHeight),
				BackgroundTransparency = 1,
				LayoutOrder = Index,
				Parent = State.List,
			}, { Corner(Metrics.Radius) })
			local Marker = Create("Frame", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 2, 0.5, 0),
				Size = UDim2.fromOffset(2, 16),
				BackgroundTransparency = 1,
				Parent = Button,
			}, { Corner(1) })
			local Name = Create("TextLabel", {
				Position = UDim2.fromOffset(12, 4),
				Size = UDim2.new(1, -70, 0, 16),
				Text = Result.Name,
				FontFace = Typography.Medium.Face,
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = Button,
			})
			local Path = Create("TextLabel", {
				Position = UDim2.fromOffset(12, 19),
				Size = UDim2.new(1, -24, 0, 13),
				Text = Result.Path,
				TextSize = 11,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = Button,
			})
			local Kind = Create("TextLabel", {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -8, 0, 4),
				Size = UDim2.fromOffset(56, 16),
				Text = (SearchKinds[Result.Kind] or string.lower(Result.Kind)) .. (Result.Badge and (" " .. Result.Badge.Text) or ""),
				FontFace = Typography.Mono.Face,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = Button,
			})
			Theme:Bind(Button, { BackgroundColor3 = "Hover" })
			Theme:Bind(Marker, { BackgroundColor3 = "Accent" })
			Theme:Bind(Name, { TextColor3 = "Text" })
			Theme:Bind(Path, { TextColor3 = "TextFaint" })
			Theme:Bind(Kind, { TextColor3 = Result.Badge and Result.Badge.Color or "TextFaint" })
			Button.MouseEnter:Connect(function()
				State.Highlight = Index
				Paint()
			end)
			Button.Activated:Connect(function()
				Choose(Index)
			end)
			State.Rows[Index] = { Button = Button, Marker = Marker }
		end
		local Height = math.max(#Results, 1) * RowHeight + 8
		local Width = math.max(math.floor(Window.Search.AbsoluteSize.X / Runtime:ContentScale() + 0.5), 280)
		if Runtime.Popups:IsOpen(State) then
			Runtime.Popups:Resize(Height)
		else
			Runtime.Popups:Open({
				Frame = Popup,
				Anchor = Window.Search,
				Width = Width,
				Height = Height,
				Owner = State,
				Align = "Right",
				OnClose = function()
					State.Popup = nil
					State.Rows = {}
					State.Empty = nil
				end,
			})
		end
		Paint()
	end

	Runtime.Maid:Give(SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if SearchBox:IsFocused() then
			Build()
		end
	end))
	Runtime.Maid:Give(SearchBox.Focused:Connect(function()
		Animate(Window.SearchStroke, Motion.Fast, { Transparency = 0.2 }, Enum.EasingStyle.Quad)
		if SearchBox.Text ~= "" then
			Build()
		end
	end))
	Runtime.Maid:Give(SearchBox.FocusLost:Connect(function(EnterPressed)
		Animate(Window.SearchStroke, Motion.Fast, { Transparency = 1 }, Enum.EasingStyle.Quad)
		if EnterPressed then
			Choose(State.Highlight)
		end
	end))
	Runtime.Maid:Give(Runtime.Input.KeyDown:Connect(function(KeyCode, Typing)
		if SearchBox:IsFocused() and #State.Rows > 0 then
			if KeyCode == Enum.KeyCode.Down then
				State.Highlight = State.Highlight % #State.Results + 1
				Paint()
			elseif KeyCode == Enum.KeyCode.Up then
				State.Highlight = (State.Highlight - 2) % math.max(#State.Results, 1) + 1
				Paint()
			end
			return
		end
		if KeyCode == Enum.KeyCode.F and not Typing and Runtime.Window.Visible then
			local UserInputService = Services.UserInputService
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
				task.defer(function()
					SearchBox.Text = ""
					SearchBox:CaptureFocus()
					task.defer(function()
						if SearchBox.Text == "f" or SearchBox.Text == "F" then
							SearchBox.Text = ""
						end
					end)
				end)
			end
		end
	end))

	State.Build = Build
	State.Choose = Choose
	return State
end

local Overlay = {}
Overlay.__index = Overlay

local OverlayEdge = 6

local function SnapAxis(Value, Size, Screen, Grid)
	local Low = OverlayEdge
	local High = Screen - Size - OverlayEdge
	if High < Low then
		return Value, nil, nil
	end
	local Best, Distance, Guide
	local function Try(Candidate, Line)
		if Candidate < Low - 0.5 or Candidate > High + 0.5 then
			return
		end
		local Gap = math.abs(Candidate - Value)
		if Distance == nil or Gap < Distance then
			Best, Distance, Guide = Candidate, Gap, Line
		end
	end
	local Left = math.floor(Value / Grid) * Grid
	Try(Left, Left)
	Try(Left + Grid, Left + Grid)
	local Right = math.floor((Screen - Value - Size) / Grid) * Grid
	Try(Screen - Size - Right, Screen - Right)
	Try(Screen - Size - Right - Grid, Screen - Right - Grid)
	local Middle = math.floor((Screen - Size) / 2 + 0.5)
	Try(Middle, math.floor(Screen / 2 + 0.5))
	if Best == nil then
		return Value, nil, nil
	end
	return Best, Distance, Guide
end

function Overlay.new(Runtime, Key, Frame, Default)
	local Self = setmetatable({
		Runtime = Runtime,
		Key = Key,
		Frame = Frame,
		Default = Default,
		X = 0,
		Y = 0,
		AnchorX = 0,
		AnchorY = 0,
		Draggable = true,
	}, Overlay)
	local Edit = Outline()
	Edit.Transparency = 1
	Edit.Parent = Frame
	Runtime.Theme:Bind(Edit, { Color = "Accent" })
	Self.Edit = Edit
	local Saved = Runtime.Session.Overlays and Runtime.Session.Overlays[Key]
	if typeof(Saved) == "table" and typeof(Saved.X) == "number" then
		Self:Import(Saved)
	else
		Self:Reset()
	end
	Runtime.Maid:Give(Frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not Self.Dragging then
			Self:Apply()
		end
	end))
	Runtime.Maid:Give(Frame.InputBegan:Connect(function(InputObject)
		if not Util.IsPointer(InputObject) or not Self.Draggable or not Runtime:EditingOverlays() then
			return
		end
		if Runtime:Obstructed(Util.Pointer(InputObject), Frame) then
			return
		end
		Self:BeginDrag(InputObject)
	end))
	Runtime.Overlays[#Runtime.Overlays + 1] = Self
	return Self
end

function Overlay.Layer(Self)
	return Self.Frame.Parent or Self.Runtime.Layers.Overlays
end

function Overlay.BeginDrag(Self, InputObject)
	local Runtime = Self.Runtime
	local Frame = Self.Frame
	local Layer = Self:Layer()
	local Start = Util.Pointer(InputObject)
	local Origin = Util.ToLayer(Layer, Frame.AbsolutePosition)
	local Grab = Start - Frame.AbsolutePosition
	local Settings = Runtime.Settings
	Self.Dragging = true
	CancelTween(Frame, "Position")
	Runtime:ShowSnapGrid(Settings.Snap and Settings.ShowGrid)
	Runtime.Input:BeginDrag(InputObject, function(Point)
		local Screen = Layer.AbsoluteSize
		local Size = Frame.AbsoluteSize
		local Left = Origin.X + Point.X - Start.X
		local Top = Origin.Y + Point.Y - Start.Y
		local GuideX, GuideY
		if Settings.Snap then
			local Grid = Settings.GridSize
			local Pull = math.max(3, Grid * 0.35)
			local SnapLeft, LeftGap, LineX = SnapAxis(Left, Size.X, Screen.X, Grid)
			local SnapTop, TopGap, LineY = SnapAxis(Top, Size.Y, Screen.Y, Grid)
			if LeftGap and LeftGap <= Pull then
				Left = SnapLeft
				GuideX = LineX
			end
			if TopGap and TopGap <= Pull then
				Top = SnapTop
				GuideY = LineY
			end
		end
		Self:Place(Left, Top, false)
		Runtime:ShowSnapGuides(GuideX, GuideY)
		local Now = Frame.AbsolutePosition
		Runtime.OverlayMoved:Fire(Self.Key, Vector2.new(Point.X - Now.X - Grab.X, Point.Y - Now.Y - Grab.Y))
	end, function()
		Self.Dragging = false
		if Settings.Snap and Frame.Parent then
			local Screen = Layer.AbsoluteSize
			local Size = Frame.AbsoluteSize
			local Current = Util.ToLayer(Layer, Frame.AbsolutePosition)
			local Left = SnapAxis(Current.X, Size.X, Screen.X, Settings.GridSize)
			local Top = SnapAxis(Current.Y, Size.Y, Screen.Y, Settings.GridSize)
			Self:Place(Left, Top, true)
		end
		Runtime:ShowSnapGuides(nil, nil)
		Runtime:ShowSnapGrid(false)
		Runtime:SaveSession()
	end)
end

function Overlay.Place(Self, Left, Top, Animated)
	local Layer = Self:Layer()
	local Screen = Layer.AbsoluteSize
	if Screen.X <= 0 or Screen.Y <= 0 then
		return
	end
	local Size = Self.Frame.AbsoluteSize
	Left = Util.Clamp(Left, OverlayEdge, Screen.X - Size.X - OverlayEdge)
	Top = Util.Clamp(Top, OverlayEdge, Screen.Y - Size.Y - OverlayEdge)
	Self.AnchorX = (Left + Size.X / 2) > Screen.X / 2 and 1 or 0
	Self.AnchorY = (Top + Size.Y / 2) > Screen.Y / 2 and 1 or 0
	Self.X = (Left + Self.AnchorX * Size.X) / Screen.X
	Self.Y = (Top + Self.AnchorY * Size.Y) / Screen.Y
	Self:Apply(Animated)
end

function Overlay.Apply(Self, Animated)
	local Layer = Self:Layer()
	local Screen = Layer.AbsoluteSize
	if Screen.X <= 0 or Screen.Y <= 0 then
		return
	end
	if Self.PendingReset then
		Self.PendingReset = false
		Self:Reset()
		return
	end
	local Frame = Self.Frame
	local Size = Frame.AbsoluteSize
	local Left = Self.X * Screen.X - Self.AnchorX * Size.X
	local Top = Self.Y * Screen.Y - Self.AnchorY * Size.Y
	Left = Util.Clamp(Left, OverlayEdge, math.max(OverlayEdge, Screen.X - Size.X - OverlayEdge))
	Top = Util.Clamp(Top, OverlayEdge, math.max(OverlayEdge, Screen.Y - Size.Y - OverlayEdge))
	local Anchor = Vector2.new(Self.AnchorX, Self.AnchorY)
	local Target = UDim2.fromOffset(math.floor(Left + Self.AnchorX * Size.X + 0.5), math.floor(Top + Self.AnchorY * Size.Y + 0.5))
	if Animated and Frame.Visible then
		local Current = Util.ToLayer(Layer, Frame.AbsolutePosition)
		Frame.AnchorPoint = Anchor
		Frame.Position = UDim2.fromOffset(Current.X + Self.AnchorX * Size.X, Current.Y + Self.AnchorY * Size.Y)
		Animate(Frame, Motion.Fast, { Position = Target })
	else
		Frame.AnchorPoint = Anchor
		Animate(Frame, 0, { Position = Target })
	end
	if Self.OnAnchor then
		Self.OnAnchor()
	end
end

function Overlay.Reset(Self)
	local Screen = Self:Layer().AbsoluteSize
	if Screen.X <= 0 or Screen.Y <= 0 then
		Self.PendingReset = true
		return
	end
	local Inset = Services.GuiService:GetGuiInset()
	local Point, Anchor = Self.Default(Screen, Inset)
	Self.AnchorX = Anchor.X
	Self.AnchorY = Anchor.Y
	Self.X = Point.X / math.max(Screen.X, 1)
	Self.Y = Point.Y / math.max(Screen.Y, 1)
	Self:Apply()
end

function Overlay.Export(Self)
	return { X = Self.X, Y = Self.Y, AnchorX = Self.AnchorX, AnchorY = Self.AnchorY }
end

function Overlay.Import(Self, Data)
	if typeof(Data) ~= "table" or typeof(Data.X) ~= "number" or typeof(Data.Y) ~= "number" then
		return false
	end
	Self.X = Util.Clamp(Data.X, 0, 1)
	Self.Y = Util.Clamp(Data.Y, 0, 1)
	Self.AnchorX = Data.AnchorX == 1 and 1 or 0
	Self.AnchorY = Data.AnchorY == 1 and 1 or 0
	Self:Apply()
	return true
end

function Overlay.SetPosition(Self, Position)
	local Screen = Self:Layer().AbsoluteSize
	if typeof(Position) == "UDim2" then
		Self.X = Util.Clamp(Position.X.Scale + Position.X.Offset / math.max(Screen.X, 1), 0, 1)
		Self.Y = Util.Clamp(Position.Y.Scale + Position.Y.Offset / math.max(Screen.Y, 1), 0, 1)
	elseif typeof(Position) == "Vector2" then
		Self.X = Util.Clamp(Position.X / math.max(Screen.X, 1), 0, 1)
		Self.Y = Util.Clamp(Position.Y / math.max(Screen.Y, 1), 0, 1)
	else
		return
	end
	Self.AnchorX = Self.X > 0.5 and 1 or 0
	Self.AnchorY = Self.Y > 0.5 and 1 or 0
	Self:Apply()
	Self.Runtime:SaveSession()
end

function Overlay.SetEditing(Self, Editing)
	Animate(Self.Edit, Motion.Fast, { Transparency = (Editing and Self.Draggable) and 0.45 or 1 }, Enum.EasingStyle.Quad)
end

local function OverlayPanel(Runtime, Name)
	local Frame = Create("Frame", {
		Name = Name,
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 0.06,
		Visible = false,
		Parent = Runtime.Layers.Overlays,
	}, { Corner(5) })
	local Border = Outline()
	Border.Parent = Frame
	Runtime.Theme:Bind(Frame, { BackgroundColor3 = "Background" })
	Runtime.Theme:Bind(Border, { Color = "Line" })
	return Frame
end

local ModuleMethods = {}
ModuleMethods.__index = ModuleMethods

function ModuleMethods.SetEnabled(Self, State)
	State = State == true
	if Self.Removed or Self.Enabled == State then
		return Self
	end
	Self.Enabled = State
	if State then
		Self.EnabledAt = os.clock()
	end
	Self.List:Schedule()
	return Self
end

function ModuleMethods.SetName(Self, Name)
	Self.Name = tostring(Name)
	Self.List:Schedule()
	return Self
end

function ModuleMethods.SetDescription(Self, Text)
	Self.Description = Text ~= nil and tostring(Text) or nil
	Self.List:Schedule()
	return Self
end

function ModuleMethods.SetKeyLabel(Self, Text)
	Self.KeyLabel = Text ~= nil and tostring(Text) or nil
	Self.List:Schedule()
	return Self
end

function ModuleMethods.SetVisible(Self, State)
	Self.Visible = State ~= false
	Self.List:Schedule()
	return Self
end

function ModuleMethods.IsEnabled(Self)
	return Self.Enabled
end

function ModuleMethods.Destroy(Self)
	if Self.Removed then
		return
	end
	Self.Removed = true
	Self.Enabled = false
	if Self.Connection then
		Self.Connection:Disconnect()
	end
	Self.List.Modules[Self] = nil
	Self.List:Schedule()
end

ModuleMethods.Remove = ModuleMethods.Destroy
ModuleMethods.Unregister = ModuleMethods.Destroy

local ArrayList = {}
ArrayList.__index = ArrayList

local ArraySorts = { "Width", "Name", "Recent", "Order" }

function ArrayList.new(Runtime)
	local Options = Runtime.Options
	local Self = setmetatable({
		Runtime = Runtime,
		Modules = {},
		Entries = {},
		Counter = 0,
		Pending = false,
		Settings = {
			Visible = Options.ArrayList == true,
			Sort = "Width",
			Alignment = "Auto",
			Reverse = false,
			ShowKeys = true,
			ShowDescriptions = true,
		},
	}, ArrayList)
	local Root = Create("Frame", {
		Name = "ArrayList",
		Size = UDim2.fromOffset(140, 22),
		Visible = Self.Settings.Visible,
		Parent = Runtime.Layers.Overlays,
	})
	local Placeholder = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		Text = "array list",
		FontFace = Typography.Mono.Face,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = Root,
	})
	Runtime.Theme:Bind(Placeholder, { TextColor3 = "TextFaint" })
	Self.Root = Root
	Self.Placeholder = Placeholder
	Self.Overlay = Overlay.new(Runtime, "ArrayList", Root, function(Screen, Inset)
		return Vector2.new(Screen.X - 12, Inset.Y + 10), Vector2.new(1, 0)
	end)
	Self.Overlay.OnAnchor = function()
		if Self.Settings.Alignment == "Auto" and Self.LastRight ~= (Self.Overlay.AnchorX == 1) then
			Self:Schedule()
		end
	end
	return Self
end

function ArrayList.Register(Self, Name, Options)
	Options = Options or {}
	Self.Counter = Self.Counter + 1
	local Module = setmetatable({
		List = Self,
		Name = tostring(Name or "Module"),
		Description = Options.Description,
		Binding = Options.Binding,
		KeyLabel = Options.KeyLabel,
		Badge = ResolveBadge(Options.Badge),
		Enabled = false,
		Visible = Options.Visible ~= false,
		Order = Self.Counter,
		EnabledAt = 0,
	}, ModuleMethods)
	Self.Modules[Module] = true
	if Module.Binding then
		Module.Connection = Module.Binding.Updated:Connect(function()
			Self:Schedule()
		end)
	end
	if Options.Enabled then
		Module:SetEnabled(true)
	end
	return Module
end

function ArrayList.Schedule(Self)
	if Self.Pending then
		return
	end
	Self.Pending = true
	task.defer(function()
		Self.Pending = false
		if not Self.Runtime.Unloaded then
			Self:Reflow()
		end
	end)
end

function ArrayList.IsRight(Self)
	local Alignment = Self.Settings.Alignment
	if Alignment == "Right" then
		return true
	elseif Alignment == "Left" then
		return false
	end
	return Self.Overlay.AnchorX == 1
end

function ArrayList.CreateEntry(Self)
	local Theme = Self.Runtime.Theme
	local Frame = Create("Frame", {
		Name = "Entry",
		Size = UDim2.fromOffset(0, 20),
		BackgroundTransparency = 1,
		Parent = Self.Root,
	})
	local Bar = Create("Frame", {
		Name = "Bar",
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundTransparency = 1,
		Parent = Frame,
	})
	local Mark = Create("TextLabel", {
		Name = "Mark",
		Size = UDim2.fromOffset(0, 20),
		FontFace = Typography.Bold.Face,
		TextSize = 13,
		TextTransparency = 1,
		Visible = false,
		Parent = Frame,
	})
	local Name = Create("TextLabel", {
		Name = "Name",
		Size = UDim2.fromOffset(0, 20),
		FontFace = Typography.Medium.Face,
		TextSize = 13,
		TextTransparency = 1,
		Parent = Frame,
	})
	local Description = Create("TextLabel", {
		Name = "Description",
		Size = UDim2.fromOffset(0, 20),
		TextSize = 12,
		TextTransparency = 1,
		Parent = Frame,
	})
	local Key = Create("TextLabel", {
		Name = "Key",
		Size = UDim2.fromOffset(0, 20),
		FontFace = Typography.Mono.Face,
		TextSize = 11,
		TextTransparency = 1,
		Parent = Frame,
	})
	Theme:Bind(Frame, { BackgroundColor3 = "Background" })
	Theme:Bind(Bar, { BackgroundColor3 = "Accent" })
	Theme:Bind(Name, { TextColor3 = "Text" })
	Theme:Bind(Mark, { TextColor3 = "Negative" })
	Theme:Bind(Description, { TextColor3 = "TextFaint" })
	Theme:Bind(Key, { TextColor3 = "TextFaint" })
	return { Frame = Frame, Bar = Bar, Mark = Mark, Name = Name, Description = Description, Key = Key, Fresh = true, Leaving = false, Token = 0 }
end

function ArrayList.FadeEntry(Self, Entry, Hidden, Duration)
	Animate(Entry.Frame, Duration, { BackgroundTransparency = Hidden and 1 or 0.18 }, Enum.EasingStyle.Quad)
	Animate(Entry.Bar, Duration, { BackgroundTransparency = Hidden and 1 or 0 }, Enum.EasingStyle.Quad)
	Animate(Entry.Name, Duration, { TextTransparency = Hidden and 1 or 0 }, Enum.EasingStyle.Quad)
	Animate(Entry.Mark, Duration, { TextTransparency = Hidden and 1 or 0 }, Enum.EasingStyle.Quad)
	Animate(Entry.Description, Duration, { TextTransparency = Hidden and 1 or 0 }, Enum.EasingStyle.Quad)
	Animate(Entry.Key, Duration, { TextTransparency = Hidden and 1 or 0 }, Enum.EasingStyle.Quad)
end

function ArrayList.Leave(Self, Module, Entry)
	Entry.Leaving = true
	Entry.Token = Entry.Token + 1
	local Token = Entry.Token
	local Shift = Self.LastRight and 18 or -18
	local Current = Entry.Frame.Position
	Animate(Entry.Frame, Motion.Base, { Position = UDim2.new(Current.X.Scale, Current.X.Offset + Shift, Current.Y.Scale, Current.Y.Offset) }, Enum.EasingStyle.Quad)
	Self:FadeEntry(Entry, true, Motion.Base)
	task.delay(Motion.Base * Motion.Scale + 0.03, function()
		if Entry.Leaving and Entry.Token == Token and Self.Entries[Module] == Entry then
			Self.Entries[Module] = nil
			Self.Runtime.Theme:Unbind(Entry.Frame)
			Entry.Frame:Destroy()
		end
	end)
end

function ArrayList.Measure(Self, Module)
	local Settings = Self.Settings
	local Description = Settings.ShowDescriptions and Module.Description or nil
	local KeyText
	if Settings.ShowKeys then
		if Module.KeyLabel then
			KeyText = Module.KeyLabel
		elseif Module.Binding then
			if Module.Binding.Key then
				KeyText = Keys.Label(Module.Binding.Key)
			elseif Module.Binding.Mode == "Always" then
				KeyText = "always"
			end
		end
	end
	if KeyText then
		KeyText = "[" .. KeyText .. "]"
	end
	local NameWidth = math.floor(Util.Measure(Module.Name, 13, Typography.Medium.Enum)) + 1
	local DescriptionWidth = Description and math.floor(Util.Measure(Description, 12, Typography.Regular.Enum)) + 1 or 0
	local KeyWidth = KeyText and math.floor(Util.Measure(KeyText, 11, Typography.Mono.Enum)) + 1 or 0
	local MarkWidth = Module.Badge and math.floor(Util.Measure(Module.Badge.Text, 13, Typography.Bold.Enum)) + 1 or 0
	local Width = 10 + (Module.Badge and (MarkWidth + 5) or 0) + NameWidth + (Description and (6 + DescriptionWidth) or 0) + (KeyText and (6 + KeyWidth) or 0) + 10
	return Width, Description, KeyText, NameWidth, DescriptionWidth, KeyWidth, MarkWidth
end

function ArrayList.Reflow(Self)
	local Settings = Self.Settings
	local Right = Self:IsRight()
	Self.LastRight = Right
	local Active = {}
	for Module in next, Self.Modules do
		if Module.Enabled and Module.Visible and not Module.Removed then
			Active[#Active + 1] = Module
		end
	end
	local Wanted = {}
	for Index = 1, #Active do
		local Module = Active[Index]
		Wanted[Module] = true
		local Entry = Self.Entries[Module]
		if not Entry then
			Entry = Self:CreateEntry()
			Self.Entries[Module] = Entry
		elseif Entry.Leaving then
			Entry.Leaving = false
			Entry.Token = Entry.Token + 1
			Entry.Revived = true
		end
		local Width, Description, KeyText, NameWidth, DescriptionWidth, KeyWidth, MarkWidth = Self:Measure(Module)
		local Badge = Module.Badge
		local Theme = Self.Runtime.Theme
		Module.Width = Width
		Entry.Name.Text = Module.Name
		Entry.Description.Text = Description or ""
		Entry.Description.Visible = Description ~= nil
		Entry.Key.Text = KeyText or ""
		Entry.Key.Visible = KeyText ~= nil
		Entry.Mark.Visible = Badge ~= nil
		Theme:Set(Entry.Bar, "BackgroundColor3", Badge and Badge.Tint and Badge.Color or "Accent", 0)
		local X = 10
		Entry.Name.Position = UDim2.fromOffset(X, 0)
		Entry.Name.Size = UDim2.fromOffset(NameWidth, 20)
		X = X + NameWidth
		if Badge then
			X = X + 5
			Entry.Mark.Text = Badge.Text
			Theme:Set(Entry.Mark, "TextColor3", Badge.Color, 0)
			Entry.Mark.Position = UDim2.fromOffset(X, 0)
			Entry.Mark.Size = UDim2.fromOffset(MarkWidth, 20)
			X = X + MarkWidth
		end
		if Description then
			X = X + 6
			Entry.Description.Position = UDim2.fromOffset(X, 0)
			Entry.Description.Size = UDim2.fromOffset(DescriptionWidth, 20)
			X = X + DescriptionWidth
		end
		if KeyText then
			X = X + 6
			Entry.Key.Position = UDim2.fromOffset(X, 0)
			Entry.Key.Size = UDim2.fromOffset(KeyWidth, 20)
		end
		Entry.Bar.AnchorPoint = Vector2.new(Right and 1 or 0, 0)
		Entry.Bar.Position = UDim2.fromScale(Right and 1 or 0, 0)
	end
	for Module, Entry in next, Self.Entries do
		if not Wanted[Module] and not Entry.Leaving then
			Self:Leave(Module, Entry)
		end
	end
	local Sort = Settings.Sort
	table.sort(Active, function(First, Second)
		if Sort == "Width" and First.Width ~= Second.Width then
			return First.Width > Second.Width
		elseif Sort == "Name" and First.Name ~= Second.Name then
			return string.lower(First.Name) < string.lower(Second.Name)
		elseif Sort == "Recent" and First.EnabledAt ~= Second.EnabledAt then
			return First.EnabledAt > Second.EnabledAt
		end
		return First.Order < Second.Order
	end)
	if Settings.Reverse then
		local Reversed = {}
		for Index = #Active, 1, -1 do
			Reversed[#Reversed + 1] = Active[Index]
		end
		Active = Reversed
	end
	local Height = 20
	local Gap = 1
	local Count = #Active
	local MaxWidth = 0
	for Index = 1, Count do
		MaxWidth = math.max(MaxWidth, Active[Index].Width)
	end
	local Editing = Self.Runtime:EditingOverlays()
	Self.Placeholder.Visible = Count == 0 and Editing
	local Total = Count * Height + math.max(Count - 1, 0) * Gap
	Self.Root.Size = UDim2.fromOffset(math.max(MaxWidth, Count == 0 and 140 or 0), math.max(Total, Count == 0 and 22 or Height))
	local Upward = Self.Overlay.AnchorY == 1
	for Index = 1, Count do
		local Module = Active[Index]
		local Entry = Self.Entries[Module]
		local Slot = Upward and (Count - Index) or (Index - 1)
		local Y = Slot * (Height + Gap)
		local Target = UDim2.new(Right and 1 or 0, 0, 0, Y)
		Entry.Frame.AnchorPoint = Vector2.new(Right and 1 or 0, 0)
		if Entry.Fresh then
			Entry.Fresh = false
			Entry.Frame.Size = UDim2.fromOffset(Module.Width, Height)
			Entry.Frame.Position = UDim2.new(Right and 1 or 0, Right and 18 or -18, 0, Y)
			Self:FadeEntry(Entry, false, Motion.Base)
		elseif Entry.Revived then
			Entry.Revived = false
			Self:FadeEntry(Entry, false, Motion.Fast)
		end
		Animate(Entry.Frame, Motion.Slow, { Position = Target, Size = UDim2.fromOffset(Module.Width, Height) })
	end
	Self.Overlay:Apply()
end

function ArrayList.SetVisible(Self, State)
	Self.Settings.Visible = State ~= false
	Self.Root.Visible = Self.Settings.Visible
	Self:Schedule()
	return Self
end

function ArrayList.GetVisible(Self)
	return Self.Settings.Visible
end

function ArrayList.SetSorting(Self, Mode)
	if Util.Find(ArraySorts, Mode) then
		Self.Settings.Sort = Mode
		Self:Schedule()
	end
	return Self
end

function ArrayList.GetSorting(Self)
	return Self.Settings.Sort
end

function ArrayList.GetSortModes()
	return Util.Copy(ArraySorts)
end

function ArrayList.SetReverse(Self, State)
	Self.Settings.Reverse = State == true
	Self:Schedule()
	return Self
end

function ArrayList.SetAlignment(Self, Alignment)
	if Alignment == "Auto" or Alignment == "Left" or Alignment == "Right" then
		Self.Settings.Alignment = Alignment
		Self:Schedule()
	end
	return Self
end

function ArrayList.SetShowKeys(Self, State)
	Self.Settings.ShowKeys = State ~= false
	Self:Schedule()
	return Self
end

function ArrayList.SetShowDescriptions(Self, State)
	Self.Settings.ShowDescriptions = State ~= false
	Self:Schedule()
	return Self
end

function ArrayList.SetDraggable(Self, State)
	Self.Overlay.Draggable = State ~= false
	Self.Overlay:SetEditing(Self.Runtime:EditingOverlays())
	return Self
end

function ArrayList.SetPosition(Self, Position)
	Self.Overlay:SetPosition(Position)
	Self:Schedule()
	return Self
end

function ArrayList.GetPosition(Self)
	return Vector2.new(Self.Overlay.X, Self.Overlay.Y)
end

function ArrayList.ResetPosition(Self)
	Self.Overlay:Reset()
	Self:Schedule()
	return Self
end

function ArrayList.GetModules(Self)
	local List = {}
	for Module in next, Self.Modules do
		List[#List + 1] = Module
	end
	table.sort(List, function(First, Second)
		return First.Order < Second.Order
	end)
	return List
end

function ArrayList.GetEnabled(Self)
	local Names = {}
	local Modules = Self:GetModules()
	for Index = 1, #Modules do
		if Modules[Index].Enabled then
			Names[#Names + 1] = Modules[Index].Name
		end
	end
	return Names
end

local Hotkeys = {}
Hotkeys.__index = Hotkeys

function Hotkeys.new(Runtime)
	local Self = setmetatable({
		Runtime = Runtime,
		Records = {},
		Counter = 0,
		Pending = false,
		Settings = { Visible = Runtime.Options.Hotkeys == true, ShowInactive = true },
	}, Hotkeys)
	local Root = OverlayPanel(Runtime, "Hotkeys")
	Root.Size = UDim2.fromOffset(200, 0)
	Root.AutomaticSize = Enum.AutomaticSize.Y
	local Content = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = Root,
	}, { Padding(8, 10, 8, 10), Layout({ Padding = UDim.new(0, 2) }) })
	local Title = Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 16),
		Text = "KEYBINDS",
		FontFace = Typography.Bold.Face,
		TextSize = 10,
		LayoutOrder = 0,
		Parent = Content,
	})
	local Empty = Create("TextLabel", {
		Name = "Empty",
		Size = UDim2.new(1, 0, 0, 18),
		Text = "no bound keys",
		FontFace = Typography.Mono.Face,
		TextSize = 11,
		LayoutOrder = 1,
		Visible = false,
		Parent = Content,
	})
	Runtime.Theme:Bind(Title, { TextColor3 = "TextFaint" })
	Runtime.Theme:Bind(Empty, { TextColor3 = "TextFaint" })
	Self.Root = Root
	Self.Content = Content
	Self.Empty = Empty
	Self.Overlay = Overlay.new(Runtime, "Hotkeys", Root, function(Screen)
		return Vector2.new(12, Screen.Y - 12), Vector2.new(0, 1)
	end)
	return Self
end

function Hotkeys.Track(Self, BindingObject, Widget)
	if Self.Records[BindingObject] then
		return
	end
	local Runtime = Self.Runtime
	local Theme = Runtime.Theme
	Self.Counter = Self.Counter + 1
	local Row = Create("Frame", {
		Name = "Binding",
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = Self.Counter + 1,
		Parent = Self.Content,
	})
	local Name = Create("TextLabel", {
		Size = UDim2.new(1, -86, 1, 0),
		TextSize = 12,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = Row,
	})
	local Key = Create("TextLabel", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 84, 1, 0),
		FontFace = Typography.Mono.Face,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = Row,
	})
	Theme:Bind(Name, { TextColor3 = "TextDim" })
	Theme:Bind(Key, { TextColor3 = "TextFaint" })
	local Record = { Binding = BindingObject, Widget = Widget, Row = Row, Name = Name, Key = Key }
	Self.Records[BindingObject] = Record
	Record.Connection = BindingObject.Updated:Connect(function()
		Self:Schedule()
	end)
	Widget.Maid:Give(function()
		Self:Untrack(BindingObject)
	end)
	Self:Schedule()
end

function Hotkeys.Untrack(Self, BindingObject)
	local Record = Self.Records[BindingObject]
	if not Record then
		return
	end
	Self.Records[BindingObject] = nil
	Record.Connection:Disconnect()
	Self.Runtime.Theme:Unbind(Record.Row)
	Record.Row:Destroy()
	Self:Schedule()
end

function Hotkeys.Schedule(Self)
	if Self.Pending then
		return
	end
	Self.Pending = true
	task.defer(function()
		Self.Pending = false
		if not Self.Runtime.Unloaded then
			Self:Refresh()
		end
	end)
end

function Hotkeys.Refresh(Self)
	local Theme = Self.Runtime.Theme
	local Shown = 0
	for BindingObject, Record in next, Self.Records do
		local Bound = BindingObject.Key ~= nil or BindingObject.Mode == "Always"
		local Visible = Bound and (Self.Settings.ShowInactive or BindingObject.Active)
		Record.Row.Visible = Visible
		if Visible then
			Shown = Shown + 1
			local Badge = Record.Widget.BadgeSpec
			Record.Name.Text = Record.Widget.Name .. (Badge and ("  " .. Badge.Text) or "")
			local Label = BindingObject.Key and Keys.Label(BindingObject.Key) or "-"
			Record.Key.Text = "[" .. Label .. "] " .. string.lower(BindingObject.Mode)
			Theme:Set(Record.Name, "TextColor3", BindingObject.Active and (Badge and Badge.Color or "Text") or "TextDim", Motion.Fast)
			Theme:Set(Record.Key, "TextColor3", BindingObject.Active and (Badge and Badge.Color or "Accent") or "TextFaint", Motion.Fast)
		end
	end
	local Editing = Self.Runtime:EditingOverlays()
	Self.Empty.Visible = Shown == 0
	Self.Root.Visible = Self.Settings.Visible and (Shown > 0 or Editing)
	Self.Shown = Shown
end

function Hotkeys.SetVisible(Self, State)
	Self.Settings.Visible = State ~= false
	Self:Refresh()
	return Self
end

function Hotkeys.GetVisible(Self)
	return Self.Settings.Visible
end

function Hotkeys.SetShowInactive(Self, State)
	Self.Settings.ShowInactive = State ~= false
	Self:Refresh()
	return Self
end

function Hotkeys.SetPosition(Self, Position)
	Self.Overlay:SetPosition(Position)
	return Self
end

function Hotkeys.ResetPosition(Self)
	Self.Overlay:Reset()
	return Self
end

local WatermarkFields = { "FPS", "Ping", "Time", "Elapsed", "Players" }

local Watermark = {}
Watermark.__index = Watermark

function Watermark.new(Runtime)
	local Options = Runtime.Options
	local Self = setmetatable({
		Runtime = Runtime,
		Text = tostring(Options.WatermarkText or Options.Title or "somnia"),
		Fields = {},
		Visible = Options.Watermark == true,
		Started = os.clock(),
	}, Watermark)
	local Initial = Options.WatermarkFields or { "FPS", "Ping", "Time" }
	for Index = 1, #Initial do
		Self.Fields[Initial[Index]] = true
	end
	local Root = OverlayPanel(Runtime, "Watermark")
	Root.Size = UDim2.fromOffset(0, 26)
	Root.AutomaticSize = Enum.AutomaticSize.X
	local Bar = Create("Frame", {
		Position = UDim2.fromOffset(0, 6),
		Size = UDim2.fromOffset(2, 14),
		BackgroundTransparency = 0,
		Parent = Root,
	}, { Corner(1) })
	local Label = Create("TextLabel", {
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 12,
		RichText = true,
		Parent = Root,
	}, { Padding(0, 12, 0, 12) })
	Runtime.Theme:Bind(Bar, { BackgroundColor3 = "Accent" })
	Runtime.Theme:Bind(Label, { TextColor3 = "Text" })
	Self.Root = Root
	Self.Label = Label
	Self.Overlay = Overlay.new(Runtime, "Watermark", Root, function(Screen, Inset)
		return Vector2.new(12, Inset.Y + 10), Vector2.new(0, 0)
	end)
	Runtime.Maid:Give(Runtime.Theme.Changed:Connect(function()
		Self:Render()
	end))
	Self:SetVisible(Self.Visible)
	return Self
end

function Watermark.Render(Self)
	local Runtime = Self.Runtime
	local Tokens = Runtime.Theme.Tokens
	local Faint = Util.ToHex(Tokens.TextFaint)
	local Accent = Util.ToHex(Tokens.Accent)
	local Separator = '<font color="#' .. Faint .. '">   ·   </font>'
	local function Unit(Value, Suffix)
		return tostring(Value) .. '<font color="#' .. Faint .. '"> ' .. Suffix .. "</font>"
	end
	local Parts = { '<font color="#' .. Accent .. '"><b>' .. Self.Text .. "</b></font>" }
	if Self.Fields.FPS then
		Parts[#Parts + 1] = Unit(Runtime.Ticker.Fps, "fps")
	end
	if Self.Fields.Ping then
		Parts[#Parts + 1] = Unit(Util.Ping(), "ms")
	end
	if Self.Fields.Time then
		local Time, Suffix = Util.Clock()
		Parts[#Parts + 1] = Unit(Time, Suffix)
	end
	if Self.Fields.Elapsed then
		Parts[#Parts + 1] = Util.Duration(os.clock() - Self.Started)
	end
	if Self.Fields.Players then
		Parts[#Parts + 1] = Unit(#Services.Players:GetPlayers(), "players")
	end
	Self.Label.Text = table.concat(Parts, Separator)
end

function Watermark.SetVisible(Self, State)
	Self.Visible = State == true
	Self.Root.Visible = Self.Visible
	if Self.Visible then
		Self.Runtime.Ticker:Add("Watermark", 0.5, function()
			Self:Render()
		end)
		Self:Render()
	else
		Self.Runtime.Ticker:Remove("Watermark")
	end
	return Self
end

function Watermark.GetVisible(Self)
	return Self.Visible
end

function Watermark.SetText(Self, Text)
	Text = tostring(Text or "")
	if Text == "" then
		Text = tostring(Self.Runtime.Options.Title or "somnia")
	end
	Self.Text = string.gsub(string.gsub(string.gsub(Text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
	Self:Render()
	return Self
end

function Watermark.GetText(Self)
	return Self.Text
end

function Watermark.SetFields(Self, Selection)
	Self.Fields = {}
	if typeof(Selection) == "table" then
		for Key, Value in next, Selection do
			if typeof(Key) == "string" and Value == true then
				Self.Fields[Key] = true
			elseif typeof(Value) == "string" then
				Self.Fields[Value] = true
			end
		end
	end
	Self:Render()
	return Self
end

function Watermark.GetFields(Self)
	local List = {}
	for Index = 1, #WatermarkFields do
		if Self.Fields[WatermarkFields[Index]] then
			List[#List + 1] = WatermarkFields[Index]
		end
	end
	return List
end

function Watermark.GetFieldOptions()
	return Util.Copy(WatermarkFields)
end

function Watermark.ResetTimer(Self)
	Self.Started = os.clock()
	Self:Render()
	return Self
end

function Watermark.SetPosition(Self, Position)
	Self.Overlay:SetPosition(Position)
	return Self
end

local InfoFields = { "FPS", "Ping", "Time", "Memory", "Resolution" }

local MovementFields = { "Speed", "Vertical", "Velocity", "Top speed", "Position", "State", "Walk speed", "Jump" }

local MovementStates = {
	RunningNoPhysics = "Running",
	StrafingNoPhysics = "Strafing",
	Freefall = "Airborne",
	FallingDown = "Falling down",
	GettingUp = "Getting up",
	PlatformStanding = "Platform stand",
}

local function Tenth(Value)
	local Rounded = math.floor(Value * 10 + 0.5) / 10
	if Rounded == 0 then
		Rounded = 0
	end
	return Rounded
end

local function Short(Value)
	local Rounded = Tenth(Value)
	if Rounded % 1 == 0 then
		return tostring(math.floor(Rounded))
	end
	return string.format("%.1f", Rounded)
end

local function FieldSet(Selection)
	local Result = {}
	if typeof(Selection) == "table" then
		for Key, Value in next, Selection do
			if typeof(Key) == "string" and Value == true then
				Result[Key] = true
			elseif typeof(Value) == "string" then
				Result[Value] = true
			end
		end
	end
	return Result
end

local function FieldList(Set, Order)
	local List = {}
	for Index = 1, #Order do
		if Set[Order[Index]] then
			List[#List + 1] = Order[Index]
		end
	end
	return List
end

local function InfoColumns(Runtime, Order, Parent)
	local Frame = Create("Frame", {
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		LayoutOrder = Order,
		Parent = Parent,
	}, { Layout({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18) }) })
	local KeysLabel = Create("TextLabel", {
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextSize = 12,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.15,
		LayoutOrder = 0,
		Parent = Frame,
	})
	local ValuesLabel = Create("TextLabel", {
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		FontFace = Typography.Mono.Face,
		TextSize = 12,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.15,
		LayoutOrder = 1,
		Parent = Frame,
	})
	Runtime.Theme:Bind(KeysLabel, { TextColor3 = "TextDim" })
	Runtime.Theme:Bind(ValuesLabel, { TextColor3 = "Text" })
	return { Frame = Frame, Keys = KeysLabel, Values = ValuesLabel }
end

local InfoPanel = {}
InfoPanel.__index = InfoPanel

function InfoPanel.new(Runtime)
	local Options = Runtime.Options
	local Self = setmetatable({
		Runtime = Runtime,
		Fields = FieldSet(Options.InfoFields or { "FPS", "Ping" }),
		MovementFields = FieldSet(Options.InfoMovementFields or { "Speed", "Vertical", "Position", "State" }),
		Movement = Options.InfoMovement == true,
		Custom = {},
		Visible = Options.InfoPanel == true,
		Peak = 0,
	}, InfoPanel)
	local Root = OverlayPanel(Runtime, "InfoPanel")
	Root.AutomaticSize = Enum.AutomaticSize.XY
	local Content = Create("Frame", {
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Parent = Root,
	}, {
		Padding(8, 12, 9, 12),
		Layout({ Padding = UDim.new(0, 4) }),
		Create("UISizeConstraint", { MinSize = Vector2.new(150, 0) }),
	})
	local Title = Create("TextLabel", {
		Size = UDim2.fromOffset(0, 14),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = string.upper(tostring(Options.InfoTitle or "Session")),
		FontFace = Typography.Bold.Face,
		TextSize = 10,
		LayoutOrder = 0,
		Parent = Content,
	})
	local MovementTitle = Create("TextLabel", {
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = "MOVEMENT",
		FontFace = Typography.Bold.Face,
		TextSize = 10,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		LayoutOrder = 2,
		Visible = false,
		Parent = Content,
	})
	Runtime.Theme:Bind(Title, { TextColor3 = "TextFaint" })
	Runtime.Theme:Bind(MovementTitle, { TextColor3 = "TextFaint" })
	Self.Root = Root
	Self.Title = Title
	Self.MovementTitle = MovementTitle
	Self.General = InfoColumns(Runtime, 1, Content)
	Self.Motion = InfoColumns(Runtime, 3, Content)
	Self.Motion.Frame.Visible = false
	Self.Overlay = Overlay.new(Runtime, "InfoPanel", Root, function(Screen, Inset)
		return Vector2.new(12, Inset.Y + 46), Vector2.new(0, 0)
	end)
	Self:SetVisible(Self.Visible)
	return Self
end

function InfoPanel.Sample(Self)
	local KeyList = {}
	local ValueList = {}
	local Fields = Self.MovementFields
	local Character = LocalPlayer and LocalPlayer.Character
	local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
	local Root = Humanoid and Humanoid.RootPart or (Character and Character:FindFirstChild("HumanoidRootPart"))
	local Velocity = Root and Root.AssemblyLinearVelocity
	local Ground = Velocity and Vector3.new(Velocity.X, 0, Velocity.Z).Magnitude
	if Ground and Ground > Self.Peak then
		Self.Peak = Ground
	end
	for Index = 1, #MovementFields do
		local Field = MovementFields[Index]
		if Fields[Field] then
			local Key = Field
			local Value
			if Field == "Speed" then
				Value = Ground and (string.format("%.1f", Tenth(Ground)) .. " studs/s")
			elseif Field == "Vertical" then
				Value = Velocity and (string.format("%+.1f", Tenth(Velocity.Y)) .. " studs/s")
			elseif Field == "Velocity" then
				Value = Velocity and string.format("%.1f, %.1f, %.1f", Tenth(Velocity.X), Tenth(Velocity.Y), Tenth(Velocity.Z))
			elseif Field == "Top speed" then
				Value = string.format("%.1f", Tenth(Self.Peak)) .. " studs/s"
			elseif Field == "Position" then
				local Position = Root and Root.Position
				Value = Position and string.format("%d, %d, %d", math.floor(Position.X + 0.5), math.floor(Position.Y + 0.5), math.floor(Position.Z + 0.5))
			elseif Field == "State" then
				if Humanoid then
					local Name = Humanoid:GetState().Name
					Value = MovementStates[Name] or Name
					if Value == "Running" and (Ground or 0) < 0.5 then
						Value = "Idle"
					end
				end
			elseif Field == "Walk speed" then
				Value = Humanoid and Short(Humanoid.WalkSpeed)
			elseif Field == "Jump" then
				if Humanoid and not Humanoid.UseJumpPower then
					Key = "Jump height"
					Value = Short(Humanoid.JumpHeight)
				else
					Key = "Jump power"
					Value = Humanoid and Short(Humanoid.JumpPower)
				end
			end
			KeyList[#KeyList + 1] = Key
			ValueList[#ValueList + 1] = Value or "-"
		end
	end
	return KeyList, ValueList
end

function InfoPanel.Render(Self)
	local Runtime = Self.Runtime
	local KeyList = {}
	local ValueList = {}
	local function Push(Key, Value)
		KeyList[#KeyList + 1] = Key
		ValueList[#ValueList + 1] = tostring(Value)
	end
	local Fields = Self.Fields
	if Fields.FPS then
		Push("Frame rate", Runtime.Ticker.Fps .. " fps")
	end
	if Fields.Ping then
		Push("Latency", Util.Ping() .. " ms")
	end
	if Fields.Time then
		local Time, Suffix = Util.Clock()
		Push("Local time", Time .. " " .. Suffix)
	end
	if Fields.Memory then
		local Success, Memory = pcall(function()
			return Services.Stats:GetTotalMemoryUsageMb()
		end)
		Push("Memory", Success and (math.floor(Memory + 0.5) .. " MB") or "-")
	end
	if Fields.Resolution then
		local Screen = Runtime.Gui.AbsoluteSize
		Push("Viewport", math.floor(Screen.X) .. " x " .. math.floor(Screen.Y))
	end
	for Index = 1, #Self.Custom do
		local Entry = Self.Custom[Index]
		local Value = Entry.Value
		if typeof(Value) == "function" then
			Value = Util.Call(Value)
		end
		Push(Entry.Key, Value == nil and "-" or Value)
	end
	local MotionKeys, MotionValues = {}, {}
	if Self.Movement then
		MotionKeys, MotionValues = Self:Sample()
	end
	local HasMotion = #MotionKeys > 0
	if #KeyList == 0 and not HasMotion then
		Push("Empty", "-")
	end
	local HasGeneral = #KeyList > 0
	local Width = 0
	for Index = 1, #KeyList do
		Width = math.max(Width, Util.Measure(KeyList[Index], 12, Typography.Regular.Enum))
	end
	for Index = 1, #MotionKeys do
		Width = math.max(Width, Util.Measure(MotionKeys[Index], 12, Typography.Regular.Enum))
	end
	local KeySize = UDim2.fromOffset(math.ceil(Width) + 2, 0)
	local General = Self.General
	local Motion = Self.Motion
	Self.Title.Visible = HasGeneral
	General.Frame.Visible = HasGeneral
	Self.MovementTitle.Visible = HasMotion
	Self.MovementTitle.Size = UDim2.fromOffset(0, HasGeneral and 20 or 14)
	Motion.Frame.Visible = HasMotion
	General.Keys.Size = KeySize
	Motion.Keys.Size = KeySize
	General.Keys.Text = table.concat(KeyList, "\n")
	General.Values.Text = table.concat(ValueList, "\n")
	Motion.Keys.Text = table.concat(MotionKeys, "\n")
	Motion.Values.Text = table.concat(MotionValues, "\n")
end

function InfoPanel.Track(Self)
	if Self.Visible then
		Self.Runtime.Ticker:Add("InfoPanel", Self.Movement and 0.1 or 0.25, function()
			Self:Render()
		end)
		Self:Render()
	else
		Self.Runtime.Ticker:Remove("InfoPanel")
	end
end

function InfoPanel.SetVisible(Self, State)
	Self.Visible = State == true
	Self.Root.Visible = Self.Visible
	Self:Track()
	return Self
end

function InfoPanel.GetVisible(Self)
	return Self.Visible
end

function InfoPanel.SetMovement(Self, State)
	Self.Movement = State == true
	Self:Track()
	return Self
end

function InfoPanel.GetMovement(Self)
	return Self.Movement
end

function InfoPanel.SetMovementFields(Self, Selection)
	Self.MovementFields = FieldSet(Selection)
	if Self.Visible then
		Self:Render()
	end
	return Self
end

function InfoPanel.GetMovementFields(Self)
	return FieldList(Self.MovementFields, MovementFields)
end

function InfoPanel.GetMovementOptions()
	return Util.Copy(MovementFields)
end

function InfoPanel.ResetPeak(Self)
	Self.Peak = 0
	if Self.Visible then
		Self:Render()
	end
	return Self
end

function InfoPanel.Set(Self, Key, Value)
	Key = tostring(Key)
	for Index = 1, #Self.Custom do
		if Self.Custom[Index].Key == Key then
			Self.Custom[Index].Value = Value
			if Self.Visible then
				Self:Render()
			end
			return Self
		end
	end
	Self.Custom[#Self.Custom + 1] = { Key = Key, Value = Value }
	if Self.Visible then
		Self:Render()
	end
	return Self
end

function InfoPanel.Remove(Self, Key)
	Key = tostring(Key)
	for Index = 1, #Self.Custom do
		if Self.Custom[Index].Key == Key then
			table.remove(Self.Custom, Index)
			break
		end
	end
	if Self.Visible then
		Self:Render()
	end
	return Self
end

function InfoPanel.Clear(Self)
	Self.Custom = {}
	if Self.Visible then
		Self:Render()
	end
	return Self
end

function InfoPanel.SetFields(Self, Selection)
	Self.Fields = FieldSet(Selection)
	if Self.Visible then
		Self:Render()
	end
	return Self
end

function InfoPanel.GetFields(Self)
	return FieldList(Self.Fields, InfoFields)
end

function InfoPanel.GetFieldOptions()
	return Util.Copy(InfoFields)
end

function InfoPanel.SetTitle(Self, Text)
	Self.Title.Text = string.upper(tostring(Text or ""))
	return Self
end

function InfoPanel.SetPosition(Self, Position)
	Self.Overlay:SetPosition(Position)
	return Self
end

local KeystrokeFields = { "WASD", "Mouse", "Space" }

local KeystrokeOrder = { "W", "A", "S", "D", "LMB", "RMB", "Space" }

local KeystrokeMouse = { "LMB", "RMB" }

local KeystrokeInputs = {
	[Enum.KeyCode.W] = "W",
	[Enum.KeyCode.A] = "A",
	[Enum.KeyCode.S] = "S",
	[Enum.KeyCode.D] = "D",
	[Enum.KeyCode.Space] = "Space",
	[Enum.UserInputType.MouseButton1] = "LMB",
	[Enum.UserInputType.MouseButton2] = "RMB",
}

local KeystrokeSize = 34
local KeystrokeGap = 4
local KeystrokeSpace = 22

local Keystrokes = {}
Keystrokes.__index = Keystrokes

function Keystrokes.new(Runtime)
	local Options = Runtime.Options
	local Self = setmetatable({
		Runtime = Runtime,
		Visible = Options.Keystrokes == true,
		Fields = FieldSet(Options.KeystrokesFields or KeystrokeFields),
		ShowCps = Options.KeystrokesCPS ~= false,
		Pressed = {},
		Clicks = { LMB = {}, RMB = {} },
		Tiles = {},
		Empty = true,
	}, Keystrokes)
	local Root = Create("Frame", {
		Name = "Keystrokes",
		Size = UDim2.fromOffset(0, 0),
		Visible = false,
		Parent = Runtime.Layers.Overlays,
	}, { Corner(5) })
	Self.Root = Root
	for Index = 1, #KeystrokeOrder do
		local Id = KeystrokeOrder[Index]
		Self.Tiles[Id] = Self:Tile(Id)
	end
	Self.Overlay = Overlay.new(Runtime, "Keystrokes", Root, function(Screen)
		return Vector2.new(12, math.floor(Screen.Y / 2 - 60)), Vector2.new(0, 0)
	end)
	local UserInputService = Services.UserInputService
	Runtime.Maid:Give(UserInputService.InputBegan:Connect(function(InputObject)
		Self:Input(InputObject, true)
	end))
	Runtime.Maid:Give(UserInputService.InputEnded:Connect(function(InputObject)
		Self:Input(InputObject, false)
	end))
	Runtime.Maid:Give(UserInputService.WindowFocusReleased:Connect(function()
		Self:ReleaseAll()
	end))
	Self:Layout()
	Self:SetVisible(Self.Visible)
	return Self
end

function Keystrokes.Tile(Self, Id)
	local Theme = Self.Runtime.Theme
	local Frame = Create("Frame", {
		Name = Id,
		BackgroundTransparency = 0.06,
		Visible = false,
		Parent = Self.Root,
	}, { Corner(5) })
	local Border = Outline()
	Border.Parent = Frame
	local Label = Create("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		Text = Id == "Space" and "" or Id,
		FontFace = Typography.Medium.Face,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = Frame,
	})
	local Sub = Create("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -4),
		Size = UDim2.new(1, 0, 0, 10),
		Text = "0 CPS",
		FontFace = Typography.Mono.Face,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = Frame,
	})
	local Bar = Create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(28, 2),
		BackgroundTransparency = 0,
		Visible = Id == "Space",
		Parent = Frame,
	}, { Corner(1) })
	Theme:Bind(Frame, { BackgroundColor3 = "Background" })
	Theme:Bind(Border, { Color = "Line" })
	Theme:Bind(Label, { TextColor3 = "TextDim" })
	Theme:Bind(Sub, { TextColor3 = "TextFaint" })
	Theme:Bind(Bar, { BackgroundColor3 = "TextDim" })
	return { Frame = Frame, Border = Border, Label = Label, Sub = Sub, Bar = Bar }
end

function Keystrokes.Layout(Self)
	local Tiles = Self.Tiles
	local Fields = Self.Fields
	local Size = KeystrokeSize
	local Gap = KeystrokeGap
	local Width = Size * 3 + Gap * 2
	local Top = 0
	local function Place(Id, Left, Y, TileWidth, TileHeight)
		local Frame = Tiles[Id].Frame
		Frame.Position = UDim2.fromOffset(Left, Y)
		Frame.Size = UDim2.fromOffset(TileWidth, TileHeight)
		Frame.Visible = true
	end
	for Index = 1, #KeystrokeOrder do
		Tiles[KeystrokeOrder[Index]].Frame.Visible = false
	end
	if Fields.WASD then
		Place("W", Size + Gap, 0, Size, Size)
		Top = Size + Gap
		Place("A", 0, Top, Size, Size)
		Place("S", Size + Gap, Top, Size, Size)
		Place("D", (Size + Gap) * 2, Top, Size, Size)
		Top = Top + Size + Gap
	end
	if Fields.Mouse then
		local Half = math.floor((Width - Gap) / 2)
		Place("LMB", 0, Top, Half, Size)
		Place("RMB", Width - Half, Top, Half, Size)
		Top = Top + Size + Gap
	end
	if Fields.Space then
		Place("Space", 0, Top, Width, KeystrokeSpace)
		Top = Top + KeystrokeSpace + Gap
	end
	local Height = math.max(Top - Gap, 0)
	Self.Empty = Height == 0
	Self.Root.Size = UDim2.fromOffset(Self.Empty and 0 or Width, Height)
	for Index = 1, #KeystrokeMouse do
		local Tile = Tiles[KeystrokeMouse[Index]]
		Tile.Sub.Visible = Self.ShowCps
		Tile.Label.Position = UDim2.fromOffset(0, Self.ShowCps and -5 or 0)
	end
	Self.Root.Visible = Self.Visible and not Self.Empty
end

function Keystrokes.Input(Self, InputObject, Down)
	local Id = KeystrokeInputs[InputObject.KeyCode] or KeystrokeInputs[InputObject.UserInputType]
	if not Id then
		return
	end
	if Down then
		if InputObject.UserInputType == Enum.UserInputType.Keyboard and InputHub.Typing() then
			return
		end
		local Clicks = Self.Clicks[Id]
		if Clicks then
			Clicks[#Clicks + 1] = os.clock()
		end
	elseif not Self.Pressed[Id] then
		return
	end
	Self:SetPressed(Id, Down)
	if Down and Self.Clicks[Id] then
		Self:UpdateCps()
	end
end

function Keystrokes.SetPressed(Self, Id, Down)
	local Tile = Self.Tiles[Id]
	if not Tile then
		return
	end
	Self.Pressed[Id] = Down == true or nil
	local Theme = Self.Runtime.Theme
	local Duration = Down and 0 or Motion.Fast
	Theme:Set(Tile.Frame, "BackgroundColor3", Down and "Accent" or "Background", Duration)
	Theme:Set(Tile.Border, "Color", Down and "Accent" or "Line", Duration)
	Theme:Set(Tile.Label, "TextColor3", Down and "AccentText" or "TextDim", Duration)
	Theme:Set(Tile.Sub, "TextColor3", Down and "AccentText" or "TextFaint", Duration)
	Theme:Set(Tile.Bar, "BackgroundColor3", Down and "AccentText" or "TextDim", Duration)
end

function Keystrokes.ReleaseAll(Self)
	for Index = 1, #KeystrokeOrder do
		local Id = KeystrokeOrder[Index]
		if Self.Pressed[Id] then
			Self:SetPressed(Id, false)
		end
	end
end

function Keystrokes.GetCPS(Self, Button)
	local Key = Button or "LMB"
	local Clicks = Self.Clicks[Key]
	if not Clicks then
		return 0
	end
	local Cutoff = os.clock() - 1
	local First = 1
	while Clicks[First] and Clicks[First] < Cutoff do
		First = First + 1
	end
	if First > 1 then
		local Kept = {}
		for Index = First, #Clicks do
			Kept[#Kept + 1] = Clicks[Index]
		end
		Self.Clicks[Key] = Kept
		Clicks = Kept
	end
	return #Clicks
end

function Keystrokes.UpdateCps(Self)
	for Index = 1, #KeystrokeMouse do
		local Id = KeystrokeMouse[Index]
		local Text = Self:GetCPS(Id) .. " CPS"
		local Sub = Self.Tiles[Id].Sub
		if Sub.Text ~= Text then
			Sub.Text = Text
		end
	end
end

function Keystrokes.Track(Self)
	if Self.Visible and Self.ShowCps and Self.Fields.Mouse then
		Self.Runtime.Ticker:Add("Keystrokes", 0.1, function()
			Self:UpdateCps()
		end)
		Self:UpdateCps()
	else
		Self.Runtime.Ticker:Remove("Keystrokes")
	end
end

function Keystrokes.SetVisible(Self, State)
	Self.Visible = State == true
	Self.Root.Visible = Self.Visible and not Self.Empty
	Self:Track()
	return Self
end

function Keystrokes.GetVisible(Self)
	return Self.Visible
end

function Keystrokes.SetFields(Self, Selection)
	Self.Fields = FieldSet(Selection)
	Self:Layout()
	Self:Track()
	return Self
end

function Keystrokes.GetFields(Self)
	return FieldList(Self.Fields, KeystrokeFields)
end

function Keystrokes.GetFieldOptions()
	return Util.Copy(KeystrokeFields)
end

function Keystrokes.SetShowCPS(Self, State)
	Self.ShowCps = State ~= false
	Self:Layout()
	Self:Track()
	return Self
end

function Keystrokes.GetShowCPS(Self)
	return Self.ShowCps
end

function Keystrokes.IsPressed(Self, Id)
	return Self.Pressed[Id] == true
end

function Keystrokes.SetPosition(Self, Position)
	Self.Overlay:SetPosition(Position)
	return Self
end

function Keystrokes.ResetPosition(Self)
	Self.Overlay:Reset()
	return Self
end

local ToastColors = {
	Info = "Accent",
	Success = "Positive",
	Warning = "Warning",
	Error = "Negative",
}

local Toasts = {}
Toasts.__index = Toasts

function Toasts.new(Runtime)
	return setmetatable({ Runtime = Runtime, List = {} }, Toasts)
end

function Toasts.Restack(Self)
	local Bottom = 16
	for Index = #Self.List, 1, -1 do
		local Toast = Self.List[Index]
		local Height = Toast.Frame.AbsoluteSize.Y
		Animate(Toast.Frame, Toast.Fresh and 0 or Motion.Slow, { Position = UDim2.new(1, -16 + Toast.Shift, 1, -Bottom) })
		Toast.Fresh = false
		Bottom = Bottom + Height + 8
	end
end

function Toasts.Push(Self, Options)
	Options = Util.Options(Options)
	local Runtime = Self.Runtime
	local Theme = Runtime.Theme
	local Handle = {}
	if not Runtime.Settings.Notifications or Runtime.Unloaded then
		function Handle.Dismiss() end
		function Handle.SetTitle() return Handle end
		function Handle.SetText() return Handle end
		Handle.Dismissed = true
		return Handle
	end
	local Kind = ToastColors[Options.Type] and Options.Type or "Info"
	local Width = tonumber(Options.Width) or 300
	local Frame = Create("Frame", {
		Name = "Toast",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 24, 1, -16),
		Size = UDim2.fromOffset(Width, 56),
		BackgroundTransparency = 0,
		Parent = Runtime.Layers.Toasts,
	}, { Corner(5) })
	local Border = Outline()
	Border.Parent = Frame
	local Inner = Create("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = Frame,
	}, { Padding(10, 14, 12, 28), Layout({ Padding = UDim.new(0, 3) }) })
	local Dot = Create("Frame", {
		Position = UDim2.fromOffset(12, 15),
		Size = UDim2.fromOffset(6, 6),
		BackgroundTransparency = 0,
		Parent = Frame,
	}, { Corner(3) })
	local Title = Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(Options.Title or "Notice"),
		FontFace = Typography.Medium.Face,
		TextWrapped = true,
		LayoutOrder = 1,
		Parent = Inner,
	})
	local BodyText = tostring(Options.Text or Options.Description or Options.Content or "")
	local Body = Create("TextLabel", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = BodyText,
		TextSize = 12,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Visible = BodyText ~= "",
		LayoutOrder = 2,
		Parent = Inner,
	})
	local Progress = Create("Frame", {
		Name = "Progress",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 0.2,
		Parent = Frame,
	})
	Theme:Bind(Frame, { BackgroundColor3 = "Panel" })
	Theme:Bind(Border, { Color = "LineStrong" })
	Theme:Bind(Dot, { BackgroundColor3 = ToastColors[Kind] })
	Theme:Bind(Title, { TextColor3 = "Text" })
	Theme:Bind(Body, { TextColor3 = "TextDim" })
	Theme:Bind(Progress, { BackgroundColor3 = ToastColors[Kind] })

	local Toast = { Frame = Frame, Shift = 24, Fresh = true }
	local Dismissed = false
	local Lifetime

	function Handle.Dismiss()
		if Dismissed then
			return
		end
		Dismissed = true
		Handle.Dismissed = true
		if Lifetime then
			Lifetime:Cancel()
		end
		local Index = Util.Find(Self.List, Toast)
		if Index then
			table.remove(Self.List, Index)
		end
		Fader.Apply(Fader.Capture(Frame), true, Motion.Base)
		local Current = Frame.Position
		Animate(Frame, Motion.Base, { Position = UDim2.new(Current.X.Scale, Current.X.Offset + 24, Current.Y.Scale, Current.Y.Offset) }, Enum.EasingStyle.Quad)
		task.delay(Motion.Base * Motion.Scale + 0.05, function()
			Theme:Unbind(Frame)
			Frame:Destroy()
		end)
		Self:Restack()
		Util.Spawn(Options.OnDismiss)
	end

	function Handle.SetTitle(Caller, Text)
		Title.Text = tostring(Text)
		return Handle
	end

	function Handle.SetText(Caller, Text)
		Body.Text = tostring(Text)
		Body.Visible = Body.Text ~= ""
		return Handle
	end

	if typeof(Options.Actions) == "table" and #Options.Actions > 0 then
		local ActionRow = Create("Frame", {
			Size = UDim2.new(1, 0, 0, 24),
			LayoutOrder = 3,
			Parent = Inner,
		}, { Layout({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12) }) })
		for Index = 1, #Options.Actions do
			local Action = Options.Actions[Index]
			local Text = tostring(Action.Text or Action.Name or "Action")
			local Button = Create("TextButton", {
				Size = UDim2.fromOffset(math.floor(Util.Measure(Text, 12, Typography.Medium.Enum)) + 2, 24),
				Text = Text,
				FontFace = Typography.Medium.Face,
				TextSize = 12,
				LayoutOrder = Index,
				Parent = ActionRow,
			})
			Theme:Bind(Button, { TextColor3 = "Accent" })
			Button.Activated:Connect(function()
				Util.Spawn(Action.Callback)
				Handle.Dismiss()
			end)
		end
	end

	Frame.InputBegan:Connect(function(InputObject)
		if InputObject.UserInputType == Enum.UserInputType.MouseButton2 then
			Handle.Dismiss()
		end
	end)
	Frame.MouseEnter:Connect(function()
		if Lifetime and not Dismissed then
			Lifetime:Pause()
		end
	end)
	Frame.MouseLeave:Connect(function()
		if Lifetime and not Dismissed then
			Lifetime:Play()
		end
	end)

	local Records = Fader.Capture(Frame)
	Fader.Apply(Records, true, 0)
	Fader.Apply(Records, false, Motion.Base)
	Self.List[#Self.List + 1] = Toast
	local function Fit()
		local Height = math.max(Inner.AbsoluteSize.Y, 36)
		if Frame.Size.Y.Offset ~= Height then
			Frame.Size = UDim2.fromOffset(Width, Height)
		end
	end
	Inner:GetPropertyChangedSignal("AbsoluteSize"):Connect(Fit)
	Frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if not Dismissed then
			Self:Restack()
		end
	end)
	Fit()
	Toast.Shift = 0
	Toast.Fresh = false
	Frame.Position = UDim2.new(1, 8, 1, -16)
	Self:Restack()

	local Duration = tonumber(Options.Duration or Options.Lifetime)
	if Duration == nil then
		Duration = 4
	end
	if Duration > 0 then
		Lifetime = Services.TweenService:Create(Progress, TweenInfo.new(Duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 1) })
		Lifetime.Completed:Connect(function(State)
			if State == Enum.PlaybackState.Completed then
				Handle.Dismiss()
			end
		end)
		Lifetime:Play()
	else
		Progress.Visible = false
	end

	while #Self.List > 5 do
		local Oldest = Self.List[1]
		table.remove(Self.List, 1)
		Fader.Apply(Fader.Capture(Oldest.Frame), true, Motion.Fast)
		local OldFrame = Oldest.Frame
		task.delay(Motion.Fast * Motion.Scale + 0.05, function()
			Theme:Unbind(OldFrame)
			OldFrame:Destroy()
		end)
	end
	return Handle
end

local Config = {}
Config.__index = Config

local function FileApi()
	return typeof(writefile) == "function" and typeof(readfile) == "function" and typeof(isfile) == "function"
		and typeof(isfolder) == "function" and typeof(makefolder) == "function" and typeof(listfiles) == "function"
end

function Config.new(Runtime)
	local Folder = tostring(Runtime.Options.ConfigFolder or ("somnia/" .. (Util.SafeName(Runtime.Options.Title or "Interface") ~= "" and Util.SafeName(Runtime.Options.Title or "Interface") or "Interface")))
	local Self = setmetatable({ Runtime = Runtime, Folder = Folder }, Config)
	local Memory = Environment.somniaConfigs
	if typeof(Memory) ~= "table" then
		Memory = {}
		Environment.somniaConfigs = Memory
	end
	Memory[Folder] = Memory[Folder] or { Files = {}, Autoload = nil }
	Self.Memory = Memory[Folder]
	return Self
end

function Config.UsesFiles()
	return FileApi()
end

function Config.Ensure(Self)
	if not FileApi() then
		return false
	end
	local Success = pcall(function()
		local Path = ""
		for Segment in string.gmatch(Self.Folder .. "/configs", "[^/\\]+") do
			Path = Path == "" and Segment or (Path .. "/" .. Segment)
			if not isfolder(Path) then
				makefolder(Path)
			end
		end
	end)
	return Success
end

function Config.Path(Self, Name)
	return Self.Folder .. "/configs/" .. Name .. ".json"
end

function Config.Encode(Self)
	local Runtime = Self.Runtime
	local Values = {}
	for Flag, Widget in next, Runtime.Store.Widgets do
		if Widget.Serialize and Widget.Options.NoSave ~= true and Widget.Options.IgnoreConfig ~= true then
			Values[Flag] = Widget:Serialize()
		end
	end
	local Overlays = {}
	for Index = 1, #Runtime.Overlays do
		local Item = Runtime.Overlays[Index]
		Overlays[Item.Key] = Item:Export()
	end
	local Data = {
		Version = 1,
		Library = somnia.Version,
		Values = Values,
		Interface = {
			Theme = Runtime.Theme.Name,
			Accent = Runtime.Theme.Accent and Util.ToHex(Runtime.Theme.Accent) or false,
			Colors = Runtime.Theme:ExportOverrides(),
			Opacity = Runtime.Settings.Opacity,
			Snap = { Enabled = Runtime.Settings.Snap, Grid = Runtime.Settings.GridSize, ShowGrid = Runtime.Settings.ShowGrid },
			Overlays = Overlays,
		},
	}
	return Services.HttpService:JSONEncode(Data)
end

function Config.Save(Self, Name)
	Name = Util.SafeName(Name)
	if Name == "" then
		return false, "Enter a profile name first."
	end
	local Success, Encoded = pcall(Self.Encode, Self)
	if not Success then
		return false, "Could not encode the profile."
	end
	if FileApi() and Self:Ensure() then
		local Written = pcall(writefile, Self:Path(Name), Encoded)
		if not Written then
			return false, "Could not write the profile file."
		end
	else
		Self.Memory.Files[Name] = Encoded
	end
	return true, Name
end

function Config.Read(Self, Name)
	if FileApi() then
		local Path = Self:Path(Name)
		local Exists = pcall(function()
			assert(isfile(Path))
		end)
		if not Exists then
			return nil
		end
		local Success, Content = pcall(readfile, Path)
		return Success and Content or nil
	end
	return Self.Memory.Files[Name]
end

function Config.Load(Self, Name)
	Name = Util.SafeName(Name)
	if Name == "" then
		return false, "Select a profile first."
	end
	local Content = Self:Read(Name)
	if not Content then
		return false, "Profile '" .. Name .. "' does not exist."
	end
	local Success, Data = pcall(Services.HttpService.JSONDecode, Services.HttpService, Content)
	if not Success or typeof(Data) ~= "table" or typeof(Data.Values) ~= "table" then
		return false, "Profile '" .. Name .. "' is unreadable."
	end
	local Runtime = Self.Runtime
	local Interface = Data.Interface
	if typeof(Interface) == "table" then
		if typeof(Interface.Theme) == "string" and ThemeLibrary[Interface.Theme] then
			Runtime.Theme.Name = Interface.Theme
		end
		if typeof(Interface.Accent) == "string" then
			Runtime.Theme.Accent = Util.FromHex(Interface.Accent)
		elseif Interface.Accent == false then
			Runtime.Theme.Accent = nil
		end
		Runtime.Theme:ImportOverrides(Interface.Colors)
		Runtime.Theme:Compute()
		Runtime.Theme:Apply()
		if typeof(Interface.Opacity) == "number" then
			Runtime:SetWindowOpacity(Interface.Opacity)
		end
		if typeof(Interface.Snap) == "table" then
			Runtime.Settings.ShowGrid = Interface.Snap.ShowGrid ~= false
			Runtime:SetOverlaySnap(Interface.Snap.Enabled == true, Interface.Snap.Grid)
		end
		if typeof(Interface.Overlays) == "table" then
			for Index = 1, #Runtime.Overlays do
				local Item = Runtime.Overlays[Index]
				if Interface.Overlays[Item.Key] then
					Item:Import(Interface.Overlays[Item.Key])
				end
			end
		end
	end
	for Flag, Value in next, Data.Values do
		local Widget = Runtime.Store.Widgets[Flag]
		if Widget and Widget.Set and Widget.Options.NoSave ~= true and Widget.Options.IgnoreConfig ~= true then
			local Applied = pcall(Widget.Set, Widget, Value)
			if not Applied then
				warn("[somnia] could not apply '" .. tostring(Flag) .. "' from profile")
			end
		elseif not Widget then
			Runtime.Store.Memory[Flag] = Value
		end
	end
	Runtime.ArrayList:Schedule()
	return true, Name
end

function Config.List(Self)
	local Names = {}
	if FileApi() then
		if Self:Ensure() then
			local Success, Files = pcall(listfiles, Self.Folder .. "/configs")
			if Success and typeof(Files) == "table" then
				for Index = 1, #Files do
					local Name = string.match(tostring(Files[Index]), "([^/\\]+)%.json$")
					if Name then
						Names[#Names + 1] = Name
					end
				end
			end
		end
	else
		for Name in next, Self.Memory.Files do
			Names[#Names + 1] = Name
		end
	end
	table.sort(Names)
	return Names
end

function Config.Delete(Self, Name)
	Name = Util.SafeName(Name)
	if Name == "" then
		return false, "Select a profile first."
	end
	if FileApi() then
		if typeof(delfile) ~= "function" then
			return false, "This environment cannot delete files."
		end
		local Success = pcall(delfile, Self:Path(Name))
		if not Success then
			return false, "Profile '" .. Name .. "' could not be deleted."
		end
	else
		if not Self.Memory.Files[Name] then
			return false, "Profile '" .. Name .. "' does not exist."
		end
		Self.Memory.Files[Name] = nil
	end
	if Self:GetAutoload() == Name then
		Self:SetAutoload(nil)
	end
	return true, Name
end

function Config.SetAutoload(Self, Name)
	Name = Name and Util.SafeName(Name) or nil
	if Name == "" then
		Name = nil
	end
	if FileApi() and Self:Ensure() then
		local Path = Self.Folder .. "/autoload.txt"
		if Name then
			pcall(writefile, Path, Name)
		elseif typeof(delfile) == "function" then
			pcall(delfile, Path)
		else
			pcall(writefile, Path, "")
		end
	else
		Self.Memory.Autoload = Name
	end
	return true, Name
end

function Config.GetAutoload(Self)
	if FileApi() then
		local Path = Self.Folder .. "/autoload.txt"
		local Success, Content = pcall(function()
			if isfile(Path) then
				return readfile(Path)
			end
			return nil
		end)
		if Success and typeof(Content) == "string" and Content ~= "" then
			return Content
		end
		return nil
	end
	return Self.Memory.Autoload
end

function Config.LoadAutoload(Self)
	local Name = Self:GetAutoload()
	if not Name then
		return false, "No autoload profile is set."
	end
	return Self:Load(Name)
end

local RuntimeMethods = {}
RuntimeMethods.__index = RuntimeMethods

function RuntimeMethods.ContentScale(Self)
	local Window = Self.Window
	if Window and Window.Holder and Window.Size.X > 0 then
		local Width = Window.Holder.AbsoluteSize.X
		if Width > 0 then
			return Width / Window.Size.X
		end
	end
	return math.max(Self.Scale or 1, 0.01)
end

function RuntimeMethods.Obstructed(Self, Point, Object)
	if not Point then
		return false
	end
	if Self.Popups and Self.Popups:Covers(Point, Object) then
		return true
	end
	local Window = Self.Window
	if Window and Window.Visible and Object and Window.Holder.Parent and not Object:IsDescendantOf(Window.Holder) and Util.Inside(Window.Holder, Point) then
		return true
	end
	return false
end

function RuntimeMethods.EditingOverlays(Self)
	return Self.Settings.OverlayDrag and Self.Window ~= nil and Self.Window.Visible and not Self.Unloaded
end

function RuntimeMethods.RefreshOverlays(Self)
	local Editing = Self:EditingOverlays()
	for Index = 1, #Self.Overlays do
		Self.Overlays[Index]:SetEditing(Editing)
	end
	if Self.ArrayList then
		Self.ArrayList:Schedule()
	end
	if Self.Hotkeys then
		Self.Hotkeys:Schedule()
	end
end

function RuntimeMethods.SaveSession(Self)
	if Self.Unloaded or not Self.Window then
		return
	end
	local Session = Self.Session
	local Screen = Self.Gui.AbsoluteSize
	local Window = Self.Window
	if Screen.X > 0 and Screen.Y > 0 then
		Session.Window = {
			X = Window.Position.X / Screen.X,
			Y = Window.Position.Y / Screen.Y,
			Width = Window.Size.X,
			Height = Window.Size.Y,
		}
	end
	local Overlays = {}
	for Index = 1, #Self.Overlays do
		local Item = Self.Overlays[Index]
		Overlays[Item.Key] = Item:Export()
	end
	Session.Overlays = Overlays
	Session.Scale = Self.UserScale
	Session.Snap = { Enabled = Self.Settings.Snap, Grid = Self.Settings.GridSize, ShowGrid = Self.Settings.ShowGrid }
end

function RuntimeMethods.UpdateScale(Self)
	local Window = Self.Window
	local Screen = Self.Gui.AbsoluteSize
	if not Self.Resizing then
		local Fit = 1
		if Screen.X > 0 and Screen.Y > 0 then
			Fit = math.min(1, (Screen.X - 24) / Window.Size.X, (Screen.Y - 24) / Window.Size.Y)
		end
		Self.FitScale = Util.Clamp(Fit, 0.45, 1)
	end
	Self.Scale = Self.FitScale * Self.UserScale
	Animate(Window.Scaler, 0, { Scale = Self.Scale })
	Window:SetPosition(Window.Position.X, Window.Position.Y)
	Self.Popups:Place()
end

function RuntimeMethods.GetTab(Self, Reference)
	local Kind = typeof(Reference)
	if Kind == "table" and Reference.IsTab then
		return Util.Find(Self.Tabs, Reference) and Reference or nil
	elseif Kind == "number" then
		return Self.Tabs[math.floor(Reference)]
	elseif Kind == "string" then
		for Index = 1, #Self.Tabs do
			if Self.Tabs[Index].Name == Reference then
				return Self.Tabs[Index]
			end
		end
	end
	return nil
end

function RuntimeMethods.AddTab(Self, Name, Options)
	if typeof(Name) == "table" then
		Options = Name
		Name = Options.Name
	end
	Options = Util.Options(Options)
	Name = tostring(Name or ("Tab " .. (#Self.Tabs + 1)))
	local Theme = Self.Theme
	local Window = Self.Window
	local Page = Create("ScrollingFrame", {
		Name = "Tab",
		Size = UDim2.fromScale(1, 1),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		CanvasSize = UDim2.new(),
		Visible = false,
		Parent = Window.Body,
	})
	Theme:Bind(Page, { ScrollBarImageColor3 = "LineStrong" })
	local Holder = Create("Frame", {
		Name = "Columns",
		Position = UDim2.fromOffset(Metrics.Padding, Metrics.PageTop),
		Size = UDim2.new(0, Window.ContentWidth, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = Page,
	})
	local ColumnLayout = Layout({ FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, Metrics.Gutter) })
	ColumnLayout.Parent = Holder
	local Left = Create("Frame", {
		Name = "Left",
		Size = UDim2.new(0, Window.ColumnWidth, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = Holder,
	}, { Layout({ Padding = UDim.new(0, Metrics.SectionGap) }) })
	local Right = Create("Frame", {
		Name = "Right",
		Size = UDim2.new(0, Window.ColumnWidth, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = Holder,
	}, { Layout({ Padding = UDim.new(0, Metrics.SectionGap) }) })
	local Button = Create("TextButton", {
		Name = "Tab",
		Size = UDim2.fromOffset(60, Metrics.Header),
		Text = Name,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = Window.TabStrip,
	})
	Theme:Bind(Button, { TextColor3 = "TextDim" })
	local Tab = setmetatable({
		IsTab = true,
		Runtime = Self,
		Name = Name,
		Options = Options,
		Sections = {},
		Order = 0,
		Page = Page,
		Button = Button,
		ColumnLayout = ColumnLayout,
		Columns = { Left = Left, Right = Right, Holder = Holder },
	}, TabMethods)
	local Index = tonumber(Options.Index)
	if Index then
		table.insert(Self.Tabs, Util.Clamp(math.floor(Index), 1, #Self.Tabs + 1), Tab)
	else
		Self.Tabs[#Self.Tabs + 1] = Tab
	end
	Button.Activated:Connect(function()
		Self:SelectTab(Tab)
	end)
	Button.MouseEnter:Connect(function()
		if Self.ActiveTab ~= Tab then
			Theme:Set(Button, "TextColor3", "Text", Motion.Fast)
		end
	end)
	Button.MouseLeave:Connect(function()
		if Self.ActiveTab ~= Tab then
			Theme:Set(Button, "TextColor3", "TextDim", Motion.Fast)
		end
	end)
	Self.Maid:Give(Holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		Tab:UpdateCanvas()
	end))
	Tab:Layout(Window.ContentWidth, Window.ColumnWidth, Window.Compact)
	Window:LayoutTabs()
	if not Self.ActiveTab then
		Self:SelectTab(Tab, true)
	end
	Window:SetStatus()
	return Tab
end

RuntimeMethods.Tab = RuntimeMethods.AddTab

function RuntimeMethods.RemoveTab(Self, Reference)
	local Tab = Self:GetTab(Reference)
	if Tab then
		Tab:Remove()
		return true
	end
	return false
end

function RuntimeMethods.SelectTab(Self, Reference, Instant)
	local Tab = Self:GetTab(Reference)
	if not Tab or Self.ActiveTab == Tab then
		return Tab
	end
	local Theme = Self.Theme
	local Previous = Self.ActiveTab
	Self.ActiveTab = Tab
	Self.Popups:Close("Tab")
	for Index = 1, #Self.Tabs do
		local Item = Self.Tabs[Index]
		Item.Page.Visible = Item == Tab
		Theme:Set(Item.Button, "TextColor3", Item == Tab and "Text" or "TextDim", Motion.Fast)
	end
	if Previous and not Instant and not Previous.Removed then
		local Direction = (Util.Find(Self.Tabs, Tab) or 0) > (Util.Find(Self.Tabs, Previous) or 0) and 1 or -1
		Tab.Columns.Holder.Position = UDim2.fromOffset(Metrics.Padding + Direction * 16, Metrics.PageTop)
		Animate(Tab.Columns.Holder, Motion.Slow, { Position = UDim2.fromOffset(Metrics.Padding, Metrics.PageTop) })
	else
		Animate(Tab.Columns.Holder, 0, { Position = UDim2.fromOffset(Metrics.Padding, Metrics.PageTop) })
	end
	Tab:UpdateCanvas()
	Self.Window:PlaceIndicator(not Instant)
	Self.Window:SetStatus()
	Util.Spawn(Self.Options.OnTabChanged, Tab.Name)
	return Tab
end

function RuntimeMethods.ShowTip(Self, Widget)
	Self.HoveredWidget = Widget
	local Badge = Widget.BadgeSpec
	if Self.Settings.Tips and (Widget.Tip or Badge) and Self.Window then
		local Tip = Widget.Tip
		if Badge then
			Tip = Tip and (Badge.Label .. "  ·  " .. Tip) or Badge.Label
		end
		Self.Window:SetStatus(Widget.Name, Tip)
	end
end

function RuntimeMethods.HideTip(Self, Widget)
	if Self.HoveredWidget == Widget then
		Self.HoveredWidget = nil
		if Self.Window and not Self.Unloaded then
			Self.Window:SetStatus()
		end
	end
end

function RuntimeMethods.SetStatus(Self, Text)
	Self.StatusText = Text ~= nil and tostring(Text) or nil
	Self.Window:SetStatus()
end

function RuntimeMethods.SetVisible(Self, State)
	State = State ~= false
	if Self.Unloaded or Self.Window.Visible == State then
		return
	end
	Self.Popups:Close("Hidden")
	if not State then
		local Focused = Services.UserInputService:GetFocusedTextBox()
		if Focused and Focused:IsDescendantOf(Self.Gui) then
			Focused:ReleaseFocus()
		end
	end
	Self.Window:SetVisible(State)
	Self:RefreshOverlays()
	if State then
		Self.Ticker:Add("Footer", 0.5, function()
			Self.Window:UpdateHint()
		end)
	else
		Self.Ticker:Remove("Footer")
	end
	if Self.Launcher then
		Self.Launcher.Text = State and "Hide" or tostring(Self.Options.Title or "somnia")
	end
	Util.Spawn(Self.Options.OnVisibilityChanged, State)
end

function RuntimeMethods.IsVisible(Self)
	return Self.Window.Visible
end

function RuntimeMethods.Toggle(Self)
	Self:SetVisible(not Self.Window.Visible)
end

function RuntimeMethods.OpenColorPicker(Self, Widget, Slot, Anchor)
	if Self.Unloaded then
		return
	end
	if not Self.ColorPicker then
		Self.ColorPicker = BuildColorPopover(Self)
	end
	Self.ColorPicker.Open(Widget, Slot or 1, Anchor or Widget.Swatches[Slot or 1])
end

function RuntimeMethods.Notify(Self, Options)
	return Self.Toasts:Push(Options)
end

local DialogStyles = {
	Default = { "Field", "Text" },
	Primary = { "Accent", "AccentText" },
	Danger = { "Negative", "Background" },
}

function RuntimeMethods.Dialog(Self, Options)
	Options = Util.Options(Options)
	local Handle = { Closed = false }
	function Handle.Close()
		Handle.Closed = true
	end
	function Handle.SetTitle()
		return Handle
	end
	function Handle.SetText()
		return Handle
	end
	if Self.Unloaded then
		Handle.Closed = true
		return Handle
	end
	if Self.ActiveDialog then
		local Queued = { Options = Options, Handle = Handle }
		Self.DialogQueue[#Self.DialogQueue + 1] = Queued
		function Handle.Close()
			local Index = Util.Find(Self.DialogQueue, Queued)
			if Index then
				table.remove(Self.DialogQueue, Index)
			end
			Handle.Closed = true
		end
		return Handle
	end
	Self:ShowDialog(Options, Handle)
	return Handle
end

function RuntimeMethods.ShowDialog(Self, Options, Handle)
	local Theme = Self.Theme
	Self:SetVisible(true)
	Self.Popups:Close("Dialog")
	local Backdrop = Create("TextButton", {
		Name = "Dialog",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.3,
		Parent = Self.Window.DialogLayer,
	})
	local Panel = Create("Frame", {
		Name = "Panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(tonumber(Options.Width) or 340, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		Parent = Backdrop,
	}, { Corner(Metrics.Corner), Padding(18, 18, 16, 18), Layout({ Padding = UDim.new(0, 8) }) })
	local Scaler = Create("UIScale", { Scale = 0.96, Parent = Panel })
	local Border = Outline()
	Border.Parent = Panel
	local Title = Create("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = tostring(Options.Title or "Confirm"),
		FontFace = Typography.Bold.Face,
		TextSize = 15,
		TextWrapped = true,
		LayoutOrder = 1,
		Parent = Panel,
	})
	local BodyText = tostring(Options.Text or Options.Description or Options.Content or "")
	local Body = Create("TextLabel", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = BodyText,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.1,
		Visible = BodyText ~= "",
		LayoutOrder = 2,
		Parent = Panel,
	})
	Create("Frame", { Size = UDim2.new(1, 0, 0, 4), LayoutOrder = 3, Parent = Panel })
	local ButtonRow = Create("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, 28),
		LayoutOrder = 4,
		Parent = Panel,
	}, {
		Layout({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 8),
		}),
	})
	Theme:Bind(Backdrop, { BackgroundColor3 = "Background" })
	Theme:Bind(Panel, { BackgroundColor3 = "Panel" })
	Theme:Bind(Border, { Color = "LineStrong" })
	Theme:Bind(Title, { TextColor3 = "Text" })
	Theme:Bind(Body, { TextColor3 = "TextDim" })

	local Buttons = typeof(Options.Buttons) == "table" and #Options.Buttons > 0 and Options.Buttons or { { Text = "Close", Style = "Primary" } }
	local PrimaryIndex = #Buttons
	local CancelIndex
	for Index = 1, #Buttons do
		local Entry = Buttons[Index]
		if Entry.Style == "Primary" or Entry.Style == "Danger" or Entry.Primary then
			PrimaryIndex = Index
		end
		if not CancelIndex and (Entry.Role == "Cancel" or Entry.Text == "Cancel" or Entry.Name == "Cancel") then
			CancelIndex = Index
		end
	end

	local KeyConnection
	local Closing = false
	local function Close(Pressed)
		if Closing then
			return
		end
		Closing = true
		Handle.Closed = true
		if KeyConnection then
			KeyConnection:Disconnect()
		end
		if Self.ActiveDialog == Handle then
			Self.ActiveDialog = nil
		end
		Fader.Apply(Fader.Capture(Backdrop), true, Motion.Fast)
		Animate(Scaler, Motion.Fast, { Scale = 0.96 }, Enum.EasingStyle.Quad)
		task.delay(Motion.Fast * Motion.Scale + 0.04, function()
			Theme:Unbind(Backdrop)
			Backdrop:Destroy()
		end)
		if Pressed then
			Util.Spawn(Pressed.Callback)
		else
			Util.Spawn(Options.OnDismiss)
		end
		task.defer(function()
			if Self.Unloaded or Self.ActiveDialog then
				return
			end
			local Next = table.remove(Self.DialogQueue, 1)
			if Next and not Next.Handle.Closed then
				Self:ShowDialog(Next.Options, Next.Handle)
			end
		end)
	end

	for Index = 1, #Buttons do
		local Entry = Buttons[Index]
		local Text = tostring(Entry.Text or Entry.Name or "Button")
		local Style = DialogStyles[Entry.Style] and Entry.Style or (Entry.Primary and "Primary" or "Default")
		local Button = Create("TextButton", {
			Name = "Button",
			Size = UDim2.fromOffset(math.floor(Util.Measure(Text, 13, Typography.Medium.Enum)) + 30, 28),
			BackgroundTransparency = 0,
			Text = Text,
			FontFace = Typography.Medium.Face,
			TextSize = 13,
			LayoutOrder = Index,
			Parent = ButtonRow,
		}, { Corner(Metrics.Radius) })
		Theme:Bind(Button, { BackgroundColor3 = DialogStyles[Style][1], TextColor3 = DialogStyles[Style][2] })
		Button.MouseEnter:Connect(function()
			if Style == "Default" then
				Theme:Set(Button, "BackgroundColor3", "FieldHover", Motion.Fast)
			else
				Animate(Button, Motion.Fast, { BackgroundTransparency = 0.12 }, Enum.EasingStyle.Quad)
			end
		end)
		Button.MouseLeave:Connect(function()
			if Style == "Default" then
				Theme:Set(Button, "BackgroundColor3", "Field", Motion.Fast)
			else
				Animate(Button, Motion.Fast, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quad)
			end
		end)
		Button.Activated:Connect(function()
			Close(Entry)
		end)
	end

	Backdrop.Activated:Connect(function()
		if Options.Dismissible == true then
			Close(nil)
		end
	end)

	KeyConnection = Self.Input.KeyDown:Connect(function(KeyCode, Typing)
		if Typing then
			return
		end
		if KeyCode == Enum.KeyCode.Return or KeyCode == Enum.KeyCode.KeypadEnter then
			Close(Buttons[PrimaryIndex])
		elseif KeyCode == Enum.KeyCode.Escape then
			if CancelIndex then
				Close(Buttons[CancelIndex])
			elseif Options.Dismissible ~= false then
				Close(nil)
			end
		end
	end)

	function Handle.Close()
		Close(nil)
	end

	function Handle.SetTitle(Caller, Text)
		Title.Text = tostring(Text)
		return Handle
	end

	function Handle.SetText(Caller, Text)
		Body.Text = tostring(Text)
		Body.Visible = Body.Text ~= ""
		return Handle
	end

	Self.ActiveDialog = Handle
	local Records = Fader.Capture(Backdrop)
	Fader.Apply(Records, true, 0)
	Fader.Apply(Records, false, Motion.Base)
	Animate(Scaler, Motion.Base, { Scale = 1 })
end

function RuntimeMethods.Confirm(Self, Options)
	Options = Util.Options(Options)
	if not coroutine.isyieldable() then
		warn("[somnia] Confirm must be called from a yieldable thread")
		return false
	end
	local Thread = coroutine.running()
	local Done = false
	local Cleanup
	local function Resume(Value)
		if Done then
			return
		end
		Done = true
		Self.Maid:Drop(Cleanup)
		task.spawn(Thread, Value)
	end
	Cleanup = function()
		Resume(false)
	end
	Self.Maid:Give(Cleanup)
	Self:Dialog({
		Title = Options.Title or "Are you sure?",
		Text = Options.Text or Options.Description,
		Width = Options.Width,
		Buttons = {
			{ Text = Options.CancelText or "Cancel", Role = "Cancel", Callback = function()
				Resume(false)
			end },
			{ Text = Options.ConfirmText or "Confirm", Style = Options.Danger and "Danger" or "Primary", Callback = function()
				Resume(true)
			end },
		},
		OnDismiss = function()
			Resume(false)
		end,
	})
	return coroutine.yield()
end

function RuntimeMethods.Reveal(Self, Scroller, Object)
	if not Scroller or not Object or not Object.Parent then
		return
	end
	local Scale = Self:ContentScale()
	local Current = Scroller.CanvasPosition.Y
	local Top = Current + (Object.AbsolutePosition.Y - Scroller.AbsolutePosition.Y) / Scale
	local Height = Object.AbsoluteSize.Y / Scale
	local View = Scroller.AbsoluteSize.Y / Scale
	local Target = Current
	if Height > View - 24 then
		Target = Top - 12
	elseif Top < Current + 12 then
		Target = Top - 24
	elseif Top + Height > Current + View - 12 then
		Target = Top + Height - View + 24
	end
	local Limit = math.max(0, Scroller.AbsoluteCanvasSize.Y / Scale - View)
	Target = Util.Clamp(Target, 0, Limit)
	if math.abs(Target - Current) > 1 then
		Animate(Scroller, Motion.Slow, { CanvasPosition = Vector2.new(Scroller.CanvasPosition.X, Target) })
	end
end

function RuntimeMethods.Navigate(Self, Target)
	if typeof(Target) == "string" then
		Target = Self.Store:Resolve(Target) or Self:GetTab(Target)
	end
	if typeof(Target) ~= "table" then
		return false
	end
	local Tab, Section, Widget
	if Target.IsWidget then
		Widget = Target
		Section = Target.Section
		Tab = Target.Tab
	elseif Target.IsSection then
		Section = Target
		Tab = Target.Tab
	elseif Target.IsTab then
		Tab = Target
	end
	if not Tab or Tab.Removed or (Widget and Widget.Removed) then
		return false
	end
	Self:SetVisible(true)
	Self:SelectTab(Tab)
	if Widget then
		Section:SelectPage(Widget.Page)
	end
	Self.NavigateToken = (Self.NavigateToken or 0) + 1
	local Token = Self.NavigateToken
	task.delay(0.06, function()
		if Self.Unloaded or Self.NavigateToken ~= Token or Tab.Removed then
			return
		end
		Tab:UpdateCanvas()
		if Section and not Section.Removed then
			Section:UpdateScroll()
		end
		if Widget and Section.Scroll then
			Self:Reveal(Section.Scroll, Widget.Root)
		end
		local Focus
		if Widget then
			Focus = Section.Scroll and Section.Frame or Widget.Root
		elseif Section then
			Focus = Section.Frame
		end
		if Focus then
			Self:Reveal(Tab.Page, Focus)
		end
		if Widget then
			Widget:Highlight()
		elseif Section and not Section.Removed then
			Self.Theme:Set(Section.Title, "TextColor3", "Accent", Motion.Fast)
			task.delay(0.9, function()
				if not Section.Removed then
					Self.Theme:Set(Section.Title, "TextColor3", "TextFaint", Motion.Slow)
				end
			end)
		end
	end)
	return true
end

function RuntimeMethods.Search(Self, Query)
	local Results = CollectSearch(Self, Query)
	local Plain = {}
	for Index = 1, #Results do
		local Result = Results[Index]
		Plain[Index] = { Name = Result.Name, Kind = Result.Kind, Path = Result.Path, Target = Result.Target, Score = Result.Score, Badge = Result.Badge and Result.Badge.Label or nil }
	end
	return Plain
end

function RuntimeMethods.GetWidget(Self, ...)
	return Self.Store:Resolve(...)
end

function RuntimeMethods.GetValue(Self, ...)
	local Widget = Self.Store:Resolve(...)
	if Widget then
		return Widget:Get()
	end
	local First = ...
	if First ~= nil and select("#", ...) == 1 then
		return Self.Store.Memory[tostring(First)]
	end
	return nil
end

function RuntimeMethods.SetValue(Self, Flag, Value, Silent)
	local Widget = Self.Store:Resolve(Flag)
	if Widget and Widget.Set then
		Widget:Set(Value, Silent == true)
		return true
	end
	if Flag ~= nil then
		Self.Store.Memory[tostring(Flag)] = Value
	end
	return false
end

function RuntimeMethods.ResetValue(Self, Flag)
	local Widget = Self.Store:Resolve(Flag)
	if Widget then
		Widget:Reset()
		return true
	end
	return false
end

function RuntimeMethods.OnChanged(Self, Flag, Handler)
	local Widget = Self.Store:Resolve(Flag)
	if Widget then
		return Widget:OnChanged(Handler)
	end
	return nil
end

function RuntimeMethods.SetTheme(Self, Name)
	return Self.Theme:SetTheme(tostring(Name))
end

function RuntimeMethods.GetTheme(Self)
	return Self.Theme.Name
end

local function ThemesFor(Mode)
	local List = {}
	for Index = 1, #ThemeOrder do
		local Name = ThemeOrder[Index]
		local Definition = ThemeLibrary[Name]
		if Definition and (Mode == nil or Definition.Mode == Mode) then
			List[#List + 1] = Name
		end
	end
	return List
end

function RuntimeMethods.GetThemes(Self, Mode)
	if Mode == "Dark" or Mode == "Light" then
		return ThemesFor(Mode)
	end
	return ThemesFor(nil)
end

function RuntimeMethods.GetThemeMode(Self, Name)
	local Definition = ThemeLibrary[tostring(Name or Self.Theme.Name)]
	return Definition and Definition.Mode or nil
end

function RuntimeMethods.SetThemeColor(Self, Token, Color)
	if Color ~= nil and typeof(Color) ~= "Color3" then
		Color = Util.ParseColor(Color)
	end
	return Self.Theme:SetOverride(tostring(Token), Color)
end

function RuntimeMethods.GetThemeColor(Self, Token)
	Token = tostring(Token)
	local Overridden = Self.Theme.Overrides[Token] ~= nil or (Token == "Accent" and Self.Theme.Accent ~= nil)
	return Self.Theme.Tokens[Token], Overridden
end

function RuntimeMethods.ResetThemeColors(Self, IncludeAccent)
	Self.Theme.Overrides = {}
	if IncludeAccent ~= false then
		Self.Theme.Accent = nil
	end
	Self.Theme:Compute()
	Self.Theme:Apply()
end

function RuntimeMethods.GetThemeTokens(Self)
	return Util.Shallow(Self.Theme.Tokens)
end

function RuntimeMethods.SetWindowOpacity(Self, Value)
	Value = Util.Clamp(tonumber(Value) or 1, 0.5, 1)
	Self.Settings.Opacity = Value
	if Self.Window then
		Self.Window.Surface.BackgroundTransparency = 1 - Value
	end
	return Value
end

function RuntimeMethods.GetWindowOpacity(Self)
	return Self.Settings.Opacity
end

function RuntimeMethods.SetOverlaySnap(Self, Enabled, GridSize)
	if Enabled ~= nil then
		Self.Settings.Snap = Enabled == true
	end
	local Grid = tonumber(GridSize)
	if Grid then
		Self.Settings.GridSize = math.floor(Util.Clamp(Grid, 4, 128))
		Self.SnapGridKey = nil
	end
	Self:SaveSession()
	return Self.Settings.Snap, Self.Settings.GridSize
end

function RuntimeMethods.GetOverlaySnap(Self)
	return Self.Settings.Snap, Self.Settings.GridSize, Self.Settings.ShowGrid
end

function RuntimeMethods.SetSnapGridVisible(Self, State)
	Self.Settings.ShowGrid = State ~= false
	Self:SaveSession()
end

function RuntimeMethods.ShowSnapGrid(Self, State)
	local Layer = Self.Layers and Self.Layers.Overlays
	if not Layer then
		return
	end
	if not State then
		if Self.SnapGrid then
			Self.SnapGrid.Visible = false
		end
		return
	end
	local Screen = Layer.AbsoluteSize
	local Grid = Self.Settings.GridSize
	local Key = tostring(Grid) .. ":" .. tostring(math.floor(Screen.X)) .. "x" .. tostring(math.floor(Screen.Y))
	if not Self.SnapGrid then
		Self.SnapGrid = Create("Frame", {
			Name = "SnapGrid",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
			Visible = false,
			Parent = Layer,
		})
	end
	if Self.SnapGridKey ~= Key then
		Self.SnapGridKey = Key
		local Old = Self.SnapGrid:GetChildren()
		for Index = 1, #Old do
			Self.Theme:Unbind(Old[Index])
			Old[Index]:Destroy()
		end
		local Step = Grid * math.max(1, math.ceil(32 / Grid))
		local X = Step
		while X < Screen.X do
			local Line = Create("Frame", {
				Position = UDim2.fromOffset(X, 0),
				Size = UDim2.new(0, 1, 1, 0),
				BackgroundTransparency = 0.82,
				ZIndex = 0,
				Parent = Self.SnapGrid,
			})
			Self.Theme:Bind(Line, { BackgroundColor3 = "TextFaint" })
			X = X + Step
		end
		local Y = Step
		while Y < Screen.Y do
			local Line = Create("Frame", {
				Position = UDim2.fromOffset(0, Y),
				Size = UDim2.new(1, 0, 0, 1),
				BackgroundTransparency = 0.82,
				ZIndex = 0,
				Parent = Self.SnapGrid,
			})
			Self.Theme:Bind(Line, { BackgroundColor3 = "TextFaint" })
			Y = Y + Step
		end
	end
	Self.SnapGrid.Visible = true
end

function RuntimeMethods.ShowSnapGuides(Self, X, Y)
	local Layer = Self.Layers and Self.Layers.Overlays
	if not Layer then
		return
	end
	if not Self.SnapGuides then
		if X == nil and Y == nil then
			return
		end
		local Vertical = Create("Frame", {
			Name = "GuideX",
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundTransparency = 0.3,
			ZIndex = 0,
			Visible = false,
			Parent = Layer,
		})
		local Horizontal = Create("Frame", {
			Name = "GuideY",
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundTransparency = 0.3,
			ZIndex = 0,
			Visible = false,
			Parent = Layer,
		})
		Self.Theme:Bind(Vertical, { BackgroundColor3 = "Accent" })
		Self.Theme:Bind(Horizontal, { BackgroundColor3 = "Accent" })
		Self.SnapGuides = { X = Vertical, Y = Horizontal }
	end
	local Guides = Self.SnapGuides
	Guides.X.Visible = X ~= nil
	Guides.Y.Visible = Y ~= nil
	if X then
		Guides.X.Position = UDim2.fromOffset(math.floor(X + 0.5), 0)
	end
	if Y then
		Guides.Y.Position = UDim2.fromOffset(0, math.floor(Y + 0.5))
	end
end

function RuntimeMethods.OnThemeChanged(Self, Handler)
	if typeof(Handler) ~= "function" then
		return nil
	end
	return Self.Theme.Changed:Connect(function()
		Handler(Self.Theme.Name, Self.Theme.Mode)
	end)
end

function RuntimeMethods.OnOverlayMoved(Self, Handler)
	if typeof(Handler) ~= "function" then
		return nil
	end
	return Self.OverlayMoved:Connect(Handler)
end

function RuntimeMethods.ResetOverlayPositions(Self)
	for Index = 1, #Self.Overlays do
		Self.Overlays[Index]:Reset()
	end
	Self:SaveSession()
end

function RuntimeMethods.RegisterTheme(Self, Name, Definition)
	Name = tostring(Name or "")
	if Name == "" or typeof(Definition) ~= "table" then
		return false
	end
	local Colors = typeof(Definition.Colors) == "table" and Definition.Colors or Definition
	local Clean = {}
	for Key, Value in next, Colors do
		if typeof(Value) == "Color3" then
			Clean[Key] = Value
		end
	end
	ThemeLibrary[Name] = { Mode = Definition.Mode == "Light" and "Light" or "Dark", Colors = Clean }
	if not Util.Find(ThemeOrder, Name) then
		ThemeOrder[#ThemeOrder + 1] = Name
	end
	return true
end

function RuntimeMethods.SetAccent(Self, Color)
	if Color ~= nil and typeof(Color) ~= "Color3" then
		Color = Util.ParseColor(Color)
	end
	Self.Theme:SetAccent(Color)
end

function RuntimeMethods.GetAccent(Self)
	return Self.Theme.Tokens.Accent, Self.Theme.Accent ~= nil
end

function RuntimeMethods.SetMode(Self, Mode)
	Mode = Mode == "Light" and "Light" or "Dark"
	return Self.Theme:SetTheme(Self.Theme.LastByMode[Mode])
end

function RuntimeMethods.GetMode(Self)
	return Self.Theme.Mode
end

function RuntimeMethods.SetScale(Self, Value)
	Self.UserScale = Util.Clamp(tonumber(Value) or 1, 0.5, 2)
	Self:UpdateScale()
	Self:SaveSession()
end

function RuntimeMethods.GetScale(Self)
	return Self.UserScale, Self.Scale
end

function RuntimeMethods.SetToggleKey(Self, Key)
	local Normalized = Keys.Normalize(Key)
	if not Normalized then
		return false
	end
	Self.MenuBinding:SetKey(Normalized)
	Self.Window:UpdateHint()
	return true
end

function RuntimeMethods.GetToggleKey(Self)
	return Self.MenuBinding.Key
end

function RuntimeMethods.SetTitle(Self, Text)
	Self.Window.Title.Text = tostring(Text or "")
	Self.Window:LayoutHeader()
end

function RuntimeMethods.SetSubtitle(Self, Text)
	Self.Window.Subtitle.Text = tostring(Text or "")
	Self.Window:LayoutHeader()
end

function RuntimeMethods.SetSize(Self, Width, Height)
	if typeof(Width) == "Vector2" then
		Width, Height = Width.X, Width.Y
	elseif typeof(Width) == "UDim2" then
		Width, Height = Width.X.Offset, Width.Y.Offset
	end
	Self.Window:Resize(Vector2.new(tonumber(Width) or Self.Window.Size.X, tonumber(Height) or Self.Window.Size.Y))
	Self:UpdateScale()
	Self:SaveSession()
end

function RuntimeMethods.GetSize(Self)
	return Self.Window.Size
end

function RuntimeMethods.Center(Self)
	Self.Window:Center()
	Self:SaveSession()
end

function RuntimeMethods.SetAnimations(Self, State)
	Motion.Scale = State == false and 0 or 1
end

function RuntimeMethods.GetAnimations(Self)
	return Motion.Scale > 0
end

function RuntimeMethods.SetNotifications(Self, State)
	Self.Settings.Notifications = State ~= false
end

function RuntimeMethods.GetNotifications(Self)
	return Self.Settings.Notifications
end

function RuntimeMethods.SetTips(Self, State)
	Self.Settings.Tips = State ~= false
	if not Self.Settings.Tips then
		Self.Window:SetStatus()
	end
end

function RuntimeMethods.SetOverlayDrag(Self, State)
	Self.Settings.OverlayDrag = State ~= false
	Self:RefreshOverlays()
end

function RuntimeMethods.GetOverlayDrag(Self)
	return Self.Settings.OverlayDrag
end

function RuntimeMethods.SaveConfig(Self, Name)
	return Self.Config:Save(Name)
end

function RuntimeMethods.LoadConfig(Self, Name)
	return Self.Config:Load(Name)
end

function RuntimeMethods.DeleteConfig(Self, Name)
	return Self.Config:Delete(Name)
end

function RuntimeMethods.ListConfigs(Self)
	return Self.Config:List()
end

function RuntimeMethods.SetAutoload(Self, Name)
	return Self.Config:SetAutoload(Name)
end

function RuntimeMethods.GetAutoload(Self)
	return Self.Config:GetAutoload()
end

function RuntimeMethods.LoadAutoload(Self)
	local Success, Message = Self.Config:LoadAutoload()
	if Success then
		Self:Notify({ Title = "Profile loaded", Text = "Autoloaded '" .. tostring(Message) .. "'.", Type = "Success", Duration = 3 })
	end
	return Success, Message
end

function RuntimeMethods.OnUnload(Self, Callback)
	if typeof(Callback) == "function" then
		Self.UnloadCallbacks[#Self.UnloadCallbacks + 1] = Callback
	end
end

function RuntimeMethods.Unload(Self)
	if Self.Unloaded or Self.Unloading then
		return
	end
	Self:SaveSession()
	Self.Unloading = true
	for Index = 1, #Self.UnloadCallbacks do
		Util.Call(Self.UnloadCallbacks[Index])
	end
	Self.Popups:Close("Unload")
	Self.Input:Release()
	local Tabs = Util.Copy(Self.Tabs)
	for Index = #Tabs, 1, -1 do
		pcall(Tabs[Index].Remove, Tabs[Index])
	end
	Self.Unloaded = true
	Self.Ticker:Destroy()
	Self.Input:Destroy()
	Self.Maid:Clean()
	Self.Theme.Bindings = {}
	Self.Theme.Changed:Destroy()
	pcall(Self.Gui.Destroy, Self.Gui)
	if Environment.somniaRuntime == Self then
		Environment.somniaRuntime = nil
	end
end

RuntimeMethods.Destroy = RuntimeMethods.Unload

function RuntimeMethods.AddSettingsTab(Self, Options)
	Options = Util.Options(Options)
	local Prefix = tostring(Options.Prefix or "somnia.")
	local Tab = Self:AddTab(Options.Name or "Settings")
	local Theme = Self.Theme
	local List = Self.ArrayList
	local Keybinds = Self.Hotkeys
	local Mark = Self.Watermark
	local Info = Self.InfoPanel
	local Strokes = Self.Keystrokes

	local AccentPresets = {
		{ "Lime", RGB(186, 230, 104) },
		{ "Azure", RGB(102, 172, 255) },
		{ "Coral", RGB(255, 122, 102) },
		{ "Violet", RGB(150, 128, 255) },
		{ "Amber", RGB(245, 190, 80) },
		{ "Mint", RGB(90, 220, 170) },
		{ "Rose", RGB(240, 110, 160) },
	}
	local AccentNames = { "Theme" }
	for Index = 1, #AccentPresets do
		AccentNames[#AccentNames + 1] = AccentPresets[Index][1]
	end
	AccentNames[#AccentNames + 1] = "Custom"
	local function PresetFor(Color)
		if not Color then
			return "Theme"
		end
		for Index = 1, #AccentPresets do
			local Preset = AccentPresets[Index][2]
			if math.abs(Preset.R - Color.R) < 0.004 and math.abs(Preset.G - Color.G) < 0.004 and math.abs(Preset.B - Color.B) < 0.004 then
				return AccentPresets[Index][1]
			end
		end
		return "Custom"
	end

	local Appearance = Tab:AddSection("Appearance", { Side = "Left", Pages = { "Theme", "Colors" } })
	local ThemePage = Appearance:Page("Theme")
	local ColorPage = Appearance:Page("Colors")
	local Syncing = false
	local PaletteCombo
	local ModeCombo = ThemePage:Combo({
		Name = "Mode",
		Flag = Prefix .. "ThemeMode",
		Options = { "Dark", "Light" },
		Default = Theme.Mode,
		Required = true,
		IgnoreConfig = true,
		Tip = "Switches between the dark and light palette families",
		Callback = function(Value)
			if Syncing then
				return
			end
			if Theme.Mode ~= Value then
				Self:SetMode(Value)
			end
		end,
	})
	PaletteCombo = ThemePage:Combo({
		Name = "Palette",
		Flag = Prefix .. "Theme",
		Options = Self:GetThemes(Theme.Mode),
		Default = Theme.Name,
		Required = true,
		IgnoreConfig = true,
		Tip = "Premade palettes; choosing one clears custom surface colours",
		Callback = function(Value)
			if not Syncing and Value and Value ~= Theme.Name then
				Self:SetTheme(Value)
			end
		end,
	})
	local AccentCombo = ThemePage:Combo({
		Name = "Accent",
		Flag = Prefix .. "AccentPreset",
		Options = AccentNames,
		Default = PresetFor(Theme.Accent),
		Required = true,
		IgnoreConfig = true,
		Tip = "Theme keeps the palette's own accent; Custom uses the colour below",
		Callback = function(Value)
			if Syncing or Value == "Custom" then
				return
			end
			if Value == "Theme" then
				Self:SetAccent(nil)
				return
			end
			for Index = 1, #AccentPresets do
				if AccentPresets[Index][1] == Value then
					Self:SetAccent(AccentPresets[Index][2])
				end
			end
		end,
	})
	local AccentPicker = ThemePage:ColorPicker({
		Name = "Accent colour",
		Flag = Prefix .. "Accent",
		Default = Theme.Tokens.Accent,
		NoAlpha = true,
		IgnoreConfig = true,
		Tip = "Pick any accent; the preset above switches to Custom",
		Callback = function(Color)
			if not Syncing then
				Self:SetAccent(Color)
			end
		end,
	})
	local SurfacePickers = {}
	local SurfaceNames = { { "Background", "Background" }, { "Panel", "Panels" }, { "Field", "Fields" }, { "Text", "Text" } }
	for Index = 1, #SurfaceNames do
		local Token, Label = SurfaceNames[Index][1], SurfaceNames[Index][2]
		SurfacePickers[Token] = ColorPage:ColorPicker({
			Name = Label,
			Flag = Prefix .. "Color" .. Token,
			Default = Theme.Tokens[Token],
			NoAlpha = true,
			IgnoreConfig = true,
			Tip = Token == "Background" and "Panels, fields, lines and dim text are re-derived from this" or nil,
			Callback = function(Color)
				if not Syncing then
					Self:SetThemeColor(Token, Color)
				end
			end,
		})
	end
	local OpacitySlider = ColorPage:SliderInt({
		Name = "Window opacity",
		Flag = Prefix .. "Opacity",
		Min = 70,
		Max = 100,
		Default = math.floor(Self.Settings.Opacity * 100 + 0.5),
		Suffix = "%",
		IgnoreConfig = true,
		Callback = function(Value)
			if not Syncing then
				Self:SetWindowOpacity(Value / 100)
			end
		end,
	})
	ColorPage:Button({
		Name = "Reset colours",
		Tip = "Back to the palette's own colours and accent",
		Callback = function()
			Self:ResetThemeColors(true)
		end,
	})
	local function SyncAppearance()
		Syncing = true
		ModeCombo:Set(Theme.Mode, true)
		local Names = Self:GetThemes(Theme.Mode)
		local Current = PaletteCombo:GetOptions()
		local Same = #Current == #Names
		if Same then
			for Index = 1, #Names do
				if Names[Index] ~= Current[Index] then
					Same = false
				end
			end
		end
		if not Same then
			PaletteCombo:SetOptions(Names)
		end
		PaletteCombo:Set(Theme.Name, true)
		AccentCombo:Set(PresetFor(Theme.Accent), true)
		AccentPicker:Set(Theme.Tokens.Accent, true)
		for Token, Picker in next, SurfacePickers do
			Picker:Set(Theme.Tokens[Token], true)
		end
		OpacitySlider:Set(math.floor(Self.Settings.Opacity * 100 + 0.5), true)
		Syncing = false
	end
	Self.Maid:Give(Theme.Changed:Connect(SyncAppearance))
	Self.SyncAppearance = SyncAppearance

	local Interface = Tab:AddSection("Interface", { Side = "Left" })
	local ScaleSlider
	ScaleSlider = Interface:SliderFloat({
		Name = "Scale",
		Flag = Prefix .. "Scale",
		Min = 0.6,
		Max = 1.4,
		Step = 0.05,
		Decimals = 2,
		Default = Self.UserScale,
		Suffix = "x",
		Tip = "Applied on release; the window also fits small screens automatically",
		Callback = function(Value)
			if ScaleSlider and not ScaleSlider.Dragging then
				Self:SetScale(Value)
			end
		end,
		OnRelease = function(Value)
			Self:SetScale(Value)
		end,
	})
	Interface:Keybind({
		Name = "Menu key",
		Flag = Prefix .. "MenuKey",
		Binding = Self.MenuBinding,
		Modes = { "Toggle" },
		ShowMode = false,
		Overlay = false,
		AllowUnbind = false,
		Tip = "Click to rebind, Esc cancels",
		OnBind = function()
			Self.Window:UpdateHint()
		end,
	})
	Interface:Toggle({
		Name = "Animations",
		Flag = Prefix .. "Animations",
		Default = Motion.Scale > 0,
		ArrayList = false,
		Callback = function(State)
			Self:SetAnimations(State)
		end,
	})
	Interface:Toggle({
		Name = "Notifications",
		Flag = Prefix .. "Notifications",
		Default = Self.Settings.Notifications,
		ArrayList = false,
		Callback = function(State)
			Self:SetNotifications(State)
		end,
	})
	Interface:Toggle({
		Name = "Status bar hints",
		Flag = Prefix .. "Tips",
		Default = Self.Settings.Tips,
		ArrayList = false,
		Tip = "Shows the hovered control's hint down here",
		Callback = function(State)
			Self:SetTips(State)
		end,
	})
	Interface:Buttons({
		{ Name = "Center window", Callback = function()
			Self:Center()
		end },
		{ Name = "Unload", Style = "Danger", Confirm = "Unload?", Callback = function()
			Self:Unload()
		end },
	})

	local Overlays = Tab:AddSection("Overlays", { Side = "Right", Pages = { "Modules", "Keybinds", "HUD", "Layout" } })
	local Modules = Overlays:Page("Modules")
	Modules:Toggle({
		Name = "Array list",
		Flag = Prefix .. "ArrayList",
		Default = List.Settings.Visible,
		ArrayList = false,
		Callback = function(State)
			List:SetVisible(State)
		end,
	})
	Modules:Combo({
		Name = "Sorting",
		Flag = Prefix .. "ArraySort",
		Options = ArraySorts,
		Default = List.Settings.Sort,
		Required = true,
		Callback = function(Value)
			List:SetSorting(Value)
		end,
	})
	Modules:Combo({
		Name = "Alignment",
		Flag = Prefix .. "ArrayAlign",
		Options = { "Auto", "Left", "Right" },
		Default = List.Settings.Alignment,
		Required = true,
		Tip = "Auto follows whichever screen edge the list is nearest",
		Callback = function(Value)
			List:SetAlignment(Value)
		end,
	})
	Modules:Toggle({
		Name = "Reverse order",
		Flag = Prefix .. "ArrayReverse",
		Default = List.Settings.Reverse,
		ArrayList = false,
		Callback = function(State)
			List:SetReverse(State)
		end,
	})
	Modules:Toggle({
		Name = "Key indicators",
		Flag = Prefix .. "ArrayKeys",
		Default = List.Settings.ShowKeys,
		ArrayList = false,
		Callback = function(State)
			List:SetShowKeys(State)
		end,
	})
	Modules:Toggle({
		Name = "Descriptions",
		Flag = Prefix .. "ArrayDescriptions",
		Default = List.Settings.ShowDescriptions,
		ArrayList = false,
		Callback = function(State)
			List:SetShowDescriptions(State)
		end,
	})
	Modules:Button({
		Name = "Reset position",
		Callback = function()
			List:ResetPosition()
		end,
	})

	local KeysPage = Overlays:Page("Keybinds")
	KeysPage:Toggle({
		Name = "Hotkey list",
		Flag = Prefix .. "Hotkeys",
		Default = Keybinds.Settings.Visible,
		ArrayList = false,
		Callback = function(State)
			Keybinds:SetVisible(State)
		end,
	})
	KeysPage:Toggle({
		Name = "Include inactive",
		Flag = Prefix .. "HotkeysInactive",
		Default = Keybinds.Settings.ShowInactive,
		ArrayList = false,
		Callback = function(State)
			Keybinds:SetShowInactive(State)
		end,
	})
	KeysPage:Button({
		Name = "Reset position",
		Callback = function()
			Keybinds:ResetPosition()
		end,
	})
	KeysPage:Toggle({
		Name = "Keystrokes",
		Flag = Prefix .. "Keystrokes",
		Default = Strokes:GetVisible(),
		ArrayList = false,
		Tip = "Shows WASD, mouse and space presses on screen",
		Callback = function(State)
			Strokes:SetVisible(State)
		end,
	})
	KeysPage:Combo({
		Name = "Shown keys",
		Flag = Prefix .. "KeystrokesFields",
		Multi = true,
		Options = Keystrokes.GetFieldOptions(),
		Default = Strokes:GetFields(),
		Callback = function(Selected)
			Strokes:SetFields(Selected)
		end,
	})
	KeysPage:Toggle({
		Name = "Clicks per second",
		Flag = Prefix .. "KeystrokesCPS",
		Default = Strokes:GetShowCPS(),
		ArrayList = false,
		Tip = "Shows CPS under the mouse buttons",
		Callback = function(State)
			Strokes:SetShowCPS(State)
		end,
	})
	KeysPage:Button({
		Name = "Reset keystrokes position",
		Callback = function()
			Strokes:ResetPosition()
		end,
	})
	KeysPage:Tip("Right-click any key chip to switch between toggle, hold, always and click.")

	local Hud = Overlays:Page("HUD")
	Hud:Toggle({
		Name = "Watermark",
		Flag = Prefix .. "Watermark",
		Default = Mark.Visible,
		ArrayList = false,
		Callback = function(State)
			Mark:SetVisible(State)
		end,
	})
	Hud:InputText({
		Name = "Label",
		Flag = Prefix .. "WatermarkText",
		Default = Mark.Text,
		MaxLength = 24,
		OnChanged = function(Text)
			Mark:SetText(Text)
		end,
		Callback = function(Text)
			Mark:SetText(Text)
		end,
	})
	Hud:Combo({
		Name = "Fields",
		Flag = Prefix .. "WatermarkFields",
		Multi = true,
		Options = Watermark.GetFieldOptions(),
		Default = Mark:GetFields(),
		Callback = function(Selected)
			Mark:SetFields(Selected)
		end,
	})
	Hud:Toggle({
		Name = "Info panel",
		Flag = Prefix .. "InfoPanel",
		Default = Info.Visible,
		ArrayList = false,
		Callback = function(State)
			Info:SetVisible(State)
		end,
	})
	Hud:Combo({
		Name = "Panel rows",
		Flag = Prefix .. "InfoFields",
		Multi = true,
		Options = InfoPanel.GetFieldOptions(),
		Default = Info:GetFields(),
		Callback = function(Selected)
			Info:SetFields(Selected)
		end,
	})
	Hud:Toggle({
		Name = "Track movement",
		Flag = Prefix .. "InfoMovement",
		Default = Info:GetMovement(),
		ArrayList = false,
		Tip = "Adds a movement block to the info panel",
		Callback = function(State)
			Info:SetMovement(State)
		end,
	})
	Hud:Combo({
		Name = "Movement rows",
		Flag = Prefix .. "InfoMovementFields",
		Multi = true,
		Options = InfoPanel.GetMovementOptions(),
		Default = Info:GetMovementFields(),
		Tip = "Speed is ground speed, Velocity is the full X, Y, Z vector",
		Callback = function(Selected)
			Info:SetMovementFields(Selected)
		end,
	})
	Hud:Buttons({
		{ Name = "Reset timer", Tip = "Restarts the watermark's elapsed clock", Callback = function()
			Mark:ResetTimer()
		end },
		{ Name = "Reset top speed", Tip = "Clears the info panel's top speed", Callback = function()
			Info:ResetPeak()
		end },
	})

	local Arrange = Overlays:Page("Layout")
	Arrange:Toggle({
		Name = "Draggable overlays",
		Flag = Prefix .. "OverlayDrag",
		Default = Self.Settings.OverlayDrag,
		ArrayList = false,
		Tip = "While the menu is open, drag any overlay to move it",
		Callback = function(State)
			Self:SetOverlayDrag(State)
		end,
	})
	Arrange:Toggle({
		Name = "Snap to grid",
		Flag = Prefix .. "Snap",
		Default = Self.Settings.Snap,
		ArrayList = false,
		Tip = "Edges are pulled gently toward grid lines and settle on release",
		Callback = function(State)
			Self:SetOverlaySnap(State)
		end,
	})
	Arrange:SliderInt({
		Name = "Grid size",
		Flag = Prefix .. "GridSize",
		Min = 4,
		Max = 64,
		Step = 4,
		Default = Self.Settings.GridSize,
		Suffix = " px",
		Callback = function(Value)
			Self:SetOverlaySnap(nil, Value)
		end,
	})
	Arrange:Toggle({
		Name = "Show grid while dragging",
		Flag = Prefix .. "ShowGrid",
		Default = Self.Settings.ShowGrid,
		ArrayList = false,
		Callback = function(State)
			Self:SetSnapGridVisible(State)
		end,
	})
	Arrange:Button({
		Name = "Reset all positions",
		Callback = function()
			Self:ResetOverlayPositions()
		end,
	})

	local Profiles = Tab:AddSection("Profiles", { Side = "Right" })
	local ProfileName = Profiles:InputText({
		Name = "Name",
		Placeholder = "profile name",
		MaxLength = 32,
		NoSave = true,
		Filter = function(Text)
			return (string.gsub(Text, "[^%w%-_ ]", ""))
		end,
	})
	local ProfileList = Profiles:Combo({
		Name = "Profile",
		Options = Self:ListConfigs(),
		NoSave = true,
		Placeholder = "none saved",
		Callback = function(Value)
			if Value then
				ProfileName:Set(Value, true)
			end
		end,
	})
	local Status = Profiles:Tip("")
	local function Describe()
		local Storage = Config.UsesFiles() and ("Saved to " .. Self.Config.Folder .. "/configs") or "No file access here, profiles last for this session"
		local Autoload = Self:GetAutoload()
		Status:SetText(Storage .. "\nAutoload: " .. (Autoload or "off"))
	end
	local function Refresh(Select)
		ProfileList:SetOptions(Self:ListConfigs())
		if Select then
			ProfileList:Set(Select, true)
		end
		Describe()
	end
	local function Report(Success, Message, Done)
		Self:Notify({
			Title = Success and Done or "Profile error",
			Text = Success and ("'" .. tostring(Message) .. "'") or tostring(Message),
			Type = Success and "Success" or "Error",
			Duration = 3,
		})
	end
	Profiles:Buttons({
		{ Name = "Save", Style = "Primary", Callback = function()
			local Name = ProfileName.Value ~= "" and ProfileName.Value or ProfileList.Value
			local Success, Message = Self:SaveConfig(Name)
			Report(Success, Message, "Profile saved")
			if Success then
				Refresh(Message)
			end
		end },
		{ Name = "Load", Callback = function()
			local Success, Message = Self:LoadConfig(ProfileList.Value or ProfileName.Value)
			Report(Success, Message, "Profile loaded")
		end },
	})
	Profiles:Buttons({
		{ Name = "Autoload", Tip = "Toggle autoload for the selected profile", Callback = function()
			local Name = ProfileList.Value
			if not Name then
				Report(false, "Select a profile first.", "")
				return
			end
			if Self:GetAutoload() == Name then
				Self:SetAutoload(nil)
			else
				Self:SetAutoload(Name)
			end
			Describe()
		end },
		{ Name = "Refresh", Callback = function()
			Refresh(ProfileList.Value)
		end },
		{ Name = "Delete", Style = "Danger", Confirm = "Sure?", Callback = function()
			local Success, Message = Self:DeleteConfig(ProfileList.Value)
			Report(Success, Message, "Profile deleted")
			Refresh(nil)
		end },
	})
	Describe()
	return Tab
end

local FacadeMethods = {
	"AddTab", "Tab", "GetTab", "RemoveTab", "SelectTab",
	"GetValue", "SetValue", "GetWidget", "ResetValue", "OnChanged",
	"Notify", "Dialog", "Confirm",
	"SetTheme", "GetTheme", "GetThemes", "RegisterTheme", "SetAccent", "GetAccent", "SetMode", "GetMode",
	"SetScale", "GetScale", "SetVisible", "IsVisible", "Toggle", "SetToggleKey", "GetToggleKey",
	"SetTitle", "SetSubtitle", "SetSize", "GetSize", "Center", "SetStatus",
	"SetAnimations", "GetAnimations", "SetNotifications", "GetNotifications", "SetTips", "SetOverlayDrag", "GetOverlayDrag",
	"SetThemeColor", "GetThemeColor", "ResetThemeColors", "GetThemeTokens", "GetThemeMode", "SetWindowOpacity", "GetWindowOpacity",
	"SetOverlaySnap", "GetOverlaySnap", "SetSnapGridVisible", "OnOverlayMoved", "OnThemeChanged", "ResetOverlayPositions",
	"SaveConfig", "LoadConfig", "DeleteConfig", "ListConfigs", "SetAutoload", "GetAutoload", "LoadAutoload",
	"AddSettingsTab", "Search", "Navigate", "OnUnload", "Unload",
}

local function BuildFacade(Runtime)
	local Facade = {}
	for Index = 1, #FacadeMethods do
		local Name = FacadeMethods[Index]
		local Method = RuntimeMethods[Name]
		Facade[Name] = function(First, ...)
			if First == Facade then
				return Method(Runtime, ...)
			end
			return Method(Runtime, First, ...)
		end
	end
	Facade.Version = somnia.Version
	Facade.ArrayList = Runtime.ArrayList
	Facade.Hotkeys = Runtime.Hotkeys
	Facade.Watermark = Runtime.Watermark
	Facade.InfoPanel = Runtime.InfoPanel
	Facade.Keystrokes = Runtime.Keystrokes
	Facade.Tabs = Runtime.Tabs
	Facade.Keys = somnia.Keys
	function Facade.IsUnloaded()
		return Runtime.Unloaded == true
	end
	return Facade
end

local function PurgeStale(Container)
	local Success, Children = pcall(function()
		return Container:GetChildren()
	end)
	if not Success then
		return
	end
	for Index = 1, #Children do
		local Child = Children[Index]
		local Marked = false
		pcall(function()
			Marked = Child:GetAttribute("somniaInterface") == true
		end)
		if Marked then
			pcall(Child.Destroy, Child)
		end
	end
end

local function MountGui(Gui)
	local Candidates = {}
	if typeof(gethui) == "function" then
		local Success, Result = pcall(gethui)
		if Success and typeof(Result) == "Instance" then
			Candidates[#Candidates + 1] = Result
		end
	end
	if not Services.RunService:IsStudio() then
		local Success, CoreGui = pcall(GetService, "CoreGui")
		if Success and CoreGui then
			Candidates[#Candidates + 1] = CoreGui
		end
	end
	if LocalPlayer then
		local PlayerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:WaitForChild("PlayerGui", 10)
		if PlayerGui then
			Candidates[#Candidates + 1] = PlayerGui
		end
	end
	for Index = 1, #Candidates do
		PurgeStale(Candidates[Index])
	end
	if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
		pcall(syn.protect_gui, Gui)
	elseif typeof(protectgui) == "function" then
		pcall(protectgui, Gui)
	end
	for Index = 1, #Candidates do
		local Target = Candidates[Index]
		local Success = pcall(function()
			Gui.Parent = Target
		end)
		if Success and Gui.Parent ~= nil then
			return Target
		end
	end
	return nil
end

function somnia.new(Options)
	Options = Util.Options(Options)
	local Previous = Environment.somniaRuntime
	if typeof(Previous) == "table" and typeof(Previous.Unload) == "function" then
		local Success, Message = pcall(Previous.Unload, Previous)
		if not Success then
			warn("[somnia] previous interface failed to unload cleanly: " .. tostring(Message))
		end
	end

	local Runtime = setmetatable({}, RuntimeMethods)
	Runtime.Options = Options
	Runtime.Maid = Maid.new()
	Runtime.Store = Store.new()
	if Options.PersistValues == true then
		Runtime.Store.Loud = true
		if typeof(Previous) == "table" and typeof(Previous.Store) == "table" and typeof(Previous.Store.Memory) == "table" then
			for Flag, Value in next, Previous.Store.Memory do
				Runtime.Store.Memory[Flag] = Value
			end
		end
	end
	Runtime.Tabs = {}
	Runtime.Overlays = {}
	Runtime.UnloadCallbacks = {}
	Runtime.DialogQueue = {}
	Runtime.Settings = {
		Tips = Options.Tips ~= false,
		Notifications = Options.Notifications ~= false,
		OverlayDrag = Options.DraggableOverlays ~= false,
		Snap = Options.Snap == true or Options.SnapOverlays == true,
		GridSize = math.floor(Util.Clamp(tonumber(Options.GridSize) or 16, 4, 128)),
		ShowGrid = Options.ShowGrid ~= false,
		Opacity = 1,
	}
	local SessionKey = tostring(Options.Title or "somnia")
	if typeof(Environment.somniaSession) ~= "table" then
		Environment.somniaSession = {}
	end
	if Options.RestoreSession == false or typeof(Environment.somniaSession[SessionKey]) ~= "table" then
		Environment.somniaSession[SessionKey] = {}
	end
	Runtime.Session = Environment.somniaSession[SessionKey]
	local SavedSnap = Runtime.Session.Snap
	if typeof(SavedSnap) == "table" then
		Runtime.Settings.Snap = SavedSnap.Enabled == true
		Runtime.Settings.GridSize = math.floor(Util.Clamp(tonumber(SavedSnap.Grid) or Runtime.Settings.GridSize, 4, 128))
		Runtime.Settings.ShowGrid = SavedSnap.ShowGrid ~= false
	end
	Runtime.OverlayMoved = Signal.new()
	Runtime.Maid:Give(Runtime.OverlayMoved)
	Motion.Scale = Options.Animations == false and 0 or 1
	Runtime.Theme = ThemeEngine.new(Options.Theme, Options.Accent)
	if typeof(Options.ThemeColors) == "table" then
		for Index = 1, #ThemeColorKeys do
			local Key = ThemeColorKeys[Index]
			if Key ~= "Accent" and typeof(Options.ThemeColors[Key]) == "Color3" then
				Runtime.Theme.Overrides[Key] = Options.ThemeColors[Key]
			end
		end
		Runtime.Theme:Compute()
	end
	Runtime.Input = InputHub.new(Runtime.Maid)
	Runtime.Ticker = Ticker.new()
	Runtime.UserScale = Util.Clamp(tonumber(Runtime.Session.Scale or Options.Scale) or 1, 0.5, 2)
	Runtime.FitScale = 1
	Runtime.Scale = Runtime.UserScale

	local Gui = Create("ScreenGui", {
		Name = Services.HttpService:GenerateGUID(false),
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 99999,
		IgnoreGuiInset = true,
	})
	pcall(function()
		Gui.ScreenInsets = Enum.ScreenInsets.None
	end)
	Gui:SetAttribute("somniaInterface", true)
	if not MountGui(Gui) then
		error("[somnia] could not find a container for the interface")
	end
	Runtime.Gui = Gui
	Runtime.Layers = {
		Overlays = Create("Frame", { Name = "Overlays", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = Gui }),
		Popups = Create("Frame", { Name = "Popups", Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = Gui }),
		Toasts = Create("Frame", { Name = "Toasts", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = Gui }),
	}
	Runtime.Popups = Popups.new(Runtime)
	Runtime.MenuBinding = Binding.new(Runtime.Input, Options.ToggleKey or Options.Keybind or Enum.KeyCode.RightShift, "Toggle")
	if not Runtime.MenuBinding.Key then
		Runtime.MenuBinding:SetKey(Enum.KeyCode.RightShift)
	end
	Runtime.Maid:Give(Runtime.MenuBinding.Pressed:Connect(function()
		Runtime:Toggle()
	end))
	Runtime.Window = BuildWindow(Runtime)
	Runtime.Toasts = Toasts.new(Runtime)
	Runtime.ArrayList = ArrayList.new(Runtime)
	Runtime.Hotkeys = Hotkeys.new(Runtime)
	Runtime.Watermark = Watermark.new(Runtime)
	Runtime.InfoPanel = InfoPanel.new(Runtime)
	Runtime.Keystrokes = Keystrokes.new(Runtime)
	Runtime.Config = Config.new(Runtime)
	Runtime.Search = BuildSearch(Runtime)
	Runtime.Maid:Give(Gui)
	Runtime.Maid:Give(Runtime.Ticker)

	local Window = Runtime.Window
	local Saved = Runtime.Session.Window
	if typeof(Saved) == "table" and typeof(Saved.Width) == "number" and typeof(Saved.Height) == "number" then
		Window:Resize(Vector2.new(Saved.Width, Saved.Height))
	else
		Window:Resize(Window.Size)
	end
	Runtime:UpdateScale()
	local Screen = Gui.AbsoluteSize
	if typeof(Saved) == "table" and typeof(Saved.X) == "number" and Screen.X > 0 then
		Window:SetPosition(Saved.X * Screen.X, Saved.Y * Screen.Y)
	else
		Window:Center()
	end
	Window:LayoutTabs()
	Window:SetStatus()
	Window:UpdateHint()
	if tonumber(Options.Opacity) then
		Runtime:SetWindowOpacity(Options.Opacity)
	end

	Runtime.Maid:Give(Gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local NeedsCenter = not Runtime.Positioned
		Runtime:UpdateScale()
		if NeedsCenter then
			Window:Center()
		end
		for Index = 1, #Runtime.Overlays do
			Runtime.Overlays[Index]:Apply()
		end
		Runtime.Toasts:Restack()
	end))

	if Services.UserInputService.TouchEnabled then
		local Launcher = Create("TextButton", {
			Name = "Launcher",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, Services.GuiService:GetGuiInset().Y + 8),
			Size = UDim2.fromOffset(96, 26),
			BackgroundTransparency = 0.06,
			Text = "Hide",
			FontFace = Typography.Medium.Face,
			TextSize = 12,
			ZIndex = 5,
			Parent = Gui,
		}, { Corner(13) })
		local LauncherStroke = Outline()
		LauncherStroke.Parent = Launcher
		Runtime.Theme:Bind(Launcher, { BackgroundColor3 = "Panel", TextColor3 = "Text" })
		Runtime.Theme:Bind(LauncherStroke, { Color = "LineStrong" })
		Launcher.Activated:Connect(function()
			Runtime:Toggle()
		end)
		Runtime.Launcher = Launcher
	end

	Runtime.Ticker:Add("Footer", 0.5, function()
		Window:UpdateHint()
	end)
	Runtime:RefreshOverlays()
	Environment.somniaRuntime = Runtime
	local Facade = BuildFacade(Runtime)
	Runtime.Facade = Facade

	if Options.Visible == false then
		Runtime:SetVisible(false)
	end

	return Facade
end

somnia.CreateWindow = somnia.new
somnia.Window = somnia.new

function somnia.GetThemes(Mode)
	if Mode == "Dark" or Mode == "Light" then
		return ThemesFor(Mode)
	end
	return ThemesFor(nil)
end

somnia.Keys = {
	Normalize = Keys.Normalize,
	Label = Keys.Label,
	FromVirtualKey = function(Code)
		return Keys.Normalize(tonumber(Code))
	end,
	ToVirtualKey = Keys.VirtualKey,
}

function somnia.GetActive()
	local Runtime = Environment.somniaRuntime
	if typeof(Runtime) == "table" then
		return Runtime.Facade
	end
	return nil
end

Environment.somnia = somnia

return somnia
