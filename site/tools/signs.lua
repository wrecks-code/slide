-- Draws the signs of a fight once each, by the simulator of the addon. Every icon has a colour of its own, signs.py puts the picture there.
C_Timer.After = function() end
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
tick(1)
for _, o in ipairs(allobjs) do if o.parent == UIParent then o.shown = false end end

-- The simulator only knows some of the game's class colours.
local COLORS = {PALADIN = {0.96, 0.55, 0.73}, PRIEST = {1, 1, 1}, MAGE = {0.25, 0.78, 0.92}, SHAMAN = {0, 0.44, 0.87}}
C_ClassColor.GetClassColor = function(class) return {GetRGB = function() return unpack(COLORS[class]) end} end
UIParent:SetAlpha(1)

local HEIGHT, WIDE = 56, 270
local list = io.open(os.getenv("SHOTS") .. "icons.txt", "w")
local count = 0
local function picture(texture, name)
    count = count + 1
    texture.isIcon, texture.solid, texture.cleared, texture.c, texture.grey = true, nil, nil, {count / 100, 0, 0}, nil
    texture.file = "icon"
    list:write(name, "\n")
end
local function row(x, y, class, name, health, spec)
    local bar = ns.bar(UIParent, WIDE, HEIGHT)
    bar:SetPoint("CENTER", x, y)
    bar.fill:SetStatusBarColor(ns.classShade(class))
    bar.fill:SetValue(health / 100)
    local over = CreateFrame("Frame", nil, bar)
    over:SetAllPoints()
    over:SetFrameLevel(bar:GetFrameLevel() + 8)
    local label = ns.text(over, 20)
    label:SetPoint("LEFT", 12, 0)
    label:SetText(name)
    if health < 100 then
        local number = ns.text(over, 22)
        number:SetPoint("RIGHT", -10, 0)
        number:SetText(health)
    end
    local icon = ns.flatIcon(bar, HEIGHT)
    icon:SetPoint("RIGHT", bar, "LEFT", -4, 0)
    icon.cooldown:Hide()
    picture(icon.art, "spec_" .. spec)
    return bar, icon
end

local dying = row(-400, 200, "PALADIN", "Grodan", 16, 70)
ns.dyingSign(dying, 36, -63):SetAlpha(1)

local caster = row(400, 200, "PRIEST", "Selwyn", 92, 257)
local cast = ns.castBar(caster, WIDE + HEIGHT + 4, 36)
cast:SetPoint("TOPRIGHT", caster, "BOTTOMRIGHT", 0, -6)
cast.bar.fill:SetMinMaxValues(0, 1)
cast.bar.fill:SetValue(0.55)
cast.name:SetText("Flash Heal")
cast.fixed:SetAlpha(1)
cast:Show()
cast:SetAlpha(1)
picture(cast.icon.art, "2061")

local _, face = row(-400, -200, "MAGE", "Thessa", 74, 62)
local sign = ns.immuneSign(face, HEIGHT)
sign:Flash("icon")
sign:SetAlpha(1)
picture(sign.art, "5782")

local target, targetIcon = row(400, -200, "SHAMAN", "Morrak", 100, 264)
ns.outline(target, "target"):Show()
ns.outline(targetIcon, "target"):Show()
list:close()
UIParent.shown = true
svg(os.getenv("SHOTS") .. "signs.svg", 1.5)
