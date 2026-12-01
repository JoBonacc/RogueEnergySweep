-- Mock the native API contract around actual addon functions; not a live-client test.
local f=assert(io.open("addon/RogueEnergySweep/RogueEnergySweep.lua")); local src=f:read("*a"); f:close()
local function section(a,b)
    local start=assert(src:find(a,1,true))
    local stop=assert(src:find(b,start+1,true))
    return src:sub(start,stop-1)
end
local secret=setmetatable({}, {__add=function() error("secret arithmetic") end,__div=function() error("secret arithmetic") end,__lt=function() error("secret comparison") end})
local env=setmetatable({ENERGY=3,lastMaxEnergy=100,issecretvalue=function(v) return rawequal(v,secret) end}, {__index=_G})
env.C_CurveUtil={CreateCurve=function() return {points={},AddPoint=function(self,x,y) self.points[#self.points+1]={x,y} end} end}
local function eval(curve,x)
    local points=curve.points
    for i=2,#points do
        local a,b=points[i-1],points[i]
        if x<=b[1] then return a[2]+(b[2]-a[2])*(x-a[1])/(b[1]-a[1]) end
    end
    return points[#points][2]
end
local function near(a,b) assert(math.abs(a-b)<1e-6,tostring(a).." != "..tostring(b)) end
env.UnitPowerPercent=function(unit,power,raw,curve) assert(unit=="player" and power==3 and raw==false); return eval(curve,.15) end
local code=section("local function IsSecret","local MODES")..section("local function MakeCurve","local function GetButtonSlot")..section("local function GetSpellFromSlot","local function Clear(")..section("local function ErrorNote","local function Paint")..section("local function Evaluate","-- Native widgets consume protected ranges")..section("local function Countdown","local function ResetProgress")
local make,spell,cost,evaluate,countdown=assert(load(code.."\nreturn MakeCurve,GetSpellFromSlot,GetEnergyCost,Evaluate,Countdown","api mocks","t",env))()
local fill=make(45,"fill"); local deficit=make(45,"deficit"); local visible=make(45,"visibility")
near(eval(fill,.15),1/3); near(eval(deficit,.15),2/3); near(eval(fill,.45),1); near(eval(visible,.44),1); near(eval(visible,.45),0); near(eval(visible,.8),0)
near(eval(make(120,"fill"),1),100/120); near(eval(make(120,"visibility"),1),1)
local value,ok=evaluate(fill); assert(ok); near(value,1/3)
env.UnitPowerPercent=function() return secret end; value,ok=evaluate(fill); assert(ok and rawequal(value,secret))
env.UnitPowerPercent=function() error("API rejected") end; value,ok=evaluate(fill); assert(not ok and value==nil)
env.UnitPowerPercent=nil; value,ok=evaluate(fill); assert(not ok)
env.C_ActionBar={GetSpell=function() return 123 end}; assert(spell(1)==123)
env.C_ActionBar.GetSpell=function() return secret end; assert(spell(1)==nil)
env.C_ActionBar.GetSpell=function() error("restricted") end; assert(spell(1)==nil)
env.C_Spell={GetSpellPowerCost=function() return {{type=0,cost=5},{type=3,cost=45,minCost=40}} end}
local n,known=cost(123); assert(n==40 and known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=45}} end; n,known=cost(123); assert(n==45 and known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=30,requiredAuraID=123,hasRequiredAura=false},{type=3,cost=45,requiredAuraID=0,hasRequiredAura=false}} end; n,known=cost(123); assert(n==45 and known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=30,requiredAuraID=123,hasRequiredAura=true}} end; n,known=cost(123); assert(n==30 and known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=30,requiredAuraID=123,hasRequiredAura=true},{type=3,cost=45}} end; n,known=cost(123); assert(n==nil and not known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=30,requiredAuraID=123,hasRequiredAura=secret}} end; n,known=cost(123); assert(n==nil and not known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=30,costPercent=10}} end; n,known=cost(123); assert(n==nil and not known)
env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=secret}} end; n,known=cost(123); assert(n==nil and not known)
env.C_Spell.GetSpellPowerCost=function() return secret end; n,known=cost(123); assert(n==nil and not known)
env.C_Spell.GetSpellPowerCost=function() return {{type=0,cost=5}} end; local _,_,readable=cost(123); assert(readable)
local group={}; local p,d=countdown(group,45,1/3,2/3); near(p,0); near(d,1)
p,d=countdown(group,45,2/3,1/3); near(p,.5); near(d,.5)
p,d=countdown(group,45,1,0); near(p,1); near(d,0)
p,d=countdown(group,45,.2,.8); near(p,0); near(d,1)
env.C_CurveUtil.CreateCurve=function() error("missing curve") end; assert(make(45,"fill")==nil)
print("PASS: mock curve readiness, cost discovery, protected values, missing API fallback, public countdown")

-- Keep the original native radial geometry; explicit 0/1 offsets were associated
-- with an invisible radial overlay in live testing of v0.6.0.
local radialInit=section("local function MakeOverlay","local function RebuildGroups")
assert(not radialInit:find("SetRadialProgressBarStartOffset",1,true))
assert(not radialInit:find("SetRadialProgressBarEndOffset",1,true))
assert(radialInit:find("pcall(radial.SetRadialProgressBarPercent, radial, 0)",1,true))
print("PASS: default radial geometry regression guard (not a visual rendering test)")

-- Test actual direct rendering helpers using opaque mock values and widgets.
local directCode=section("local function IsSecret","local MODES")..section("local function Clear(","local function ClearAll")..section("local function ErrorNote","local function Countdown")
local function widget()
    local w={}
    function w:Hide() self.shown=false end
    function w:Show() self.shown=true end
    function w:SetAlpha(v) self.alpha=v end
    function w:SetMinMaxValues(lo,hi) if self.reject and rawequal(lo,secret) then error("rejected protected range") end; self.lo=lo; self.hi=hi end
    function w:SetValue(v) self.value=v end
    function w:SetRadialProgressBarPercent(v) self.value=v end
    return w
end
local env2=setmetatable({issecretvalue=env.issecretvalue,DB={mode="bar",thickness=4}}, {__index=_G})
local paint,paintDirect=assert(load(directCode.."\nreturn Paint,PaintDirect","direct mocks","t",env2))()
local rec={frame=widget(),radial=widget(),bar=widget(),rising=widget(),riseTint=widget(),line=widget(),track=widget(),edges={widget(),widget(),widget(),widget()},native=true}
local snapshot={start=secret,startDeficit=secret}
assert(paintDirect(rec,secret,secret,secret,snapshot))
assert(rawequal(rec.bar.lo,secret) and rawequal(rec.bar.value,secret) and rec.bar.hi==1 and rec.progressState=="native countdown")
assert(paint(rec,.5,.5,1)); assert(rec.bar.lo==0 and rec.bar.hi==1 and rec.bar.value==.5)
env2.DB.mode="rising"; assert(paintDirect(rec,secret,secret,secret,snapshot))
assert(rawequal(rec.rising.lo,secret) and rawequal(rec.riseTint.lo,secret) and rec.line.shown)
env2.DB.mode="radial"; rec.countdownRadial=widget()
assert(paintDirect(rec,secret,secret,secret,snapshot))
assert(rec.countdownRadial.lo==0 and rawequal(rec.countdownRadial.hi,secret) and rec.countdownRadial.shown)
assert(paint(rec,.5,.5,1) and not rec.countdownRadial.shown and rec.radial.shown)
env2.DB.mode="bar"; rec.bar.reject=true
assert(not paintDirect(rec,secret,secret,secret,snapshot)); assert(rec.renderError:find("rejected protected range",1,true))
assert(not rec.bar.shown and rec.mode==nil)
assert(paint(rec,.4,.6,1) and rec.bar.lo==0 and rec.bar.value==.4)
env2.DB.mode="radial"; rec.native=false; assert(not paint(rec,.4,.6,1) and not rec.bar.shown and not rec.radial.shown); rec.native=true
env2.DB.mode="rising"; local oldLine=rec.line; rec.line=nil; assert(not paint(rec,.4,.6,1) and not rec.bar.shown and not rec.rising.shown); rec.line=oldLine
print("PASS: direct native ranges, public range restoration, radial selection and rejected range fallback")

-- Perimeter uses four clipped copies of the full range; check public geometry
-- and native range forwarding independently from the client visual engine.
local function layoutWidget()
    local w=widget()
    function w:EnableMouse() end
    function w:SetAllPoints(relative) self.relative=relative end
    function w:SetClipsChildren(v) self.clips=v end
    function w:ClearAllPoints() self.anchor=nil end
    function w:SetSize(x,y) self.width=x; self.height=y end
    function w:SetPoint(p,r,rp,x,y) self.anchor={p,rp,x,y} end
    return w
end
env2.CreateFrame=function() return layoutWidget() end
env2.NewBar=function(parent,lo,hi,orientation,reverse)
    local w=layoutWidget(); w.orientation=orientation; w.reverse=reverse; w.parent=parent; return w
end
env2.Style=function() end
rec.frame.GetWidth=function() return 40 end
rec.frame.GetHeight=function() return 36 end
env2.DB.mode="perimeter"
assert(paintDirect(rec,secret,secret,secret,snapshot))
for i=1,4 do
    assert(rec.countdownClips[i].clips and rec.countdownClips[i].shown)
    assert(rawequal(rec.countdownEdges[i].lo,secret) and rawequal(rec.countdownEdges[i].value,secret))
end
assert(rec.countdownEdges[1].width==160 and rec.countdownEdges[1].anchor[3]==0)
assert(rec.countdownEdges[2].height==144 and rec.countdownEdges[2].anchor[4]==36)
assert(rec.countdownEdges[3].anchor[3]==80 and rec.countdownEdges[4].anchor[4]==-108)
assert(paint(rec,.5,.5,1))
for i=1,4 do assert(not rec.countdownClips[i].shown and rec.edges[i].shown) end
rec.countdownClips=nil; rec.countdownEdges=nil; rec.countdownLayout=nil
env2.CreateFrame=function() local w=layoutWidget(); w.SetClipsChildren=nil; return w end
assert(not paintDirect(rec,secret,secret,secret,snapshot))
assert(paint(rec,.5,.5,1))
-- Protected snapshot is retained until a subsequent generation, and is never
-- read back from a texture or used in Lua arithmetic.
env.UnitPowerPercent=function() return secret end
env.progressGeneration=1
local sg={startFillCurve={},startDeficitCurve={}}
local pf,pd,success,source,direct=countdown(sg,45,secret,secret)
assert(success and direct and sg.generation==1 and rawequal(sg.start,secret) and rawequal(pf,secret))
env.progressGeneration=2
pf,pd,success,source,direct=countdown(sg,45,secret,secret)
assert(success and direct and sg.generation==2 and rawequal(pd,secret))
print("PASS: protected snapshot generation, clipped perimeter geometry, missing clipping fallback")

-- Verify the diagnostic labels, not just the counts.
local summaryEnv=setmetatable({records={}}, {__index=_G})
local summary=assert(load(section("local function ProgressSummary()","local function Status()").."\nreturn ProgressSummary","summary mocks","t",summaryEnv))()
assert(summary()=="no active indicators")
for i=1,5 do summaryEnv.records[i]={cost=45,progressState="native countdown"} end
local label,counts=summary()
assert(label=="native countdown: 5" and counts["native countdown"]==5)
summaryEnv.records[5].progressState="energy fallback"
summaryEnv.records[6]={cost=0,progressState="energy"}
assert(summary()=="native countdown: 4 | energy fallback: 1")
print("PASS: actual progress diagnostic labels and mixed counts")

-- Test the actual color settings and native picker callback wiring.
local colorEnv=setmetatable({RogueEnergySweepDB={color="cyan"}},{__index=_G})
local colorCode=section("local function IsSecret","local function RefreshMaxEnergy")
local init,resolve,hex,setCustom,setHex,openPicker,getDB=assert(load("local DB\n"..colorCode.."\nreturn InitDB,ResolveColor,ColorHex,SetCustomColor,SetColorHex,OpenCustomColorPicker,function() return DB end","color mocks","t",colorEnv))()
init(); assert(getDB().color=="cyan" and hex(resolve())=="#38D9FF")
assert(setHex("#AB12EF") and hex(resolve())=="#AB12EF")
assert(not setHex("#123") and not setHex("xyzxyz") and hex(resolve())=="#AB12EF")
assert(not setCustom(nil,1,0) and not setCustom(math.huge,0,0))
assert(setCustom(-1,2,.5) and hex(resolve())=="#00FF80")
init(); assert(getDB().color=="custom" and hex(resolve())=="#00FF80")
local updates=0
local function applied() updates=updates+1 end
assert(not openPicker(applied))
local picker={}
function picker:SetupColorPickerAndShow(info) self.info=info end
function picker:GetColorRGB() return .1,.2,.3 end
colorEnv.ColorPickerFrame=picker
getDB().color="amber"
assert(openPicker(applied) and picker.info.hasOpacity==false)
assert(picker.info.r==1 and picker.info.g==.78)
picker.info.swatchFunc(); assert(getDB().color=="custom" and hex(resolve())=="#1A334D" and updates==1)
picker.info.cancelFunc(); assert(getDB().color=="amber" and updates==2 and hex(getDB().customColor)=="#00FF80")
assert(setHex("112233")); assert(openPicker(applied)); picker.info.swatchFunc(); picker.info.cancelFunc()
assert(getDB().color=="custom" and hex(resolve())=="#112233")
getDB().customColor={0/0,1,1}; init(); assert(getDB().color=="amber" and getDB().customColor==nil)
colorEnv.RogueEnergySweepDB={}; init(); assert(getDB().color=="amber")
print("PASS: color preset migration, custom RGB and hex, picker live callbacks and cancellation")

-- Target-specific finisher detection and safe independent opacity gate.
local comboEnv=setmetatable({ENERGY=3,issecretvalue=env.issecretvalue},{__index=_G})
local comboCode=section("local function IsSecret","local MODES")..section("local FINISHERS","local function Clear(")
local getCost,getAlpha,applyGate=assert(load(comboCode.."\nreturn GetEnergyCost,TargetComboAlpha,ApplyComboGate","combo mocks","t",comboEnv))()
comboEnv.C_Spell={GetSpellPowerCost=function() return {{type=3,cost=35},{type=4,cost=5,minCost=1}} end}
local c,e,readable,finisher=getCost(999); assert(c==35 and e and readable and finisher)
comboEnv.C_Spell.GetSpellPowerCost=function() return {{type=4,minCost=1,cost=5},{type=3,cost=25}} end
c,e,readable,finisher=getCost(999); assert(c==25 and finisher)
comboEnv.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=35}} end
c,e,readable,finisher=getCost(6760); assert(finisher)
c,e,readable,finisher=getCost(1752); assert(not finisher)
comboEnv.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=35},{type=4,minCost=0,cost=5}} end
c,e,readable,finisher=getCost(999); assert(not finisher)
local points=0
comboEnv.UnitExists=function(unit) assert(unit=="target"); return true end
comboEnv.GetComboPoints=function(unit,target) assert(unit=="player" and target=="target"); return points end
comboEnv.UnitPower=function() error("must not read generic combo points") end
assert(getAlpha()==0); points=1; assert(getAlpha()==1); points=5; assert(getAlpha()==1)
comboEnv.UnitExists=function() return false end; assert(getAlpha()==0)
comboEnv.UnitExists=function() return true end
points=secret
comboEnv.C_CurveUtil={CreateCurve=function() return {AddPoint=function() end,Evaluate=function(_,v) assert(rawequal(v,secret)); return secret end} end}
local alpha,source=getAlpha(); assert(rawequal(alpha,secret) and source=="target points (native curve)")
local gate={SetAlpha=function(self,v) self.alpha=v end}
local fin={finisher=true,comboGate=gate}
assert(applyGate(fin,alpha,true) and rawequal(gate.alpha,secret))
assert(applyGate(fin,0,false) and gate.alpha==1)
fin.finisher=false; assert(applyGate(fin,0,true) and gate.alpha==1)
fin.finisher=true; assert(applyGate(fin,0,true) and gate.alpha==0)
gate.SetAlpha=function(self,v) if rawequal(v,secret) then error("rejected") end; self.alpha=v end
assert(not applyGate(fin,secret,true) and gate.alpha==0)
comboEnv.GetComboPoints=nil; assert(getAlpha()==0)
assert(src:find('"PLAYER_TARGET_CHANGED","COMBO_TARGET_CHANGED"',1,true))
assert(src:find('power=="COMBO_POINTS"',1,true))
assert(src:find('DB.finisherComboOnly and not demo',1,true))
print("PASS: finisher detection, target-only combo gate, secret alpha forwarding and fail-closed behavior")

-- Verify context-sensitive controls remain unavailable for unrelated modes.
local optCode=section("local function StyleOptions","local function CreateOptions")
local styleOptions,available=assert(load(optCode.."\nreturn StyleOptions,SetControlAvailable","options mocks","t",_G))()
for _,case in ipairs({{"rising",true,true},{"bar",false,true},{"perimeter",false,true},{"radial",false,false}}) do
    local tint,thickness=styleOptions(case[1]); assert(tint==case[2] and thickness==case[3])
end
local function optionWidget()
    return {Enable=function(self) self.enabled=true end,Disable=function(self) self.enabled=false end,Show=function(self) self.visible=true end,Hide=function(self) self.visible=false end}
end
local control,label=optionWidget(),optionWidget()
available(control,label,false); assert(control.enabled==false and control.visible==false and label.visible==false)
available(control,label,true); assert(control.enabled and control.visible and label.visible)
assert(src:find("SetControlAvailable(tint,tintLabel,tintAvailable)",1,true))
assert(src:find("SetControlAvailable(thickness,thicknessLabel,thicknessAvailable)",1,true))
assert(src:find('if DB.mode=="rising" then DB.tint=v end',1,true))
print("PASS: context-sensitive options availability and guarded tint changes")

-- Layout contract: controls have their own rows and leave room for slider knobs.
local layoutCode=section("local OPTION_LAYOUT =","local function CreateOptions")
local layout=assert(load(layoutCode.."\nreturn OPTION_LAYOUT","layout checks","t",_G))()
local function sliderBottom(y) return y+layout.sliderOffset+layout.sliderHeight end
assert(layout.tint-sliderBottom(layout.thickness)>=6)
assert(layout.progress-(layout.tint+layout.buttonHeight)>=10)
assert(layout.appearance-(layout.progressStatus+12)>=10)
assert(layout.preview-sliderBottom(layout.opacity)>=12)
assert(layout.previewIcons-sliderBottom(layout.previewSliders)>=10)
assert(layout.previewCosts-(layout.previewIcons+48)>=4)
assert(layout.footer-(layout.previewCosts+12)>=10)
assert(src:find('line:SetPoint("LEFT",heading,"RIGHT",12,0)',1,true))
assert(src:find('Check("Tint filled area",16,-layout.tint',1,true))
print("PASS: options row separation and heading-aligned dividers")

-- Cooldown filtering must request ignoreGCD and never compare secret duration.
local filterEnv=setmetatable({DB={excludedSpells={}},issecretvalue=env.issecretvalue},{__index=_G})
local filterCode=section("local function IsSecret","local MODES")..section("local cooldownCurve","local function Clear(")
local cdAlpha,cdGate,excluded=assert(load(filterCode.."\nreturn CooldownAlpha,ApplyCooldownGate,IsExcluded","filter mocks","t",filterEnv))()
assert(cdAlpha(123)==0)
local remaining=0
filterEnv.C_Spell={GetSpellCooldownDuration=function(id,ignore) assert(id==123 and ignore==true); return {GetRemainingDuration=function() return remaining end,EvaluateRemainingDuration=function(_,curve) assert(curve); if rawequal(remaining,secret) then return secret end; return remaining==0 and 1 or 0 end} end}
filterEnv.C_CurveUtil={CreateCurve=function() return {AddPoint=function() end} end}
assert(cdAlpha(123)==1)
remaining=12; assert(cdAlpha(123)==0)
remaining=secret; local alpha,source=cdAlpha(123); assert(rawequal(alpha,secret) and source=="native cooldown")
local r={spellID=123,cooldownGate={SetAlpha=function(self,v) self.alpha=v end}}
assert(cdGate(r,alpha) and rawequal(r.cooldownGate.alpha,secret))
r.cooldownGate.SetAlpha=function(self,v) if rawequal(v,secret) then error("rejected") end; self.alpha=v end
assert(not cdGate(r,secret) and r.cooldownGate.alpha==0)
filterEnv.C_Spell.GetSpellCooldownDuration=function() error("restricted") end
assert(cdAlpha(123)==0)
assert(not excluded(r)); filterEnv.DB.excludedSpells[123]=true; assert(excluded(r))
assert(src:find('not demo and IsExcluded(record)',1,true))
assert(src:find('DB.hideCooldowns and not demo',1,true))
print("PASS: cooldown GCD exclusion, native secret alpha, fail-closed and ability exclusions")

local entriesEnv=setmetatable({records={{cost=35,spellID=123},{cost=35,spellID=123},{cost=0,spellID=999},{cost=25,spellID=234}},DB={excludedSpells={[123]=true,[345]=true}},C_Spell={GetSpellInfo=function(id) return {name="Ability "..id,iconID=id+1000} end}}, {__index=_G})
local entryCode=section("local function IsSecret","local MODES")..section("local function AbilityFilterEntries","local function OpenAbilityFilters")
local list=assert(load(entryCode.."\nreturn AbilityFilterEntries","entry mocks","t",entriesEnv))()
local entries=list()
assert(#entries==3 and entries[1].id==123 and entries[1].tracked and entries[2].id==234 and entries[3].id==345 and not entries[3].tracked)
assert(entries[1].icon==1123)
assert(src:find('Button("Test on bars",324,-layout.previewIcons',1,true))
print("PASS: deduplicated ability filter list, retained exclusions and compact preview actions")

-- Active appearance remains backward compatible and is copied on migration.
local prefsEnv=setmetatable({RogueEnergySweepDB={mode="rising",color="cyan",opacity=.7,thickness=2,tint=false,combatOnly=true,excludedSpells={[123]=true}}},{__index=_G})
local initPrefs,styleMode,resetStyle,saveStyle,getPrefs=assert(load("local DB\n"..colorCode.."\nreturn InitDB,SetStyle,ResetAppearance,SaveAppearance,function() return DB end","appearance mocks","t",prefsEnv))()
initPrefs()
local prefs=getPrefs()
assert(prefs.stylePrefs.bar.color=="cyan" and prefs.stylePrefs.radial.opacity==.7 and prefs.stylePrefs.rising.tint==false)
prefs.color="purple"; prefs.reverse=true; prefs.tintOpacity=.35
assert(styleMode("bar") and prefs.color=="cyan" and prefs.reverse==false)
prefs.color="white"; prefs.thickness=6; saveStyle()
assert(styleMode("rising") and prefs.color=="purple" and prefs.reverse==true and prefs.tintOpacity==.35)
resetStyle(); assert(prefs.color=="amber" and prefs.thickness==4 and prefs.reverse==false and prefs.combatOnly and prefs.excludedSpells[123])
assert(styleMode("bar") and prefs.color=="white" and prefs.thickness==6)
initPrefs(); assert(prefs.mode=="bar" and prefs.color=="white" and prefs.stylePrefs.rising.color=="amber")
local dirCode=section("local function EdgeRange","local function ApplyDirection")
local ranges=assert(load(dirCode.."\nreturn EdgeRange","edge order","t",_G))()
local a,b,flip=ranges(1,false); assert(a==0 and b==.25 and not flip)
a,b,flip=ranges(1,true); assert(a==.75 and b==1 and flip)
a,b,flip=ranges(4,true); assert(a==0 and b==.25 and flip)
-- Exercise reversed native clipped geometry with the existing opaque snapshot mocks.
env2.CreateFrame=function() return layoutWidget() end
rec.countdownClips=nil; rec.countdownEdges=nil; rec.countdownLayout=nil
env2.DB.mode="perimeter"; env2.DB.reverse=true
assert(paintDirect(rec,secret,secret,secret,snapshot))
assert(rec.countdownEdges[1].anchor[3]==120 and rec.countdownEdges[2].anchor[4]==-72)
assert(rec.countdownEdges[3].anchor[3]==-40 and rec.countdownEdges[4].anchor[4]==0)
env2.DB.reverse=false
assert(paintDirect(rec,secret,secret,secret,snapshot))
assert(rec.countdownEdges[1].anchor[3]==0 and rec.countdownEdges[4].anchor[4]==-108)
local timingCode=section("local function IsSecret","local MODES")..section("local function RecordTiming","local function Update()")
local timing=assert(load(timingCode.."\nreturn RecordTiming","timing mock","t",_G))()
local sample={updates=0,total=0,max=0}
timing(sample,.25); timing(sample,1.5); timing(sample,-1); timing(sample,0/0)
assert(sample.updates==2 and sample.total==1.75 and sample.max==1.5)
assert(src:find('panel:SetScript("OnUpdate",nil)',1,true))
assert(src:find('if previewEnergy>=100 then StopPreview() end',1,true))
assert(src:find('StopPreview(); if abilityFilters',1,true))
assert(src:find('if not performanceSample.enabled or type(debugprofilestop)',1,true))
print("PASS: appearance migration, per-style reset, reversed perimeter geometry, timing and preview lifecycle")

local categoryCode=section("local FINISHERS","local function GetEnergyCost")
local category=assert(load(categoryCode.."\nreturn SpellCategory","category mocks","t",_G))()
assert(category(1752,false)=="builder" and category(11294,false)=="builder")
assert(category(2098,false)=="finisher" and category(1316709,false)=="finisher")
assert(category(999,true)=="finisher" and category(1766,false)=="other")
assert(category(1329283,false)=="other") -- Shank can be a conditional builder.
filterEnv.DB.showCategories={builder=false,finisher=true,other=true}
filterEnv.DB.excludedSpells={}
r.category="builder"; assert(excluded(r))
r.category="other"; assert(not excluded(r))
filterEnv.DB.excludedSpells[123]=true; assert(excluded(r))
assert(src:find('record.category=SpellCategory(spellID,entry.finisher)',1,true))
assert(src:find('DB.showCategories[key]=self:GetChecked()',1,true))
assert(src:find('Slider("TintOpacity",240,-(layout.tint-8)',1,true))
print("PASS: known ability categories, conservative unknown handling and category/individual filters")

-- True gradient follows native fill geometry; no protected values are read.
local fillEnv=setmetatable({DB={mode="rising",tint=true,opacity=1,tintOpacity=.2,fillEffect="gradient",reverse=false},CreateColor=function(r,g,b,a) return {r=r,g=g,b=b,a=a} end},{__index=_G})
local fillCode=section("local function RisingFillStyle","local function Style(record)")
local styleFill=assert(load(fillCode.."\nreturn RisingFillStyle","gradient mocks","t",fillEnv))()
local gradient={Hide=function(self) self.shown=false end,Show=function(self) self.shown=true end,SetBlendMode=function(self,v) self.blend=v end,SetGradient=function(self,o,lo,hi) self.orientation=o;self.low=lo;self.high=hi end}
local fillRecord={riseGradient=gradient,line={SetBlendMode=function(self,v) self.blend=v end},riseTint={SetStatusBarColor=function(self,r,g,b,a) self.alpha=a end}}
styleFill(fillRecord,.2,1,.3)
assert(gradient.shown and gradient.blend=="BLEND" and gradient.orientation=="VERTICAL")
assert(gradient.high.a==.5 and gradient.low.a<gradient.high.a and fillRecord.riseTint.alpha==0 and fillRecord.fillEffectActual=="gradient")
fillEnv.DB.reverse=true; styleFill(fillRecord,.2,1,.3)
assert(gradient.low.a==.5 and gradient.high.a<gradient.low.a)
fillEnv.DB.fillEffect="luminous"; styleFill(fillRecord,.2,1,.3)
assert(gradient.blend=="ADD" and fillRecord.line.blend=="ADD" and fillRecord.fillEffectActual=="luminous")
fillEnv.DB.tint=false; styleFill(fillRecord,.2,1,.3)
assert(not gradient.shown and fillRecord.riseTint.alpha==0 and fillRecord.line.blend=="BLEND")
fillEnv.DB.tint=true; fillEnv.DB.fillEffect="solid"; styleFill(fillRecord,.2,1,.3)
assert(not gradient.shown and fillRecord.riseTint.alpha==.2 and fillRecord.fillEffectActual=="solid")
fillEnv.DB.fillEffect="gradient"; gradient.SetGradient=function() error("unsupported") end
styleFill(fillRecord,.2,1,.3)
assert(not gradient.shown and fillRecord.riseTint.alpha==0 and fillRecord.fillEffectActual=="unavailable")
fillRecord.riseGradient=nil; styleFill(fillRecord,.2,1,.3); assert(fillRecord.riseTint.alpha==0 and fillRecord.fillError)
assert(prefs.fillEffect=="solid")
prefs.fillEffect="luminous"; saveStyle(); assert(styleMode("rising") and prefs.fillEffect=="solid")
assert(styleMode("bar") and prefs.fillEffect=="luminous")
resetStyle(); assert(prefs.fillEffect=="solid")
assert(layout.fillEffect-(layout.tint-8+layout.sliderOffset+layout.sliderHeight)>=6)
assert(layout.progress-(layout.fillEffect+layout.buttonHeight)>=10)
assert(src:find('gradient:SetAllPoints(nativeFill)',1,true))
print("PASS: rising gradient endpoints, additive blend, direction, unavailable tint suppression, appearance persistence and spacing")

-- Readiness has its own native curve; it never needs 1-secret arithmetic.
env.C_CurveUtil={CreateCurve=function() return {points={},AddPoint=function(self,x,y) self.points[#self.points+1]={x,y} end} end}
near(eval(make(45,"ready"),.44),0); near(eval(make(45,"ready"),.45),1)
near(eval(make(45,"ready"),.9),1); near(eval(make(120,"ready"),1),0)
local readyEnv=setmetatable({issecretvalue=env.issecretvalue,READY_ONESHOT={burst=true,flash=true,softflash=true}},{__index=_G})
local readyCode=section("local function IsSecret","local MODES")..section("local function ReadySignal","local function StopReadyVisual")
local signal,transition,choice=assert(load(readyCode.."\nreturn ReadySignal,ReadyTransition,ReadyChoice","ready mocks","t",readyEnv))()
local rr={spellID=1752}
local ready,source=signal(rr,1); assert(ready==true and source=="public energy")
assert(not transition(rr,ready,source)) -- no flash on first sample
assert(not transition(rr,false,source)); assert(transition(rr,true,source)); assert(not transition(rr,true,source))
assert(not transition(rr,nil,"protected threshold")); assert(not transition(rr,true,source))
assert(choice("burst",nil,true)=="none" and choice("burst",nil,false)=="none")
assert(choice("flash",false,true)=="flash" and choice("proc",nil,false)=="proc")
readyEnv.C_Spell={IsSpellUsable=function(id) assert(id==1752); return false,true end}
ready,source=signal(rr,secret); assert(ready==nil and source:find("unavailable",1,true))
assert(not transition(rr,ready,source))
readyEnv.C_Spell.IsSpellUsable=function() return true,false end
ready,source=signal(rr,secret); assert(ready==nil and not transition(rr,ready,source))
rr.finisher=true; ready,source=signal(rr,secret); assert(ready==nil and source:find("unavailable",1,true))
rr.finisher=false; readyEnv.C_Spell.IsSpellUsable=function() return secret,secret end
ready,source=signal(rr,secret); assert(ready==nil)
assert(src:find('pcall(record.readyGate.SetAlpha,record.readyGate,alpha)',1,true))
assert(src:find('SafeUpdateReady(record,readyAlpha,not demo and comboOK and cooldownOK and comboPublic~=0 and cooldownPublic~=0',1,true))
assert(src:find('Clear(record); ClearReady(record); record.progressState="excluded"',1,true))
assert(src:find('UI-HUD-ActionBar-Casting-Complete-Glow',1,true))
assert(src:find('UI-HUD-ActionBar-GCD-Flipbook',1,true))
assert(src:find('UI-HUD-ActionBar-Proc-Loop-Flipbook',1,true))
print("PASS: ready curve, public transition and source changes, protected fallback, filter wiring and native asset selection")

-- Exercise the real visual lifecycle with mock native frames/animations.
local function nativeWidget(parent)
    local w={parent=parent,shown=false,animations={},scripts={},playCount=0}
    for _,method in ipairs({"EnableMouse","SetAllPoints","SetFrameLevel","SetPoint","SetHeight","SetWidth","SetTexture","SetAtlas","SetBlendMode","AddMaskTexture","SetVertexColor","SetTarget","SetDuration","SetOrder","SetScaleFrom","SetScaleTo","SetSmoothing","SetFromAlpha","SetToAlpha","SetFlipBookRows","SetFlipBookColumns","SetFlipBookFrames"}) do
        w[method]=function(self,...) self[method.."Args"]={...} end
    end
    function w:GetFrameLevel() return 1 end
    function w:SetAlpha(v) self.alpha=v end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    function w:CreateTexture() return nativeWidget(self) end
    function w:CreateMaskTexture() return nativeWidget(self) end
    function w:CreateAnimationGroup() return nativeWidget(self) end
    function w:CreateAnimation(kind) local a=nativeWidget(self); a.kind=kind; self.animations[#self.animations+1]=a; return a end
    function w:SetScript(name,fn) self.scripts[name]=fn end
    function w:SetLooping(v) self.looping=v end
    function w:Play() self.playCount=self.playCount+1 end
    function w:Stop() self.stopped=true end
    return w
end
local visualEnv=setmetatable({issecretvalue=env.issecretvalue,WHITE="white",
    READY_ONESHOT={burst=true,flash=true,softflash=true},
    DB={readyEffect="burst",readyFallback=true,readyOpacity=.7,readyMatchColor=false},
    CreateFrame=function(_,_,parent) return nativeWidget(parent) end,
    C_Texture={GetAtlasInfo=function() return {} end},
    ResolveColor=function() return {.2,.5,1} end}, {__index=_G})
local visualCode=section("local function IsSecret","local MODES")..section("local function ReadySignal","local function RebuildGroups")
local updateReady,clearReady=assert(load(visualCode.."\nreturn SafeUpdateReady,ClearReady","ready lifecycle","t",visualEnv))()
local record={frame=nativeWidget(),comboGate=nativeWidget(),spellID=1752}
updateReady(record,1,true); assert(not record.readyVisual) -- no initial flash
updateReady(record,0,true); updateReady(record,1,true)
local burst=record.readyVisual
assert(burst and burst.effect=="burst" and burst.anim.playCount==1)
assert(burst.anim.animations[1].kind=="Scale" and burst.anim.animations[2].kind=="Alpha")
assert(burst.textures[1].SetAtlasArgs[1]=="UI-HUD-ActionBar-Casting-Complete-Glow")
assert(record.readyGate.parent==record.comboGate)
updateReady(record,1,true); assert(burst.anim.playCount==1)
burst.anim.scripts.OnFinished(); assert(not record.readyVisual and not burst.frame.shown)
updateReady(record,1,true); assert(burst.anim.playCount==1)
updateReady(record,0,true); updateReady(record,1,true); assert(burst.anim.playCount==2)
updateReady(record,1,false); assert(not record.readyVisual and record.readyPrevious==nil and record.readyGate.alpha==0)
visualEnv.DB.readyEffect="flash"; updateReady(record,secret,true)
assert(not record.readyVisual and record.readyActual=="unavailable")
visualEnv.DB.readyFallback=false; updateReady(record,secret,true); assert(not record.readyVisual)
visualEnv.DB.readyEffect="proc"; updateReady(record,secret,true)
assert(record.readyVisual.effect=="proc" and record.readyVisual.anim.looping=="REPEAT")
local proc=record.readyVisual
assert(proc.anim.animations[1].SetFlipBookRowsArgs[1]==6 and proc.anim.animations[1].SetFlipBookFramesArgs[1]==30)
visualEnv.DB.readyEffect="flash"; updateReady(record,0,true); updateReady(record,1,true)
assert(record.readyVisual.effect=="flash" and record.readyVisual.anim.animations[1].SetFlipBookFramesArgs[1]==22)
visualEnv.DB.readyEffect="none"; updateReady(record,1,true); assert(not record.readyVisual)
visualEnv.DB.readyEffect="burst"; visualEnv.C_Texture.GetAtlasInfo=function() return nil end
local missing={frame=nativeWidget(),comboGate=nativeWidget(),spellID=1752}
updateReady(missing,0,true); updateReady(missing,1,true)
assert(not missing.readyVisual and missing.readyActual=="unavailable" and missing.readyReason:find("artwork unavailable",1,true))
visualEnv.DB.readyEffect="halo"; updateReady(missing,secret,true); assert(not missing.readyVisual and missing.readyActual=="unavailable")
clearReady(missing); assert(not missing.readyVisual)
print("PASS: actual ready lifecycle, one-shot non-repetition, native flipbooks, protected alpha, filter cleanup and missing-art suppression")

-- Standalone tracker consumes the same groups and retains conservative public geometry.
env.C_CurveUtil={CreateCurve=function() return {points={},AddPoint=function(self,x,y) self.points[#self.points+1]={x,y} end} end}
near(eval(make(100,"dial"),.5),.375); near(eval(make(100,"dial"),1),.75)
local tf=assert(io.open("addon/RogueEnergySweep/Tracker.lua")); local ts=tf:read("*a"); tf:close()
local function trackerSection(a,b)
    local start=assert(ts:find(a,1,true)); local stop=assert(ts:find(b,start+1,true)); return ts:sub(start,stop-1)
end
local dialPoint,sorted=assert(load(trackerSection("local function DialPoint","local function SpellInfo").."\nreturn DialPoint,SortedEntries","tracker geometry","t",_G))()
local x,y=dialPoint(0,100,100); near(x,0); near(y,-100)
x,y=dialPoint(100,100,100); near(x,100); near(y,0)
local entries=sorted({[1]={spellID=1,cost=45,current=true},[2]={spellID=2,cost=25,current=true},[3]={spellID=3,cost=35,current=false}},{[3]=true},false,function() return false end)
assert(#entries==1 and entries[1].spellID==3)
entries=sorted({[1]={spellID=1,cost=45,current=true},[2]={spellID=2,cost=25,current=true}},{},true,function() return false end)
assert(#entries==2 and entries[1].spellID==2)
assert(src:find("Tracker.Group(cost,group,fill,deficit,visibility,readyAlpha",1,true))
assert(src:find("for cost in pairs(Tracker.Costs()) do AddCost(cost)",1,true))
assert(ts:find("pcall(row.combo.SetAlpha,row.combo,c)",1,true))
assert(ts:find("pcall(dial.fill.SetRadialProgressBarPercent,dial.fill,value)",1,true))
print("PASS: tracker dial native curve, public threshold geometry, selection and shared group wiring")
assert(loadfile("addon/RogueEnergySweep/Tracker.lua"))

local trackerNS={}
local frames={}
local function trackerWidget(parent,kind,name)
    local w={parent=parent,kind=kind,name=name,shown=false,alpha=1,points={},children={},scripts={},scale=1}
    if parent and parent.children then parent.children[#parent.children+1]=w end
    for _,method in ipairs({"SetMovable","SetClampedToScreen","RegisterForDrag","SetFrameStrata","SetFrameLevel","SetDrawLayer","SetBlendMode","SetVertexColor","SetTextColor","SetColorTexture","SetStatusBarColor","SetStatusBarTexture","SetRenderMode","SetRadialProgressBarReverse","SetRadialProgressBarPercent","SetMinMaxValues","SetValue","SetText","SetWidth","SetHeight","SetTexture","SetAllPoints","SetPoint","SetSize","ClearAllPoints","EnableMouse","SetScale","StartMoving","StopMovingOrSizing"}) do
        w[method]=function(self,...) self[method.."Args"]={...} end
    end
    function w:SetScript(k,v) self.scripts[k]=v end
    function w:GetFrameLevel() return 1 end
    function w:GetCenter() return 0,0 end
    function w:GetEffectiveScale() return 1 end
    function w:GetName() return self.name end
    function w:SetAlpha(v) self.alpha=v end
    function w:Show() self.shown=true end
    function w:Hide() self.shown=false end
    function w:IsShown() return self.shown end
    function w:SetShown(v) self.shown=v end
    function w:CreateTexture() return trackerWidget(self,"Texture") end
    function w:CreateFontString() return trackerWidget(self,"FontString") end
    return w
end
local ui=trackerWidget(nil,"UIParent")
local trackerEnv=setmetatable({UIParent=ui,unpack=table.unpack,issecretvalue=env.issecretvalue,
    C_SpellBook={IsSpellKnown=function(id,bank) assert(bank==0); return id==1 or id==2 or id==3 or id==4 end},
    C_Spell={GetSpellInfo=function(id) return {name="Ability "..id,iconID=id+100} end},
    UnitPower=function() return secret end,
    CreateFrame=function(kind,name,parent) local w=trackerWidget(parent,kind,name); frames[#frames+1]=w; return w end
},{__index=_G})
assert(loadfile("addon/RogueEnergySweep/Tracker.lua","t",trackerEnv))("RogueEnergySweep",trackerNS)
local tracker=trackerNS.Tracker
local paints,readies=0,0
tracker.Configure({safe=function(v) if rawequal(v,secret) then return nil end; if type(v)=="number" then return v end end,
    secret=env.issecretvalue,excluded=function() return false end,
    cost=function() return 35,true,true,true end,category=function() return "finisher" end,
    curve=function(cost,kind) return {cost=cost,kind=kind} end,
    evaluate=function() return secret,true end,
    make=function(button) return {button=button} end,
    style=function() end,clear=function() end,clearReady=function() end,
    ready=function(_,alpha) assert(rawequal(alpha,secret)); readies=readies+1 end,
    paint=function(_,fill,deficit,visibility,group,direct) assert(rawequal(fill,secret) and rawequal(visibility,secret)); paints=paints+1 end,
    cooldown=function() return secret,"native" end})
local trackerDB={readyEffect="none"}
tracker.Init(trackerDB)
assert(trackerDB.tracker.enabled==false and trackerDB.tracker.actionBars==true)
local tracked={{spellID=1,cost=35,finisher=true,category="finisher"},{spellID=2,cost=35,category="builder"},{spellID=3,cost=45,category="builder"}}
tracker.Command("dial"); assert(tracker.Sync(tracked,100)); assert(tracker.Begin(false))
assert(tracker.Costs()[35] and tracker.Costs()[45])
tracker.Group(35,{start=secret},secret,secret,secret,secret,true,true,secret,true,{},true,false)
tracker.Finish(false); assert(tracker.Status():find("native radial",1,true) and tracker.Status():find("last error none",1,true))
for _,layoutName in ipairs({"bars","rings","icons","freeform"}) do
    tracker.Command(layoutName); assert(tracker.Sync(tracked,100)); assert(tracker.Begin(false))
    tracker.Group(35,{start=secret},secret,secret,secret,secret,true,true,secret,true,{},true,false)
    assert(tracker.Status():find("last error none",1,true))
end
assert(paints==4 and readies==10)
trackerDB.tracker.auto=false; trackerDB.tracker.selected[1]=true
assert(tracker.Sync({tracked[3]},100)); assert(tracker.Costs()[35] and not tracker.Costs()[45])
tracker.Command("off"); assert(tracker.Sync(tracked,100)); assert(not tracker.Begin(false) and trackerDB.tracker.actionBars)
print("PASS: all five tracker layouts, protected group forwarding, manual selection, ready effects and disabled lifecycle")

assert(loadfile("addon/RogueEnergySweep/Chains.lua"))
local chainFile=assert(io.open("addon/RogueEnergySweep/Chains.lua")); local chainSrc=chainFile:read("*a"); chainFile:close()
local first=assert(chainSrc:find("local function RepeatThreshold",1,true)); local last=assert(chainSrc:find("local function GetColor",first,true))
local repeatCost,followCost=assert(load(chainSrc:sub(first,last-1).."\nreturn RepeatThreshold,FollowThreshold","chain thresholds","t",_G))()
assert(repeatCost(45,2,10)==80 and repeatCost(35,3,10)==85 and followCost(45,60,10)==95)
assert(followCost(45,25,10)==60 and followCost(45,5,10)==45)
assert(followCost(45,60,10,4)==65 and followCost(45,60,10,5.5)==50 and followCost(45,60,10,10)==45)
print("PASS: repeat and follow-up threshold math")

local bpSource=assert(io.open("addon/RogueEnergySweep/Tracker.lua")); local bpText=bpSource:read("*a"); bpSource:close()
local bpFirst=assert(bpText:find("local function Breakpoints",1,true)); local bpLast=assert(bpText:find("local function BreakpointItem",bpFirst,true))
local points=assert(load(bpText:sub(bpFirst,bpLast-1).."\nreturn Breakpoints","breakpoints","t",_G))()
local bp=points({{cost=25},{cost=45},{cost=45},{cost=60},{cost=120}},100)
assert(#bp==5 and bp[1]==0 and bp[2]==25 and bp[3]==45 and bp[4]==60 and bp[5]==100)
bp=points({{cost=25},{cost=35},{cost=45},{cost=60}},100)
assert(#bp==6 and bp[3]==35)
print("PASS: unique breakpoint costs, over-cap handling and talent change")
-- Run the real new breakpoint layouts with the previous native frame mock.
trackerDB.tracker.auto=true
for _,name in ipairs({"segments","staircase","lights","arc"}) do
    tracker.Command(name); assert(tracker.Sync(tracked,100)); assert(tracker.Begin(false))
    tracker.Finish(false)
    assert(tracker.Status():find("last error none",1,true),tracker.Status())
    assert(tracker.Status():find("4 breakpoints",1,true),tracker.Status())
end
tracker.Command("off"); tracker.Sync(tracked,100)
print("PASS: actual breakpoint widget layouts with opaque native energy")
-- Ability Chains uses native bar inputs and never inspects the curve result.
local chainsNS={}
local chainWidgets={}
local chainEnv=setmetatable({C_CurveUtil=env.C_CurveUtil,
    C_Spell={GetSpellInfo=function(id) return {name=id==1 and "Sinister Strike" or "Backstab"} end},
    CreateFrame=function(kind,name,parent)
        local w=trackerWidget(parent,kind,name)
        function w:SetOrientation(v) self.orientation=v end
        chainWidgets[#chainWidgets+1]=w
        return w
    end},{__index=_G})
assert(loadfile("addon/RogueEnergySweep/Chains.lua","t",chainEnv))("RogueEnergySweep",chainsNS)
local chains=chainsNS.Chains
local reads=0
chains.Configure({safe=function(v) if type(v)=="number" then return v end end,secret=env.issecretvalue,
    excluded=function() return false end,evaluate=function(c) reads=reads+1; return secret,true end})
local chainDB={chains={enabled=true,followCooldowns=false,template="custom",rules={[1]={repeatPips=true,follow={2}}}}}
chains.Init(chainDB)
local cb1={spellID=1,cost=45,category="builder",comboGate=trackerWidget(nil,"Frame"),frame=trackerWidget(nil,"Frame")}
local cb2={spellID=2,cost=60,category="builder",comboGate=trackerWidget(nil,"Frame"),frame=trackerWidget(nil,"Frame")}
chains.Sync({cb1,cb2},100); chains.Begin(); chains.Update(cb1,true)
local bars=0
for _,w in ipairs(chainWidgets) do if w.kind=="StatusBar" then bars=bars+1; assert(rawequal(w.SetValueArgs[1],secret)) end end
assert(chainDB.chains.repeatCount=="additional")
assert(bars==3 and reads==3, "expected two additional pips including partial third cast, one follow-up")
chains.Begin(); chains.Update(cb1,false)
assert(not chainWidgets[1].shown)
chainDB.chains.rules[1]={repeatPips=false,follow={}}
chains.Sync({cb1,cb2},100); chains.Begin(); chains.Update(cb1,true)
assert(not chainWidgets[1].shown)
assert(chains.Status():find("last error none",1,true),chains.Status())
-- Explicit reserve must cover a later page change without combat allocation.
chains.Reserve({cb1,cb2}); local allocated=#chainWidgets
chainEnv.InCombatLockdown=function() return true end
chainDB.chains.rules[2]={repeatPips=true,follow={1}}
chains.Sync({cb2,cb1},100); chains.Begin(); chains.Update(cb2,true)
assert(#chainWidgets==allocated and chains.Status():find("last error none",1,true))
chainEnv.InCombatLockdown=nil
print("PASS: native Ability Chains widgets, protected samples, additional repeat slots, follow-up, and stale rule cleanup")

-- Arsenal shares the real Chains settings and curve builder.
trackerNS.Chains=chains
trackerDB.chains={enabled=false,regen=10,fraction=true,maxPips=4,
    colors={[3]=2},rules={}}
chains.Init(trackerDB)
local arsenalEntry={spellID=3,name="Sinister Strike",category="builder",cost=45}
local spec=chains.ArsenalSpec(arsenalEntry,100,false)
assert(spec.colorIndex==2 and #spec.defs==3 and spec.defs[1].hi==45 and spec.defs[2].hi==80 and spec.defs[3].hi==115)
near(eval(chains.BuildPipCurve(80,115,true,100),1),20/35)
local discounted=chains.ArsenalSpec({spellID=3,name="Sinister Strike",category="builder",cost=35},100,false)
assert(#discounted.defs==4 and discounted.defs[3].hi==85)
local utility={spellID=4,name="Gouge",category="other",cost=45}
assert(#chains.ArsenalSpec(utility,100,false).defs==1)
assert(#chains.ArsenalSpec(utility,100,true).defs==3)
trackerDB.chains.rules[4]={repeatPips=true,follow={}}
assert(#chains.ArsenalSpec(utility,100,false).defs==3)
trackerDB.chains.rules[4]=nil
local allArsenal={{spellID=1,cost=35,finisher=true,category="finisher"},{spellID=3,cost=45,category="builder"},{spellID=4,cost=45,category="other"}}
trackerDB.tracker.auto=true; trackerDB.tracker.arsenalAllRepeats=false
trackerEnv.UnitPower=function() return secret end
for _,style in ipairs({"circle","diamond","charge","count"}) do
    tracker.Command(style)
    for _,vertical in ipairs({false,true}) do
        trackerDB.tracker.vertical=vertical
        assert(tracker.Sync(allArsenal,100))
        assert(tracker.Begin(false))
        tracker.Finish(false)
        local result=tracker.Status()
        assert(result:find("3 abilities",1,true) and result:find("last error none",1,true),result)
        assert(result:find(style=="count" and "numeric cast counts unavailable" or "native arsenal pips",1,true),result)
    end
end
trackerEnv.UnitPower=function() return 100 end
tracker.Finish(false)
assert(tracker.Status():find("public arsenal counts",1,true))
local foundTwo=false
local function Look(w)
    if w.kind=="FontString" and w.shown and w.SetTextArgs and w.SetTextArgs[1]=="2" then foundTwo=true end
    for _,child in ipairs(w.children or {}) do Look(child) end
end
Look(ui); assert(foundTwo)
trackerDB.chains.colors[3]=4
assert(tracker.Sync(allArsenal,100))
trackerDB.chains.fraction=false
assert(tracker.Sync(allArsenal,100))
assert(#chains.ArsenalSpec(arsenalEntry,100,false).defs==2)
trackerDB.tracker.auto=false; trackerDB.tracker.selected={[3]=true}
assert(tracker.Sync(allArsenal,100)); assert(tracker.Begin(false)); tracker.Finish(false)
assert(tracker.Status():find("1 abilities",1,true))
tracker.Command("off"); tracker.Sync(allArsenal,100); assert(not tracker.Begin(false))
print("PASS: Arsenal shared thresholds/palette, utility defaults, all styles/orientations, protected fallback, public counts, selection and disabled lifecycle")

;(function()
-- Warning windows (half-energy transitions match existing native ready curves).
local wc=chains.BuildWarningCurve(45,60,100)
near(eval(wc,.44),0); near(eval(wc,.45),1); near(eval(wc,.55),1); near(eval(wc,.59),1); near(eval(wc,.60),0); near(eval(wc,1),0)
wc=chains.BuildWarningCurve(60,110,100)
near(eval(wc,.59),0); near(eval(wc,.60),1); near(eval(wc,1),1)
wc=chains.BuildWarningCurve(45,45,100); near(eval(wc,.45),0); near(eval(wc,1),0)
local warnNS={}
local warningFrames={}
local energyValue=55
local warningEnv=setmetatable({C_CurveUtil=env.C_CurveUtil,
    C_Spell={GetSpellInfo=function(id) return {name=({[1]="Sinister Strike",[2]="Backstab",[3]="Kick",[4]="Gouge"})[id]} end},
    CreateFrame=function(kind,name,parent)
        local w=trackerWidget(parent,kind,name)
        function w:SetOrientation(v) self.orientation=v end
        function w:CreateAnimationGroup()
            local g={plays=0,stops=0}; function g:SetLooping() end
            function g:CreateAnimation() return {SetFromAlpha=function() end,SetToAlpha=function() end,SetDuration=function() end} end
            function g:Play() self.plays=self.plays+1 end; function g:Stop() self.stops=self.stops+1 end
            self.animation=g; return g
        end
        warningFrames[#warningFrames+1]=w; return w
    end},{__index=_G})
assert(loadfile("addon/RogueEnergySweep/Chains.lua","t",warningEnv))("RogueEnergySweep",warnNS)
local warnings=warnNS.Chains
warnings.Configure({safe=function(v) if type(v)=="number" then return v end end,secret=env.issecretvalue,
    excluded=function() return false end,evaluate=function(c) if rawequal(energyValue,secret) then return secret,true end; return eval(c,energyValue/100),true end})
local warningDB={chains={enabled=true,followCooldowns=false,template="custom",globalFollow={[3]="warning"},
    rules={[1]={repeatPips=false,follow={2,3,4},conditions={[2]="warning"}}}}}
warnings.Init(warningDB)
local function Source(id,cost) return {spellID=id,cost=cost,category="builder",comboGate=trackerWidget(nil,"Frame"),frame=trackerWidget(nil,"Frame")} end
local wa,wb,wk,wg=Source(1,45),Source(2,60),Source(3,25),Source(4,45)
local wr={wa,wb,wk,wg}
warnings.Sync(wr,100)
local function Bars(r)
    local out={}
    for _,w in ipairs(warningFrames) do if w.kind=="StatusBar" and w.parent.parent.parent.parent==r.comboGate and w.parent.shown then out[#out+1]=w end end
    return out
end
warnings.Begin(); warnings.Update(wa,true)
local wbars=Bars(wa)
assert(#wbars==3)
assert(wbars[1].SetStatusBarTextureArgs[1]:find("ChainWarning",1,true))
assert(wbars[2].SetStatusBarTextureArgs[1]:find("ChainWarning",1,true))
assert(wbars[3].SetStatusBarTextureArgs[1]:find("ChainDiamond",1,true))
near(wbars[1].parent.alpha,1); near(wbars[2].parent.alpha,1); near(wbars[3].SetValueArgs[1],0)
assert(wbars[1].animation.plays==1)
energyValue=60; warnings.Begin(); warnings.Update(wa,true); near(wbars[1].parent.alpha,0); near(wbars[2].parent.alpha,1)
energyValue=44; warnings.Begin(); warnings.Update(wa,true); near(wbars[1].parent.alpha,0); near(wbars[2].parent.alpha,0)
energyValue=secret; warnings.Begin(); warnings.Update(wa,true)
assert(rawequal(wbars[1].parent.alpha,secret) and wbars[1].SetValueArgs[1]==1)
assert(wbars[1].animation.plays==1)
warnings.Update(wa,false); assert(not wbars[1].parent.parent.parent.shown and wbars[1].animation.stops==1)
assert(#Bars(wk)==0,"reserved ability itself must not get its own global warning")
assert(warnings.SetLocal(4,2,"opportunity"))
assert(warnings.SetTiming(4,2,"custom",4))
assert(select(2,warnings.OptionsTiming(4,2))==4)
warningDB.chains.separateFollow=true; warningDB.chains.followStyle.shape="square"; warningDB.chains.followStyle.size=16
warnings.Sync(wr,100); energyValue=55; warnings.Begin(); warnings.Update(wg,true)
local gougeBars=Bars(wg)
assert(#gougeBars==2)
near(gougeBars[1].parent.alpha,1); near(gougeBars[2].SetValueArgs[1],0)
assert(gougeBars[2].SetStatusBarTextureArgs[1]:find("WHITE8X8",1,true))
energyValue=64; warnings.Begin(); warnings.Update(wg,true); near(gougeBars[2].SetValueArgs[1],0)
energyValue=65; warnings.Begin(); warnings.Update(wg,true); near(gougeBars[2].SetValueArgs[1],1)
near(gougeBars[1].parent.alpha,0)
assert(warnings.SetLocal(4,2,"warning")); assert(select(2,warnings.OptionsTiming(4,2))==4)
warnings.Sync(wr,100); energyValue=64; warnings.Begin(); warnings.Update(wg,true)
near(Bars(wg)[2].parent.alpha,1)
-- Enable the real cooldown gate on warning and opportunity pips. Its
-- native alpha is independent of the protected energy alpha.
warningDB.chains.followCooldowns=true
local remaining={[3]=2,[2]=3.4,[4]=0}; local evaluations=0
warningEnv.C_Spell.GetSpellCooldownDuration=function(id,ignore)
    assert(ignore==true)
    return {EvaluateRemainingDuration=function(_,curve)
        evaluations=evaluations+1
        local v=remaining[id] or 0
        if rawequal(v,secret) then return secret end
        return eval(curve,v)
    end}
end
warnings.Sync(wr,100); energyValue=55; warnings.Begin(); warnings.Update(wa,true)
wbars=Bars(wa)
near(wbars[1].parent.parent.alpha,0); near(wbars[1].parent.alpha,1)
near(wbars[2].parent.parent.alpha,0)
near(wbars[3].parent.parent.alpha,1)
remaining[3]=.9
warnings.RefreshCooldowns()
near(wbars[1].parent.parent.alpha,1); near(wbars[1].parent.alpha,1)
remaining[3]=secret; energyValue=secret
warnings.Begin(); warnings.Update(wa,true)
assert(rawequal(wbars[1].parent.parent.alpha,secret) and rawequal(wbars[1].parent.alpha,secret))
warningEnv.C_Spell.GetSpellCooldownDuration=function() return nil end
warnings.RefreshCooldowns(); near(wbars[1].parent.parent.alpha,0)
warningDB.chains.followCooldowns=false
warnings.Sync(wr,100); warnings.Begin(); warnings.Update(wa,true)
near(Bars(wa)[1].parent.parent.alpha,1)
warningDB.chains.separateFollow=false
warnings.Command("minimal"); assert(warningDB.chains.globalFollow[3]=="warning")
warnings.Sync(wr,100); warnings.Begin(); warnings.Update(wb,true)
assert(#Bars(wb)>=1)
warnings.Command("off"); warnings.Sync(wr,100); warnings.Update(wb,true)
assert(warnings.Status():find("last error none",1,true),warnings.Status())
print("PASS: warning energy windows, global precedence, duplicate suppression, local legacy opportunity, protected alpha, pulse lifecycle and template persistence")

end)()

;(function()
    local oNS={}
    local widgets={}
    local function widget(kind,name,parent)
        local w=trackerWidget(parent,kind,name)
        widgets[#widgets+1]=w
        for _,method in ipairs({"SetFontObject","SetTextColor","SetJustifyH","SetJustifyV","SetVerticalScroll","SetScrollChild","UpdateScrollChildRect","SetChecked","SetValueStep","SetObeyStepOnDrag","LockHighlight","UnlockHighlight","Enable","Disable","SetMinMaxValues"}) do
            w[method]=function(self,...) self[method.."Args"]={...} end
        end
        function w:GetHeight() return 540 end
        function w:GetWidth() return 1024 end
        function w:GetStringHeight() return 16 end
        function w:GetChecked() return self.SetCheckedArgs and self.SetCheckedArgs[1] end
        function w:Click() if self.scripts.OnClick then self.scripts.OnClick(self) end end
        function w:HookScript(event,fn)
            local old=self.scripts[event]
            self.scripts[event]=function(...) if old then old(...) end; fn(...) end
        end
        function w:SetupMenu(generator)
            self.menuItems={}
            generator(self,{CreateRadio=function(_,label,selected,choose) self.menuItems[#self.menuItems+1]={label=label,selected=selected,choose=choose} end,SetScrollMode=function() end})
        end
        function w:IsMenuOpen() return self.menuOpen==true end
        function w:CloseMenu() self.menuOpen=false end
        function w:SetDefaultText() end
        function w:CreateTexture() return widget("Texture",nil,self) end
        function w:CreateFontString() return widget("FontString",nil,self) end
        return w
    end
    local parent=widget("Frame","UIParent")
    local env2=setmetatable({UIParent=parent,unpack=table.unpack,UISpecialFrames={},CreateFrame=function(kind,name,parent,template) if kind=="DropdownButton" then assert(template=="WowStyle2DropdownTemplate") end; return widget(kind,name,parent) end},{__index=_G})
    assert(loadfile("addon/RogueEnergySweep/Options.lua","t",env2))("RogueEnergySweep",oNS)
    local options=oNS.Options
    assert(options.Family("staircase")[1]=="segments" and options.Family("rings")[1]=="icons" and options.Family("arsenal")[1]=="arsenal")
    assert(options.Cycle("off")=="opportunity" and options.Cycle("opportunity")=="warning" and options.Cycle("warning")=="off")
    -- Use the real tracker and Chains configuration APIs under the native mocks.
    oNS.Tracker=tracker; oNS.Chains=chains
    local db2=trackerDB
    db2.enabled=true; db2.mode="rising"; db2.progress="energy"; db2.color="amber"; db2.opacity=.9; db2.thickness=4; db2.tint=true; db2.tintOpacity=.15; db2.fillEffect="luminous"
    db2.readyEffect="none"; db2.readyOpacity=.7; db2.showCategories={builder=true,finisher=true,other=true}; db2.excludedSpells={}
    chains.Sync(allArsenal or {{spellID=1,cost=45,category="builder"},{spellID=2,cost=60,category="builder"},{spellID=3,cost=25,category="other"}},100)
    local applied,painted,scanned,sliderApplies,cleared=0,0,0,0,0
    options.Configure({db=function() return db2 end,apply=function(kind) applied=applied+1; if kind=="slider" then sliderApplies=sliderApplies+1 end; options.Refresh() end,scan=function() scanned=scanned+1 end,
        say=function(message) error(message) end,style=function(v) db2.mode=v end,progress=function(v) db2.progress=v end,
        resetStyle=function() end, color=function() return {1,.78,.16} end,presets={{"amber","Gold"}},colors={amber={1,.78,.16}},custom=function() return true end,
        filters=function() return {{id=1,name="Sinister Strike",tracked=true}} end,excluded=function() return false end,diagnostic=function() end,
        status=function() return "ok" end,profile=function() end,profiling=function() return false end,command=function() end,
        previewMake=function() return {} end,previewPaint=function() painted=painted+1 end,previewClear=function() cleared=cleared+1 end})
    db2.tracker.enabled=true; db2.tracker.actionBars=true; db2.chains.enabled=true
    options.Register()
    for _,entry in ipairs({{"bars"},{"bars","appearance"},{"bars","behavior"},{"bars","ready"},{"bars","filters"},{"hud"},{"hud","abilities"},{"hud","position"},{"hud","appearance"},{"planning"},{"planning","rules"},{"planning","global"},{"planning","appearance"},{"planning","followappearance"},{"planning","templates"},{"advanced"},{"setup"}}) do
        assert(options.Open(entry[1],entry[2]),"failed page "..table.concat(entry,"/"))
    end
    local function Click(label)
        for i=#widgets,1,-1 do local w=widgets[i]; if w.shown and w.SetTextArgs and w.SetTextArgs[1]==label and w.scripts.OnClick then w:Click(); return true end end
        error("no visible control: "..label)
    end
    local function Choose(label,control)
        for i=#widgets,1,-1 do local w=widgets[i]; if w.shown and w.menuItems and (not control or w.resLabel==control) then
            for _,item in ipairs(w.menuItems) do if item.label==label then item.choose(); return true end end
        end end
        error("no visible dropdown choice: "..label)
    end
    assert(options.Open("overview"))
    db2.tracker.actionBars=true; assert(options.Open("bars"))
    assert(Choose("Bottom bar")); assert(db2.mode=="bar" and applied>0)
    assert(Choose("Soft flash")); assert(db2.readyEffect=="softflash")
    -- Simulate consecutive native slider values with external asynchronous
    -- refresh requests between them. The control must not be recycled.
    local opacity
    for _,w in ipairs(widgets) do if w.shown and w.kind=="Slider" and w.SetMinMaxValuesArgs and w.SetMinMaxValuesArgs[1]==15 and w.SetMinMaxValuesArgs[2]==100 then opacity=w; break end end
    assert(opacity)
    local valueChanged=opacity.scripts.OnValueChanged
    local priorCleared,priorSlider=cleared,sliderApplies
    opacity.scripts.OnMouseDown(opacity,"LeftButton")
    local queued={}
    env2.C_Timer={After=function(_,fn) queued[#queued+1]=fn end}
    for _,v in ipairs({30,45,60,75}) do
        valueChanged(opacity,v); options.Refresh()
        assert(opacity.shown and opacity.scripts.OnValueChanged==valueChanged and cleared==priorCleared)
        near(db2.opacity,v/100)
    end
    assert(sliderApplies==priorSlider+4)
    opacity.scripts.OnMouseUp(opacity,"LeftButton")
    assert(#queued==1 and cleared==priorCleared)
    queued[1]()
    assert(cleared==priorCleared+1 and opacity.scripts.OnValueChanged~=valueChanged)
    near(db2.opacity,.75)
    env2.C_Timer=nil
    print("PASS: continuous slider drag, deferred external refresh, final value and live apply")

    db2.tracker.enabled=true; db2.tracker.layout="arsenal"; assert(options.Open("hud"))
    assert(Choose("Available casts")); assert(db2.tracker.layout=="arsenal")
    for _,layout in ipairs({"arsenal","segments","staircase","lights","arc","dial","bars","rings","icons","freeform"}) do
        db2.tracker.layout=layout; assert(options.Open("hud")); assert(options.Open("hud","appearance")); assert(options.Open("hud","position"))
    end
    assert(options.Open("planning","global")); assert(options.Open("planning","rules"))
    -- Exercise actual add/edit/remove relationship controls, not just page rendering.
    db2.chains.template="custom"; db2.chains.rules={}; db2.chains.globalFollow={}
    chains.Init(db2); chains.Sync({cb1,cb2},100)
    assert(options.Open("planning","rules"))
    assert(Choose("Sinister Strike (45)","After using")); assert(Choose("Backstab (60)","Follow with"))
    assert(Click("Add combination"))
    local configured=chains.OptionsRule(1); assert(#configured.follow==1 and configured.follow[1]==2)
    assert(Click("Edit")); assert(Choose("Warn when unaffordable","Follow-up indicator")); assert(chains.OptionsRule(1).conditions[2]=="warning")
    assert(Choose("Custom window")); assert(select(1,chains.OptionsTiming(1,2))=="custom")
    assert(Click("Remove")); assert(#chains.OptionsRule(1).follow==0)
    assert(options.Open("planning","global")); assert(Click("Add reservation")); assert(next(db2.chains.globalFollow)~=nil)
    assert(Click("Remove")); assert(next(db2.chains.globalFollow)==nil)
    db2.tracker.actionBars=false; assert(options.Open("bars","filters"))
    assert(Click("- Choose abilities (all features)"))
    db2.tracker.actionBars=true
    assert(options.Open("planning","appearance")); assert(options.Open("planning","followappearance"))
    -- Repeated visits must reuse controls, not allocate indefinitely.
    local count=#widgets
    for i=1,3 do assert(options.Open("planning","rules")); assert(options.Open("bars")); assert(options.Open("hud")) end
    local after=#widgets; assert(after<=count+5,"unbounded settings widget allocation")
    assert(painted>0)
    print("PASS: unified settings all pages, all HUD layouts, navigation, native preview wiring, saved settings and widget reuse")
end)()

;(function()
    -- User can hide repeat pips without losing warning diamonds or Arsenal counts.
    local localNS={}
    local made={}
    local env3=setmetatable({C_CurveUtil=env.C_CurveUtil,
        C_Spell={GetSpellInfo=function(id) return {name=id==1 and "Sinister Strike" or "Kick"} end},
        CreateFrame=function(kind,name,parent)
            local w=trackerWidget(parent,kind,name)
            function w:SetOrientation(v) self.orientation=v end
            made[#made+1]=w; return w
        end},{__index=_G})
    assert(loadfile("addon/RogueEnergySweep/Chains.lua","t",env3))("RogueEnergySweep",localNS)
    local C=localNS.Chains
    C.Configure({safe=function(v) if type(v)=="number" then return v end end,secret=env.issecretvalue,excluded=function() return false end,evaluate=function() return secret,true end})
    local d={chains={enabled=true,repeatEnabled=false,globalFollow={[2]="warning"}}}
    C.Init(d)
    local a={spellID=1,cost=45,category="builder",comboGate=trackerWidget(nil,"Frame"),frame=trackerWidget(nil,"Frame")}
    local k={spellID=2,cost=25,category="other",comboGate=trackerWidget(nil,"Frame"),frame=trackerWidget(nil,"Frame")}
    C.Sync({a,k},100); C.Begin(); C.Update(a,true)
    local count=0
    for _,w in ipairs(made) do if w.kind=="StatusBar" then count=count+1; assert(w.SetStatusBarTextureArgs[1]:find("ChainWarning",1,true)) end end
    assert(count==1)
    assert(#C.ArsenalSpec({spellID=1,cost=45,category="builder",name="Sinister Strike"},100,false).defs==3)
    assert(C.SetGlobal(2,"off")); assert(C.SetLocal(1,2,"opportunity")); assert(C.OptionsRule(1).conditions[2]=="opportunity")
    assert(C.SetLocal(1,2,"warning")); assert(C.OptionsRule(1).conditions[2]=="warning")
    assert(C.SetLocal(1,2,"off")); assert(#C.OptionsRule(1).follow==0)
    print("PASS: independent repeat-pip switch, Arsenal independence and new local/global settings API")
end)()


;(function()
    local extra=chains.RepeatDefinitions(3,45,100,4,10,true,true)
    local total=chains.RepeatDefinitions(3,45,100,4,10,true,false)
    assert(#extra==2 and extra[1].n==1 and extra[1].casts==2 and extra[1].lo==45 and extra[1].hi==80)
    assert(#total==3 and total[1].hi==45 and total[2].hi==80)
    local c=chains.BuildPipCurve(extra[1].lo,extra[1].hi,true,100)
    near(eval(c,.45),0); near(eval(c,.8),1); near(eval(c,.625),.5)
    assert(#chains.RepeatDefinitions(3,60,100,4,10,false,true)==0)
    assert(#chains.RepeatDefinitions(3,60,100,4,10,true,true)==1)
    assert(#chains.RepeatDefinitions(3,120,100,4,10,true,true)==0)
    local zero=chains.RepeatDefinitions(3,10,100,3,10,true,true)
    assert(#zero==3 and zero[1].hi==10 and zero[1].lo==10)
    local d={chains={enabled=true,repeatCount="total",size=24,placement="outside",repeatShape="square",align="center",outline=3,brightness=.25,inactiveOpacity=.4}}
    chains.Init(d); assert(d.chains.repeatCount=="total" and d.chains.size==24 and d.chains.outline==3)
    assert(chains.Command("additional")); assert(d.chains.repeatCount=="additional")
    assert(#chains.ArsenalSpec({spellID=1,cost=45,name="Sinister Strike",category="builder"},100,false).defs==3)
    assert(chains.Command("total")); assert(d.chains.repeatCount=="total")
    assert(not src:find("GCD.Project",1,true) and not src:find("GCD.Begin",1,true))
    print("PASS: additional/total thresholds, partial pips, over-cap and zero marginal costs, visibility preferences, Arsenal independence and GCD retirement")
end)()

;(function()
    local decision=assert(load(section("local function IsSecret","local MODES")..section("local FINISHERS","-- Known combo-point")..section("local function GetEnergyCost","-- Forever combo points").."\nreturn CountdownCastDecision","countdown cast decisions","t",env))()
    local function Expect(rows,expected,reason,id)
        env.C_Spell.GetSpellPowerCost=function() return rows end
        local reset,why=decision(id or 123)
        assert(reset==expected and why==reason,tostring(why))
    end
    Expect(nil,false,"unknown") -- documented nil for no resource costs (Pick Pocket)
    Expect({},false,"free")
    Expect({{type=0,cost=5}},false,"free")
    Expect({{type=3,cost=0}},false,"free")
    Expect({{type=3,cost=45}},true,"confirmed")
    Expect({{type=3,cost=60,minCost=40}},true,"confirmed")
    Expect({{type=3,cost=secret}},false,"unknown")
    Expect(secret,false,"unknown")
    Expect({secret},false,"unknown")
    Expect({{type=secret,name=secret,cost=45}},false,"unknown")
    Expect({{type=3,cost=45}},false,"unknown",secret)
    env.C_Spell.GetSpellPowerCost=function() error("unavailable") end
    local reset,reason=decision(123); assert(not reset and reason=="unknown")
    assert(src:find("if reset then progressGeneration=progressGeneration+1 end",1,true))
    -- Drive the actual protected countdown with the same decision contract.
    local g={public=false,generation=-1}; local samples=0
    local e=setmetatable({SafeNumber=function(v) if type(v)=="number" then return v end end,progressGeneration=0,MakeCurve=function() return {} end,Evaluate=function() samples=samples+1; return secret,true end},{__index=_G})
    local run=assert(load(section("local function Countdown(","local function ResetProgress").."\nreturn Countdown","cast snapshot","t",e))()
    run(g,60,secret,secret); assert(samples==2)
    env.C_Spell.GetSpellPowerCost=function() return nil end
    if decision(921) then e.progressGeneration=e.progressGeneration+1 end
    run(g,60,secret,secret); assert(samples==2 and g.generation==0)
    env.C_Spell.GetSpellPowerCost=function() return {{type=3,cost=45}} end
    if decision(1752) then e.progressGeneration=e.progressGeneration+1 end
    run(g,60,secret,secret); assert(samples==4 and g.generation==1)
    print("PASS: free/nil-cost and protected cast decisions preserve countdown; confirmed energy cast resets")
end)()

;(function()
    local ns={}; local rank,cp=3,5
    local names={[1776]="Gouge",[53]="Backstab",[1766]="Kick",[408]="Kidney Shot",[8643]="Kidney Shot",[1833]="Cheap Shot",[2094]="Blind",[13741]="Improved Gouge"}
    local e=setmetatable({C_Spell={GetSpellInfo=function(id) return {name=names[id]} end},
        C_SpecializationInfo={GetActiveSpecGroup=function() return 1 end,GetCombatConfigIDForSpecGroup=function(group) assert(group==1); return 42 end},
        C_Traits={GetConfigInfo=function(config) assert(config==42); return {treeIDs={11}} end,
            GetTreeNodes=function(tree) assert(tree==11); return {12} end,
            GetNodeInfo=function(config,node) assert(config==42 and node==12); return {entryIDs={13},activeRank=rank,currentRank=3,activeEntry={entryID=13}} end,
            GetEntryInfo=function(config,entry) assert(config==42 and entry==13); return {definitionID=14} end,
            GetDefinitionInfo=function(def) assert(def==14); return {spellID=13741} end},
        GetComboPoints=function(unit,target) assert(unit=="player" and target=="target"); return cp end},{__index=_G})
    assert(loadfile("addon/RogueEnergySweep/Chains.lua","t",e))("RogueEnergySweep",ns)
    local C=ns.Chains
    C.Configure({safe=function(v) if type(v)=="number" then return v end end,secret=env.issecretvalue,excluded=function() return false end})
    local d={chains={template="custom",rules={[1776]={follow={53,1766}},[408]={follow={53}}}}}
    C.Init(d); local r={}
    for _,id in ipairs({1776,53,1766,408,8643,1833,2094}) do r[#r+1]={spellID=id,cost=45,category="builder"} end
    C.Sync(r,100)
    local mode,window=C.OptionsTiming(1776,53); assert(mode=="control"); near(window,5)
    mode,window=C.OptionsTiming(1776,1766); assert(mode=="gcd" and window==1)
    near(select(2,C.OptionsTiming(408,53)),4.5); near(select(2,C.OptionsTiming(8643,53)),5.5)
    near(select(2,C.OptionsTiming(1833,53)),3.5); near(select(2,C.OptionsTiming(2094,53)),9.5)
    rank=0; cp=1; C.Sync(r,100); near(select(2,C.OptionsTiming(1776,53)),5); C.InvalidateTalents(); C.Sync(r,100); near(select(2,C.OptionsTiming(1776,53)),3.5); assert(select(2,C.OptionsTiming(408,53))==nil)
    rank=secret; cp=secret; C.InvalidateTalents(); C.Sync(r,100); assert(select(2,C.OptionsTiming(1776,53))==nil); assert(select(2,C.OptionsTiming(8643,53))==nil)
    rank=0; cp=5; C.InvalidateTalents(); C.Sync(r,100); near(select(2,C.OptionsTiming(1776,53)),3.5)
    assert(C.SetTiming(1776,53,"custom",3)); near(select(2,C.OptionsTiming(1776,53)),3)
    assert(C.SetTiming(1776,53,"gcd")); near(select(2,C.OptionsTiming(1776,53)),1)
    assert(C.SetTiming(1776,53,"control")); near(select(2,C.OptionsTiming(1776,53)),3.5)
    d.chains.controlMargin=0; near(select(2,C.OptionsTiming(1776,53)),3.999)
    assert(C.SetLocal(1776,53,"off")); assert(C.SetLocal(1776,53,"opportunity")); assert(C.OptionsTiming(1776,53)=="control")
    d.chains.rules[1776]={follow={53},window=4}; assert(C.OptionsTiming(1776,53)=="custom"); near(select(2,C.OptionsTiming(1776,53)),4)
    assert(src:find("TRAIT_CONFIG_UPDATED",1,true) and src:find("Chains.InvalidateTalents()",1,true))
    print("PASS: per-relationship automatic timing, active trait ranks, cache invalidation, target combo points, protected values, safety margin and migration")
end)()

;(function()
    local ns={}; local scripts={}; local registered={}; local clock=0
    local frame={RegisterEvent=function(_,e) registered[e]=true end,UnregisterAllEvents=function() registered={} end,SetScript=function(_,k,v) scripts[k]=v end}
    local e=setmetatable({issecretvalue=function(v) return v==secret end,GetTime=function() return clock end,CreateFrame=function() return frame end,
        GetBuildInfo=function() return "1.60.1","71091","date",16001 end,
        UnitPower=function() return secret end,UnitPowerMax=function() return 100 end,GetComboPoints=function() return 3 end,GetPowerRegenForPowerType=function() return secret,secret end,
        C_Secrets={GetPowerTypeSecrecy=function(p) return p==4 and 0 or 2 end,ShouldUnitStatsBeSecret=function() return true end},
        C_Spell={GetSpellPowerCost=function() return {{type=3,cost=secret,minCost=45,requiredAuraID=1,hasRequiredAura=false}} end,
            GetSpellInfo=function(id) return {name=id==1776 and "Gouge" or "Test"} end,
            GetSpellCooldownDuration=function(id,ignore) return {GetRemainingDuration=function() return id==29515 and secret or (ignore and 8 or 1) end} end,
            GetSpellCooldown=function(id) return {startTime=secret,duration=secret,isActive=true,isOnGCD=true} end},
        C_UnitAuras={GetAuraDataBySpellName=function(unit,name,filter) if unit=="target" and name=="Gouge" and filter=="HARMFUL" then return {spellId=1776,duration=4,expirationTime=12345.125,auraInstanceID=130501} end end}}, {__index=_G})
    assert(loadfile("addon/RogueEnergySweep/APIDiagnostics.lua","t",e))("RogueEnergySweep",ns)
    local D=ns.APIDiagnostics
    D.Configure({spells=function() return {999} end})
    local report=D.SelfTest(); assert(report:find("energy=<secret>",1,true)); assert(report:find("regen=<secret> / <secret>",1,true)); assert(report:find("spell 999",1,true)); assert(report:find("hasRequiredAura=false",1,true)); assert(report:find("instance=130501",1,true)); assert(report:find("duration=4",1,true)); assert(report:find("cooldown probe 29515",1,true)); assert(report:find("remainingAll=<secret>",1,true)); assert(not report:find("isOnGCD=",1,true)); assert(report:find("interface=16001",1,true))
    assert(D.Start()); assert(registered.UNIT_SPELLCAST_SUCCEEDED); assert(not D.Start())
    scripts.OnEvent(frame,"UNIT_SPELLCAST_SUCCEEDED","player",nil,secret)
    clock=1; scripts.OnUpdate(frame,.3); scripts.OnEvent(frame,"UNIT_AURA","target"); scripts.OnEvent(frame,"SPELL_UPDATE_COOLDOWN"); D.Stop()
    assert(D.Report():find("isOnGCD=true",1,true)); local _,n=D.Report():gsub("cost 999=", ""); assert(n==1)
    assert(D.Report():find("spell=<secret>",1,true)); assert(not scripts.OnUpdate and next(registered)==nil)
    assert(D.Start()); for i=1,500 do if scripts.OnEvent then scripts.OnEvent(frame,"PLAYER_TARGET_CHANGED") end end
    assert(D.Status():find("limit reached",1,true)); assert(not scripts.OnUpdate)
    print("PASS: opt-in API diagnostics, secret-safe formatting, read-only snapshots, event capture, bounded recording and cleanup")
end)()

;(function()
    local ns={}; local known={[1758]=true,[2589]=true,[1777]=true}
    local e=setmetatable({C_SpellBook={IsSpellKnown=function(id,bank) assert(bank==0); return known[id] or false end},issecretvalue=function(v) return v==secret end},{__index=_G})
    assert(loadfile("addon/RogueEnergySweep/SpellFamilies.lua","t",e))("RogueEnergySweep",ns)
    local d={excludedSpells={[1752]=true},chains={rules={[1752]={follow={53,2589,1776},conditions={[53]="warning"},timing={[53]={mode="custom",seconds=3}}},[1757]={follow={53,1776,2589},conditions={[53]="opportunity"},timing={[53]={mode="custom",seconds=4}}}},colors={[53]=1,[2589]=2},globalFollow={[1776]="warning"}},tracker={selected={[53]=true},positions={[53]={x=5,y=6}}}}
    ns.SpellFamilies.Migrate(d)
    assert(d.excludedSpells[1758] and not d.excludedSpells[1752]); local r=d.chains.rules[1758]
    assert(#r.follow==2 and r.follow[1]==2589 and r.follow[2]==1777 and r.conditions[2589]=="opportunity" and r.timing[2589].seconds==4)
    assert(d.chains.colors[2589]==2 and d.chains.globalFollow[1777]=="warning" and d.tracker.selected[2589] and d.tracker.positions[2589].x==5)
    ns.SpellFamilies.Migrate(d); assert(#r.follow==2)
    print("PASS: rank migration across rules, targets, timing, colors, filters and HUD selection/positions")
end)()

;(function()
    local ns={}; local target={SetAlpha=function(self,v) self.value=v end}
    local e=setmetatable({issecretvalue=function(v) return rawequal(v,secret) end,C_CurveUtil=env.C_CurveUtil,C_Spell={GetSpellCooldownDuration=function(id,ignore)
        assert(id==1766 and ignore); return {EvaluateRemainingDuration=function(_,curve) assert(curve); return secret end}
    end}},{__index=_G})
    assert(loadfile("addon/RogueEnergySweep/APIDiagnostics.lua","t",e))("RogueEnergySweep",ns)
    local D=ns.APIDiagnostics; local c=D.WindowCurve(3.5)
    near(eval(c,3.5),1); near(eval(c,3.51),0)
    assert(D.ApplyWindow(1766,c,target) and rawequal(target.value,secret))
    e.C_Spell.GetSpellCooldownDuration=function() return nil end; assert(not D.ApplyWindow(1766,c,target))
    print("PASS: native cooldown diagnostic forwards protected result without reading it")
end)()

-- Native controller provider: real module under mocked Blizzard page objects.
;(function()
    local n={}; local hooks={}; local scans,changes=0,0
    local active=true
    local function button(id)
        local b={id=id,activeButtonShape="Square",scripts={}}
        function b:GetID() return self.id end
        function b:UpdateWithStorageId(v) self.id=v end
        function b:SetShapeToCircle() self.activeButtonShape="Circle" end
        function b:SetShapeToSquare() self.activeButtonShape="Square" end
        function b:HookScript(k,fn) self.scripts[k]=fn end
        return b
    end
    local a,b,c,d=button(501),button(502),button(0),button(504)
    local page={bars={{actionButtons={a}},{actionButtons={b}},{actionButtons={c}},{actionButtons={d}}}}
    function page:GetPageableActionBarsInIndexOrder() return self.bars end
    function page:OnPageChange() end
    function page:SetActiveActionBar() end
    local main={PageUnit=page,scripts={}}
    function main:IsShown() return active end
    function main:HookScript(k,fn) self.scripts[k]=fn end
    local ge=setmetatable({GamepadMainActionBarFrame=main,
        GetActionInfo=function(id) if id==504 then return "macro",12 end; return "spell",id+100 end,
        hooksecurefunc=function(obj,key,fn)
            local original=obj[key]
            obj[key]=function(...) original(...); fn(...) end
            hooks[#hooks+1]={obj,key}
        end},{__index=_G})
    assert(loadfile("addon/RogueEnergySweep/Gamepad.lua","t",ge))("RogueEnergySweep",n)
    local g=n.Gamepad
    local lastChanged
    g.Configure({safe=function(v) if type(v)=="number" then return v end end,secret=env.issecretvalue,scan=function() scans=scans+1 end,changed=function(v) changes=changes+1; lastChanged=v end})
    local discovered={}
    g.Collect(function(v) discovered[#discovered+1]=v end)
    assert(#discovered==4 and g.IsButton(a) and g.Spell(a)==601 and g.Spell(b)==602 and g.Spell(c)==nil and g.Spell(d)==nil)
    assert(g.Status():find("4 native buttons",1,true))
    local count=#hooks; g.Collect(function() end); assert(#hooks==count)
    a:UpdateWithStorageId(515); assert(lastChanged==a and g.Spell(a)==615)
    page:OnPageChange(); page:SetActiveActionBar(); a.scripts.OnSizeChanged()
    assert(changes==4)
    local function tex() return {AddMaskTexture=function(self,mask) self.mask=mask end} end
    local mask={SetAllPoints=function() end,SetAtlas=function(self,atlas) self.atlas=atlas end}
    local r={button=a,frame={CreateMaskTexture=function() return mask end},radial=tex(),riseTint={GetStatusBarTexture=tex},rising={GetStatusBarTexture=tex},line=tex(),riseGradient=tex()}
    g.Prepare(r); assert(r.gamepadShape=="Square" and mask.atlas=="SquareMask" and r.radial.mask==mask)
    a:SetShapeToCircle(); g.RefreshShape(r); assert(mask.atlas=="CircleMask" and not g.ShapeError(r,"radial"))
    a:SetShapeToSquare(); g.RefreshShape(r); assert(mask.atlas=="SquareMask")
    active=false; main.scripts.OnHide(); assert(g.Spell(a)==nil)
    g.Collect(function() error("hidden controller bar discovered") end)
    active=true; main.scripts.OnShow(); assert(scans==1)
    a.id=secret; assert(g.Spell(a)==nil)
    assert(g.Status():find("0 hook errors",1,true))
    assert(src:find("r.gamepadPending=true",1,true) and src:find("if record.gamepadPending then",1,true) and src:find("record.gamepadPending=nil",1,true))
    print("PASS: native controller discovery, absolute storage IDs, page/shape/size callbacks, masks, hidden/empty/unsupported slots and deduplication")
end)()
