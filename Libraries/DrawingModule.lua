local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local DrawingModule = {}
DrawingModule.__index = DrawingModule
DrawingModule.Version = "1.1.5"

local DefaultColor = Color3.fromRGB(255, 255, 255)

function DrawingModule.new(Config: {any}?)
    Config = Config or {}

    local self = setmetatable({}, DrawingModule)

	self.Enabled = false
	
	self.Players = Config.Players ~= false
	self.NPCFolder = Config.NPCFolder
	self.GetTargets = Config.GetTargets
	self.Filter = Config.Filter
	self.GetName = Config.GetName

    self.Box = Config.Box or false
    self.HealthBar = Config.HealthBar or false
    self.Tracer = Config.Tracer or false
    self.Skeleton = Config.Skeleton or false
    self.Name = Config.Name or false
    self.Arrows = Config.Arrows or false
    self.Chams = Config.Chams or false
    self.ChamsFill = Config.ChamsFill or false
    self.Rainbow = Config.Rainbow or false

    self.TracerOrigin = Config.TracerOrigin or "Character"
    self.DefaultColor = Config.DefaultColor or DefaultColor
    self.ChamsColor = Config.ChamsColor or DefaultColor
    self.ChamsOutline = Config.ChamsOutline or DefaultColor
    self.MaxDistance = Config.MaxDistance or 300

    self.BoxDrawings = {}
    self.HealthBarDrawings = {}
    self.TracerDrawings = {}
    self.SkeletonDrawings = {}
    self.NameDrawings = {}
    self.ArrowDrawings = {}
    self.ChamDrawings = {}

    self.TargetColors = {}
    self.ActiveTargets = {}
    self.Connections = {}

    self.RenderConnection = nil

    return self
end

function DrawingModule:GetCamera()
    return workspace.CurrentCamera
end

function DrawingModule:GetCharacter(Target)
	if typeof(Target) ~= "Instance" then
		return nil
	end

	if Target:IsA("Player") then
		return Target.Character
	elseif Target:IsA("Model") then
		return Target
	end

	return nil
end

function DrawingModule:CreateDrawing(Type: string, Properties: {any})
    local Object = Drawing.new(Type)

    for Property, Value in next, Properties do
        Object[Property] = Value
    end

    return Object
end

function DrawingModule:GetRainbow()
    local Hue = (tick() * 0.175) % 1

    return Color3.fromHSV(Hue, 0.9, 0.9)
end

function DrawingModule:GetColor(Target: Player)
    if self.Rainbow then
        return self:GetRainbow()
    end

    return self.TargetColors[Target] or self.DefaultColor
end

function DrawingModule:HideTable(Drawings, Target: Player)
    local Object = Drawings[Target]

    if not Object then
        return
    end

    if type(Object) == "table" then
        for _, DrawingObject in next, Object do
            DrawingObject.Visible = false
        end
    else
        Object.Visible = false
    end
end

function DrawingModule:Hide(Target: Player)
    self:HideTable(self.BoxDrawings, Target)
    self:HideTable(self.HealthBarDrawings, Target)
    self:HideTable(self.TracerDrawings, Target)
    self:HideTable(self.NameDrawings, Target)
    self:HideTable(self.ArrowDrawings, Target)

    local Skeleton = self.SkeletonDrawings[Target]

    if Skeleton then
        for _, Line in next, Skeleton do
            Line.Visible = false
        end
    end
end

function DrawingModule:Cleanup(Target: Player)
    local DrawingTables = {
        self.BoxDrawings,
        self.HealthBarDrawings,
        self.TracerDrawings,
        self.NameDrawings,
        self.ArrowDrawings
    }

    for _, DrawingTable in next, DrawingTables do
        local Object = DrawingTable[Target]

        if Object then
            if type(Object) == "table" then
                for _, DrawingObject in next, Object do
                    DrawingObject:Remove()
                end
            else
                Object:Remove()
            end

            DrawingTable[Target] = nil
        end
    end

    local Skeleton = self.SkeletonDrawings[Target]

    if Skeleton then
        for _, Line in next, Skeleton do
            Line:Remove()
        end

        self.SkeletonDrawings[Target] = nil
    end

    local Highlight = self.ChamDrawings[Target]

    if Highlight then
        Highlight:Destroy()
        self.ChamDrawings[Target] = nil
    end

    self.TargetColors[Target] = nil
end

function DrawingModule:RemoveESP()
    for Target in next, self.BoxDrawings do
        self:Cleanup(Target)
    end

    for Target in next, self.HealthBarDrawings do
        self:Cleanup(Target)
    end

    for Target in next, self.TracerDrawings do
        self:Cleanup(Target)
    end

    for Target in next, self.SkeletonDrawings do
        self:Cleanup(Target)
    end

    for Target in next, self.NameDrawings do
        self:Cleanup(Target)
    end

    for Target in next, self.ArrowDrawings do
        self:Cleanup(Target)
    end

    for Target in next, self.ChamDrawings do
        self:Cleanup(Target)
    end
end

function DrawingModule:GetBounds(Character: Model, Camera: Camera)
    local Success, BoundingCFrame, BoundingSize = pcall(function()
        return Character:GetBoundingBox()
    end)

    if not Success then
        return
    end

    local HalfSize = BoundingSize / 2

    local Corners = {
        Vector3.new(-HalfSize.X, -HalfSize.Y, -HalfSize.Z),
        Vector3.new(-HalfSize.X, -HalfSize.Y, HalfSize.Z),
        Vector3.new(-HalfSize.X, HalfSize.Y, -HalfSize.Z),
        Vector3.new(-HalfSize.X, HalfSize.Y, HalfSize.Z),
        Vector3.new(HalfSize.X, -HalfSize.Y, -HalfSize.Z),
        Vector3.new(HalfSize.X, -HalfSize.Y, HalfSize.Z),
        Vector3.new(HalfSize.X, HalfSize.Y, -HalfSize.Z),
        Vector3.new(HalfSize.X, HalfSize.Y, HalfSize.Z)
    }

    local Minimum = Vector2.new(math.huge, math.huge)
    local Maximum = Vector2.new(-math.huge, -math.huge)
    local VisibleCorners = 0

    for _, Corner in next, Corners do
        local WorldPosition = BoundingCFrame:PointToWorldSpace(Corner)
        local ScreenPosition, OnScreen = Camera:WorldToViewportPoint(WorldPosition)

        if ScreenPosition.Z > 0 then
            Minimum = Vector2.new(
                math.min(Minimum.X, ScreenPosition.X),
                math.min(Minimum.Y, ScreenPosition.Y)
            )

            Maximum = Vector2.new(
                math.max(Maximum.X, ScreenPosition.X),
                math.max(Maximum.Y, ScreenPosition.Y)
            )

            VisibleCorners += 1
        end
    end

    if VisibleCorners == 0 then
        return
    end

    local Width = Maximum.X - Minimum.X
    local Height = Maximum.Y - Minimum.Y

    local Center = Vector2.new(
        (Minimum.X + Maximum.X) / 2,
        (Minimum.Y + Maximum.Y) / 2
    )

    return Center, Width, Height
end

function DrawingModule:DrawBox(Target: Player, Position: Vector2, Width: number, Height: number, Color: Color3)
    if not self.Box then
        self:HideTable(self.BoxDrawings, Target)
        return
    end

    local Box = self.BoxDrawings[Target]

    if not Box then
        Box = self:CreateDrawing("Square", {
            Thickness = 1.5,
            Filled = false,
            Transparency = 1
        })

        self.BoxDrawings[Target] = Box
    end

    Box.Position = Vector2.new(
        Position.X - Width / 2,
        Position.Y - Height / 2
    )

    Box.Size = Vector2.new(Width, Height)
    Box.Color = Color
    Box.Visible = true
end

function DrawingModule:DrawHealthBar(Target: Player, Position: Vector2, Width: number, Height: number, Humanoid: Humanoid)
    if not self.HealthBar then
        self:HideTable(self.HealthBarDrawings, Target)
        return
    end

    local Bar = self.HealthBarDrawings[Target]

    if not Bar then
        Bar = self:CreateDrawing("Square", {
            Thickness = 1,
            Filled = true,
            Transparency = 1
        })

        self.HealthBarDrawings[Target] = Bar
    end

    local HealthPercent = math.clamp(Humanoid.Health / Humanoid.MaxHealth, 0, 1)

    local HealthColor

    if HealthPercent <= 0.5 then
        HealthColor = Color3.fromRGB(255, 150, 150):Lerp(
            Color3.fromRGB(255, 220, 150),
            HealthPercent * 2
        )
    else
        HealthColor = Color3.fromRGB(255, 220, 150):Lerp(
            Color3.fromRGB(150, 255, 150),
            (HealthPercent - 0.5) * 2
        )
    end

    local BarHeight = Height * HealthPercent

    Bar.Size = Vector2.new(3, BarHeight)

    Bar.Position = Vector2.new(
        Position.X + Width / 2 + 3,
        Position.Y + Height / 2 - BarHeight
    )

    Bar.Color = HealthColor
    Bar.Visible = true
end

function DrawingModule:DrawTracer(Target: Player, Position: Vector2, Color: Color3)
    if not self.Tracer then
        self:HideTable(self.TracerDrawings, Target)
        return
    end

    local Camera = self:GetCamera()

    if not Camera then
        return
    end

    local Tracer = self.TracerDrawings[Target]

    if not Tracer then
        Tracer = self:CreateDrawing("Line", {
            Thickness = 1.5,
            Transparency = 1
        })

        self.TracerDrawings[Target] = Tracer
    end

    local Viewport = Camera.ViewportSize

    local Origin = Vector2.new(
        Viewport.X / 2,
        self.TracerOrigin == "Top" and 0
            or self.TracerOrigin == "Bottom" and Viewport.Y
            or Viewport.Y / 2
    )

    Tracer.From = Origin
    Tracer.To = Position
    Tracer.Color = Color
    Tracer.Visible = true
end

function DrawingModule:DrawName(Target: Player, Position: Vector2, Height: number, Distance: number, Color: Color3)
    if not self.Name then
        self:HideTable(self.NameDrawings, Target)
        return
    end

    local Name = self.NameDrawings[Target]

    if not Name then
        Name = self:CreateDrawing("Text", {
            Font = 2,
            Size = 14,
            Center = true,
            Outline = true,
            Transparency = 1
        })

        self.NameDrawings[Target] = Name
    end

	local Label

	if self.GetName then
		Label = self.GetName(Target)
	end

	if not Label then
		Label = Target:IsA("Player")
			and Target.DisplayName
			or Target:GetAttribute("EntityLabel") or Target.Name
	end

	Name.Text = Label .. " [" .. Distance .. "m]"
    Name.Position = Vector2.new(
        Position.X,
        Position.Y - Height / 2 - 16
    )

    Name.Color = Color
    Name.Visible = true
end

function DrawingModule:DrawBone(Target: Player, Index: number, Part1: BasePart, Part2: BasePart, Color: Color3, Camera: Camera)
    if not Part1 or not Part2 then
        return
    end

    local Position1, OnScreen1 = Camera:WorldToViewportPoint(Part1.Position)
    local Position2, OnScreen2 = Camera:WorldToViewportPoint(Part2.Position)

    local Skeleton = self.SkeletonDrawings[Target]

    if not Skeleton then
        Skeleton = {}
        self.SkeletonDrawings[Target] = Skeleton
    end

    local Line = Skeleton[Index]

    if not Line then
        Line = self:CreateDrawing("Line", {
            Thickness = 1.5,
            Transparency = 1
        })

        Skeleton[Index] = Line
    end

    Line.From = Vector2.new(Position1.X, Position1.Y)
    Line.To = Vector2.new(Position2.X, Position2.Y)
    Line.Color = Color
    Line.Visible = OnScreen1 and OnScreen2 and Position1.Z > 0 and Position2.Z > 0
end

function DrawingModule:DrawSkeleton(Target: Player, Character: Model, Color: Color3, Camera: Camera)
    if not self.Skeleton then
        self:HideTable(self.SkeletonDrawings, Target)
        return
    end

    local function GetPart(Name: string)
        local Part = Character:FindFirstChild(Name)

        if Part and Part:IsA("BasePart") then
            return Part
        end
    end

    local Head = GetPart("Head")
    local UpperTorso = GetPart("UpperTorso")
    local LowerTorso = GetPart("LowerTorso")
    local Torso = GetPart("Torso")

    local LeftUpperArm = GetPart("LeftUpperArm")
    local LeftLowerArm = GetPart("LeftLowerArm")
    local LeftHand = GetPart("LeftHand")

    local RightUpperArm = GetPart("RightUpperArm")
    local RightLowerArm = GetPart("RightLowerArm")
    local RightHand = GetPart("RightHand")

    local LeftUpperLeg = GetPart("LeftUpperLeg")
    local LeftLowerLeg = GetPart("LeftLowerLeg")
    local LeftFoot = GetPart("LeftFoot")

    local RightUpperLeg = GetPart("RightUpperLeg")
    local RightLowerLeg = GetPart("RightLowerLeg")
    local RightFoot = GetPart("RightFoot")

    local LeftArm = GetPart("Left Arm")
    local RightArm = GetPart("Right Arm")
    local LeftLeg = GetPart("Left Leg")
    local RightLeg = GetPart("Right Leg")

    if Torso then
        self:DrawBone(Target, 1, Head, Torso, Color, Camera)
        self:DrawBone(Target, 2, Torso, LeftArm, Color, Camera)
        self:DrawBone(Target, 3, Torso, RightArm, Color, Camera)
        self:DrawBone(Target, 4, Torso, LeftLeg, Color, Camera)
        self:DrawBone(Target, 5, Torso, RightLeg, Color, Camera)

        return
    end

    self:DrawBone(Target, 1, Head, UpperTorso, Color, Camera)
    self:DrawBone(Target, 2, UpperTorso, LowerTorso, Color, Camera)

    self:DrawBone(Target, 3, UpperTorso, LeftUpperArm, Color, Camera)
    self:DrawBone(Target, 4, LeftUpperArm, LeftLowerArm, Color, Camera)
    self:DrawBone(Target, 5, LeftLowerArm, LeftHand, Color, Camera)

    self:DrawBone(Target, 6, UpperTorso, RightUpperArm, Color, Camera)
    self:DrawBone(Target, 7, RightUpperArm, RightLowerArm, Color, Camera)
    self:DrawBone(Target, 8, RightLowerArm, RightHand, Color, Camera)

    self:DrawBone(Target, 9, LowerTorso, LeftUpperLeg, Color, Camera)
    self:DrawBone(Target, 10, LeftUpperLeg, LeftLowerLeg, Color, Camera)
    self:DrawBone(Target, 11, LeftLowerLeg, LeftFoot, Color, Camera)

    self:DrawBone(Target, 12, LowerTorso, RightUpperLeg, Color, Camera)
    self:DrawBone(Target, 13, RightUpperLeg, RightLowerLeg, Color, Camera)
    self:DrawBone(Target, 14, RightLowerLeg, RightFoot, Color, Camera)
end

function DrawingModule:DrawArrows(Target: Player, Character: Model, Color: Color3, Camera: Camera)
    if not self.Arrows then
        self:HideTable(self.ArrowDrawings, Target)
        return
    end

	local Root = Character:FindFirstChild("HumanoidRootPart") or Character:FindFirstChild("Torso")

    if not Root then
        self:HideTable(self.ArrowDrawings, Target)
        return
    end

    local Viewport = Camera.ViewportSize
    local Center = Viewport / 2

    local ToTarget = Root.Position - Camera.CFrame.Position

    local Direction = Vector2.new(
        ToTarget:Dot(Camera.CFrame.RightVector),
        -ToTarget:Dot(Camera.CFrame.UpVector)
    )

    if ToTarget:Dot(Camera.CFrame.LookVector) < 0 then
        Direction = -Direction
    end

    if Direction.Magnitude == 0 then
        return
    end

    Direction = Direction.Unit

    local HalfSize = Vector2.new(Viewport.X / 2 - 30, Viewport.Y / 2 - 30)

    local ScaleX = Direction.X == 0 and math.huge or HalfSize.X / math.abs(Direction.X)
    local ScaleY = Direction.Y == 0 and math.huge or HalfSize.Y / math.abs(Direction.Y)

    local Distance = math.min(ScaleX, ScaleY)
    local Position = Center + Direction * Distance

    local Angle = math.atan2(Direction.Y, Direction.X)
    local Size = 10

    local Points = {
        Position + Vector2.new(math.cos(Angle) * Size, math.sin(Angle) * Size),
        Position + Vector2.new(math.cos(Angle + 2.5) * Size, math.sin(Angle + 2.5) * Size),
        Position + Vector2.new(math.cos(Angle - 2.5) * Size, math.sin(Angle - 2.5) * Size)
    }

    local Drawings = self.ArrowDrawings[Target]

    if not Drawings then
        Drawings = {}
        self.ArrowDrawings[Target] = Drawings
    end

    for Index = 1, 3 do
        local Line = Drawings[Index]

        if not Line then
            Line = self:CreateDrawing("Line", {
                Thickness = 1.5,
                Transparency = 1
            })

            Drawings[Index] = Line
        end

        Line.From = Points[Index]
        Line.To = Points[Index % 3 + 1]
        Line.Color = Color
        Line.Visible = true
    end
end

function DrawingModule:DrawChams(Target: Player, Character: Model, Color: Color3)
    if not self.Chams then
        local Highlight = self.ChamDrawings[Target]

        if Highlight then
            Highlight.Enabled = false
        end

        return
    end

    local Highlight = self.ChamDrawings[Target]

    if not Highlight then
        Highlight = Instance.new("Highlight")
        Highlight.Name = "DrawingModule"
        Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop

        self.ChamDrawings[Target] = Highlight
    end

    if Highlight.Adornee ~= Character then
        Highlight.Adornee = Character
        Highlight.Parent = Character
    end

    Highlight.FillColor = self.Rainbow and Color or self.ChamsColor
    Highlight.OutlineColor = self.Rainbow and Color or self.ChamsOutline
    Highlight.FillTransparency = self.ChamsFill and 0.4 or 1
    Highlight.OutlineTransparency = 0
    Highlight.Enabled = true
end


function DrawingModule:Update(Target: Instance)
	local Camera = self:GetCamera()

	if not Camera then
		self:Hide(Target)
		return
	end

	local Character = self:GetCharacter(Target)

	if not Character or not Character.Parent then
		self:Cleanup(Target)
		return
	end

	local Root = Character:FindFirstChild("HumanoidRootPart")
		or Character:FindFirstChild("Torso")

	if not Root or not Root:IsA("BasePart") then
		self:Hide(Target)
		return
	end

	local Humanoid = Character:FindFirstChildWhichIsA("Humanoid")
	local LocalCharacter = LocalPlayer.Character
	local LocalRoot = LocalCharacter and (
		LocalCharacter:FindFirstChild("HumanoidRootPart")
			or LocalCharacter:FindFirstChild("Torso")
	)

	local Distance = math.floor(
		((LocalRoot and LocalRoot.Position or Camera.CFrame.Position) - Root.Position).Magnitude
	)

	if self.MaxDistance > 0 and Distance > self.MaxDistance then
		self:Hide(Target)

		local Highlight = self.ChamDrawings[Target]

		if Highlight then
			Highlight.Enabled = false
		end

		return
	end

	local Color = self:GetColor(Target)
	local Position, Width, Height = self:GetBounds(Character, Camera)

	if not Position then
		self:Hide(Target)
		self:DrawArrows(Target, Character, Color, Camera)
		return
	end

	local Viewport = Camera.ViewportSize

	local OnScreen =
		Position.X + Width / 2 > 0
		and Position.X - Width / 2 < Viewport.X
		and Position.Y + Height / 2 > 0
		and Position.Y - Height / 2 < Viewport.Y

	if not OnScreen then
		self:Hide(Target)
		self:DrawArrows(Target, Character, Color, Camera)
		self:DrawChams(Target, Character, Color)
		return
	end

	self:HideTable(self.ArrowDrawings, Target)

	self:DrawBox(Target, Position, Width, Height, Color)

	if Humanoid then
		self:DrawHealthBar(Target, Position, Width, Height, Humanoid)
	else
		self:HideTable(self.HealthBarDrawings, Target)
	end

	self:DrawTracer(Target, Position, Color)
	self:DrawName(Target, Position, Height, Distance, Color)
	self:DrawSkeleton(Target, Character, Color, Camera)
	self:DrawChams(Target, Character, Color)
end


function DrawingModule:Setup(Target: Instance)
	if typeof(Target) ~= "Instance" then
		return
	end

	if Target:IsA("Player") and Target == LocalPlayer then
		return
	end

	if not Target:IsA("Player") and not Target:IsA("Model") then
		return
	end

	if self.Filter and not self.Filter(Target) then
		self.ActiveTargets[Target] = nil
		self:Cleanup(Target)
		return
	end

	self.ActiveTargets[Target] = true
end

function DrawingModule:SetColor(Target: Player, Color: Color3)
    self.TargetColors[Target] = Color
end

function DrawingModule:Destroy(Target: Instance | {Instance}?)
	if not Target then
		for ActiveTarget in next, self.ActiveTargets do
			self:Cleanup(ActiveTarget)
		end

		self.ActiveTargets = {}
		return
	end

	local function RemoveTarget(Entity: Instance)
		if typeof(Entity) ~= "Instance" then
			return
		end

		if Entity:IsA("Player") or Entity:IsA("Model") then
			self.ActiveTargets[Entity] = nil
			self:Cleanup(Entity)
		end
	end

	if typeof(Target) == "Instance" then
		RemoveTarget(Target)
	elseif type(Target) == "table" then
		for _, Entity in next, Target do
			RemoveTarget(Entity)
		end
	end
end

function DrawingModule:Add(Target: Instance)
	if typeof(Target) ~= "Instance" then
		return
	end

	if Target:IsA("Player") then
		if Target == LocalPlayer then
			return
		end
	elseif not Target:IsA("Model") then
		return
	end

	self:Setup(Target)
end

function DrawingModule:Refresh()
	if not self.Enabled or not self.NPCFolder then
		return
	end

	for _, Target in ipairs(self.NPCFolder:GetChildren()) do
		if Target:IsA("Model") then
			self:Setup(Target)
		end
	end
end

function DrawingModule:Enable()
	if self.Enabled then
		return
	end

	self.Enabled = true

	if self.Players ~= false then
		for _, Target in ipairs(Players:GetPlayers()) do
			self:Setup(Target)
		end

		table.insert(self.Connections, Players.PlayerAdded:Connect(function(Target)
			self:Setup(Target)
		end))

		table.insert(self.Connections, Players.PlayerRemoving:Connect(function(Target)
			self.ActiveTargets[Target] = nil
			self:Cleanup(Target)
		end))
	end

	if self.GetTargets then
		for _, Target in ipairs(self.GetTargets()) do
			self:Setup(Target)
		end
	elseif self.NPCFolder then
		for _, NPC in ipairs(self.NPCFolder:GetChildren()) do
			if NPC:IsA("Model") then
				self:Setup(NPC)
			end
		end

		table.insert(self.Connections, self.NPCFolder.ChildAdded:Connect(function(NPC)
			if NPC:IsA("Model") then
				self:Setup(NPC)
			end
		end))

		table.insert(self.Connections, self.NPCFolder.ChildRemoved:Connect(function(NPC)
			if NPC:IsA("Model") then
				self.ActiveTargets[NPC] = nil
				self:Cleanup(NPC)
			end
		end))
	end

	self.RenderConnection = RunService.RenderStepped:Connect(function()
		if not self.Enabled then
			return
		end

		if self.GetTargets then
			for _, Target in ipairs(self.GetTargets()) do
				if not self.ActiveTargets[Target] then
					self:Setup(Target)
				end
			end
		end

		for Target in next, self.ActiveTargets do
			if self.Filter and not self.Filter(Target) then
				self.ActiveTargets[Target] = nil
				self:Cleanup(Target)
			else
				self:Update(Target)
			end
		end
	end)
end

function DrawingModule:Disable()
    if not self.Enabled then
        return
    end

    self.Enabled = false

    if self.RenderConnection then
        self.RenderConnection:Disconnect()
        self.RenderConnection = nil
    end

    for _, Connection in next, self.Connections do
        Connection:Disconnect()
    end

    self.Connections = {}

    self:RemoveESP()
    self.ActiveTargets = {}
end

return DrawingModule
