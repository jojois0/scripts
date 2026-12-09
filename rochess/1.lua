if not game:IsLoaded() then
    game.Loaded:Wait()
end

local cloneref = cloneref or function(o) return o end
local queue_on_teleport = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
local httprequest = request or http_request or (http and http.request) or (syn and syn.request)
local genv = (getgenv and getgenv()) or _G

if type(genv.moveassist_cleanup) == "function" then
    pcall(genv.moveassist_cleanup)
    genv.moveassist_cleanup = nil
end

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
local httpservice = services.HttpService
local worksvc = services.Workspace
local localplayer = players.LocalPlayer

local app = require(replicatedstorage:WaitForChild("ChessClient"):WaitForChild("App"))
local mastermindbotplayer = require(replicatedstorage:WaitForChild("Chess"):WaitForChild("VortexBot"))
local boardhelper = require(replicatedstorage:WaitForChild("Chess"):WaitForChild("Engine"))

local lastsession    = nil
local lasttimeplayed = -1
local lastturn       = nil
local currentpromo   = nil
local activearrow    = nil
local pondercache    = {}
local thinktoken     = 0
local hookedoverlay  = nil
local hookedarrows   = nil
local dragging       = false
local draginput      = nil
local dragstart      = nil
local panelstartpos  = nil
local connections    = {}
local ratings        = { 1600, 2000, 2500, 3000 }
local sfdepths       = { 4, 6, 8, 10, 12, 15, 18 }
local ratingidx      = 1
local depthidx       = 5
local usestockfish   = false
local showthreat     = true
local running        = true

local colorbest      = Color3.fromRGB(80, 160, 255)
local startfen       = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

local promomap = {
    q = 5,
    r = 4,
    b = 3,
    n = 2,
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

local engbtn = Instance.new("TextButton")
engbtn.Size = UDim2.fromOffset(28, 22)
engbtn.Position = UDim2.new(1, -84, 0, 0)
engbtn.BackgroundTransparency = 1
engbtn.Font = Enum.Font.Code
engbtn.TextSize = 12
engbtn.TextColor3 = Color3.fromRGB(160, 160, 160)
engbtn.Text = "vb"
engbtn.Parent = titlebar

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

local function setstatus(txt)
    pcall(function()
        if status.Text ~= txt then
            status.Text = txt
        end
    end)
end

local function updateratingtext()
    if usestockfish then
        ratingbtn.Text = "d" .. tostring(sfdepths[depthidx])
    else
        ratingbtn.Text = tostring(ratings[ratingidx])
    end
end

local function cleararrows()
    currentpromo = nil
    activearrow = nil
    pcall(function()
        if app.board then
            app.board:setArrow("ubest", nil)
            app.board:setArrow("uthreat", nil)
        end
    end)
end

local function drawarrow(tag, move, color)
    if type(move) ~= "string" or #move < 4 or not app.board then
        return
    end
    activearrow = { tag = tag, move = move, color = color }
    local fromsq, tosq = move:sub(1, 2), move:sub(3, 4)
    pcall(function()
        app.board:setArrow(tag, boardhelper.algToIndex64(fromsq), boardhelper.algToIndex64(tosq), color, 0.2)
    end)
end

local function cleanup()
    if not running then
        return
    end
    running = false
    thinktoken = thinktoken + 1
    table.clear(pondercache)
    cleararrows()
    for _, c in ipairs(connections) do
        pcall(function()
            c:Disconnect()
        end)
    end
    table.clear(connections)
    if gui and gui.Parent then
        gui:Destroy()
    end
    if genv.moveassist_cleanup == cleanup then
        genv.moveassist_cleanup = nil
    end
end

genv.moveassist_cleanup = cleanup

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

local function hookboard()
    if not app.board then
        return
    end

    local overlay = app.board.overlayLayer
    if overlay and overlay ~= hookedoverlay then
        hookedoverlay = overlay
        table.insert(connections, overlay.ChildAdded:Connect(function(child)
            if not running or child.Name ~= "PromoColumn" or not currentpromo then
                return
            end
            local code = promomap[currentpromo:lower()]
            if not code then
                return
            end
            task.spawn(function()
                local btn = child:WaitForChild("Choice" .. code, 2)
                if not running or not btn or not btn.Parent then
                    return
                end
                local function applyhl()
                    if not running or not btn or not btn.Parent then
                        return
                    end
                    if btn.BackgroundColor3 ~= colorbest then
                        btn.BackgroundColor3 = colorbest
                    end
                    if btn.BackgroundTransparency ~= 0.2 then
                        btn.BackgroundTransparency = 0.2
                    end
                end
                applyhl()
                table.insert(connections, btn:GetPropertyChangedSignal("BackgroundColor3"):Connect(applyhl))
                table.insert(connections, btn:GetPropertyChangedSignal("BackgroundTransparency"):Connect(applyhl))
            end)
        end))
    end

    local arrowlayer = app.board.arrowLayer
    if arrowlayer and arrowlayer ~= hookedarrows then
        hookedarrows = arrowlayer
        table.insert(connections, arrowlayer.ChildRemoved:Connect(function()
            if not running or not activearrow then
                return
            end
            task.defer(function()
                if running and activearrow and app.board and app.board.arrows and not app.board.arrows[activearrow.tag] then
                    drawarrow(activearrow.tag, activearrow.move, activearrow.color)
                end
            end)
        end))
    end
end

local function resetturn()
    thinktoken = thinktoken + 1
    table.clear(pondercache)
    cleararrows()
    lasttimeplayed = -1
    lastturn = nil
end

table.insert(connections, recalcbtn.Activated:Connect(resetturn))

table.insert(connections, userinputservice.InputBegan:Connect(function(input, gp)
    if gp or not userinputservice.KeyboardEnabled or userinputservice:GetFocusedTextBox() then
        return
    end
    if input.KeyCode == Enum.KeyCode.R then
        resetturn()
    end
end))

table.insert(connections, threatbtn.Activated:Connect(function()
    showthreat = not showthreat
    threatbtn.TextColor3 = showthreat and colorbest or Color3.fromRGB(95, 95, 100)
    resetturn()
end))

table.insert(connections, engbtn.Activated:Connect(function()
    usestockfish = not usestockfish
    engbtn.Text = usestockfish and "sf" or "vb"
    engbtn.TextColor3 = usestockfish and colorbest or Color3.fromRGB(160, 160, 160)
    updateratingtext()
    resetturn()
end))

table.insert(connections, ratingbtn.Activated:Connect(function()
    if usestockfish then
        depthidx = (depthidx % #sfdepths) + 1
    else
        ratingidx = (ratingidx % #ratings) + 1
    end
    updateratingtext()
    resetturn()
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

table.insert(connections, close.Activated:Connect(cleanup))

local function isvalid(sexsision, movecount, token)
    return running
        and thinktoken == token
        and app.session == sexsision
        and type(sexsision.ucis) == "table"
        and #sexsision.ucis == movecount
end

local function isendgame()
    local pos = app.board and app.board.position
    if type(pos) ~= "table" then
        return false
    end
    local count = 0
    for i = 1, 64 do
        if pos[i] and pos[i] ~= 0 then
            count = count + 1
        end
    end
    return count > 0 and count <= 12
end

local function getbookmove(sexsision, ucis)
    if sexsision.startFen and sexsision.startFen ~= "" and sexsision.startFen ~= startfen then
        return nil
    end
    return openingbook[table.concat(ucis, " ")]
end

local function getcurrentfen(sexsision)
    if sexsision.engine and type(sexsision.engine.getFen) == "function" then
        local ok, fen = pcall(function()
            return sexsision.engine:getFen()
        end)
        if ok and type(fen) == "string" and fen ~= "" then
            return fen
        end
    end
    return nil
end

local function parsecapidata(data)
    if type(data) ~= "table" or data.type == "error" or data.error then
        return nil, nil
    end
    local move = data.move or data.lan
    if type(move) ~= "string" or #move < 4 then
        if type(data.from) == "string" and type(data.to) == "string" then
            move = data.from .. data.to .. (type(data.promotion) == "string" and data.promotion or "")
        end
    end
    local reply = type(data.continuationArr) == "table" and data.continuationArr[1] or nil
    if type(move) == "string" and #move >= 4 then
        return move, reply
    end
    return nil, nil
end

local function runchessapi(fen, depth, sexsision, movecount, token)
    local done = false
    local okreq, res = false, nil
    local thinkms = depth <= 12 and 50 or (depth <= 15 and 80 or 100)

    task.spawn(function()
        okreq, res = pcall(function()
            return httprequest({
                Url = "https://chess-api.com/v1",
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                },
                Body = httpservice:JSONEncode({
                    fen = fen,
                    depth = depth,
                    maxThinkingTime = thinkms,
                }),
            })
        end)
        done = true
    end)

    local start = os.clock()
    while not done and isvalid(sexsision, movecount, token) do
        if os.clock() - start >= 5.0 then
            warn("[move assist] sf: chess-api timed out")
            return false, nil, nil
        end
        task.wait(0.02)
    end

    if not done or not isvalid(sexsision, movecount, token) then
        return false, nil, nil
    end

    if not okreq or type(res) ~= "table" or (res.StatusCode and res.StatusCode ~= 200) or type(res.Body) ~= "string" or res.Body == "" then
        warn("[move assist] sf: chess-api failed:", okreq and (res and res.StatusCode) or res)
        return false, nil, nil
    end

    local okjson, data = pcall(function()
        return httpservice:JSONDecode(res.Body)
    end)
    if not okjson or type(data) ~= "table" then
        return false, nil, nil
    end

    local move, reply = parsecapidata(data)
    if move then
        return true, move, reply
    end
    return false, nil, nil
end

local function runsfonline(fen, depth, sexsision, movecount, token)
    local done = false
    local okreq, res = false, nil
    local url = "https://stockfish.online/api/s/v2.php?fen=" .. httpservice:UrlEncode(fen) .. "&depth=" .. tostring(math.clamp(depth, 1, 15))

    task.spawn(function()
        okreq, res = pcall(function()
            return httprequest({
                Url = url,
                Method = "GET",
            })
        end)
        done = true
    end)

    local start = os.clock()
    while not done and isvalid(sexsision, movecount, token) do
        if os.clock() - start >= 4.0 then
            warn("[move assist] sf: stockfish.online timed out")
            return false, nil, nil
        end
        task.wait(0.02)
    end

    if not done or not isvalid(sexsision, movecount, token) then
        return false, nil, nil
    end

    if not okreq or type(res) ~= "table" or (res.StatusCode and res.StatusCode ~= 200) or type(res.Body) ~= "string" or res.Body == "" then
        return false, nil, nil
    end

    local okjson, data = pcall(function()
        return httpservice:JSONDecode(res.Body)
    end)
    if not okjson or type(data) ~= "table" or not data.success or type(data.bestmove) ~= "string" then
        return false, nil, nil
    end

    local move = data.bestmove:match("bestmove%s+(%S+)")
    local reply = data.bestmove:match("ponder%s+(%S+)")
    if type(move) == "string" and #move >= 4 and move ~= "(none)" then
        return true, move, (type(reply) == "string" and #reply >= 4 and reply ~= "(none)") and reply or nil
    end
    return false, nil, nil
end

local function runstockfish(sexsision, movecount, token)
    if not httprequest then
        warn("[move assist] sf: no http request function")
        return false, nil, nil
    end
    if sexsision.variant then
        return false, nil, nil
    end

    local fen = getcurrentfen(sexsision)
    if not fen then
        warn("[move assist] sf: could not read fen")
        return false, nil, nil
    end

    local depth = sfdepths[depthidx] or 12
    local ok, move, reply = runchessapi(fen, depth, sexsision, movecount, token)
    if ok and move then
        return true, move, reply
    end

    if not isvalid(sexsision, movecount, token) then
        return false, nil, nil
    end

    return runsfonline(fen, depth, sexsision, movecount, token)
end

local function runvortex(sexsision, movecount, token, extrauci)
    local fen, ucis
    if type(sexsision.searchArgs) == "function" then
        local ok, f, u = pcall(function()
            return sexsision:searchArgs()
        end)
        if ok and type(u) == "table" then
            fen, ucis = f, table.clone(u)
        end
    end
    if not ucis then
        fen = sexsision.startFen
        ucis = type(sexsision.ucis) == "table" and table.clone(sexsision.ucis) or {}
    end
    if extrauci then
        table.insert(ucis, extrauci)
    end

    if isendgame() and type(mastermindbotplayer.analyse) == "function" then
        local ok, res = pcall(function()
            return mastermindbotplayer.analyse(fen, ucis, 0.8, 14)
        end)
        if ok and type(res) == "table" and type(res.best) == "string" and #res.best >= 4 then
            return true, res.best
        end
    end

    return pcall(function()
        return mastermindbotplayer.think(fen, ucis, { rating = ratings[ratingidx] }, {
            cancelled = function()
                return not isvalid(sexsision, movecount, token)
            end
        })
    end)
end

local function runengine(sexsision, movecount, token, extrauci)
    if usestockfish and not extrauci then
        local ok, move, reply = runstockfish(sexsision, movecount, token)
        if ok and move then
            return true, move, reply
        end
        if not isvalid(sexsision, movecount, token) then
            return false, nil, nil
        end
    end
    local ok, move = runvortex(sexsision, movecount, token, extrauci)
    return ok, move, nil
end

local function step()
    hookboard()

    local sexsision = app.session
    if not sexsision or sexsision.kind == "idle" or sexsision.over or type(sexsision.ucis) ~= "table" then
        setstatus("Join a Game")
        if lasttimeplayed ~= -1 or lastturn ~= nil or lastsession ~= nil then
            table.clear(pondercache)
            cleararrows()
            lastsession = nil
            lasttimeplayed = -1
            lastturn = nil
        end
        return
    end

    if sexsision ~= lastsession then
        table.clear(pondercache)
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

    thinktoken = thinktoken + 1
    local token = thinktoken

    cleararrows()
    lastsession = sexsision
    lasttimeplayed = movecount
    lastturn = myturn

    local ucis = table.clone(sexsision.ucis)
    local linekey = table.concat(ucis, " ")
    local cfgtag = usestockfish and ("sf|" .. sfdepths[depthidx]) or ("vb|" .. ratings[ratingidx])
    local cachekey = cfgtag .. "|" .. linekey
    local bookmove = getbookmove(sexsision, ucis)

    task.spawn(function()
        if myturn then
            local cached = pondercache[cachekey]
            local ok, bestmove = true, bookmove or cached
            if not bestmove then
                setstatus(usestockfish and "SF Thinking..." or "Thinking...")
                ok, bestmove = runengine(sexsision, movecount, token)
            end

            if not isvalid(sexsision, movecount, token) then
                return
            end

            if ok and type(bestmove) == "string" and #bestmove >= 4 then
                local promo = bestmove:sub(5, 5)
                currentpromo = promo ~= "" and promo or nil
                drawarrow("ubest", bestmove, colorbest)
                local whereitwas, whereitgoes = bestmove:sub(1, 2), bestmove:sub(3, 4)
                setstatus(promo ~= "" and (whereitwas .. " > " .. whereitgoes .. " (" .. promo:upper() .. ")") or (whereitwas .. " > " .. whereitgoes))
            else
                setstatus("No move found")
            end
        else
            if not showthreat then
                setstatus("Wait for your turn")
                return
            end

            local ok, threatmove, sfreply = true, bookmove, nil
            if not threatmove then
                setstatus(usestockfish and "SF Opponent..." or "Opponent turn...")
                ok, threatmove, sfreply = runengine(sexsision, movecount, token)
            end

            if not isvalid(sexsision, movecount, token) then
                return
            end

            if ok and type(threatmove) == "string" and #threatmove >= 4 then
                drawarrow("uthreat", threatmove, colorbest)
                local whereitwas, whereitgoes = threatmove:sub(1, 2), threatmove:sub(3, 4)
                local promo = threatmove:sub(5, 5)
                setstatus(promo ~= "" and ("threat: " .. whereitwas .. " > " .. whereitgoes .. " (" .. promo:upper() .. ")") or ("threat: " .. whereitwas .. " > " .. whereitgoes))

                local ponderline = linekey ~= "" and (linekey .. " " .. threatmove) or threatmove
                local ponderkey = cfgtag .. "|" .. ponderline
                if not pondercache[ponderkey] then
                    if type(sfreply) == "string" and #sfreply >= 4 then
                        pondercache[ponderkey] = sfreply
                    elseif not usestockfish then
                        local ok2, reply = runvortex(sexsision, movecount, token, threatmove)
                        if isvalid(sexsision, movecount, token) then
                            if ok2 and type(reply) == "string" and #reply >= 4 then
                                pondercache[ponderkey] = reply
                            end
                        end
                    end
                end
            else
                setstatus("Wait for your turn")
            end
        end
    end)
end

task.spawn(function()
    while running and task.wait(0.1) do
        pcall(step)
    end
end)
