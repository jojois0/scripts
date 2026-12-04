if not game:IsLoaded() then
    game.Loaded:Wait()
end

local cloneref = cloneref or function(o) return o end
local queue_on_teleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
local genv = (getgenv and getgenv()) or _G

if queue_on_teleport and not genv.moveassist_queued then
    genv.moveassist_queued = true
    queue_on_teleport([[
        loadstring(game:HttpGet("https://raw.githubusercontent.com/jojois0/scripts/refs/heads/main/rochess/1.lua"))()
    ]])
end

local services = setmetatable({}, {
    __index = function(self, service)
        local s = cloneref(game:GetService(service))
        rawset(self, service, s)
        return s
    end
})

local players = services.Players
local userinputservice = services.UserInputService
local replicatedstorage = services.ReplicatedStorage
local localplayer = players.LocalPlayer

local app = require(replicatedstorage:WaitForChild("ChessClient"):WaitForChild("App"))
local mastermindbotplayer = require(replicatedstorage:WaitForChild("Chess"):WaitForChild("VortexBot"))
local boardhelper = require(replicatedstorage:WaitForChild("Chess"):WaitForChild("Engine"))

-- variables
local lasttimeplayed = -1
local dragging       = false
local dragstart      = nil
local panelstartpos  = nil
local connections    = {}
local ratings        = { 1200, 1600, 2000, 2500 }
local ratingidx      = 1

-- prevent duplicate guis
local guiparent = (gethui and gethui()) or localplayer:WaitForChild("PlayerGui")
local existing = guiparent:FindFirstChild("MoveAssist")
if existing then
    existing:Destroy()
end

-- gui
local gui = Instance.new("ScreenGui")
gui.Name = "MoveAssist"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = guiparent

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(190, 70)
panel.Position = UDim2.fromOffset(12, 68)
panel.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
panel.BorderSizePixel = 1
panel.BorderColor3 = Color3.fromRGB(55, 55, 60)
panel.Active = true
panel.Parent = gui

local titlebar = Instance.new("Frame")
titlebar.Size = UDim2.new(1, 0, 0, 22)
titlebar.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
titlebar.BorderSizePixel = 0
titlebar.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -64, 1, 0)
title.Position = UDim2.fromOffset(8, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Code
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(200, 200, 200)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "move assist"
title.Parent = titlebar

local ratingbtn = Instance.new("TextButton")
ratingbtn.Size = UDim2.fromOffset(36, 22)
ratingbtn.Position = UDim2.new(1, -56, 0, 0)
ratingbtn.BackgroundTransparency = 1
ratingbtn.Font = Enum.Font.Code
ratingbtn.TextSize = 12
ratingbtn.TextColor3 = Color3.fromRGB(160, 160, 160)
ratingbtn.Text = tostring(ratings[ratingidx])
ratingbtn.Parent = titlebar

local close = Instance.new("TextButton")
close.Size = UDim2.fromOffset(20, 22)
close.Position = UDim2.new(1, -20, 0, 0)
close.BackgroundTransparency = 1
close.Font = Enum.Font.Code
close.TextSize = 14
close.TextColor3 = Color3.fromRGB(200, 200, 200)
close.Text = "X"
close.Parent = titlebar

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -16, 1, -28)
status.Position = UDim2.fromOffset(8, 28)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Code
status.TextSize = 15
status.TextColor3 = Color3.fromRGB(255, 255, 255)
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextYAlignment = Enum.TextYAlignment.Top
status.Text = "Join a Game"
status.Parent = panel

table.insert(connections, ratingbtn.MouseButton1Click:Connect(function()
    ratingidx = (ratingidx % #ratings) + 1
    ratingbtn.Text = tostring(ratings[ratingidx])
    lasttimeplayed = -1
end))

table.insert(connections, titlebar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging      = true
        dragstart     = input.Position
        panelstartpos = panel.Position
    end
end))

table.insert(connections, userinputservice.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragstart
        panel.Position = UDim2.new(panelstartpos.X.Scale, panelstartpos.X.Offset + d.X, panelstartpos.Y.Scale, panelstartpos.Y.Offset + d.Y)
    end
end))

table.insert(connections, userinputservice.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end))

close.MouseButton1Click:Connect(function()
    pcall(function() app.board:setArrow("best", nil) end)
    for _, c in ipairs(connections) do
        c:Disconnect()
    end
    gui:Destroy()
end)


-- logic / the main stuff

local function cleararrow()
    pcall(function() app.board:setArrow("best", nil) end)
end

task.spawn(function()
    while task.wait(0.25) do
        if not gui.Parent then
            cleararrow()
            break
        end

        local sexsision = app.session

        if not sexsision or sexsision.kind ~= "online" or sexsision.over then
            status.Text = "Join a Game"
            if lasttimeplayed ~= -1 then
                cleararrow()
                lasttimeplayed = -1
            end

        elseif not sexsision:isMyTurn() then
            if #sexsision.ucis ~= lasttimeplayed then
                cleararrow()
                lasttimeplayed = -1
            end
            status.Text = "Wait for your turn"

        elseif #sexsision.ucis ~= lasttimeplayed then
            status.Text = "Thinking..."
            local ok, thesigmamove = pcall(function()
                return mastermindbotplayer.think(sexsision.startFen, table.clone(sexsision.ucis), { rating = ratings[ratingidx] }, {})
            end)

            if ok and type(thesigmamove) == "string" and #thesigmamove >= 4 then
                local whereitwas, whereitgoes = thesigmamove:sub(1, 2), thesigmamove:sub(3, 4)
                local promo = thesigmamove:sub(5, 5)

                pcall(function()
                    app.board:setArrow("best", boardhelper.algToIndex64(whereitwas), boardhelper.algToIndex64(whereitgoes), Color3.fromRGB(120, 230, 130), 0.2)
                end)

                lasttimeplayed = #sexsision.ucis
                status.Text = promo ~= "" and (whereitwas .. " > " .. whereitgoes .. " (" .. promo:upper() .. ")") or (whereitwas .. " > " .. whereitgoes)
            else
                status.Text = "No move found"
            end
        end
    end
end)
