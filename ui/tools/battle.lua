-- A battleground with COUNT players a side, in retail and in WoW Forever: everything has its place, nothing lies on anything else.
UIWidgetTopCenterContainerFrame.widgetFrames={} MultiBarLeft=MultiBarLeft or CreateFrame("Frame",nil,UIParent)
W.names=setmetatable({player="Merl",target="Tarkas"},{__index=function(_,u) return u end})
local N={} for w in ("Dredge Selwyn Tessa Morrak Grodan Thessa Vex Kael Runa Orin Bram Ilya Sorn Maeve Tarkas Wildorn Fenn Lyra Hask Odra Pell Quill Rook Sable Tamsin Ulric Vane Wren Yorin Zara Aldo Brisa Corin Dara Edda Falk Gwen Hale Isolde Jorn"):gmatch("%S+") do N[#N+1]=w end
local CL={"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
local count=tonumber(os.getenv("COUNT") or 15)
SlideUISettings={modules={}} for _,m in ipairs(ns.modules()) do SlideUISettings.modules[m.key]=({units=1,score=1,foes=1,raid=1,everyday=count<=10 and 1 or nil,minimap=1,chat=nil,experience=1,fps=1})[m.key]~=nil end
IsInRaid=function() return true end IsInGroup=function() return true end GetNumGroupMembers=function() return count end
W.inst="pvp" W.state=3 W.subzone="Farm" W.scores={} W.roster={}
GetBattlefieldArenaFaction=function() return 1 end
for i=1,count do W.roster[i]=math.ceil(i/5) W.names["raid"..i]=N[i] W.scores[i]={name=N[(i+14)%40+1],faction=0,classToken=CL[i%9+1],talentSpec=({"Marksmanship","Beast Mastery","Assassination"})[i%3+1],roleAssigned=i%4==0 and 4 or 2} end
GetRaidRosterInfo=function(i) if W.roster[i] then return N[i],0,W.roster[i] end end
UnitName=function(u) return W.names[u] end
UnitClassBase=function(u) local n=tonumber(u:match("raid(%d+)") or 3) return CL[(n*5)%9+1] end
UnitGroupRolesAssigned=function(u) local n=tonumber(u:match("raid(%d+)") or 1) return n%4==0 and "HEALER" or "DAMAGER" end
local PLATES,FACING=count>15 and 12 or 0,{} -- how many enemies are near, and which of them have you as their target
UnitExists=function(u) local n=u:match("^nameplate(%d+)$") if n then return tonumber(n)<=PLATES end n=u:match("^raid(%d+)$") if n then return tonumber(n)<=count end return u=="player" or u=="target" end
W.bgzone=count>15 and 30 or 2107
W.pois=count>15 and {{name="Stonehearth Bunker",textureIndex=11},{name="Snowfall Graveyard",textureIndex=8},{name="Tower Point",textureIndex=10},{name="Icewing Bunker",textureIndex=11}} or {{name="Farm",textureIndex=31},{name="Stables",textureIndex=36}}
C_UIWidgetManager=setmetatable({GetTopCenterWidgetSetID=function() return 1 end,GetAllWidgetsBySetID=function() return count>15 and {} or {{widgetID=5,widgetType=3}} end,GetDoubleStatusBarWidgetVisualizationInfo=function() W.l=(W.l or 800)+20 return {leftBarMax=1500,leftBarValue=W.l,rightBarValue=W.l*.6} end},{__index=C_UIWidgetManager}) Enum.UIWidgetVisualizationType=Enum.UIWidgetVisualizationType or {} Enum.UIWidgetVisualizationType.DoubleStatusBar=3

-- The game's bag bar with the mouse on it: in WoW Forever in the corner where our layout has it, in Retail moved by hand into our frames.
StatusTrackingBarInfo=StatusTrackingBarInfo or {BarsEnum={}} BagsBar:SetSize(W.forever and 160 or 30,W.forever and 30 or 160) BagsBar:ClearAllPoints() if W.forever then BagsBar:SetPoint("BOTTOMRIGHT",UIParent,"BOTTOMRIGHT",-19,4) else BagsBar:SetPoint("BOTTOM",UIParent,"BOTTOMLEFT",119.3,282) end W.over=BagsBar
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") fire("GROUP_ROSTER_UPDATE") for i=1,12 do tick(1) end
if count>15 then W.pois[1].textureIndex=12 W.pois[2].textureIndex=4 tick(1) W.pois[3].textureIndex=9 else W.pois[1].textureIndex=32 tick(1) W.pois[2].textureIndex=39 end
for i=1,3 do tick(1) end
for _,b in ipairs(ns.frameGroups.raid.blocks) do local n=tonumber(b.unit:match("%d+")) b.click.shown=n<=count end

if os.getenv("O") then svg(os.getenv("O").."bg.svg",1.2) end
local bad=0
local function is(what,got,want) if got~=want then bad=bad+1 print("FAIL",(W.forever and "Forever " or "Retail ")..count.." "..what,tostring(got).." ~= "..tostring(want)) end end
local function versus(event,unit) for _,o in ipairs(allobjs) do local f=o.scripts.OnEvent if f and debug.getinfo(f).source:find("Versus.lua") then f(o,event,unit) end end end
for i=1,PLATES do W.names["nameplate"..i]=N[(i+14)%40+1] versus("NAME_PLATE_UNIT_ADDED","nameplate"..i) end
local function text(pattern) for _,o in ipairs(allobjs) do if o.kind=="text" and o.text and tostring(o.text):find(pattern) and visible(o) then return o end end end
local function box(name,list) local l,t,r,b=1e9,1e9,-1e9,-1e9 for _,o in ipairs(list) do local x,y,w,h=rect(o) l,t,r,b=math.min(l,x),math.min(t,y),math.max(r,x+w),math.max(b,y+h) end return {name,l,t,r,b} end
local team,foes,calls={},{},{}
for _,b in ipairs(ns.frameGroups.raid.blocks) do if b.click.shown then team[#team+1]=b.click end end
for _,o in ipairs(allobjs) do if o.key and o.spec and o.healer and visible(o) then foes[#foes+1]=o end if o.says then calls[#calls+1]=o end end
is("the whole team",#team,count) is("all enemies, or the ones near you",#foes,count>15 and 10 or count) is("six calls",#calls,6)
is("what a call writes",calls[3].attr.macrotext,"/instance Inc 3 Farm")
W.shield=35 for _,o in ipairs(allobjs) do local f=o.scripts.OnEvent if f and debug.getinfo(f).source:find("Raid.lua") then f(o,"UNIT_ABSORB_AMOUNT_CHANGED","raid2") end end do local seen for _,b in ipairs(ns.frameGroups.raid.blocks) do if b.unit=="raid2" then seen=b.shield.v end end is("shields in the raid",seen,35) end W.shield=nil for _,o in ipairs(allobjs) do local f=o.scripts.OnEvent if f and debug.getinfo(f).source:find("Raid.lua") then f(o,"UNIT_ABSORB_AMOUNT_CHANGED","raid2") end end
local size=count>15 and "64x32" or "72x36" is("size of a mate",team[1].w.."x"..team[1].h,size)
is("size of an enemy",foes[1].w.."x"..foes[1].h,count>15 and "120x24" or "190x21")
local score={} for _,o in ipairs(allobjs) do if o.time and o.name and o.fill and visible(o) then score[#score+1]=o end end
is("bases",#score,count>15 and 3 or 2)
is("time of a tower",count<=15 or text(W.forever and "^4:5" or "^3:5")~=nil,true)
local all={box("team",team),box("enemies",foes),box("calls",calls),box("bases",score)}
for _,name in ipairs({"player","target","minimap"}) do for _,o in ipairs(allobjs) do if o.title==({player="Player",target="Target",minimap="Minimap"})[name] then all[#all+1]=box(name,{o}) end end end
is("the frames and the map are compared too",#all,7)
for i,a in ipairs(all) do is(a[1].." on the screen",a[2]>=0 and a[4]<=UW and a[3]>=0 and a[5]<=UH,true)
  for j=i+1,#all do local b=all[j] is(a[1].." beside "..b[1],a[2]<b[4]-.5 and b[2]<a[4]-.5 and a[3]<b[5]-.5 and b[3]<a[5]-.5,false) end end
is("quests make room",ObjectiveTrackerFrame.alpha,0)
local function bags() tick(1) for _=1,9 do for _,o in ipairs(allobjs) do local f=o.scripts.OnUpdate if f and debug.getinfo(f).source:find("Everyday.lua") then f(o,.1) end end end return ("%d %s"):format(BagsBar.alpha,tostring(MainMenuBarBackpackButton:IsMouseEnabled())) end
local under=false for _,one in ipairs({all[1],all[3]}) do local x,y,w,h=rect(BagsBar) under=under or one[2]<x+w and x<one[4] and one[3]<y+h and y<one[5] end
is("the team stands on the bag bar",under,not W.forever) is("which gives way",bags(),W.forever and "1 true" or "0 false")
if count>15 then
  local old,dead=UnitIsUnit,UnitIsDeadOrGhost UnitIsUnit=function(a,b) if b=="player" and a:find("^nameplate") then return FACING[a:match("^(nameplate%d+)target")] or false end return a==b end UnitIsDeadOrGhost=function() return false end
  local function rows() local seen,arms={},{} for _,o in ipairs(allobjs) do if o.view and o.view.button==o then if visible(o.view) then seen[#seen+1]=o.key end if visible(o) then arms[#arms+1]=o end end end return seen,arms end
  local seen,arms=rows() is("ten at most",#seen,10) is("all of them can be clicked",#arms,10) is("and how many there are",text("^12 near$")~=nil,true)
  local healers=0 for _,s in ipairs(W.scores) do if s.faction==0 then healers=healers+(s.roleAssigned==4 and 1 or 0) end end
  is("a click hits the one it shows",arms[1].attr.macrotext:gsub("/targetexact ",""),arms[1].key)
  local first=arms[1].key W.combat=true
  local gone for i=1,12 do if ns.nameKey(UnitName("nameplate"..i))==first then gone="nameplate"..i end end
  gone=gone or "nameplate1" versus("NAME_PLATE_UNIT_REMOVED",gone) tick(.25) is("somebody leaves in a fight: pale for a moment",arms[1].key==first and arms[1].bar.alpha,.45)
  for _=1,5 do tick(1) end is("then gone",arms[1].view.shown,false)
  tick(.25) seen=rows() is("somebody else is there instead",#seen,10)
  for _,o in ipairs(allobjs) do if o.view and o.view.button==o and visible(o.view) and visible(o) then is("no button for somebody else",o.attr.macrotext,"/targetexact "..o.key) end end
  versus("NAME_PLATE_UNIT_ADDED",gone) W.combat=false tick(1) seen,arms=rows() is("after the fight all can be clicked again",#arms,10)
  ns.db.versusMany="healers" ns.frameGroups.versus.update() tick(1) seen=rows() local plain=#seen FACING.nameplate3=true tick(1) seen=rows()
  local hit for _,o in ipairs(allobjs) do if o.view and o.view.button==o and visible(o.view) and o.hits.shown then hit=o.key end end is("who attacks you, with swords",hit,ns.nameKey(UnitName("nameplate3")))
  ns.db.versusMany="number" ns.frameGroups.versus.update() tick(1) is("only the number",#rows(),0) is("which is there",text("^12 near$")~=nil,true)
  ns.db.versusMany="near" FACING={} ns.frameGroups.versus.update() UnitIsUnit,UnitIsDeadOrGhost=old,dead
  local all40=0 for _,o in ipairs(allobjs) do if o.view and o.view.button==o and visible(o) then all40=all40+1 end end is("back to ten",all40,10)
end
W.combat=true W.subzone="Stables" tick(1) is("a fight keeps the place it names",calls[3].attr.macrotext,"/instance Inc 3 Farm")
W.combat=false tick(1) is("and after it",calls[3].attr.macrotext,"/instance Inc 3 Stables")
if count>15 then for i=1,190 do tick(1) end W.pois[1].textureIndex=10 tick(1) is("the time is learned",ns.saved.baseSeconds[30]~=nil,true) end
W.inst=nil IsInRaid=function() return false end W.roster={}
for _,o in ipairs(allobjs) do local f=o.scripts.OnEvent if f then local s=debug.getinfo(f).source if s:find("Raid.lua") or s:find("Versus.lua") then f(o,"PLAYER_ENTERING_WORLD") end end end tick(1)
local left=0 for _,l in ipairs({team,foes,calls}) do for _,o in ipairs(l) do left=left+(visible(o) and 1 or 0) end end is("all gone outside",left,0)
is("quests are back",ObjectiveTrackerFrame.alpha,1) is("so is the bag bar",bags(),"1 true")
do local was=ns.db.editPlace ns.db.editPlace="pvp" ns.setPreview(true) for _=1,2 do tick(1) end ns.frameGroups.versus.update() is("quests make room in the preview too",ObjectiveTrackerFrame.alpha,0) ns.setPreview(false) ns.db.editPlace=was ns.frameGroups.versus.update() is("and are back after it",ObjectiveTrackerFrame.alpha,1) end
