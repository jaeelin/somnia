local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local ObjectDrawingModule = {}
ObjectDrawingModule.__index = ObjectDrawingModule
ObjectDrawingModule.Version = "2.2.0"

local function IsObject(Object: any)
	return typeof(Object) == "Instance" and (Object:IsA("BasePart") or Object:IsA("Model"))
end

local function ForEachObject(Objects: Instance | {Instance}, Callback: (Instance) -> ())
	if IsObject(Objects) then
		Objects = { Objects }
	end

	if typeof(Objects) ~= "table" then
		return
	end

	for _, object in next, Objects do
		if IsObject(object) then
			Callback(object)
		end
	end
end

function ObjectDrawingModule.new(Config: {any}?)
	Config = Config or {}

	local self = setmetatable({}, ObjectDrawingModule)

	self.Enabled = false

	self.Folder = Config.Folder or Config.NPCFolder
	self.GetTargets = Config.GetTargets
	self.Filter = Config.Filter
	self.GetName = Config.GetName
	self.ColorResolver = Config.GetColor

	self.RefreshInterval = Config.RefreshInterval or 0
	self.MaxDistance = Config.MaxDistance or 300
	self.TracerOrigin = Config.TracerOrigin or "Character"

	self.DefaultColor = Config.DefaultColor or Color3.fromRGB(255, 255, 255)
	self.ChamsColor = Config.ChamsColor
	self.ChamsOutline = Config.ChamsOutline

	self.Box = Config.Box or false
	self.Tracer = Config.Tracer or false
	self.Name = Config.Name or false
	self.Rainbow = Config.Rainbow or false
	self.Arrows = Config.Arrows or false
	self.Chams = Config.Chams or false
	self.ChamsFill = Config.ChamsFill or false

	self.BoxDrawings = {}
	self.TracerDrawings = {}
	self.NameDrawings = {}
	self.ArrowDrawings = {}
	self.ChamDrawings = {}

	self.DrawingTables = {self.BoxDrawings, self.TracerDrawings, self.NameDrawings, self.ArrowDrawings}

	self.ObjectColors = setmetatable({}, {__mode = "k"})
	self.TrackedObjects = {}
	self.ActiveTargets = self.TrackedObjects

	self.ManualObjects = {}
	self.FolderObjects = {}
	self.ProviderObjects = {}
	self.ExcludedObjects = setmetatable({}, {__mode = "k"})

	self.Connections = {}
	self.Elapsed = 0

	return self
end

function ObjectDrawingModule:GetCamera()
	return workspace.CurrentCamera
end

function ObjectDrawingModule:GetColor(Object: Instance)
	if self.Rainbow then
		return self:GetRainbow()
	end

	if self.ColorResolver then
		local color = self.ColorResolver(Object)

		if color then
			return color
		end
	end

	return self.ObjectColors[Object] or self.DefaultColor
end

function ObjectDrawingModule:SetColor(Objects: Instance | {Instance}, Color: Color3)
	ForEachObject(Objects, function(object)
		self.ObjectColors[object] = Color
	end)
end

function ObjectDrawingModule:Hide(Object: Instance)
	for _, layer in next, self.DrawingTables do
		if layer[Object] then
			layer[Object].Visible = false
		end
	end

	local highlight = self.ChamDrawings[Object]

	if highlight then
		highlight.Enabled = false
	end
end

function ObjectDrawingModule:Cleanup(Object: Instance)
	for _, layer in next, self.DrawingTables do
		if layer[Object] then
			layer[Object]:Remove()
			layer[Object] = nil
		end
	end

	if self.ChamDrawings[Object] then
		self.ChamDrawings[Object]:Destroy()
		self.ChamDrawings[Object] = nil
	end
end

function ObjectDrawingModule:Remove()
	for _, layer in next, self.DrawingTables do
		for part in next, layer do
			self:Cleanup(part)
		end
	end

	for part in next, self.ChamDrawings do
		self:Cleanup(part)
	end
end

function ObjectDrawingModule:SyncObject(Object: Instance)
	local present = self.ManualObjects[Object] or self.FolderObjects[Object] or self.ProviderObjects[Object]

	if not present then
		self.ExcludedObjects[Object] = nil
	end

	if present and not self.ExcludedObjects[Object] then
		self.TrackedObjects[Object] = true
	elseif self.TrackedObjects[Object] then
		self.TrackedObjects[Object] = nil

		self:Cleanup(Object)
	end
end

function ObjectDrawingModule:Setup(Objects: Instance | {Instance})
	ForEachObject(Objects, function(part)
		self.ExcludedObjects[part] = nil
		self.ManualObjects[part] = true

		self:SyncObject(part)
	end)
end

function ObjectDrawingModule:Add(Objects: Instance | {Instance})
	self:Setup(Objects)
end

function ObjectDrawingModule:Destroy(Objects: (Instance | {Instance})?)
	local function RemoveObject(part: Instance)
		self.ManualObjects[part] = nil
		self.ExcludedObjects[part] = true
		self.ObjectColors[part] = nil

		self:SyncObject(part)
	end

	if Objects == nil then
		for part in next, self.TrackedObjects do
			RemoveObject(part)
		end
	else
		ForEachObject(Objects, RemoveObject)
	end
end

function ObjectDrawingModule:ReplaceSource(Key: string, List: {Instance})
	local previous, current = self[Key], {}

	ForEachObject(List, function(part)
		if part.Parent then
			current[part] = true
		end
	end)

	self[Key] = current

	for part in next, previous do
		if not current[part] then
			self:SyncObject(part)
		end
	end

	for part in next, current do
		if not previous[part] then
			self:SyncObject(part)
		end
	end
end

function ObjectDrawingModule:RefreshProvider()
	self.Elapsed = 0

	if not self.GetTargets then
		if next(self.ProviderObjects) then
			self:ReplaceSource("ProviderObjects", {})
		end

		return
	end

	local ok, list = pcall(self.GetTargets)

	if not ok or type(list) ~= "table" then
		if not self.ProviderFailed then
			warn("ObjectDrawingModule.GetTargets expected an array, received " .. tostring(list))
		end

		self.ProviderFailed = true
		return
	end

	self.ProviderFailed = false

	self:ReplaceSource("ProviderObjects", list)
end

function ObjectDrawingModule:Refresh()
	self:ReplaceSource("FolderObjects", self.Folder and self.Folder:GetChildren() or {})
	self:RefreshProvider()
end

function ObjectDrawingModule:CreateDrawing(Type: string, Properties: {any})
	local drawing = Drawing.new(Type)

	for property, value in next, Properties do
		drawing[property] = value
	end

	return drawing
end

function ObjectDrawingModule:GetRainbow()
	local current_time = tick() * 0.5
	local hue = (current_time * 0.35) % 1

	local saturation = 0.9
	local value = 0.9

	return Color3.fromHSV(hue, saturation, value)
end

function ObjectDrawingModule:DrawBox(Object: Instance, ScreenPosition: Vector2, Size: Vector2, Color: Color3)
	if not self.Box then
		if self.BoxDrawings[Object] then
			self.BoxDrawings[Object].Visible = false
		end

		return
	end

	self.BoxDrawings[Object] = self.BoxDrawings[Object] or self:CreateDrawing("Square", {
		Color = Color,
		Thickness = 1.5,
		Transparency = 1,
		Filled = false
	})

	local box = self.BoxDrawings[Object]
	box.Size = Size
	box.Position = Vector2.new(
		ScreenPosition.X - Size.X / 2,
		ScreenPosition.Y - Size.Y / 2
	)
	box.Color = Color
	box.Visible = true
end

function ObjectDrawingModule:DrawTracer(Object: Instance, ScreenPosition: Vector2, Color: Color3)
	if not self.Tracer then
		if self.TracerDrawings[Object] then
			self.TracerDrawings[Object].Visible = false
		end

		return
	end

	self.TracerDrawings[Object] = self.TracerDrawings[Object] or self:CreateDrawing("Line", {
		Color = Color,
		Thickness = 1.5
	})

	local tracer = self.TracerDrawings[Object]
	local Camera = self:GetCamera()

	if not Camera then
		tracer.Visible = false
		return
	end

	local viewport_size = Camera.ViewportSize

	local camera_screen_position

	if self.TracerOrigin == "Origin" then
		camera_screen_position = Vector2.new(viewport_size.X / 2, viewport_size.Y / 2)
	elseif self.TracerOrigin == "Top" then
		camera_screen_position = Vector2.new(viewport_size.X / 2, 0)
	elseif self.TracerOrigin == "Bottom" then
		camera_screen_position = Vector2.new(viewport_size.X / 2, viewport_size.Y)
	else
		camera_screen_position = Vector2.new(viewport_size.X / 2, viewport_size.Y / 2)
	end

	tracer.From = camera_screen_position
	tracer.To = Vector2.new(ScreenPosition.X, ScreenPosition.Y)
	tracer.Color = Color
	tracer.Visible = true
end

function ObjectDrawingModule:DrawName(Object: Instance, ScreenPosition: Vector2, Size: Vector2, Distance: number, Color: Color3)
	if not self.Name then
		if self.NameDrawings[Object] then
			self.NameDrawings[Object].Visible = false
		end

		return
	end

	self.NameDrawings[Object] = self.NameDrawings[Object] or self:CreateDrawing("Text", {
		Text = Object.Name,
		Color = Color,
		Font = 2,
		Size = 14,
		Center = true,
		Outline = true
	})

	local display = tostring((self.GetName and self.GetName(Object)) or Object.Name)

	local name = self.NameDrawings[Object]
	name.Text = display .. " [" .. Distance .. " studs]"
	name.Position = ScreenPosition + Vector2.new(0, -Size.Y / 2 - 5)
	name.Color = Color
	name.Visible = true
end

function ObjectDrawingModule:GetBox(Object: Instance)
	local Camera = self:GetCamera()

	if not Camera then
		return Vector2.new(0, 0), Vector2.new(0, 0)
	end

	local object_cframe, object_size

	if Object:IsA("Model") then
		object_cframe, object_size = Object:GetBoundingBox()
	else
		object_cframe = Object.CFrame
		object_size = Object.Size
	end

	local offsets = {-0.5, 0.5}
	local corners = {}

	for _, x in next, offsets do
		for _, y in next, offsets do
			for _, z in next, offsets do
				table.insert(
					corners,
					object_cframe * Vector3.new(
						object_size.X * x,
						object_size.Y * y,
						object_size.Z * z
					)
				)
			end
		end
	end

	local min_x, min_y = math.huge, math.huge
	local max_x, max_y = -math.huge, -math.huge

	for _, corner in next, corners do
		local screen_position = Camera:WorldToViewportPoint(corner)

		if screen_position.Z > 0 then
			min_x = math.min(min_x, screen_position.X)
			min_y = math.min(min_y, screen_position.Y)
			max_x = math.max(max_x, screen_position.X)
			max_y = math.max(max_y, screen_position.Y)
		end
	end

	if max_x <= 0 or max_y <= 0 or min_x >= Camera.ViewportSize.X or min_y >= Camera.ViewportSize.Y then
		return Vector2.new(0, 0), Vector2.new(0, 0)
	end

	local size = Vector2.new(max_x - min_x, max_y - min_y)
	local center = Vector2.new((min_x + max_x) / 2, (min_y + max_y) / 2)

	return size, center
end

function ObjectDrawingModule:DrawArrows(Object: Instance, Camera: Camera, Color: Color3)
	if not self.Arrows then
		return
	end

	local center = Camera.ViewportSize * 0.5
	local point = Camera:WorldToViewportPoint((Object:IsA("Model") and Object:GetPivot().Position or Object.Position))
	local delta = Vector2.new(point.X, point.Y) - center

	if point.Z < 0 then
		delta = delta * -1
	end

	local dir = delta.Magnitude > 0.001 and delta.Unit or Vector2.new(0, 1)
	local side = Vector2.new(-dir.Y, dir.X)

	local radius = math.min((center.X - 20) / math.max(math.abs(dir.X), 0.001),
		(center.Y - 20) / math.max(math.abs(dir.Y), 0.001))
	local tip = center + dir * math.max(0, radius)

	local arrow = self.ArrowDrawings[Object]

	if not arrow then
		arrow = self:CreateDrawing("Triangle", {Filled = true, Transparency = 1})
		self.ArrowDrawings[Object] = arrow
	end

	arrow.PointA = tip
	arrow.PointB = tip - dir * 14 + side * 6
	arrow.PointC = tip - dir * 14 - side * 6
	arrow.Color = Color
	arrow.Visible = true
end

function ObjectDrawingModule:DrawChams(Object: Instance, Color: Color3)
	local highlight = self.ChamDrawings[Object]

	if not self.Chams then
		if highlight then
			highlight.Enabled = false
		end

		return
	end

	if not highlight then
		highlight = Instance.new("Highlight")
		highlight.Adornee = Object
		highlight.Parent = Object
		self.ChamDrawings[Object] = highlight
	end

	highlight.FillColor = self.ChamsColor or Color
	highlight.OutlineColor = self.ChamsOutline or Color
	highlight.FillTransparency = self.ChamsFill and 0.5 or 1
	highlight.Enabled = true
end

function ObjectDrawingModule:Update(Object: Instance, Camera: Camera?, Origin: Vector3?)
	Camera = Camera or self:GetCamera()

	if not Camera or (self.Filter and not self.Filter(Object)) then
		self:Hide(Object)
		return
	end

	local distance = ((Origin or Camera.CFrame.Position) - (Object:IsA("Model") and Object:GetPivot().Position or Object.Position)).Magnitude

	if self.MaxDistance > 0 and distance > self.MaxDistance then
		self:Hide(Object)
		return
	end

	local color = self:GetColor(Object)
	local size, center = self:GetBox(Object)

	if size.X <= 0 or size.Y <= 0 then
		self:Hide(Object)
		self:DrawArrows(Object, Camera, color)
		return
	end

	if self.ArrowDrawings[Object] then
		self.ArrowDrawings[Object].Visible = false
	end

	self:DrawBox(Object, center, size, color)
	self:DrawTracer(Object, center, color)
	self:DrawName(Object, center, size, math.floor(distance), color)
	self:DrawChams(Object, color)
end

function ObjectDrawingModule:Render()
	if self.RenderConnection or not self.Enabled then
		return
	end

	self.RenderConnection = RunService.RenderStepped:Connect(function(delta_time)
		if not self.Enabled then
			return
		end

		self.Elapsed = self.Elapsed + delta_time

		if self.Elapsed >= self.RefreshInterval then
			self:RefreshProvider()
		end

		local camera = self:GetCamera()
		local character = LocalPlayer and LocalPlayer.Character
		local root = character and (character:FindFirstChild("HumanoidRootPart")
			or character:FindFirstChild("Torso"))
		local origin = root and root:IsA("BasePart") and root.Position or (camera and camera.CFrame.Position)

		for part in next, self.TrackedObjects do
			if not part.Parent then
				self.ManualObjects[part] = nil
				self.ProviderObjects[part] = nil
				self.FolderObjects[part] = nil

				self:SyncObject(part)
			else
				self:Update(part, camera, origin)
			end
		end
	end)
end

function ObjectDrawingModule:Enable()
	if self.Enabled then
		return
	end

	self.Enabled = true

	if self.Folder then
		self.Connections[1] = self.Folder.ChildAdded:Connect(function(part)
			if IsObject(part) then
				self.FolderObjects[part] = true

				self:SyncObject(part)
			end
		end)

		self.Connections[2] = self.Folder.ChildRemoved:Connect(function(part)
			self.FolderObjects[part] = nil

			self:SyncObject(part)
		end)
	end

	self:Refresh()
	self:Render()
end

function ObjectDrawingModule:Disable()
	self.Enabled = false

	if self.RenderConnection then
		self.RenderConnection:Disconnect()
		self.RenderConnection = nil
	end

	for _, connection in next, self.Connections do
		connection:Disconnect()
	end

	self.Connections = {}

	self:Remove()

	self.FolderObjects = {}
	self.ProviderObjects = {}

	for part in next, self.TrackedObjects do
		if not self.ManualObjects[part] then
			self.TrackedObjects[part] = nil
		end
	end
end

return ObjectDrawingModule
