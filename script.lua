-- ESP Script with Shadow Lib GUI
-- Features: Skeleton ESP, Box ESP, Health Bars

local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- ESP Configuration
local ESPConfig = {
    Enabled = false,
    BoxESP = false,
    HealthBar = false,
    TeamCheck = false,
    ShowDistance = false,
    MaxDistance = 1000,
    BoxColor = Color3.fromRGB(255, 0, 0),
    HealthColor = Color3.fromRGB(0, 255, 0)
}

-- Aimbot Configuration
local AimbotConfig = {
    Enabled = false,
    TargetPart = "Head",
    FOVSize = 100,
    Smoothing = 8,
    TeamCheck = true,
    ShowFOV = true,
    MaxDistance = 1000,
    FOVColor = Color3.fromRGB(255, 255, 255)
}

-- ESP Storage
local ESPObjects = {}
local Connections = {}

-- Aimbot Storage
local CurrentTarget = nil
local FOVCircle = nil
local Mouse = LocalPlayer:GetMouse()
local AimbotActive = false
local MouseConnection = nil
local MouseUpConnection = nil

-- Arsenal Weapon Modifications
local WeaponMods = {
    InfiniteAmmo = false,
    NoSpread = false,
    NoRecoil = false
}

local OriginalWeaponStats = {}

-- Target Parts List
local TargetParts = {
    "Head",
    "Torso", 
    "UpperTorso",
    "HumanoidRootPart",
    "Left Arm",
    "LeftUpperArm",
    "Right Arm",
    "RightUpperArm"
}


-- Arsenal Weapon Functions
local function getWeaponTool()
    local character = LocalPlayer.Character
    if not character then return nil end
    
    for _, tool in pairs(character:GetChildren()) do
        if tool:IsA("Tool") and tool:FindFirstChild("GunStates") then
            return tool
        end
    end
    return nil
end

local function modifyWeapon()
    local weapon = getWeaponTool()
    if not weapon then return end
    
    local gunStates = weapon:FindFirstChild("GunStates")
    local gunScripts = weapon:FindFirstChild("GunScript_Server")
    
    if gunStates then
        -- Store original values if not already stored
        if not OriginalWeaponStats[weapon.Name] then
            OriginalWeaponStats[weapon.Name] = {
                MaxAmmo = gunStates:FindFirstChild("MaxAmmo") and gunStates.MaxAmmo.Value or 30,
                CurrentAmmo = gunStates:FindFirstChild("CurrentAmmo") and gunStates.CurrentAmmo.Value or 30,
                Spread = gunStates:FindFirstChild("Spread") and gunStates.Spread.Value or 0,
                RecoilControl = gunStates:FindFirstChild("RecoilControl") and gunStates.RecoilControl.Value or 1
            }
        end
        
        -- Apply infinite ammo
        if WeaponMods.InfiniteAmmo then
            if gunStates:FindFirstChild("MaxAmmo") then
                gunStates.MaxAmmo.Value = 9999
            end
            if gunStates:FindFirstChild("CurrentAmmo") then
                gunStates.CurrentAmmo.Value = 9999
            end
            if gunStates:FindFirstChild("StoredAmmo") then
                gunStates.StoredAmmo.Value = 9999
            end
        end
        
        -- Apply no spread
        if WeaponMods.NoSpread then
            if gunStates:FindFirstChild("Spread") then
                gunStates.Spread.Value = 0
            end
            if gunStates:FindFirstChild("MaxSpread") then
                gunStates.MaxSpread.Value = 0
            end
        end
        
        -- Apply no recoil
        if WeaponMods.NoRecoil then
            if gunStates:FindFirstChild("RecoilControl") then
                gunStates.RecoilControl.Value = 0
            end
        end
    end
end

local function restoreWeapon(weapon)
    if not weapon or not OriginalWeaponStats[weapon.Name] then return end
    
    local gunStates = weapon:FindFirstChild("GunStates")
    if gunStates then
        local original = OriginalWeaponStats[weapon.Name]
        
        if gunStates:FindFirstChild("MaxAmmo") then
            gunStates.MaxAmmo.Value = original.MaxAmmo
        end
        if gunStates:FindFirstChild("CurrentAmmo") then
            gunStates.CurrentAmmo.Value = original.CurrentAmmo
        end
        if gunStates:FindFirstChild("Spread") then
            gunStates.Spread.Value = original.Spread
        end
        if gunStates:FindFirstChild("RecoilControl") then
            gunStates.RecoilControl.Value = original.RecoilControl
        end
    end
end

-- Utility Functions
local function createDrawing(type, properties)
    local drawing = Drawing.new(type)
    for property, value in pairs(properties or {}) do
        drawing[property] = value
    end
    return drawing
end

local function getDistance(pos1, pos2)
    return (pos1 - pos2).Magnitude
end

local function worldToScreen(position)
    local screenPoint, onScreen = Camera:WorldToViewportPoint(position)
    return Vector2.new(screenPoint.X, screenPoint.Y), onScreen, screenPoint.Z
end

local function isInFOV(position)
    local screenPos, onScreen = worldToScreen(position)
    if not onScreen then return false end
    
    -- Check distance from screen center instead of mouse position
    local screenSize = Camera.ViewportSize
    local screenCenter = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
    local distance = (screenPos - screenCenter).Magnitude
    return distance <= AimbotConfig.FOVSize
end

local function getCharacterParts(character)
    local parts = {}
    if character then
        parts.Head = character:FindFirstChild("Head")
        parts.Torso = character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
        parts.HumanoidRootPart = character:FindFirstChild("HumanoidRootPart")
        parts.LeftArm = character:FindFirstChild("Left Arm") or character:FindFirstChild("LeftUpperArm")
        parts.RightArm = character:FindFirstChild("Right Arm") or character:FindFirstChild("RightUpperArm")
        parts.LeftLeg = character:FindFirstChild("Left Leg") or character:FindFirstChild("LeftUpperLeg")
        parts.RightLeg = character:FindFirstChild("Right Leg") or character:FindFirstChild("RightUpperLeg")
    end
    return parts
end

-- Aimbot Functions
local function getTargetPart(character, partName)
    if not character then return nil end
    
    -- Handle different part names for R6/R15
    if partName == "Torso" then
        return character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
    elseif partName == "Left Arm" then
        return character:FindFirstChild("Left Arm") or character:FindFirstChild("LeftUpperArm")
    elseif partName == "Right Arm" then
        return character:FindFirstChild("Right Arm") or character:FindFirstChild("RightUpperArm")
    else
        return character:FindFirstChild(partName)
    end
end

local function getClosestTarget()
    if not AimbotConfig.Enabled or not LocalPlayer.Character then return nil end
    
    local localRootPart = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not localRootPart then return nil end
    
    local closestPlayer = nil
    local shortestDistance = math.huge
    
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            -- Team check
            if AimbotConfig.TeamCheck and player.Team == LocalPlayer.Team then
                continue
            end
            
            local targetPart = getTargetPart(player.Character, AimbotConfig.TargetPart)
            if targetPart then
                local distance = getDistance(localRootPart.Position, targetPart.Position)
                
                -- Distance check
                if distance <= AimbotConfig.MaxDistance then
                    -- FOV check
                    if isInFOV(targetPart.Position) then
                        local screenPos = worldToScreen(targetPart.Position)
                        local screenSize = Camera.ViewportSize
                        local screenCenter = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
                        local screenDistance = (screenPos - screenCenter).Magnitude
                        if screenDistance < shortestDistance then
                            shortestDistance = screenDistance
                            closestPlayer = player
                        end
                    end
                end
            end
        end
    end
    
    return closestPlayer
end

local function smoothAim(targetPosition)
    if not targetPosition then return end
    
    local camera = workspace.CurrentCamera
    if not camera then return end
    
    -- Calculate target CFrame
    local targetCFrame = CFrame.lookAt(camera.CFrame.Position, targetPosition)
    
    -- Apply smoothing - Convert smoothing value to proper range
    -- Lower values = smoother/slower, Higher values = snappier/faster
    local smoothFactor = math.min(math.max(AimbotConfig.Smoothing / 20, 0.05), 1.0)
    
    -- Lerp between current and target camera orientation
    local newCFrame = camera.CFrame:Lerp(targetCFrame, smoothFactor)
    
    -- Apply the smoothed camera movement
    camera.CFrame = newCFrame
end

local function updateFOVCircle()
    if not FOVCircle then
        FOVCircle = createDrawing("Circle", {
            Color = AimbotConfig.FOVColor,
            Thickness = 2,
            Transparency = 1,
            Filled = false,
            Radius = AimbotConfig.FOVSize,
            NumSides = 50
        })
    end
    
    FOVCircle.Visible = AimbotConfig.ShowFOV and AimbotConfig.Enabled
    if FOVCircle.Visible then
        -- Center the FOV circle on screen
        local screenSize = Camera.ViewportSize
        FOVCircle.Position = Vector2.new(screenSize.X / 2, screenSize.Y / 2)
        FOVCircle.Radius = AimbotConfig.FOVSize
        FOVCircle.Color = AimbotConfig.FOVColor
    end
end

local function setupKeybinds()
    -- Clean up existing connections
    if MouseConnection then
        MouseConnection:Disconnect()
        MouseConnection = nil
    end
    if MouseUpConnection then
        MouseUpConnection:Disconnect()
        MouseUpConnection = nil
    end
    
    if not AimbotConfig.Enabled then return end
    
    -- Always use Right Mouse Button (MouseButton2)
    MouseConnection = Mouse.Button2Down:Connect(function()
        AimbotActive = true
    end)
    MouseUpConnection = Mouse.Button2Up:Connect(function()
        AimbotActive = false
    end)
    
    print("Aimbot bound to Right Mouse Button")
end

local function updateAimbot()
    if not AimbotConfig.Enabled then
        CurrentTarget = nil
        if FOVCircle then
            FOVCircle.Visible = false
        end
        return
    end
    
    -- Update FOV circle
    updateFOVCircle()
    
    -- Only aim when keybind is active
    if AimbotActive then
        local target = getClosestTarget()
        CurrentTarget = target
        
        if target and target.Character then
            local targetPart = getTargetPart(target.Character, AimbotConfig.TargetPart)
            if targetPart then
                smoothAim(targetPart.Position)
            end
        end
    else
        CurrentTarget = nil
    end
end

-- ESP Creation Functions

local function createBoxESP(player)
    local box = {
        TopLine = createDrawing("Line", {Color = Color3.fromRGB(255, 255, 255), Thickness = 2, Transparency = 1}),
        BottomLine = createDrawing("Line", {Color = Color3.fromRGB(255, 255, 255), Thickness = 2, Transparency = 1}),
        LeftLine = createDrawing("Line", {Color = Color3.fromRGB(255, 255, 255), Thickness = 2, Transparency = 1}),
        RightLine = createDrawing("Line", {Color = Color3.fromRGB(255, 255, 255), Thickness = 2, Transparency = 1}),
        Fill = createDrawing("Square", {Color = Color3.fromRGB(0, 0, 0), Thickness = 1, Transparency = 0.3, Filled = true})
    }
    return box
end

local function createHealthBar(player)
    local healthBar = {
        Background = createDrawing("Square", {Color = Color3.fromRGB(0, 0, 0), Thickness = 1, Transparency = 0.8, Filled = true}),
        Bar = createDrawing("Square", {Color = ESPConfig.HealthColor, Thickness = 1, Transparency = 1, Filled = true})
    }
    return healthBar
end

local function createNameTag(player)
    return createDrawing("Text", {
        Color = Color3.fromRGB(255, 255, 255),
        Size = 14,
        Center = true,
        Outline = true,
        Font = 2,
        Text = player.Name
    })
end

-- ESP Update Functions

local function updateBoxESP(player, box)
    if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then 
        -- Hide all box elements if character doesn't exist
        box.TopLine.Visible = false
        box.BottomLine.Visible = false
        box.LeftLine.Visible = false
        box.RightLine.Visible = false
        box.Fill.Visible = false
        return 
    end
    
    local rootPart = player.Character.HumanoidRootPart
    local humanoid = player.Character:FindFirstChild("Humanoid")
    local head = player.Character:FindFirstChild("Head")
    if not humanoid or not head then 
        -- Hide all box elements if missing parts
        box.TopLine.Visible = false
        box.BottomLine.Visible = false
        box.LeftLine.Visible = false
        box.RightLine.Visible = false
        box.Fill.Visible = false
        return 
    end
    
    if not ESPConfig.BoxESP then
        box.TopLine.Visible = false
        box.BottomLine.Visible = false
        box.LeftLine.Visible = false
        box.RightLine.Visible = false
        box.Fill.Visible = false
        return
    end
    
    -- Calculate actual player bounding box in 3D world space
    local headTop = head.Position + Vector3.new(0, head.Size.Y/2, 0)
    local rootBottom = rootPart.Position - Vector3.new(0, rootPart.Size.Y/2 + 2.5, 0) -- Account for legs
    
    -- Get torso/upper torso for width calculation
    local torso = player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
    local characterWidth = torso and torso.Size.X * 1.2 or 4 -- Default width with padding
    
    -- Project key points to screen space
    local headScreenPos, headOnScreen = worldToScreen(headTop)
    local bottomScreenPos, bottomOnScreen = worldToScreen(rootBottom)
    local leftWorldPos = rootPart.Position + rootPart.CFrame.RightVector * (-characterWidth/2)
    local rightWorldPos = rootPart.Position + rootPart.CFrame.RightVector * (characterWidth/2)
    local leftScreenPos, leftOnScreen = worldToScreen(leftWorldPos)
    local rightScreenPos, rightOnScreen = worldToScreen(rightWorldPos)
    
    -- Check if player is visible on screen
    if not (headOnScreen and bottomOnScreen and leftOnScreen and rightOnScreen) then
        box.TopLine.Visible = false
        box.BottomLine.Visible = false
        box.LeftLine.Visible = false
        box.RightLine.Visible = false
        box.Fill.Visible = false
        return
    end
    
    -- Calculate screen-space bounding box that perfectly fits the player
    local left = math.min(leftScreenPos.X, rightScreenPos.X)
    local right = math.max(leftScreenPos.X, rightScreenPos.X)
    local top = headScreenPos.Y
    local bottom = bottomScreenPos.Y
    
    -- Ensure minimum size for very distant players
    local boxWidth = math.max(right - left, 20)
    local boxHeight = math.max(bottom - top, 30)
    
    -- Recalculate bounds with minimum size
    local centerX = (left + right) / 2
    local centerY = (top + bottom) / 2
    left = centerX - boxWidth/2
    right = centerX + boxWidth/2
    top = centerY - boxHeight/2
    bottom = centerY + boxHeight/2
    
    -- Always update visibility
    box.TopLine.Visible = true
    box.BottomLine.Visible = true
    box.LeftLine.Visible = true
    box.RightLine.Visible = true
    box.Fill.Visible = true
    
    -- Draw 2D box fill (behind the outline)
    box.Fill.Position = Vector2.new(left, top)
    box.Fill.Size = Vector2.new(boxWidth, boxHeight)
    
    -- Draw 2D box outline
    box.TopLine.From = Vector2.new(left, top)
    box.TopLine.To = Vector2.new(right, top)
    
    box.BottomLine.From = Vector2.new(left, bottom)
    box.BottomLine.To = Vector2.new(right, bottom)
    
    box.LeftLine.From = Vector2.new(left, top)
    box.LeftLine.To = Vector2.new(left, bottom)
    
    box.RightLine.From = Vector2.new(right, top)
    box.RightLine.To = Vector2.new(right, bottom)
end

local function updateHealthBar(player, healthBar)
    -- Always hide first (fix caching)
    healthBar.Background.Visible = false
    healthBar.Bar.Visible = false
    
    if not player.Character or not player.Character:FindFirstChild("Humanoid") or not ESPConfig.HealthBar then 
        return 
    end
    
    local rootPart = player.Character.HumanoidRootPart
    local humanoid = player.Character:FindFirstChild("Humanoid")
    local head = player.Character:FindFirstChild("Head")
    if not humanoid or not head then return end
    
    -- Calculate same bounding box as the ESP box for perfect alignment
    local headTop = head.Position + Vector3.new(0, head.Size.Y/2, 0)
    local rootBottom = rootPart.Position - Vector3.new(0, rootPart.Size.Y/2 + 2.5, 0) -- Account for legs
    
    -- Get torso/upper torso for width calculation
    local torso = player.Character:FindFirstChild("Torso") or player.Character:FindFirstChild("UpperTorso")
    local characterWidth = torso and torso.Size.X * 1.2 or 4 -- Default width with padding
    
    -- Project key points to screen space
    local headScreenPos, headOnScreen = worldToScreen(headTop)
    local bottomScreenPos, bottomOnScreen = worldToScreen(rootBottom)
    local leftWorldPos = rootPart.Position + rootPart.CFrame.RightVector * (-characterWidth/2)
    local rightWorldPos = rootPart.Position + rootPart.CFrame.RightVector * (characterWidth/2)
    local leftScreenPos, leftOnScreen = worldToScreen(leftWorldPos)
    local rightScreenPos, rightOnScreen = worldToScreen(rightWorldPos)
    
    -- Check if player is visible on screen
    if not (headOnScreen and bottomOnScreen and leftOnScreen and rightOnScreen) then
        return
    end
    
    -- Calculate screen-space bounding box that perfectly fits the player
    local left = math.min(leftScreenPos.X, rightScreenPos.X)
    local right = math.max(leftScreenPos.X, rightScreenPos.X)
    local top = headScreenPos.Y
    local bottom = bottomScreenPos.Y
    
    -- Ensure minimum size for very distant players
    local boxWidth = math.max(right - left, 20)
    local boxHeight = math.max(bottom - top, 30)
    
    -- Recalculate bounds with minimum size
    local centerX = (left + right) / 2
    local centerY = (top + bottom) / 2
    left = centerX - boxWidth/2
    right = centerX + boxWidth/2
    top = centerY - boxHeight/2
    bottom = centerY + boxHeight/2
    
    local healthPercent = humanoid.Health / humanoid.MaxHealth
    
    -- Health bar dimensions (4px wide, spaced from box)
    local barX = left - 8 -- 4px gap from left side of box
    local barY = top
    local barWidth = 4 -- 4px wide
    local barHeight = boxHeight
    
    -- Background (thin black outline)
    healthBar.Background.Visible = true
    healthBar.Background.Position = Vector2.new(barX, barY)
    healthBar.Background.Size = Vector2.new(barWidth, barHeight)
    
    -- Health bar (colored, vertical)
    healthBar.Bar.Visible = true
    -- Health bar fills from bottom to top
    local healthBarHeight = barHeight * healthPercent
    healthBar.Bar.Position = Vector2.new(barX, barY + barHeight - healthBarHeight)
    healthBar.Bar.Size = Vector2.new(barWidth, healthBarHeight)
    
    -- Health color based on percentage
    if healthPercent > 0.7 then
        healthBar.Bar.Color = Color3.fromRGB(0, 255, 0)
    elseif healthPercent > 0.3 then
        healthBar.Bar.Color = Color3.fromRGB(255, 255, 0)
    else
        healthBar.Bar.Color = Color3.fromRGB(255, 0, 0)
    end
end

local function updateNameTag(player, nameTag)
    -- Names are disabled - always hide
    nameTag.Visible = false
end

-- Player Management
local function addPlayer(player)
    if player == LocalPlayer then return end
    
    local espData = {
        Box = createBoxESP(player),
        HealthBar = createHealthBar(player),
        NameTag = createNameTag(player)
    }
    
    ESPObjects[player] = espData
end

local function removePlayer(player)
    local espData = ESPObjects[player]
    if not espData then return end
    
    -- Clean up box
    espData.Box.TopLine:Remove()
    espData.Box.BottomLine:Remove()
    espData.Box.LeftLine:Remove()
    espData.Box.RightLine:Remove()
    espData.Box.Fill:Remove()
    
    -- Clean up health bar
    espData.HealthBar.Background:Remove()
    espData.HealthBar.Bar:Remove()
    
    -- Clean up name tag
    espData.NameTag:Remove()
    
    ESPObjects[player] = nil
end

-- Helper function to hide all ESP for a player
local function hidePlayerESP(espData)
    -- Hide box
    espData.Box.TopLine.Visible = false
    espData.Box.BottomLine.Visible = false
    espData.Box.LeftLine.Visible = false
    espData.Box.RightLine.Visible = false
    espData.Box.Fill.Visible = false
    
    -- Hide health bar
    espData.HealthBar.Background.Visible = false
    espData.HealthBar.Bar.Visible = false
    
    -- Hide name tag
    espData.NameTag.Visible = false
end

-- Main ESP Update Loop
local function updateESP()
    -- Always update all players regardless of ESP state (fix caching)
    for player, espData in pairs(ESPObjects) do
        local shouldShow = ESPConfig.Enabled and 
                          player.Character and 
                          player.Character:FindFirstChild("HumanoidRootPart")
        
        if shouldShow then
            local distance = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") and
                           (LocalPlayer.Character.HumanoidRootPart.Position - player.Character.HumanoidRootPart.Position).Magnitude or math.huge
            
            local inRange = distance <= ESPConfig.MaxDistance
            local teamValid = not ESPConfig.TeamCheck or player.Team ~= LocalPlayer.Team
            
            if inRange and teamValid then
                -- Update ESP normally
                updateBoxESP(player, espData.Box)
                updateHealthBar(player, espData.HealthBar)
                updateNameTag(player, espData.NameTag)
            else
                -- Force hide all ESP (distance/team check failed)
                hidePlayerESP(espData)
            end
        else
            -- Force hide all ESP (ESP disabled or no character)
            hidePlayerESP(espData)
        end
    end
end

-- Initialize existing players
for _, player in pairs(Players:GetPlayers()) do
    addPlayer(player)
end

-- Connect events
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(removePlayer)

-- Weapon modification update function
local function updateWeaponMods()
    if WeaponMods.InfiniteAmmo or WeaponMods.NoSpread or WeaponMods.NoRecoil then
        modifyWeapon()
    end
end

-- Main update connections
Connections.UpdateESP = RunService.Heartbeat:Connect(updateESP)
Connections.UpdateAimbot = RunService.Heartbeat:Connect(updateAimbot)
Connections.UpdateWeaponMods = RunService.Heartbeat:Connect(updateWeaponMods)

-- GUI Creation
local Window = Rayfield:CreateWindow({
   Name = ".gg/playdirty",
   LoadingTitle = "Loading PlayDirty Script",
   LoadingSubtitle = "by @adminpd on discord",
   ConfigurationSaving = {
      Enabled = true,
      FolderName = "ESPScript",
      FileName = "ESPConfig"
   },
   Discord = {
      Enabled = false
   },
   KeySystem = false
})

local AimbotTab = Window:CreateTab("Aimbot", 4483362458)
local ESPTab = Window:CreateTab("ESP Settings", 4483362458)
local MiscTab = Window:CreateTab("Misc", 4483362458)
local ConfigTab = Window:CreateTab("Configuration", 4483362458)

-- Aimbot Controls
local AimbotToggle = AimbotTab:CreateToggle({
   Name = "Enable Aimbot",
   CurrentValue = false,
   Flag = "AimbotToggle",
   Callback = function(Value)
       AimbotConfig.Enabled = Value
       if Value then
           setupKeybinds()
       else
           CurrentTarget = nil
           AimbotActive = false
           if FOVCircle then
               FOVCircle.Visible = false
           end
           -- Clean up connections
           if MouseConnection then
               MouseConnection:Disconnect()
               MouseConnection = nil
           end
           if MouseUpConnection then
               MouseUpConnection:Disconnect()
               MouseUpConnection = nil
           end
       end
   end,
})

-- Keybind is hardcoded to Right Mouse Button

local TargetPartDropdown = AimbotTab:CreateDropdown({
   Name = "Target Part",
   Options = TargetParts,
   CurrentOption = "Head",
   Flag = "TargetPart",
   Callback = function(Option)
       AimbotConfig.TargetPart = Option
   end,
})

local FOVSlider = AimbotTab:CreateSlider({
   Name = "FOV Size",
   Range = {20, 500},
   Increment = 5,
   Suffix = "px",
   CurrentValue = 100,
   Flag = "FOVSize",
   Callback = function(Value)
       AimbotConfig.FOVSize = Value
   end,
})

local SmoothingSlider = AimbotTab:CreateSlider({
   Name = "Smoothing",
   Range = {1, 20},
   Increment = 0.5,
   Suffix = "x",
   CurrentValue = 8,
   Flag = "Smoothing",
   Callback = function(Value)
       AimbotConfig.Smoothing = Value
       print("Smoothing set to:", Value, "(Factor:", Value/20, ")")
   end,
})

local DebugButton = AimbotTab:CreateButton({
   Name = "Test Aimbot (Debug)",
   Callback = function()
       if AimbotConfig.Enabled then
           local target = getClosestTarget()
           if target then
               Rayfield:Notify({
                  Title = "Aimbot Debug",
                  Content = "Target Found: " .. target.Name,
                  Duration = 2,
                  Image = 4483362458,
               })
           else
               Rayfield:Notify({
                  Title = "Aimbot Debug",
                  Content = "No valid targets in FOV",
                  Duration = 2,
                  Image = 4483362458,
               })
           end
       else
           Rayfield:Notify({
              Title = "Aimbot Debug",
              Content = "Aimbot is disabled",
              Duration = 2,
              Image = 4483362458,
           })
       end
   end,
})

local ShowFOVToggle = AimbotTab:CreateToggle({
   Name = "Show FOV Circle",
   CurrentValue = true,
   Flag = "ShowFOV",
   Callback = function(Value)
       AimbotConfig.ShowFOV = Value
       if FOVCircle then
           FOVCircle.Visible = Value and AimbotConfig.Enabled
       end
   end,
})

local TeamCheckToggle = AimbotTab:CreateToggle({
   Name = "Team Check",
   CurrentValue = true,
   Flag = "TeamCheck",
   Callback = function(Value)
       AimbotConfig.TeamCheck = Value
   end,
})

local MaxDistanceSlider = AimbotTab:CreateSlider({
   Name = "Max Distance",
   Range = {100, 2000},
   Increment = 50,
   Suffix = "studs",
   CurrentValue = 1000,
   Flag = "MaxDistance",
   Callback = function(Value)
       AimbotConfig.MaxDistance = Value
   end,
})

-- ESP Controls
local ESPToggle = ESPTab:CreateToggle({
   Name = "Enable ESP",
   CurrentValue = false,
   Flag = "ESPToggle",
   Callback = function(Value)
       ESPConfig.Enabled = Value
       if not Value then
           -- Hide all ESP when disabled
           for player, espData in pairs(ESPObjects) do
               espData.Box.TopLine.Visible = false
               espData.Box.BottomLine.Visible = false
               espData.Box.LeftLine.Visible = false
               espData.Box.RightLine.Visible = false
               espData.Box.Fill.Visible = false
               espData.HealthBar.Background.Visible = false
               espData.HealthBar.Bar.Visible = false
               espData.NameTag.Visible = false
           end
       end
   end,
})


local BoxToggle = ESPTab:CreateToggle({
   Name = "Box ESP",
   CurrentValue = false,
   Flag = "BoxESP",
   Callback = function(Value)
       ESPConfig.BoxESP = Value
   end,
})

local HealthToggle = ESPTab:CreateToggle({
   Name = "Health Bars",
   CurrentValue = false,
   Flag = "HealthBars",
   Callback = function(Value)
       ESPConfig.HealthBar = Value
   end,
})

local ESPTeamToggle = ESPTab:CreateToggle({
   Name = "Team Check",
   CurrentValue = false,
   Flag = "ESPTeamCheck",
   Callback = function(Value)
       ESPConfig.TeamCheck = Value
   end,
})

-- Misc Controls (Arsenal)
local InfiniteAmmoToggle = MiscTab:CreateToggle({
   Name = "Infinite Ammo",
   CurrentValue = false,
   Flag = "InfiniteAmmo",
   Callback = function(Value)
       WeaponMods.InfiniteAmmo = Value
       if Value then
           modifyWeapon()
           Rayfield:Notify({
              Title = "Arsenal Mod",
              Content = "Infinite Ammo enabled!",
              Duration = 2,
              Image = 4483362458,
           })
       end
   end,
})

local NoSpreadToggle = MiscTab:CreateToggle({
   Name = "No Spread",
   CurrentValue = false,
   Flag = "NoSpread",
   Callback = function(Value)
       WeaponMods.NoSpread = Value
       if Value then
           modifyWeapon()
           Rayfield:Notify({
              Title = "Arsenal Mod",
              Content = "No Spread enabled!",
              Duration = 2,
              Image = 4483362458,
           })
       end
   end,
})

local NoRecoilToggle = MiscTab:CreateToggle({
   Name = "No Recoil",
   CurrentValue = false,
   Flag = "NoRecoil",
   Callback = function(Value)
       WeaponMods.NoRecoil = Value
       if Value then
           modifyWeapon()
           Rayfield:Notify({
              Title = "Arsenal Mod",
              Content = "No Recoil enabled!",
              Duration = 2,
              Image = 4483362458,
           })
       end
   end,
})

-- Distance toggle removed since names are disabled

-- Configuration
local ESPDistanceSlider = ConfigTab:CreateSlider({
   Name = "ESP Max Distance",
   Range = {100, 2000},
   Increment = 50,
   Suffix = "studs",
   CurrentValue = 1000,
   Flag = "ESPMaxDistance",
   Callback = function(Value)
       ESPConfig.MaxDistance = Value
   end,
})

local ResetButton = ConfigTab:CreateButton({
   Name = "Reset ESP",
   Callback = function()
       -- Remove all current ESP
       for player, _ in pairs(ESPObjects) do
           removePlayer(player)
       end
       
       -- Re-add all players
       for _, player in pairs(Players:GetPlayers()) do
           addPlayer(player)
       end
       
       Rayfield:Notify({
          Title = "ESP Reset",
          Content = "ESP has been reset successfully!",
          Duration = 3,
          Image = 4483362458,
       })
   end,
})

-- Notification when loaded
Rayfield:Notify({
   Title = "PlayDirty Semi-Universal",
   Content = "Script loaded successfully! Enjoy!",
   Duration = 5,
   Image = 4483362458,
})

print("ESP & Aimbot Script loaded successfully!")
print("Powered by Rayfield Interface Suite")
