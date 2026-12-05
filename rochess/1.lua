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
local worksvc = services.Workspace
local localplayer = players.LocalPlayer

local app = require(replicatedstorage:WaitForChild("ChessClient"):WaitForChild("App"))
local mastermindbotplayer = require(replicatedstorage:WaitForChild("Chess"):WaitForChild("VortexBot"))
local boardhelper = require(replicatedstorage:WaitForChild("Chess"):WaitForChild("Engine"))

-- variables
local lastsession    = nil
local lasttimeplayed = -1
local lastturn       = nil
local dragging       = false
local draginput      = nil
local dragstart      = nil
local panelstartpos  = nil
local connections    = {}
local ratings        = { 1600, 2000, 2500, 3000 }
local ratingidx      = 1
local allowallmodes  = true
local showthreat     = true
local running        = true

local colorbest      = Color3.fromRGB(80, 160, 255)
local startfen       = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

local promoicons = {
    q = "♛",
    r = "♜",
    b = "♝",
    n = "♞",
}

local openingbook = {
    [""] = "e2e4",
    ["e2e4"] = "c7c5",
    ["e2e4 e7e5"] = "g1f3",
    ["e2e4 e7e5 g1f3"] = "b8c6",
    ["e2e4 e7e5 g1f3 b8c6"] = "f1b5",
    ["e2e4 c7c5"] = "g1f3",
    ["e2e4 c7c5 g1f3"] = "d7d6",
    ["e2e4 c7c5 g1f3 d7d6"] = "d2d4",
    ["e2e4 e7e6"] = "d2d4",
    ["e2e4 c7c6"] = "d2d4",
    ["d2d4"] = "g8f6",
    ["d2d4 d7d5"] = "c2c4",
    ["d2d4 d7d5 c2c4"] = "e7e6",
    ["d2d4 g8f6"] = "c2c4",
    ["d2d4 g8f6 c2c4"] = "e7e6",
    ["c2c4"] = "e7e5",
    ["g1f3"] = "d7d5",
}

-- prevent duplicate guis
local guiparent = localplayer:WaitForChild("PlayerGui")
if gethui then
    local ok, hui = pcall(gethui)
    if ok and hui and pcall(function() return hui.Name end) then
        guiparent = hui
    end
end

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
panel.Size = UDim2.fromOffset(225, 70)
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
titlebar.Active = true
titlebar.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -128, 1, 0)
title.Position = UDim2.fromOffset(8, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Code
title.TextSize = 13
title.TextColor3 = Color3.fromRGB(200, 200, 200)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "move assist"
title.Parent = titlebar

local recalcbtn = Instance.new("TextButton")
recalcbtn.Size = UDim2.fromOffset(18, 22)
recalcbtn.Position = UDim2.new(1, -120, 0, 0)
recalcbtn.BackgroundTransparency = 1
recalcbtn.Font = Enum.Font.Code
recalcbtn.TextSize = 12
recalcbtn.TextColor3 = Color3.fromRGB(160, 160, 160)
recalcbtn.Text = "r"
recalcbtn.Parent = titlebar

local threatbtn = Instance.new("TextButton")
threatbtn.Size = UDim2.fromOffset(18, 22)
threatbtn.Position = UDim2.new(1, -102, 0, 0)
threatbtn.BackgroundTransparency = 1
threatbtn.Font = Enum.Font.Code
threatbtn.TextSize = 12
threatbtn.TextColor3 = colorbest
threatbtn.Text = "t"
threatbtn.Parent = titlebar

local modebtn = Instance.new("TextButton")
modebtn.Size = UDim2.fromOffset(28, 22)
modebtn.Position = UDim2.new(1, -84, 0, 0)
modebtn.BackgroundTransparency = 1
modebtn.Font = Enum.Font.Code
modebtn.TextSize = 12
modebtn.TextColor3 = Color3.fromRGB(160, 160, 160)
modebtn.Text = "all"
modebtn.Parent = titlebar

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

local promobadge = Instance.new("TextLabel")
promobadge.Name = "PromoBadge"
promobadge.Size = UDim2.fromOffset(26, 26)
promobadge.AnchorPoint = Vector2.new(0.5, 0.5)
promobadge.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
promobadge.BackgroundTransparency = 0.1
promobadge.BorderSizePixel = 0
promobadge.Font = Enum.Font.SourceSansBold
promobadge.TextSize = 20
promobadge.Visible = false
promobadge.ZIndex = 10
promobadge.Parent = gui

local promocorner = Instance.new("UICorner")
promocorner.CornerRadius = UDim.new(1, 0)
promocorner.Parent = promobadge

local promostroke = Instance.new("UIStroke")
promostroke.Thickness = 1.5
promostroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
promostroke.Color = colorbest
promostroke.Parent = promobadge

local function setstatus(txt)
    pcall(function()
        if status.Text ~= txt then
            status.Text = txt
        end
    end)
end

local function cleararrows()
    pcall(function()
        app.board:setArrow("best", nil)
        app.board:setArrow("threat", nil)
    end)
    pcall(function()
        promobadge.Visible = false
    end)
end

local function clamppos(x, y)
    local cam = worksvc.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
    local maxx = math.max(0, vp.X - panel.AbsoluteSize.X)
    local maxy = math.max(0, vp.Y - panel.AbsoluteSize.Y)
    panel.Position = UDim2.fromOffset(math.clamp(x, 0, maxx), math.clamp(y, 0, maxy))
end

local cam = worksvc.CurrentCamera
if cam then
    table.insert(connections, cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        clamppos(panel.Position.X.Offset, panel.Position.Y.Offset)
    end))
end

table.insert(connections, recalcbtn.Activated:Connect(function()
    cleararrows()
    lasttimeplayed = -1
    lastturn = nil
end))

table.insert(connections, threatbtn.Activated:Connect(function()
    showthreat = not showthreat
    threatbtn.TextColor3 = showthreat and colorbest or Color3.fromRGB(95, 95, 100)
    cleararrows()
    lasttimeplayed = -1
    lastturn = nil
end))

table.insert(connections, modebtn.Activated:Connect(function()
    allowallmodes = not allowallmodes
    modebtn.Text = allowallmodes and "all" or "onl"
    lasttimeplayed = -1
    lastturn = nil
end))

table.insert(connections, ratingbtn.Activated:Connect(function()
    ratingidx = (ratingidx % #ratings) + 1
    ratingbtn.Text = tostring(ratings[ratingidx])
    lasttimeplayed = -1
    lastturn = nil
end))

table.insert(connections, titlebar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging      = true
        draginput     = input
        dragstart     = input.Position
        panelstartpos = panel.Position
    end
end))

table.insert(connections, userinputservice.InputChanged:Connect(function(input)
    if dragging and (input == draginput or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local d = input.Position - dragstart
        clamppos(panelstartpos.X.Offset + d.X, panelstartpos.Y.Offset + d.Y)
    end
end))

table.insert(connections, userinputservice.InputEnded:Connect(function(input)
    if input == draginput then
        dragging  = false
        draginput = nil
    end
end))

table.insert(connections, close.Activated:Connect(function()
    running = false
    cleararrows()
    for _, c in ipairs(connections) do
        c:Disconnect()
    end
    gui:Destroy()
end))

-- logic / the main stuff

local function getsquarepos(alg)
    local idx = boardhelper.algToIndex64(alg)
    local board = app.board
    if not board then
        return nil
    end

    local sq = nil
    local containers = { board.squares, board.tiles, board.squareFrames, board.cells }
    for _, c in ipairs(containers) do
        if type(c) == "table" then
            sq = c[idx] or c[alg] or c[tostring(idx)]
            if sq then
                break
            end
        end
    end

    if not sq and typeof(board.frame) == "Instance" then
        sq = board.frame:FindFirstChild(alg, true) or board.frame:FindFirstChild(tostring(idx), true)
    end

    if typeof(sq) == "Instance" then
        if sq:IsA("GuiObject") then
            return sq.AbsolutePosition + sq.AbsoluteSize * 0.5
        elseif sq:IsA("BasePart") then
            local curcam = worksvc.CurrentCamera
            if curcam then
                local pos, onscreen = curcam:WorldToViewportPoint(sq.Position)
                if onscreen then
                    return Vector2.new(pos.X, pos.Y)
                end
            end
        end
    end

    return nil
end

local function showpromobadge(fromsq, tosq, promo)
    local icon = promoicons[promo:lower()]
    if not icon then
        promobadge.Visible = false
        return
    end

    local p1 = getsquarepos(fromsq)
    local p2 = getsquarepos(tosq)
    if not p1 or not p2 then
        promobadge.Visible = false
        return
    end

    local mid = (p1 + p2) * 0.5
    local dir = p2 - p1
    local perp = dir.Magnitude > 1 and Vector2.new(-dir.Y, dir.X).Unit or Vector2.new(1, 0)
    local pos = mid + perp * 22

    local iswhite = tosq:sub(2, 2) == "8"
    promobadge.Text = icon
    promobadge.TextColor3 = iswhite and Color3.fromRGB(245, 245, 248) or Color3.fromRGB(20, 20, 24)
    promobadge.BackgroundColor3 = iswhite and Color3.fromRGB(22, 22, 26) or Color3.fromRGB(225, 225, 232)
    promobadge.Position = UDim2.fromOffset(pos.X, pos.Y)
    promobadge.Visible = true
end

local function drawarrow(tag, move, color)
    if type(move) ~= "string" or #move < 4 then
        return
    end
    local fromsq, tosq = move:sub(1, 2), move:sub(3, 4)
    local promo = move:sub(5, 5)
    pcall(function()
        app.board:setArrow(tag, boardhelper.algToIndex64(fromsq), boardhelper.algToIndex64(tosq), color, 0.2)
    end)
    if promo ~= "" then
        pcall(showpromobadge, fromsq, tosq, promo)
    else
        promobadge.Visible = false
    end
end

local function getbookmove(sexsision, ucis)
    if sexsision.startFen and sexsision.startFen ~= "" and sexsision.startFen ~= startfen then
        return nil
    end
    return openingbook[table.concat(ucis, " ")]
end

local function step()
    local sexsision = app.session

    if not sexsision or (not allowallmodes and sexsision.kind ~= "online") or sexsision.over or type(sexsision.ucis) ~= "table" then
        setstatus("Join a Game")
        if lasttimeplayed ~= -1 or lastturn ~= nil or lastsession ~= nil then
            cleararrows()
            lastsession = nil
            lasttimeplayed = -1
            lastturn = nil
        end
        return
    end

    local movecount = #sexsision.ucis
    local turnok, myturn = pcall(function()
        if type(sexsision.isMyTurn) == "function" then
            return sexsision:isMyTurn()
        end
        return true
    end)
    if not turnok then
        return
    end

    if sexsision == lastsession and movecount == lasttimeplayed and myturn == lastturn then
        return
    end

    cleararrows()
    lastsession = sexsision
    lasttimeplayed = movecount
    lastturn = myturn

    local ucis = table.clone(sexsision.ucis)
    local bookmove = getbookmove(sexsision, ucis)

    if myturn then
        local ok, bestmove = true, bookmove
        if not bestmove then
            setstatus("Thinking...")
            ok, bestmove = pcall(function()
                return mastermindbotplayer.think(sexsision.startFen, ucis, { rating = ratings[ratingidx] }, {})
            end)
        end

        if not running or app.session ~= sexsision or type(sexsision.ucis) ~= "table" or #sexsision.ucis ~= movecount then
            lasttimeplayed = -1
            return
        end

        if ok and type(bestmove) == "string" and #bestmove >= 4 then
            drawarrow("best", bestmove, colorbest)
            local whereitwas, whereitgoes = bestmove:sub(1, 2), bestmove:sub(3, 4)
            local promo = bestmove:sub(5, 5)
            setstatus(promo ~= "" and (whereitwas .. " > " .. whereitgoes .. " (" .. promo:upper() .. ")") or (whereitwas .. " > " .. whereitgoes))
        else
            setstatus("No move found")
        end
    else
        if not showthreat then
            setstatus("Wait for your turn")
            return
        end

        local ok, threatmove = true, bookmove
        if not threatmove then
            setstatus("Opponent turn...")
            ok, threatmove = pcall(function()
                return mastermindbotplayer.think(sexsision.startFen, ucis, { rating = ratings[ratingidx] }, {})
            end)
        end

        if not running or app.session ~= sexsision or type(sexsision.ucis) ~= "table" or #sexsision.ucis ~= movecount then
            lasttimeplayed = -1
            return
        end

        if ok and type(threatmove) == "string" and #threatmove >= 4 then
            drawarrow("threat", threatmove, colorbest)
            local whereitwas, whereitgoes = threatmove:sub(1, 2), threatmove:sub(3, 4)
            local promo = threatmove:sub(5, 5)
            setstatus(promo ~= "" and ("threat: " .. whereitwas .. " > " .. whereitgoes .. " (" .. promo:upper() .. ")") or ("threat: " .. whereitwas .. " > " .. whereitgoes))
        else
            setstatus("Wait for your turn")
        end
    end
end

task.spawn(function()
    while running and task.wait(0.1) do
        pcall(step)
    end
end)
