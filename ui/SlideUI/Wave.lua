-- A row of icons swells under the mouse like the icons of a dock: the one there most, its neighbours less, and they make room for
-- each other. What is under the mouse stays under it, so the row never runs away from a click.
local _, ns = ...
local MOST, REACH, SPEED = 1.4, 1.1, 3.5 -- how large, how far it reaches in icons, and how fast in sizes per second

-- What a point moves by when everything before it grows. list: {at, size, more} along the row.
local function pushed(list, at)
    local by = 0
    for _, one in ipairs(list) do
        by = by + one.more * Clamp((at - one.at) / one.size + 0.5, 0, 1)
    end
    return by
end

-- row: along ("x" or "y"), away (where it grows to: "up", "down", "left" or "right"), on (the frame its places are counted in, from its lower left
-- corner), read() gives the icons as they stand at rest: {frame, x, y, wide, high}, rest(icons) puts them back, inside (a frame it stays in).
function ns.wave(row)
    local icons, lines, x, y
    local driver = CreateFrame("Frame")
    driver:Hide()
    local function stop()
        driver:Hide()
        if icons then
            for _, one in ipairs(icons) do
                one.frame:SetScale(1)
            end
            row.rest(icons)
            icons = nil
        end
    end
    local function start()
        icons, lines = row.read(), {} -- read may say only now which way the row runs
        local across = row.along == "x" and "y" or "x"
        for _, one in ipairs(icons) do
            local line
            for _, other in ipairs(lines) do -- the game places them a fraction beside each other
                line = line or math.abs(other[1][across] - one[across]) < (row.along == "x" and one.high or one.wide) / 2 and other or nil
            end
            if not line then
                line = {}
                lines[#lines + 1] = line
            end
            line[#line + 1] = one
            one.line, one.now = line, 1
            one.at, one.size = one[row.along], row.along == "x" and one.wide or one.high
            one.other = row.along == "x" and one.high or one.wide
        end
    end
    -- How far the icons between this one and the edge the row stands on have grown.
    local function below(one)
        local by = 0
        for _, other in ipairs(icons) do
            if math.abs(other.at - one.at) < 1 and (row.away == "up" and other.y < one.y or row.away == "down" and other.y > one.y or row.away == "left" and other.x > one.x or row.away == "right" and other.x < one.x) then
                by = by + (other.now - 1) * other.other
            end
        end
        return by
    end
    local function near(edge)
        for _, one in ipairs(icons) do
            if math.abs(x - one.nowX) <= one.wide * one.now / 2 + edge and math.abs(y - one.nowY) <= one.high * one.now / 2 + edge then
                return true
            end
        end
        return false
    end
    local function draw(passed, over)
        local still = not over
        for _, one in ipairs(icons) do
            local far = ((x - one.x) ^ 2 + (y - one.y) ^ 2) / (one.size * REACH) ^ 2
            local goal = over and 1 + (MOST - 1) * math.exp(-far / 2) or 1
            one.now = one.now + Clamp(goal - one.now, -SPEED * passed, SPEED * passed)
            one.more = (one.now - 1) * one.size
            still = still and one.now == 1
        end
        local first, last = -math.huge, math.huge
        local left, low, wide, high = ns.rectOf(row.inside)
        local onLeft, onLow = ns.rectOf(row.on)
        local scale = row.on:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if left and onLeft then
            first = (row.along == "x" and left - onLeft or low - onLow) / scale
            last = first + (row.along == "x" and wide or high) / scale
        end
        for _, line in ipairs(lines) do
            local held, low, high = pushed(line, row.along == "x" and x or y), math.huge, -math.huge
            for _, one in ipairs(line) do
                one.to = one.at + pushed(line, one.at) - held
                low = math.min(low, one.to - one.size * one.now / 2)
                high = math.max(high, one.to + one.size * one.now / 2)
            end
            local back = high > last and last - high or low < first and first - low or 0
            for _, one in ipairs(line) do
                local grown = (one.now - 1) * one.other / 2 + below(one)
                one.nowX, one.nowY = one.x, one.y
                if row.along == "x" then
                    one.nowX, one.nowY = one.to + back, one.y + (row.away == "up" and grown or -grown)
                else
                    one.nowX, one.nowY = one.x + (row.away == "left" and -grown or grown), one.to + back
                end
                one.frame:SetScale(one.now)
                one.frame:ClearAllPoints()
                one.frame:SetPoint("CENTER", row.on, "BOTTOMLEFT", one.nowX / one.now, one.nowY / one.now)
            end
        end
        return still
    end
    local function mouse()
        local left, low = row.on:GetRect()
        local scale, atX, atY = row.on:GetEffectiveScale(), GetCursorPosition()
        return atX / scale - left, atY / scale - low
    end
    local over = false
    driver:SetScript("OnUpdate", function(_, passed)
        if not row.on:IsVisible() or row.may and not row.may() then
            return stop()
        end
        if not icons then
            start()
        end
        local oldX, oldY = x, y
        x, y = mouse()
        for _, one in ipairs(icons) do
            one.nowX, one.nowY = one.nowX or one.x, one.nowY or one.y
        end
        over = not IsMouselooking() and near(row.edge or 6)
        if not over then
            x, y = oldX or x, oldY or y -- it settles where the mouse left it
        end
        if draw(passed, over) then
            stop()
        end
    end)
    return {
        come = function() -- the mouse is on one of them
            if not row.may or row.may() then
                driver:Show()
            end
        end,
        stop = stop,
        fresh = function() -- somebody else has just put them in their places
            if icons then
                for _, one in ipairs(icons) do
                    one.frame:SetScale(1)
                end
                icons = nil
            end
        end,
    }
end
