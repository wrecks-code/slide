-- The calls of one class: CLASS=MAGE. Every spell of its table is known and ready, the healer is arena2.
local n=0 local function is(name,a,b) n=n+1 if a==b then print("ok",name) else print("FAIL",W.class.." "..name..": "..tostring(a).." ~= "..tostring(b)) end end
geterrorhandler=function() return function(m) print("FAIL",W.class.." "..tostring(m):gsub("\n.*","")) end end
local kit=ns.callSpells
W.known={} for _,list in pairs(kit) do if type(list)=="table" then for _,e in ipairs(list) do W.known[type(e)=="table" and e[1] or e]=true end end end
fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD") tick(1)
ns.db.kick,ns.db.peel,ns.db.tranq,ns.db.cleanse=true,true,true,true W.inst="arena" W.foes=3 W.order={"arena2","arena1","arena3"} W.healer="arena2" W.names.arena1="A" W.names.arena2="B" W.names.arena3="C"
fire("PLAYER_ENTERING_WORLD")
ns.updateCalls() local drv for _,o in ipairs(allobjs) do local f=o.scripts.OnUpdate if f and debug.getinfo(f).source:find("/Calls.lua") then drv=o end end
is("runs",drv~=nil and drv.shown,true)
local function run() for i=1,15 do tick(.11) drv.scripts.OnUpdate(drv,.11) end end
local function alphaOf(o) local a=1 while o do a=a*o.alpha o=o.parent end return a end
local function seen(spell) for _,o in ipairs(allobjs) do if o.number and o.texture and o.texture.file=="spell:"..C_Spell.GetSpellName(spell) or o.number and o.texture and o.texture.file=="spell:"..spell then if visible(o) and alphaOf(o)>0 then return true end end end return false end
local function id(e) return type(e)=="table" and e[1] or e end
local ue=UnitExists function UnitExists(u) if u:find("target") then return W.names[u]~=nil end return ue(u) end
W.names.player="me" W.names.arena1target="me"
W.hp=1 run()
if kit.lock then is("hold the healer",seen(kit.lock[1]),true) W.range.arena2=false run() is("out of range",seen(kit.lock[1]),false) W.range.arena2=nil W.cd[kit.lock[1]]="cd" tick(6) run() if kit.lock[2] then is("the next one",seen(kit.lock[2]),true) end W.cd[kit.lock[1]]=nil end
-- Whoever is on a mate: the next one stands in for the first while that waits, so the place is never empty.
if kit.peel[2] then W.hp=.3 W.cd[kit.peel[1]]="cd" tick(6) run() is("the second way to stop an attacker",seen(kit.peel[2]),true) W.cd[kit.peel[1]]=nil W.hp=1 run() end
is("no defence at full health",seen(id(kit.defend[1])),false)
W.hp=.05 run() for i,d in ipairs(kit.defend) do if not d.free then -- each one if the others are gone
for _,o in ipairs(kit.defend) do W.cd[o[1]]=o~=d and "cd" or nil end run() is("defence "..d[1],seen(d[1]),true) end end for _,d in ipairs(kit.defend) do W.cd[d[1]]=nil end
for _,hp in ipairs{.65,.5,.35,.2,.05} do W.hp=hp run() local many=0 for _,d in ipairs(kit.defend) do many=many+(seen(d[1]) and 1 or 0) end is("one defence at "..hp,many<=1 and (many==1 or hp>.5),true) end is("peel",seen(kit.peel[1]),true)
if kit.guard then local g for _,e in ipairs(kit.guard) do if e.own~=false and not g then g=e[1] end end if g then is("guard",seen(g),true) end end
local units={} for _,o in ipairs(allobjs) do if o.kind=="AuraContainer" and o.slots and o.enabled then units[(#o.slots==2 and "purge" or "one")..o.unit]=true end end
is("purge watches",units.purgearena1==true,kit.purge~=nil)
is("mates watched, not oneself",units.oneparty1==true and not units.oneplayer,kit.cleanse~=nil)
ns.setPreview(true) for i=1,3 do run() end is("preview",true,true) ns.setPreview(false)
SlashCmdList.SLIDEUI("") card("Alerts and cooldowns","Ability alerts") for _,p in ipairs{"Your ability","Enemy casts","Help team"} do click(p) end
click("Ability alerts") is("no switch for what it lacks",finds("A strong buff on an enemy")~=nil,kit.purge~=nil)
do local own=false for _,d in ipairs(kit.defend) do own=own or not d.heal end is("a real defensive",own,true) is("holds their healer",(kit.lock or kit.follow or kit.trap)~=nil,true) end
if W.class=="PRIEST" or W.class=="DRUID" then is("around oneself by an item",W.reach~=nil,true) end
-- The spells of the alerts, changed on the page: one out, one of your own in.
do local d for _,one in ipairs(kit.defend) do if not one.free then d=d or one end end for _,o in ipairs(kit.defend) do W.cd[o[1]]=o~=d and "cd" or nil end W.hp=.05 run() is("asks for it",seen(d[1]),true)
ns.setSpell("callDefend",d[1],false) run() is("taken out: not any more",seen(d[1]),false) W.known[424242]=true ns.setSpell("callDefend",424242,true) run() is("one of your own",seen(424242),true) is("without a reload",ns.listsChanged or false,false) ns.resetSpells("callDefend") run() is("as it was",seen(d[1]) and not seen(424242),true) W.hp=1 end
print(n,"checks")
