local engine = {}
local rules = {}

rules.startfen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

local fenmap = {
    P = 1,
    N = 2,
    B = 3,
    R = 4,
    Q = 5,
    K = 6,
    p = -1,
    n = -2,
    b = -3,
    r = -4,
    q = -5,
    k = -6,
}

local promotoabs = { q = 5, r = 4, b = 3, n = 2 }
local abstopromo = { [5] = "q", [4] = "r", [3] = "b", [2] = "n" }
local files = "abcdefgh"

local knightoffs = {
    { -2, -1 },
    { -2, 1 },
    { -1, -2 },
    { -1, 2 },
    { 1, -2 },
    { 1, 2 },
    { 2, -1 },
    { 2, 1 },
}
local kingoffs = {
    { -1, -1 },
    { -1, 0 },
    { -1, 1 },
    { 0, -1 },
    { 0, 1 },
    { 1, -1 },
    { 1, 0 },
    { 1, 1 },
}
local diagdirs = { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } }
local orthodirs = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
local queendirs = {
    { -1, -1 },
    { -1, 1 },
    { 1, -1 },
    { 1, 1 },
    { -1, 0 },
    { 1, 0 },
    { 0, -1 },
    { 0, 1 },
}

local matval = { [1] = 100, [2] = 320, [3] = 330, [4] = 500, [5] = 900, [6] = 20000 }

local function flat(rows)
    local out = table.create(64, 0)
    local k = 1
    for r = 1, 8 do
        local row = rows[r]
        for c = 1, 8 do
            out[k] = row[c]
            k += 1
        end
    end
    return out
end

local pst = {
    [1] = flat({
        { 0, 0, 0, 0, 0, 0, 0, 0 },
        { 50, 50, 50, 50, 50, 50, 50, 50 },
        { 10, 10, 20, 30, 30, 20, 10, 10 },
        { 5, 5, 10, 27, 27, 10, 5, 5 },
        { 0, 0, 0, 24, 24, 0, 0, 0 },
        { 5, -5, -10, 0, 0, -10, -5, 5 },
        { 5, 10, 10, -22, -22, 10, 10, 5 },
        { 0, 0, 0, 0, 0, 0, 0, 0 },
    }),
    [2] = flat({
        { -50, -40, -30, -30, -30, -30, -40, -50 },
        { -40, -20, 0, 0, 0, 0, -20, -40 },
        { -30, 0, 10, 15, 15, 10, 0, -30 },
        { -30, 5, 15, 20, 20, 15, 5, -30 },
        { -30, 0, 15, 20, 20, 15, 0, -30 },
        { -30, 5, 10, 15, 15, 10, 5, -30 },
        { -40, -20, 0, 5, 5, 0, -20, -40 },
        { -50, -40, -30, -30, -30, -30, -40, -50 },
    }),
    [3] = flat({
        { -20, -10, -10, -10, -10, -10, -10, -20 },
        { -10, 0, 0, 0, 0, 0, 0, -10 },
        { -10, 0, 5, 10, 10, 5, 0, -10 },
        { -10, 5, 5, 10, 10, 5, 5, -10 },
        { -10, 0, 10, 10, 10, 10, 0, -10 },
        { -10, 10, 10, 10, 10, 10, 10, -10 },
        { -10, 5, 0, 0, 0, 0, 5, -10 },
        { -20, -10, -10, -10, -10, -10, -10, -20 },
    }),
    [4] = flat({
        { 0, 0, 0, 0, 0, 0, 0, 0 },
        { 5, 10, 10, 10, 10, 10, 10, 5 },
        { -5, 0, 0, 0, 0, 0, 0, -5 },
        { -5, 0, 0, 0, 0, 0, 0, -5 },
        { -5, 0, 0, 0, 0, 0, 0, -5 },
        { -5, 0, 0, 0, 0, 0, 0, -5 },
        { -5, 0, 0, 0, 0, 0, 0, -5 },
        { 0, 0, 0, 5, 5, 0, 0, 0 },
    }),
    [5] = flat({
        { -20, -10, -10, -5, -5, -10, -10, -20 },
        { -10, 0, 0, 0, 0, 0, 0, -10 },
        { -10, 0, 5, 5, 5, 5, 0, -10 },
        { -5, 0, 5, 5, 5, 5, 0, -5 },
        { 0, 0, 5, 5, 5, 5, 0, -5 },
        { -10, 5, 5, 5, 5, 5, 0, -10 },
        { -10, 0, 5, 0, 0, 0, 0, -10 },
        { -20, -10, -10, -5, -5, -10, -10, -20 },
    }),
    [6] = flat({
        { -30, -40, -40, -50, -50, -40, -40, -30 },
        { -30, -40, -40, -50, -50, -40, -40, -30 },
        { -30, -40, -40, -50, -50, -40, -40, -30 },
        { -30, -40, -40, -50, -50, -40, -40, -30 },
        { -20, -30, -30, -40, -40, -30, -30, -20 },
        { -10, -20, -20, -20, -20, -20, -20, -10 },
        { 20, 20, 0, 0, 0, 0, 20, 20 },
        { 20, 30, 10, 0, 0, 10, 30, 20 },
    }),
}

local kingend = flat({
    { -50, -40, -30, -20, -20, -30, -40, -50 },
    { -30, -20, -10, 0, 0, -10, -20, -30 },
    { -30, -10, 20, 30, 30, 20, -10, -30 },
    { -30, -10, 30, 40, 40, 30, -10, -30 },
    { -30, -10, 30, 40, 40, 30, -10, -30 },
    { -30, -10, 20, 30, 30, 20, -10, -30 },
    { -30, -30, 0, 0, 0, 0, -30, -30 },
    { -50, -30, -30, -30, -30, -30, -30, -50 },
})

local profiles = {
    [1600] = { depth = 2, time = 0.14, noise = 36 },
    [2000] = { depth = 3, time = 0.3, noise = 12 },
    [2500] = { depth = 4, time = 0.65, noise = 0 },
    [3000] = { depth = 5, time = 1.25, noise = 0 },
}

function rules.algtoidx(sq)
    if type(sq) ~= "string" or #sq < 2 then
        return nil
    end
    local f = string.byte(sq, 1) - 96
    local r = tonumber(string.sub(sq, 2, 2))
    if not r or f < 1 or f > 8 or r < 1 or r > 8 then
        return nil
    end
    return (8 - r) * 8 + f
end

function rules.idxtoalg(idx)
    local z = idx - 1
    local r = 8 - math.floor(z / 8)
    local f = (z % 8) + 1
    return string.sub(files, f, f) .. tostring(r)
end

function rules.movetouci(m)
    local s = rules.idxtoalg(m.from) .. rules.idxtoalg(m.to)
    if m.promo and m.promo ~= 0 then
        s = s .. (abstopromo[m.promo] or "q")
    end
    return s
end

function rules.fromfen(fen)
    local src = (fen and fen ~= "") and fen or rules.startfen
    local parts = {}
    for tok in string.gmatch(src, "%S+") do
        table.insert(parts, tok)
    end
    local b = table.create(64, 0)
    local idx = 1
    for i = 1, #(parts[1] or "") do
        local ch = string.sub(parts[1], i, i)
        if ch ~= "/" then
            local n = tonumber(ch)
            if n then
                idx += n
            else
                b[idx] = fenmap[ch] or 0
                idx += 1
            end
        end
    end
    local turn = (parts[2] == "b") and -1 or 1
    local cstr = parts[3] or "-"
    local castle = 0
    if string.find(cstr, "K", 1, true) then
        castle += 1
    end
    if string.find(cstr, "Q", 1, true) then
        castle += 2
    end
    if string.find(cstr, "k", 1, true) then
        castle += 4
    end
    if string.find(cstr, "q", 1, true) then
        castle += 8
    end
    local ep = 0
    if parts[4] and parts[4] ~= "-" then
        ep = rules.algtoidx(parts[4]) or 0
    end
    return {
        b = b,
        turn = turn,
        castle = castle,
        ep = ep,
        half = tonumber(parts[5]) or 0,
        full = tonumber(parts[6]) or 1,
    }
end

function rules.isattacked(b, sq, byside)
    local z = sq - 1
    local r = math.floor(z / 8)
    local c = z % 8
    local pr = r + byside
    if pr >= 0 and pr <= 7 then
        if c > 0 and b[pr * 8 + c] == byside then
            return true
        end
        if c < 7 and b[pr * 8 + c + 2] == byside then
            return true
        end
    end
    local wn = byside * 2
    for i = 1, 8 do
        local nr = r + knightoffs[i][1]
        local nc = c + knightoffs[i][2]
        if nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 then
            if b[nr * 8 + nc + 1] == wn then
                return true
            end
        end
    end
    local wk = byside * 6
    for i = 1, 8 do
        local nr = r + kingoffs[i][1]
        local nc = c + kingoffs[i][2]
        if nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 then
            if b[nr * 8 + nc + 1] == wk then
                return true
            end
        end
    end
    local wb, wq, wr = byside * 3, byside * 5, byside * 4
    for i = 1, 4 do
        local dr, dc = diagdirs[i][1], diagdirs[i][2]
        local nr, nc = r + dr, c + dc
        while nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 do
            local p = b[nr * 8 + nc + 1]
            if p ~= 0 then
                if p == wb or p == wq then
                    return true
                end
                break
            end
            nr += dr
            nc += dc
        end
    end
    for i = 1, 4 do
        local dr, dc = orthodirs[i][1], orthodirs[i][2]
        local nr, nc = r + dr, c + dc
        while nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 do
            local p = b[nr * 8 + nc + 1]
            if p ~= 0 then
                if p == wr or p == wq then
                    return true
                end
                break
            end
            nr += dr
            nc += dc
        end
    end
    return false
end

function rules.findking(b, side)
    local k = side * 6
    for i = 1, 64 do
        if b[i] == k then
            return i
        end
    end
    return nil
end

function rules.incheck(st, side)
    local s = side or st.turn
    local ksq = rules.findking(st.b, s)
    if not ksq then
        return false
    end
    return rules.isattacked(st.b, ksq, -s)
end

function rules.makemove(st, m)
    local b = st.b
    local from, to = m.from, m.to
    local piece = b[from]
    local side = st.turn
    local abs = math.abs(piece)
    local cap = b[to]
    local undo = {
        from = from,
        to = to,
        piece = piece,
        cap = cap,
        castle = st.castle,
        ep = st.ep,
        half = st.half,
        full = st.full,
        epsq = 0,
        rfrom = 0,
        rto = 0,
    }
    b[from] = 0
    if abs == 1 and to == st.ep and cap == 0 then
        local epsq = to + side * 8
        undo.epsq = epsq
        undo.cap = b[epsq]
        b[epsq] = 0
    end
    if m.promo and m.promo ~= 0 then
        b[to] = side * m.promo
    else
        b[to] = piece
    end
    if abs == 6 and math.abs(to - from) == 2 then
        if to > from then
            undo.rfrom = from + 3
            undo.rto = from + 1
        else
            undo.rfrom = from - 4
            undo.rto = from - 1
        end
        b[undo.rto] = b[undo.rfrom]
        b[undo.rfrom] = 0
    end
    local nc = st.castle
    if nc ~= 0 then
        if from == 61 or to == 61 then
            nc = bit32.band(nc, bit32.bnot(3))
        end
        if from == 5 or to == 5 then
            nc = bit32.band(nc, bit32.bnot(12))
        end
        if from == 64 or to == 64 then
            nc = bit32.band(nc, bit32.bnot(1))
        end
        if from == 57 or to == 57 then
            nc = bit32.band(nc, bit32.bnot(2))
        end
        if from == 8 or to == 8 then
            nc = bit32.band(nc, bit32.bnot(4))
        end
        if from == 1 or to == 1 then
            nc = bit32.band(nc, bit32.bnot(8))
        end
    end
    st.castle = nc
    if abs == 1 and math.abs(to - from) == 16 then
        st.ep = (from + to) / 2
    else
        st.ep = 0
    end
    if abs == 1 or undo.cap ~= 0 then
        st.half = 0
    else
        st.half += 1
    end
    if side == -1 then
        st.full += 1
    end
    st.turn = -side
    return undo
end

function rules.unmakemove(st, u)
    local b = st.b
    st.turn = -st.turn
    st.castle = u.castle
    st.ep = u.ep
    st.half = u.half
    st.full = u.full
    b[u.from] = u.piece
    if u.epsq ~= 0 then
        b[u.to] = 0
        b[u.epsq] = u.cap
    else
        b[u.to] = u.cap
    end
    if u.rfrom ~= 0 then
        b[u.rfrom] = b[u.rto]
        b[u.rto] = 0
    end
end

local function addpawnmoves(out, from, to, ispromo, onlycaps, iscap)
    if onlycaps and not iscap and not ispromo then
        return
    end
    if ispromo then
        table.insert(out, { from = from, to = to, promo = 5 })
        if not onlycaps then
            table.insert(out, { from = from, to = to, promo = 4 })
            table.insert(out, { from = from, to = to, promo = 3 })
            table.insert(out, { from = from, to = to, promo = 2 })
        end
    else
        table.insert(out, { from = from, to = to, promo = 0 })
    end
end

function rules.genmoves(st, onlycaps)
    local b = st.b
    local side = st.turn
    local pseudo = {}
    local promorow = (side == 1) and 0 or 7
    local startrow = (side == 1) and 6 or 1
    for sq = 1, 64 do
        local p = b[sq]
        if p * side > 0 then
            local abs = math.abs(p)
            local z = sq - 1
            local r = math.floor(z / 8)
            local c = z % 8
            if abs == 1 then
                local nr = r - side
                if nr >= 0 and nr <= 7 then
                    local fwd = nr * 8 + c + 1
                    if b[fwd] == 0 then
                        addpawnmoves(pseudo, sq, fwd, nr == promorow, onlycaps, false)
                        if not onlycaps and r == startrow then
                            local fwd2 = (nr - side) * 8 + c + 1
                            if b[fwd2] == 0 then
                                table.insert(pseudo, { from = sq, to = fwd2, promo = 0 })
                            end
                        end
                    end
                    for _, dc in ipairs({ -1, 1 }) do
                        local nc = c + dc
                        if nc >= 0 and nc <= 7 then
                            local capsq = nr * 8 + nc + 1
                            if b[capsq] * side < 0 or capsq == st.ep then
                                addpawnmoves(pseudo, sq, capsq, nr == promorow, onlycaps, true)
                            end
                        end
                    end
                end
            elseif abs == 2 then
                for i = 1, 8 do
                    local nr = r + knightoffs[i][1]
                    local nc = c + knightoffs[i][2]
                    if nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 then
                        local to = nr * 8 + nc + 1
                        local t = b[to]
                        if t * side <= 0 and (not onlycaps or t ~= 0) then
                            table.insert(pseudo, { from = sq, to = to, promo = 0 })
                        end
                    end
                end
            elseif abs == 6 then
                for i = 1, 8 do
                    local nr = r + kingoffs[i][1]
                    local nc = c + kingoffs[i][2]
                    if nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 then
                        local to = nr * 8 + nc + 1
                        local t = b[to]
                        if t * side <= 0 and (not onlycaps or t ~= 0) then
                            table.insert(pseudo, { from = sq, to = to, promo = 0 })
                        end
                    end
                end
                if not onlycaps and not rules.isattacked(b, sq, -side) then
                    if side == 1 and sq == 61 then
                        if
                            bit32.band(st.castle, 1) ~= 0
                            and b[62] == 0
                            and b[63] == 0
                            and b[64] == 4
                            and not rules.isattacked(b, 62, -1)
                            and not rules.isattacked(b, 63, -1)
                        then
                            table.insert(pseudo, { from = 61, to = 63, promo = 0 })
                        end
                        if
                            bit32.band(st.castle, 2) ~= 0
                            and b[60] == 0
                            and b[59] == 0
                            and b[58] == 0
                            and b[57] == 4
                            and not rules.isattacked(b, 60, -1)
                            and not rules.isattacked(b, 59, -1)
                        then
                            table.insert(pseudo, { from = 61, to = 59, promo = 0 })
                        end
                    elseif side == -1 and sq == 5 then
                        if
                            bit32.band(st.castle, 4) ~= 0
                            and b[6] == 0
                            and b[7] == 0
                            and b[8] == -4
                            and not rules.isattacked(b, 6, 1)
                            and not rules.isattacked(b, 7, 1)
                        then
                            table.insert(pseudo, { from = 5, to = 7, promo = 0 })
                        end
                        if
                            bit32.band(st.castle, 8) ~= 0
                            and b[4] == 0
                            and b[3] == 0
                            and b[2] == 0
                            and b[1] == -4
                            and not rules.isattacked(b, 4, 1)
                            and not rules.isattacked(b, 3, 1)
                        then
                            table.insert(pseudo, { from = 5, to = 3, promo = 0 })
                        end
                    end
                end
            else
                local dirs = (abs == 3) and diagdirs or ((abs == 4) and orthodirs or queendirs)
                for i = 1, #dirs do
                    local dr, dc = dirs[i][1], dirs[i][2]
                    local nr, nc = r + dr, c + dc
                    while nr >= 0 and nr <= 7 and nc >= 0 and nc <= 7 do
                        local to = nr * 8 + nc + 1
                        local t = b[to]
                        if t == 0 then
                            if not onlycaps then
                                table.insert(pseudo, { from = sq, to = to, promo = 0 })
                            end
                        else
                            if t * side < 0 then
                                table.insert(pseudo, { from = sq, to = to, promo = 0 })
                            end
                            break
                        end
                        nr += dr
                        nc += dc
                    end
                end
            end
        end
    end
    local legal = {}
    for i = 1, #pseudo do
        local m = pseudo[i]
        local u = rules.makemove(st, m)
        if not rules.incheck(st, side) then
            table.insert(legal, m)
        end
        rules.unmakemove(st, u)
    end
    return legal
end

function rules.applyuci(st, uci)
    if type(uci) ~= "string" or #uci < 4 then
        return false
    end
    local from = rules.algtoidx(string.sub(uci, 1, 2))
    local to = rules.algtoidx(string.sub(uci, 3, 4))
    local pchar = string.sub(uci, 5, 5):lower()
    local promo = promotoabs[pchar] or 0
    if not from or not to then
        return false
    end
    local moves = rules.genmoves(st, false)
    for i = 1, #moves do
        local m = moves[i]
        if
            m.from == from
            and m.to == to
            and (m.promo == promo or (promo == 0 and m.promo == 0))
        then
            rules.makemove(st, m)
            return true
        end
    end
    return false
end

function rules.fromucis(fen, ucis)
    local st = rules.fromfen(fen)
    if type(ucis) == "table" then
        for i = 1, #ucis do
            rules.applyuci(st, ucis[i])
        end
    end
    return st
end

function rules.status(st)
    local moves = rules.genmoves(st, false)
    if #moves == 0 then
        if rules.incheck(st, st.turn) then
            return st.turn == 1 and "black wins" or "white wins"
        end
        return "stalemate"
    end
    if st.half >= 100 then
        return "draw (50-move)"
    end
    local minors = 0
    for i = 1, 64 do
        local a = math.abs(st.b[i])
        if a == 1 or a == 4 or a == 5 then
            return nil
        elseif a == 2 or a == 3 then
            minors += 1
        end
    end
    if minors <= 1 then
        return "draw"
    end
    return nil
end

local function mirror(sq)
    local z = sq - 1
    local r = math.floor(z / 8)
    local c = z % 8
    return (7 - r) * 8 + c + 1
end

local function evaluate(st)
    local b = st.b
    local score = 0
    local nonpawn = 0
    local wb, bb = 0, 0
    for i = 1, 64 do
        local p = b[i]
        if p ~= 0 then
            local a = math.abs(p)
            if a >= 2 and a <= 5 then
                nonpawn += matval[a]
            end
            if p == 3 then
                wb += 1
            elseif p == -3 then
                bb += 1
            end
        end
    end
    local endgame = nonpawn <= 2600
    for i = 1, 64 do
        local p = b[i]
        if p ~= 0 then
            local a = math.abs(p)
            local sq = (p > 0) and i or mirror(i)
            local tab = (a == 6 and endgame) and kingend or pst[a]
            local v = matval[a] + tab[sq]
            if p > 0 then
                score += v
            else
                score -= v
            end
        end
    end
    if wb >= 2 then
        score += 30
    end
    if bb >= 2 then
        score -= 30
    end
    return score * st.turn
end

local function movekey(m)
    return m.from * 1024 + m.to * 16 + m.promo
end

local function boardkey(st)
    local b = st.b
    local parts = table.create(67)
    for i = 1, 64 do
        parts[i] = string.char(b[i] + 70)
    end
    parts[65] = st.turn == 1 and "w" or "b"
    parts[66] = string.char(st.castle + 65)
    parts[67] = string.char(st.ep + 33)
    return table.concat(parts)
end

local function ordermoves(st, moves, ttkey)
    local b = st.b
    table.sort(moves, function(x, y)
        local sx, sy = 0, 0
        if ttkey then
            if movekey(x) == ttkey then
                sx = 1000000
            end
            if movekey(y) == ttkey then
                sy = 1000000
            end
        end
        local vx, vy = math.abs(b[x.to]), math.abs(b[y.to])
        if vx ~= 0 then
            sx += matval[vx] * 10 - matval[math.abs(b[x.from])]
        end
        if vy ~= 0 then
            sy += matval[vy] * 10 - matval[math.abs(b[y.from])]
        end
        if x.promo ~= 0 then
            sx += matval[x.promo] * 8
        end
        if y.promo ~= 0 then
            sy += matval[y.promo] * 8
        end
        return sx > sy
    end)
end

function engine.think(fen, ucis, opts, ctrl)
    local rating = (opts and opts.rating) or 2000
    local prof = profiles[rating] or profiles[2000]
    local st = rules.fromfen(fen)
    local history = {}
    history[boardkey(st)] = 1
    if type(ucis) == "table" then
        for i = 1, #ucis do
            if rules.applyuci(st, ucis[i]) then
                local hk = boardkey(st)
                history[hk] = (history[hk] or 0) + 1
            end
        end
    end
    local rootmoves = rules.genmoves(st, false)
    if #rootmoves == 0 then
        return nil
    end
    if #rootmoves == 1 then
        return rules.movetouci(rootmoves[1])
    end

    local deadline = os.clock() + prof.time
    local cancelled = ctrl and ctrl.cancelled
    local aborted = false
    local nodes = 0
    local curdepth = 1
    local tt = {}

    local function checkstop()
        nodes += 1
        if nodes % 512 == 0 then
            if cancelled and cancelled() then
                aborted = true
                return true
            end
            if curdepth > 1 and os.clock() >= deadline then
                aborted = true
                return true
            end
            if nodes % 4096 == 0 and task and task.wait then
                task.wait()
            end
        end
        return aborted
    end

    local function qsearch(alpha, beta, qd)
        if checkstop() then
            return 0
        end
        local best = evaluate(st)
        if best >= beta then
            return best
        end
        if best > alpha then
            alpha = best
        end
        if qd <= 0 then
            return best
        end
        local caps = rules.genmoves(st, true)
        ordermoves(st, caps, nil)
        for i = 1, #caps do
            local u = rules.makemove(st, caps[i])
            local sc = -qsearch(-beta, -alpha, qd - 1)
            rules.unmakemove(st, u)
            if aborted then
                return 0
            end
            if sc > best then
                best = sc
            end
            if sc > alpha then
                alpha = sc
            end
            if alpha >= beta then
                break
            end
        end
        return best
    end

    local function negamax(depth, alpha, beta, ply)
        if checkstop() then
            return 0
        end
        local bkey = boardkey(st)
        if ply > 0 and (history[bkey] or 0) >= 2 then
            return 0
        end
        local origalpha = alpha
        local entry = tt[bkey]
        if entry and entry.depth >= depth then
            local esc = entry.score
            if esc > 18000 then
                esc -= ply
            elseif esc < -18000 then
                esc += ply
            end
            if entry.flag == 0 then
                return esc
            elseif entry.flag == 1 and esc >= beta then
                return esc
            elseif entry.flag == 2 and esc <= alpha then
                return esc
            end
        end

        if depth <= 0 then
            return qsearch(alpha, beta, 4)
        end

        local moves = rules.genmoves(st, false)
        if #moves == 0 then
            if rules.incheck(st, st.turn) then
                return -19000 + ply
            end
            return 0
        end

        ordermoves(st, moves, entry and entry.best)
        local bestscore = -30000
        local bestm = moves[1]

        history[bkey] = (history[bkey] or 0) + 1
        for i = 1, #moves do
            local m = moves[i]
            local u = rules.makemove(st, m)
            local sc = -negamax(depth - 1, -beta, -alpha, ply + 1)
            rules.unmakemove(st, u)
            if aborted then
                history[bkey] -= 1
                return 0
            end
            if sc > bestscore then
                bestscore = sc
                bestm = m
            end
            if sc > alpha then
                alpha = sc
            end
            if alpha >= beta then
                break
            end
        end
        history[bkey] -= 1

        local flag = 0
        if bestscore <= origalpha then
            flag = 2
        elseif bestscore >= beta then
            flag = 1
        end
        local storescore = bestscore
        if storescore > 18000 then
            storescore += ply
        elseif storescore < -18000 then
            storescore -= ply
        end
        tt[bkey] = { depth = depth, score = storescore, flag = flag, best = movekey(bestm) }
        return bestscore
    end

    local bestmove = rootmoves[1]
    local bestscore = -30000
    local bestkey = nil
    local rootscores = {}

    for d = 1, prof.depth do
        curdepth = d
        ordermoves(st, rootmoves, bestkey)
        local curbest = rootmoves[1]
        local curscore = -30000
        local alpha = -30000
        local beta = 30000
        local dscores = {}

        for i = 1, #rootmoves do
            local m = rootmoves[i]
            local u = rules.makemove(st, m)
            local sc = -negamax(d - 1, -beta, -alpha, 1)
            rules.unmakemove(st, u)
            if aborted then
                break
            end
            dscores[i] = sc
            if sc > curscore then
                curscore = sc
                curbest = m
            end
            if sc > alpha then
                alpha = sc
            end
        end

        if aborted then
            break
        end
        bestmove = curbest
        bestscore = curscore
        bestkey = movekey(curbest)
        rootscores = dscores
        if curscore > 15000 then
            break
        end
    end

    if prof.noise > 0 and bestscore < 15000 and #rootscores == #rootmoves then
        local top = -30000
        for i = 1, #rootmoves do
            if rootscores[i] >= bestscore - prof.noise * 2 then
                local noisy = rootscores[i] + math.random(-prof.noise, prof.noise)
                if noisy > top then
                    top = noisy
                    bestmove = rootmoves[i]
                end
            end
        end
    end

    return rules.movetouci(bestmove)
end

engine.rules = rules
engine.startfen = rules.startfen
engine.algtoidx = rules.algtoidx
engine.idxtoalg = rules.idxtoalg

return engine
