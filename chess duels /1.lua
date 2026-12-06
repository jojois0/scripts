if not game:IsLoaded() then
    game.Loaded:Wait()
end

local players = game:GetService("Players")
local userinputservice = game:GetService("UserInputService")
local worksvc = game:GetService("Workspace")
local localplayer = players.LocalPlayer

local engine = loadstring(
    game:HttpGet("https://raw.githubusercontent.com/jojois0/scripts/refs/heads/main/chess%20duels%20/engine.luau"))()

local rules = engine.rules

local connections = {}
local guis = {}
local threads = {}

local function addconn(sig, fn)
    local c = sig:Connect(fn)
    table.insert(connections, c)
    return c
end

local pieceimages = {
    [1] = "rbxassetid://115225807911302",
    [2] = "rbxassetid://89764885361194",
    [3] = "rbxassetid://80281927019132",
    [4] = "rbxassetid://103391638779841",
    [5] = "rbxassetid://118620401880741",
    [6] = "rbxassetid://115164967554779",
    [-1] = "rbxassetid://70452849677091",
    [-2] = "rbxassetid://136899428984320",
    [-3] = "rbxassetid://101214090182304",
    [-4] = "rbxassetid://110879867494108",
    [-5] = "rbxassetid://94821738771746",
    [-6] = "rbxassetid://139566358250123",
}

local promolist = { 5, 4, 3, 2 }

local files = "abcdefgh"
local lightcol = Color3.fromRGB(184, 188, 176)
local darkcol = Color3.fromRGB(98, 114, 96)
local selcol = Color3.fromRGB(194, 178, 86)
local lastcol = Color3.fromRGB(168, 172, 92)
local checkcol = Color3.fromRGB(190, 74, 74)
local colorbest = Color3.fromRGB(80, 160, 255)
local sqsize = 44
local boardpx = sqsize * 8

local lastsession = nil
local lasttimeplayed = -1
local lastturn = nil
local thinktoken = 0
local dragging = false
local draginput = nil
local dragstart = nil
local panelstartpos = nil
local ratings = { 1600, 2000, 2500, 3000 }
local ratingidx = 1
local allowallmodes = true
local showthreat = true
local running = true

local startfen = rules.startfen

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

local app = nil

local function cleararrows()
    pcall(function()
        if app and app.board then
            app.board:setarrow("ubest", nil)
            app.board:setarrow("uthreat", nil)
        end
    end)
end

local function shutdown()
    if not running then
        return
    end
    running = false
    thinktoken += 1
    cleararrows()
    for _, c in ipairs(connections) do
        pcall(function()
            c:Disconnect()
        end)
    end
    table.clear(connections)
    for _, t in ipairs(threads) do
        pcall(task.cancel, t)
    end
    table.clear(threads)
    for _, g in ipairs(guis) do
        pcall(function()
            if g and g.Parent then
                g:Destroy()
            end
        end)
    end
    table.clear(guis)
end

local guiparent = localplayer:WaitForChild("PlayerGui")

local function createboard()
    local old = guiparent:FindFirstChild("ChessPracticeBoard")
    if old then
        old:Destroy()
    end

    local bgui = Instance.new("ScreenGui")
    bgui.Name = "ChessPracticeBoard"
    bgui.ResetOnSpawn = false
    bgui.IgnoreGuiInset = true
    bgui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    bgui.Parent = guiparent
    table.insert(guis, bgui)

    local frame = Instance.new("Frame")
    frame.Name = "boardframe"
    frame.Size = UDim2.fromOffset(boardpx + 12, boardpx + 34)
    frame.Position = UDim2.fromOffset(252, 68)
    frame.BackgroundColor3 = Color3.fromRGB(15, 15, 17)
    frame.BorderSizePixel = 1
    frame.BorderColor3 = Color3.fromRGB(55, 55, 60)
    frame.Active = true
    frame.Parent = bgui

    local bbar = Instance.new("Frame")
    bbar.Size = UDim2.new(1, 0, 0, 22)
    bbar.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
    bbar.BorderSizePixel = 0
    bbar.Active = true
    bbar.Parent = frame

    local btitle = Instance.new("TextLabel")
    btitle.Size = UDim2.new(1, -168, 1, 0)
    btitle.Position = UDim2.fromOffset(8, 0)
    btitle.BackgroundTransparency = 1
    btitle.Font = Enum.Font.Code
    btitle.TextSize = 13
    btitle.TextColor3 = Color3.fromRGB(200, 200, 200)
    btitle.TextXAlignment = Enum.TextXAlignment.Left
    btitle.Text = "chess board"
    btitle.Parent = bbar

    local function makebtn(txt, xoff, w)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(w, 22)
        b.Position = UDim2.new(1, xoff, 0, 0)
        b.BackgroundTransparency = 1
        b.Font = Enum.Font.Code
        b.TextSize = 12
        b.TextColor3 = Color3.fromRGB(160, 160, 160)
        b.Text = txt
        b.Parent = bbar
        return b
    end

    local kindbtn = makebtn("bot", -158, 28)
    local sidebtn = makebtn("w", -130, 18)
    local flipbtn = makebtn("flip", -112, 32)
    local undobtn = makebtn("undo", -80, 32)
    local newbtn = makebtn("new", -48, 28)
    local bclose = makebtn("X", -20, 20)
    bclose.TextSize = 14
    bclose.TextColor3 = Color3.fromRGB(200, 200, 200)

    local grid = Instance.new("Frame")
    grid.Name = "grid"
    grid.Size = UDim2.fromOffset(boardpx, boardpx)
    grid.Position = UDim2.fromOffset(6, 28)
    grid.BackgroundTransparency = 1
    grid.BorderSizePixel = 1
    grid.BorderColor3 = Color3.fromRGB(48, 50, 54)
    grid.ClipsDescendants = true
    grid.Parent = frame

    local arrowlayer = Instance.new("Frame")
    arrowlayer.Name = "arrowlayer"
    arrowlayer.Size = UDim2.fromScale(1, 1)
    arrowlayer.BackgroundTransparency = 1
    arrowlayer.Active = false
    arrowlayer.ZIndex = 15
    arrowlayer.Parent = grid

    local overlaylayer = Instance.new("Frame")
    overlaylayer.Name = "overlaylayer"
    overlaylayer.Size = UDim2.fromScale(1, 1)
    overlaylayer.BackgroundTransparency = 1
    overlaylayer.Active = false
    overlaylayer.ZIndex = 20
    overlaylayer.Parent = grid

    local flipped = false
    local playerside = 1
    local selected = nil
    local legalfromsel = {}
    local botbusy = false
    local botgen = 0
    local arrowdata = {}
    local squares = {}
    local pieces = {}
    local dots = {}
    local ranklabels = {}
    local filelabels = {}

    local function idxtopos(idx)
        local z = idx - 1
        local r = math.floor(z / 8)
        local c = z % 8
        if flipped then
            r = 7 - r
            c = 7 - c
        end
        return c * sqsize, r * sqsize
    end

    local function clearpromo()
        local p = overlaylayer:FindFirstChild("PromoColumn")
        if p then
            p:Destroy()
        end
    end

    local function makesession(kind)
        local s = {
            startfen = rules.startfen,
            ucis = {},
            over = false,
            kind = kind,
            st = rules.fromfen(rules.startfen),
            lastfrom = nil,
            lastto = nil,
            result = nil,
        }
        function s:ismyturn()
            if self.kind ~= "bot" then
                return true
            end
            return self.st.turn == playerside
        end
        function s:searchargs()
            return self.startfen, table.clone(self.ucis)
        end
        return s
    end

    local session = makesession("bot")

    local board = {
        overlaylayer = overlaylayer,
        arrowlayer = arrowlayer,
        arrows = {},
    }

    local function drawarrowvisual(tag, fromidx, toidx, color, trans)
        local fx, fy = idxtopos(fromidx)
        local tx, ty = idxtopos(toidx)
        local p1 = Vector2.new(fx + sqsize * 0.5, fy + sqsize * 0.5)
        local p2 = Vector2.new(tx + sqsize * 0.5, ty + sqsize * 0.5)
        local diff = p2 - p1
        local dist = diff.Magnitude
        if dist < 2 then
            return nil
        end

        local holder = Instance.new("Frame")
        holder.Name = "arrow_" .. tag
        holder.Size = UDim2.fromScale(1, 1)
        holder.BackgroundTransparency = 1
        holder.Active = false
        holder.ZIndex = 15
        holder.Parent = arrowlayer

        local ang = math.deg(math.atan2(diff.Y, diff.X))
        local headlen = 13
        local shaftlen = math.max(2, dist - headlen * 0.65)
        local dir = diff.Unit
        local mid = p1 + dir * (shaftlen * 0.5)

        local shaft = Instance.new("Frame")
        shaft.AnchorPoint = Vector2.new(0.5, 0.5)
        shaft.Position = UDim2.fromOffset(mid.X, mid.Y)
        shaft.Size = UDim2.fromOffset(shaftlen, 7)
        shaft.Rotation = ang
        shaft.BackgroundColor3 = color
        shaft.BackgroundTransparency = trans
        shaft.BorderSizePixel = 0
        shaft.Active = false
        shaft.ZIndex = 15
        shaft.Parent = holder

        for _, wingang in ipairs({ -35, 35 }) do
            local rad = math.rad(ang + 180 + wingang)
            local wdir = Vector2.new(math.cos(rad), math.sin(rad))
            local wmid = p2 + wdir * (headlen * 0.5)
            local wing = Instance.new("Frame")
            wing.AnchorPoint = Vector2.new(0.5, 0.5)
            wing.Position = UDim2.fromOffset(wmid.X, wmid.Y)
            wing.Size = UDim2.fromOffset(headlen, 5)
            wing.Rotation = ang + 180 + wingang
            wing.BackgroundColor3 = color
            wing.BackgroundTransparency = trans
            wing.BorderSizePixel = 0
            wing.Active = false
            wing.ZIndex = 16
            wing.Parent = holder
        end

        return holder
    end

    function board:setarrow(tag, fromidx, toidx, color, trans)
        local oldarrow = self.arrows[tag]
        if oldarrow then
            oldarrow:Destroy()
            self.arrows[tag] = nil
        end
        if not fromidx or not toidx then
            arrowdata[tag] = nil
            return
        end
        local c = color or colorbest
        local t = trans or 0.2
        arrowdata[tag] = { from = fromidx, to = toidx, color = c, trans = t }
        self.arrows[tag] = drawarrowvisual(tag, fromidx, toidx, c, t)
    end

    local function redrawarrows()
        for tag, info in pairs(arrowdata) do
            board:setarrow(tag, info.from, info.to, info.color, info.trans)
        end
    end

    local res = {
        board = board,
        session = session,
    }

    local render
    local maybebotmove

    local function commitmove(m)
        clearpromo()
        selected = nil
        legalfromsel = {}
        local uci = rules.movetouci(m)
        rules.makemove(session.st, m)
        table.insert(session.ucis, uci)
        session.lastfrom = m.from
        session.lastto = m.to
        local stres = rules.status(session.st)
        if stres then
            session.over = true
            session.result = stres
        end
        render()
        maybebotmove()
    end

    maybebotmove = function()
        if
            not running
            or session.over
            or session.kind ~= "bot"
            or session.st.turn == playerside
            or botbusy
        then
            return
        end
        botbusy = true
        botgen += 1
        local gen = botgen
        local cursess = session
        local fen, ucis = cursess:searchargs()
        table.insert(
            threads,
            task.spawn(function()
                task.wait(0.15)
                if not running or botgen ~= gen or res.session ~= cursess or cursess.over then
                    botbusy = false
                    return
                end
                local best = engine.think(fen, ucis, { rating = 2000 }, {
                    cancelled = function()
                        return not running
                            or botgen ~= gen
                            or res.session ~= cursess
                            or cursess.over
                    end,
                })
                botbusy = false
                if not running or botgen ~= gen or res.session ~= cursess or cursess.over then
                    return
                end
                if best and rules.applyuci(cursess.st, best) then
                    table.insert(cursess.ucis, best)
                    cursess.lastfrom = rules.algtoidx(string.sub(best, 1, 2))
                    cursess.lastto = rules.algtoidx(string.sub(best, 3, 4))
                    local stres = rules.status(cursess.st)
                    if stres then
                        cursess.over = true
                        cursess.result = stres
                    end
                    render()
                end
            end)
        )
    end

    local function openpromo(moves)
        clearpromo()
        local toidx = moves[1].to
        local x, y = idxtopos(toidx)
        local col = Instance.new("Frame")
        col.Name = "PromoColumn"
        col.Size = UDim2.fromOffset(sqsize, sqsize * 4)
        local top = (y > boardpx * 0.5) and (y - sqsize * 3) or y
        col.Position = UDim2.fromOffset(x, math.clamp(top, 0, boardpx - sqsize * 4))
        col.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
        col.BorderSizePixel = 1
        col.BorderColor3 = Color3.fromRGB(55, 55, 60)
        col.ZIndex = 22
        col.Parent = overlaylayer

        local bycode = {}
        for _, m in ipairs(moves) do
            bycode[m.promo] = m
        end

        for i, code in ipairs(promolist) do
            local btn = Instance.new("TextButton")
            btn.Name = "Choice" .. code
            btn.Size = UDim2.fromOffset(sqsize, sqsize)
            btn.Position = UDim2.fromOffset(0, (i - 1) * sqsize)
            btn.BackgroundColor3 = Color3.fromRGB(32, 34, 38)
            btn.BackgroundTransparency = 0
            btn.BorderSizePixel = 1
            btn.BorderColor3 = Color3.fromRGB(58, 60, 66)
            btn.Text = ""
            btn.ZIndex = 23
            btn.Parent = col

            local img = Instance.new("ImageLabel")
            img.Size = UDim2.fromOffset(36, 36)
            img.AnchorPoint = Vector2.new(0.5, 0.5)
            img.Position = UDim2.fromScale(0.5, 0.5)
            img.BackgroundTransparency = 1
            img.ScaleType = Enum.ScaleType.Fit
            img.Image = pieceimages[session.st.turn * code] or ""
            img.Active = false
            img.ZIndex = 24
            img.Parent = btn

            addconn(btn.Activated, function()
                local chosen = bycode[code]
                if chosen then
                    commitmove(chosen)
                end
            end)
        end
    end

    render = function()
        local b = session.st.b
        local inchecksq = rules.incheck(session.st, session.st.turn)
                and rules.findking(b, session.st.turn)
            or nil
        local legalmap = {}
        for _, m in ipairs(legalfromsel) do
            legalmap[m.to] = true
        end

        for idx = 1, 64 do
            local sq = squares[idx]
            local x, y = idxtopos(idx)
            sq.Position = UDim2.fromOffset(x, y)
            local z = idx - 1
            local islight = (math.floor(z / 8) + (z % 8)) % 2 == 0
            local bg = islight and lightcol or darkcol
            if idx == session.lastfrom or idx == session.lastto then
                bg = lastcol
            end
            if idx == selected then
                bg = selcol
            end
            if idx == inchecksq then
                bg = checkcol
            end
            sq.BackgroundColor3 = bg

            local p = b[idx]
            local img = pieces[idx]
            local id = pieceimages[p]
            if id then
                img.Image = id
                img.Visible = true
            else
                img.Visible = false
            end
            dots[idx].Visible = legalmap[idx] == true
        end

        for i = 1, 8 do
            local rlight = (i % 2) == 1
            ranklabels[i].Text = tostring(flipped and i or (9 - i))
            ranklabels[i].TextColor3 = rlight and Color3.fromRGB(72, 84, 70)
                or Color3.fromRGB(196, 200, 190)
            local flight = (i % 2) == 0
            local fi = flipped and (9 - i) or i
            filelabels[i].Text = string.sub(files, fi, fi)
            filelabels[i].TextColor3 = flight and Color3.fromRGB(72, 84, 70)
                or Color3.fromRGB(196, 200, 190)
        end

        btitle.Text = session.result and ("chess: " .. session.result) or "chess board"
    end

    local function clickedsquare(idx)
        if session.over or not session:ismyturn() then
            return
        end
        clearpromo()
        if selected then
            local matching = {}
            for _, m in ipairs(legalfromsel) do
                if m.to == idx then
                    table.insert(matching, m)
                end
            end
            if #matching == 1 then
                commitmove(matching[1])
                return
            elseif #matching > 1 then
                openpromo(matching)
                return
            end
        end

        local p = session.st.b[idx]
        if p * session.st.turn > 0 then
            selected = idx
            legalfromsel = {}
            local all = rules.genmoves(session.st, false)
            for _, m in ipairs(all) do
                if m.from == idx then
                    table.insert(legalfromsel, m)
                end
            end
        else
            selected = nil
            legalfromsel = {}
        end
        render()
    end

    for idx = 1, 64 do
        local sq = Instance.new("TextButton")
        sq.Name = "sq_" .. idx
        sq.Size = UDim2.fromOffset(sqsize, sqsize)
        sq.BorderSizePixel = 0
        sq.Text = ""
        sq.AutoButtonColor = false
        sq.ZIndex = 2
        sq.Parent = grid

        local pimg = Instance.new("ImageLabel")
        pimg.Size = UDim2.fromOffset(38, 38)
        pimg.AnchorPoint = Vector2.new(0.5, 0.5)
        pimg.Position = UDim2.fromScale(0.5, 0.5)
        pimg.BackgroundTransparency = 1
        pimg.ScaleType = Enum.ScaleType.Fit
        pimg.Active = false
        pimg.Visible = false
        pimg.ZIndex = 5
        pimg.Parent = sq

        local dot = Instance.new("Frame")
        dot.Size = UDim2.fromOffset(11, 11)
        dot.AnchorPoint = Vector2.new(0.5, 0.5)
        dot.Position = UDim2.fromScale(0.5, 0.5)
        dot.BackgroundColor3 = Color3.fromRGB(20, 24, 22)
        dot.BackgroundTransparency = 0.5
        dot.BorderSizePixel = 0
        dot.Active = false
        dot.Visible = false
        dot.ZIndex = 7
        dot.Parent = sq

        local dcorner = Instance.new("UICorner")
        dcorner.CornerRadius = UDim.new(1, 0)
        dcorner.Parent = dot

        squares[idx] = sq
        pieces[idx] = pimg
        dots[idx] = dot
        addconn(sq.Activated, function()
            clickedsquare(idx)
        end)
    end

    for i = 1, 8 do
        local rl = Instance.new("TextLabel")
        rl.Size = UDim2.fromOffset(10, 12)
        rl.Position = UDim2.fromOffset(2, (i - 1) * sqsize + 1)
        rl.BackgroundTransparency = 1
        rl.Font = Enum.Font.Code
        rl.TextSize = 10
        rl.TextColor3 = Color3.fromRGB(30, 32, 38)
        rl.TextTransparency = 0.25
        rl.TextXAlignment = Enum.TextXAlignment.Left
        rl.Active = false
        rl.ZIndex = 8
        rl.Parent = grid
        ranklabels[i] = rl

        local fl = Instance.new("TextLabel")
        fl.Size = UDim2.fromOffset(10, 12)
        fl.Position = UDim2.fromOffset(i * sqsize - 11, boardpx - 12)
        fl.BackgroundTransparency = 1
        fl.Font = Enum.Font.Code
        fl.TextSize = 10
        fl.TextColor3 = Color3.fromRGB(30, 32, 38)
        fl.TextTransparency = 0.25
        fl.TextXAlignment = Enum.TextXAlignment.Right
        fl.Active = false
        fl.ZIndex = 8
        fl.Parent = grid
        filelabels[i] = fl
    end

    local function resetgame(newkind)
        botgen += 1
        botbusy = false
        clearpromo()
        selected = nil
        legalfromsel = {}
        session = makesession(newkind or session.kind)
        res.session = session
        render()
        maybebotmove()
    end

    addconn(kindbtn.Activated, function()
        local nk = session.kind == "bot" and "2p" or "bot"
        kindbtn.Text = nk
        resetgame(nk)
    end)

    addconn(sidebtn.Activated, function()
        playerside = -playerside
        sidebtn.Text = playerside == 1 and "w" or "b"
        flipped = playerside == -1
        redrawarrows()
        resetgame(session.kind)
    end)

    addconn(flipbtn.Activated, function()
        flipped = not flipped
        render()
        redrawarrows()
    end)

    addconn(undobtn.Activated, function()
        if #session.ucis == 0 then
            return
        end
        if session.kind == "bot" and playerside == -1 and #session.ucis == 1 then
            return
        end
        botgen += 1
        botbusy = false
        clearpromo()
        selected = nil
        legalfromsel = {}
        local n = (session.kind == "bot" and #session.ucis >= 2 and session.st.turn == playerside)
                and 2
            or 1
        for _ = 1, n do
            table.remove(session.ucis)
        end
        session.st = rules.fromucis(session.startfen, session.ucis)
        session.over = false
        session.result = nil
        local last = session.ucis[#session.ucis]
        session.lastfrom = last and rules.algtoidx(string.sub(last, 1, 2)) or nil
        session.lastto = last and rules.algtoidx(string.sub(last, 3, 4)) or nil
        render()
        maybebotmove()
    end)

    addconn(newbtn.Activated, function()
        resetgame(session.kind)
    end)

    addconn(bclose.Activated, shutdown)

    local function clampboard(x, y)
        local cam = worksvc.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        local maxx = math.max(0, vp.X - frame.AbsoluteSize.X)
        local maxy = math.max(0, vp.Y - frame.AbsoluteSize.Y)
        frame.Position = UDim2.fromOffset(math.clamp(x, 0, maxx), math.clamp(y, 0, maxy))
    end

    local bcam = worksvc.CurrentCamera
    if bcam then
        addconn(bcam:GetPropertyChangedSignal("ViewportSize"), function()
            clampboard(frame.Position.X.Offset, frame.Position.Y.Offset)
        end)
    end

    local bdrag = false
    local binput = nil
    local bstart = nil
    local bpos = nil

    addconn(bbar.InputBegan, function(input)
        if
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        then
            bdrag = true
            binput = input
            bstart = input.Position
            bpos = frame.Position
        end
    end)

    addconn(userinputservice.InputChanged, function(input)
        if
            bdrag and (input == binput or input.UserInputType == Enum.UserInputType.MouseMovement)
        then
            local d = input.Position - bstart
            clampboard(bpos.X.Offset + d.X, bpos.Y.Offset + d.Y)
        end
    end)

    addconn(userinputservice.InputEnded, function(input)
        if input == binput then
            bdrag = false
            binput = nil
        end
    end)

    render()
    return res
end

app = createboard()

local existing = guiparent:FindFirstChild("MoveAssist")
if existing then
    existing:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = "MoveAssist"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = guiparent
table.insert(guis, gui)
addconn(gui.Destroying, shutdown)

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

local function setstatus(txt)
    pcall(function()
        if status.Text ~= txt then
            status.Text = txt
        end
    end)
end

local function drawarrow(tag, move, color)
    if type(move) ~= "string" or #move < 4 or not app.board then
        return
    end
    local fromsq, tosq = string.sub(move, 1, 2), string.sub(move, 3, 4)
    pcall(function()
        app.board:setarrow(tag, rules.algtoidx(fromsq), rules.algtoidx(tosq), color, 0.2)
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
    addconn(cam:GetPropertyChangedSignal("ViewportSize"), function()
        clamppos(panel.Position.X.Offset, panel.Position.Y.Offset)
    end)
end

local function resetturn()
    thinktoken += 1
    cleararrows()
    lasttimeplayed = -1
    lastturn = nil
end

addconn(recalcbtn.Activated, resetturn)

addconn(threatbtn.Activated, function()
    showthreat = not showthreat
    threatbtn.TextColor3 = showthreat and colorbest or Color3.fromRGB(95, 95, 100)
    resetturn()
end)

addconn(modebtn.Activated, function()
    allowallmodes = not allowallmodes
    modebtn.Text = allowallmodes and "all" or "bot"
    resetturn()
end)

addconn(ratingbtn.Activated, function()
    ratingidx = (ratingidx % #ratings) + 1
    ratingbtn.Text = tostring(ratings[ratingidx])
    resetturn()
end)

addconn(titlebar.InputBegan, function(input)
    if
        input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
    then
        dragging = true
        draginput = input
        dragstart = input.Position
        panelstartpos = panel.Position
    end
end)

addconn(userinputservice.InputChanged, function(input)
    if
        dragging
        and (input == draginput or input.UserInputType == Enum.UserInputType.MouseMovement)
    then
        local d = input.Position - dragstart
        clamppos(panelstartpos.X.Offset + d.X, panelstartpos.Y.Offset + d.Y)
    end
end)

addconn(userinputservice.InputEnded, function(input)
    if input == draginput then
        dragging = false
        draginput = nil
    end
end)

addconn(close.Activated, shutdown)

local function getbookmove(session, ucis)
    if session.startfen and session.startfen ~= "" and session.startfen ~= startfen then
        return nil
    end
    return openingbook[table.concat(ucis, " ")]
end

local function runthink(session, movecount, token)
    local fen, ucis
    if type(session.searchargs) == "function" then
        local ok, f, u = pcall(function()
            return session:searchargs()
        end)
        if ok then
            fen, ucis = f, u
        end
    end
    if not ucis then
        fen = session.startfen
        ucis = table.clone(session.ucis)
    end

    return pcall(function()
        return engine.think(fen, ucis, { rating = ratings[ratingidx] }, {
            cancelled = function()
                return not running
                    or thinktoken ~= token
                    or app.session ~= session
                    or type(session.ucis) ~= "table"
                    or #session.ucis ~= movecount
            end,
        })
    end)
end

local function step()
    local session = app.session
    if
        not session
        or (not allowallmodes and session.kind ~= "bot")
        or session.over
        or type(session.ucis) ~= "table"
    then
        setstatus(session and session.result or "Join a Game")
        if lasttimeplayed ~= -1 or lastturn ~= nil or lastsession ~= nil then
            cleararrows()
            lastsession = nil
            lasttimeplayed = -1
            lastturn = nil
        end
        return
    end

    local movecount = #session.ucis
    local turnok, myturn = pcall(function()
        if type(session.ismyturn) == "function" then
            return session:ismyturn()
        end
        return true
    end)
    if not turnok then
        return
    end

    if session == lastsession and movecount == lasttimeplayed and myturn == lastturn then
        return
    end

    thinktoken += 1
    local token = thinktoken

    cleararrows()
    lastsession = session
    lasttimeplayed = movecount
    lastturn = myturn

    local ucis = table.clone(session.ucis)
    local bookmove = getbookmove(session, ucis)

    if myturn then
        local ok, bestmove = true, bookmove
        if not bestmove then
            setstatus("Thinking...")
            ok, bestmove = runthink(session, movecount, token)
        end

        if
            not running
            or thinktoken ~= token
            or app.session ~= session
            or type(session.ucis) ~= "table"
            or #session.ucis ~= movecount
        then
            lasttimeplayed = -1
            return
        end

        if ok and type(bestmove) == "string" and #bestmove >= 4 then
            drawarrow("ubest", bestmove, colorbest)
            local whereitwas, whereitgoes = string.sub(bestmove, 1, 2), string.sub(bestmove, 3, 4)
            local promo = string.sub(bestmove, 5, 5)
            setstatus(
                promo ~= ""
                        and (whereitwas .. " > " .. whereitgoes .. " (" .. string.upper(promo) .. ")")
                    or (whereitwas .. " > " .. whereitgoes)
            )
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
            ok, threatmove = runthink(session, movecount, token)
        end

        if
            not running
            or thinktoken ~= token
            or app.session ~= session
            or type(session.ucis) ~= "table"
            or #session.ucis ~= movecount
        then
            lasttimeplayed = -1
            return
        end

        if ok and type(threatmove) == "string" and #threatmove >= 4 then
            drawarrow("uthreat", threatmove, colorbest)
            local whereitwas, whereitgoes =
                string.sub(threatmove, 1, 2), string.sub(threatmove, 3, 4)
            local promo = string.sub(threatmove, 5, 5)
            setstatus(
                promo ~= ""
                        and ("threat: " .. whereitwas .. " > " .. whereitgoes .. " (" .. string.upper(
                            promo
                        ) .. ")")
                    or ("threat: " .. whereitwas .. " > " .. whereitgoes)
            )
        else
            setstatus("Wait for your turn")
        end
    end
end

table.insert(
    threads,
    task.spawn(function()
        while running and task.wait(0.1) do
            pcall(step)
        end
    end)
)
