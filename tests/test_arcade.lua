-- Real Pocket launcher, input, sprites and games on a cell-addressed terminal.
colors = {white=1,orange=2,magenta=4,lightBlue=8,yellow=16,lime=32,pink=64,
    gray=128,lightGray=256,cyan=512,purple=1024,blue=2048,brown=4096,green=8192,red=16384,black=32768}
colors.toBlit = function(c)
    for i=0,15 do if 2^i==c then return ("%x"):format(i) end end
    error("Unknown colour")
end
keys = {q=16, backspace=14, up=200, right=205, down=208, left=203, space=57}
local mines = require("games.minesweeper")
local naga = require("games.naga")
math.randomseed(1248)
for first = 1, 64 do
    local s = mines.new()
    mines.input(s, first, true)
    mines.input(s, first)
    assert(not s.mines and s.flagsUsed == 1, "Flagged cells must not generate the board")
    mines.input(s, first, true)
    mines.input(s, first)
    assert(s.open[first] and s.numbers[first] == 0 and not s.result)
    local bombs, target = 0, nil
    for i=1,64 do
        if s.mines[i] then bombs, target = bombs + 1, i end
        local count = 0
        for other in pairs(s.mines) do
            local dx = math.abs((i-1)%8 - (other-1)%8)
            local dy = math.abs(math.floor((i-1)/8) - math.floor((other-1)/8))
            if other ~= i and math.max(dx,dy) <= 1 then count = count + 1 end
        end
        assert(s.numbers[i] == count, "Wrong mine adjacency")
    end
    assert(bombs == 10)
    if first % 2 == 0 then
        for i=1,64 do if not s.mines[i] then mines.input(s,i) end end
        assert(s.result == "Field cleared!" and s.count == 54)
    else
        mines.input(s,target)
        assert(s.result == "Hit TNT")
    end
    mines.input(s,"new")
    assert(s.count==0 and not s.mines and not s.result and not s.flagMode)
end

-- Find a frontier number with both mines and safe covered neighbours.
local function chordField()
    for attempt = 1, 64 do
        local state = mines.new()
        mines.input(state,attempt)
        for i = 1,64 do
            if state.open[i] and state.numbers[i] > 0 then
                local bombs, safe = {}, {}
                for other = 1,64 do
                    local dx = math.abs((i-1)%8 - (other-1)%8)
                    local dy = math.abs(math.floor((i-1)/8) - math.floor((other-1)/8))
                    if math.max(dx,dy)==1 and not state.open[other] then
                        local list = state.mines[other] and bombs or safe
                        list[#list+1] = other
                    end
                end
                if #safe>0 then return state,i,bombs,safe end
            end
        end
    end
    error("No testable chord")
end
for _, wrong in ipairs({false,true}) do
    local field,number,bombs,safe = chordField()
    local before = field.count
    mines.input(field,number)
    assert(field.count==before and not field.result)
    if wrong then bombs[1]=safe[1] end
    for _,i in ipairs(bombs) do mines.input(field,i,true) end
    mines.input(field,number)
    if wrong then assert(field.result=="Hit TNT")
    else
        assert(field.count>=before+#safe and field.result~="Hit TNT")
        for _,i in ipairs(safe) do assert(field.open[i]) end
    end
end

local W,H = naga.width,naga.height
assert(W*H>=1000, "Large Pocket courtyard")
local s = naga.new()
local start, length = s.body[1], #s.body
naga.input(s,4)
assert(s.phase=="ready" and not naga.delay(s))
s.apple = start+1
naga.input(s,2)
naga.step(s)
assert(s.body[1]==start+1 and #s.body==length+1 and s.score==1)
for _, index in ipairs(s.body) do assert(index ~= s.apple) end
naga.input(s,1); naga.input(s,3); naga.input(s,4)
naga.step(s); assert(s.body[1]==start+1-W)
naga.step(s); assert(s.body[1]==start-W)
naga.input(s,"pause"); naga.step(s); assert(s.body[1]==start-W and not naga.delay(s))
naga.input(s,"new")
s.body, s.direction, s.phase, s.apple = {1,2,W+2,W+1}, 3, "playing", W*H
naga.step(s); assert(s.body[1]==W+1 and s.phase=="playing", "The moving tail must be safe")
s.body, s.direction = {1,2,W+2,W+1}, 2
naga.step(s); assert(s.phase=="lost", "Body collision")
for _,pair in ipairs({{1,4},{1,1},{W,2},{W*H,3}}) do
    naga.input(s,"new")
    s.body, s.direction, s.phase = {pair[1]}, pair[2], "playing"
    naga.step(s); assert(s.phase=="lost", "Wall collision")
end
s.body, s.direction, s.phase, s.apple = {}, 2, "playing", W*H
for i=W*H-1,1,-1 do s.body[#s.body+1]=i end
naga.step(s); assert(s.phase=="won" and #s.body==W*H and not s.apple)

local ui = require("src.ui_buffer")
local function drawNaga(state, frame, width, height)
    frame = ui.newBuffer(width,height,colors.white,colors.black,nil,frame)
    frame.actions = {}
    naga.draw(state,frame)
    local pixels = {}
    for y=frame.canvasTop,frame.canvasTop+frame.arcadeBox.term_height-1 do
        local line=assert(frame.blitRows[y],"Missing board row")
        pixels[#pixels+1]=table.concat(line)
    end
    return frame,table.concat(pixels)
end

-- Read what a Pocket actually displays, after the two-ink encoding.
local function displayed(frame, px, py)
    local line=frame.blitRows[frame.canvasTop+math.floor((py-1)/3)]
    local col=1+math.floor((px-1)/2)
    local bits=line[1]:byte(col)-128
    local offset=(py-1)%3*2+(px-1)%2
    local foreground=bits>=0 and offset<5 and math.floor(bits/2^offset)%2==1
    return line[foreground and 2 or 3]:sub(col,col)
end

-- Check adjacent mines and the last row after conversion to terminal glyphs.
local mineFace=mines.new(true)
mineFace.result,mineFace.mines="Hit TNT",{[1]=true,[2]=true,[9]=true,[10]=true,[64]=true}
local redInk={e=true, ["2"]=true, ["6"]=true}
for _,size in ipairs({{26,20},{22,14}}) do
    local f=ui.newBuffer(size[1],size[2],colors.white,colors.black)
    f.actions={}
    mines.draw(mineFace,f)
    for _,zone in ipairs(f.actions) do
        if mineFace.mines[zone.id] then
            local x=(zone.x-1)*2+1
            local top=(zone.y-f.canvasTop)*3+1
            if zone.h==2 then
                local band=f.blitRows[zone.y+1]
                assert(band[1]:sub(zone.x,zone.x+2)=="TNT")
                assert(band[2]:sub(zone.x,zone.x+2)=="fff" and band[3]:sub(zone.x,zone.x+2)=="000")
                for px=x,x+2*zone.w-1 do
                    assert(redInk[displayed(f,px,top+2)],"TNT lost its red cap")
                    assert(redInk[displayed(f,px,top+6)],"TNT lost its red lower edge")
                end
            else
                for px=x,x+2*zone.w-1 do
                    assert(displayed(f,px,top)=="e" and displayed(f,px,top+1)=="0"
                        and displayed(f,px,top+2)=="e","Compact TNT lost its three bands")
                end
            end
        end
    end
end

local function showsApple(frame,index)
    local grid=frame.arcadeBox.courtGrid
    local x,y=(index-1)%W,math.floor((index-1)/W)
    for py=grid.y[y],grid.y[y+1]-1 do
        for px=grid.x[x],grid.x[x+1]-1 do
            if displayed(frame,px,py)=="e" then return true end
        end
    end
    return false
end

local deltas={-W,1,W,-1}
for direction,delta in ipairs(deltas) do
    local bite=naga.new(true)
    bite.body={start,start-delta,start-2*delta}
    bite.apple,bite.direction=start+delta,direction
    naga.input(bite,direction)
    for i=1,5 do
        naga.tick(bite,0.05)
        assert(bite.apple==start+delta and bite.body[1]==start and #bite.body==3 and bite.score==0,
            "An approaching head cannot eat the fruit early")
    end
    local frame=drawNaga(bite,nil,26,20)
    assert(showsApple(frame,start+delta),"Fruit must remain visible through the approach")
    naga.input(bite,"pause")
    naga.tick(bite,1)
    assert(bite.apple==start+delta and bite.score==0)
    naga.input(bite,"pause")
    naga.tick(bite,0.05)
    assert(bite.body[1]==start+delta and bite.score==1 and #bite.body==4)
    for _,part in ipairs(bite.body) do assert(part~=bite.apple) end
    frame=drawNaga(bite,frame,26,20)
    assert(not showsApple(frame,start+delta) and showsApple(frame,bite.apple),
        "The old fruit disappears and its replacement becomes visible on the scoring frame")
    naga.tick(bite,0.05)
    assert(bite.score==1 and #bite.body==4,"A bite must count exactly once")

    local miss=naga.new()
    miss.direction,miss.phase=direction,"playing"
    miss.body={start,start-delta}
    miss.apple=start+delta+(math.abs(delta)==1 and W or 1)
    naga.step(miss)
    assert(miss.score==0 and #miss.body==2,"A neighbouring lane is not a bite")
end

s=naga.new(true)
s.phase,s.apple="playing",W*H
for _,size in ipairs({{22,14},{26,20},{45,27},{90,60}}) do
    local frame=drawNaga(s,nil,size[1],size[2])
    local grid=frame.arcadeBox.courtGrid
    local bx,by=grid.x[0],grid.y[0]
    assert(bx>=2 and by>=2 and grid.x[W]<=frame.arcadeBox.width and grid.y[H]<=frame.arcadeBox.height)
    for i=1,W do assert(grid.x[i]>grid.x[i-1]) end
    for i=1,H do assert(grid.y[i]>grid.y[i-1]) end
    local anchor=grid.x[W]
    for _,index in ipairs({1,2,W-1,W,W+1,W*H-W+1,W*H-1,W*H}) do
        s.apple=index
        frame=drawNaga(s,frame,size[1],size[2])
        assert(frame.arcadeBox.courtGrid.x[W]==anchor and frame.arcadeBox.courtGrid.y[0]==by)
        assert(showsApple(frame,index),"A corner or edge apple disappeared from the fitted board")
    end
    local index=s.body[1]
    naga.tick(s,0.05)
    frame=drawNaga(s,frame,size[1],size[2])
    assert(s.body[1]==index and frame.arcadeBox.courtGrid.x[0]==bx)
end
s=naga.new()
naga.input(s,2)
local oldPosition=s.body[1]
naga.tick(s,10)
assert(s.body[1]-oldPosition<=1, "A lag spike cannot skip multiple cells")
assert(naga.swipe(1,0)==nil and naga.swipe(-3,0)==4 and naga.swipe(1,2)==3)

local w,h,x,y = 26,20,1,1
local rows, fgRows, bgRows = {},{},{}
local function clear() rows,fgRows,bgRows={},{},{} end
local paletteWrites, palette = 0, {}
local function getPalette(c)
    local rgb=palette[c] or {0.1,0.2,0.3}
    return rgb[1],rgb[2],rgb[3]
end
local function setPalette(c,r,g,b)
    if not g then
        local packed=r
        r,g,b=math.floor(packed/65536)%256/255, math.floor(packed/256)%256/255, packed%256/255
    end
    palette[c]={r,g,b}
    paletteWrites=paletteWrites+1
end
local screen = {
    getPaletteColor=getPalette, setPaletteColor=setPalette,
    getSize=function() return w,h end, isColor=function() return true end,
    setCursorBlink=function() end, setTextColor=function() end, setBackgroundColor=function() end,
    clear=clear, setCursorPos=function(a,b) x,y=a,b end,
    blit=function(t,f,b)
        assert(x==1 and y>=1 and y<=h and #t==w and #f==w and #b==w)
        rows[y],fgRows[y],bgRows[y]=t,f,b
    end,
}
term={current=function() return screen end}
pocket={}
peripheral={getType=function() return nil end}
local running, timers, serial = {}, {}, 0
os.startTimer=function() serial=serial+1; timers[serial]=true; return serial end
os.cancelTimer=function(id) timers[id]=nil end
local root=shell
shell={run=function(path,mode)
    assert(path=="/main.lua" and mode=="royale")
    running[#running+1]=mode
    assert(loadfile("main.lua"))(mode)
    return true
end}
local function position(label)
    for line=1,h do
        local col=(rows[line] or ""):find(label,1,true)
        if col then return col,line end
    end
end
local function tapLabel(label)
    local col,line=position(label)
    assert(col,"Missing "..label)
    coroutine.yield("mouse_click",1,col,line)
end
local function capture(name)
    if not arg or not arg[1] then return end
    local f=assert(io.open(arg[1].."/"..name..".txt","wb"))
    for i=1,h do f:write(rows[i],"\n",fgRows[i],"\n",bgRows[i],"\n") end
    f:close()
end
local events=coroutine.create(function()
    assert(select(2,position("CC-Royale")) < select(2,position("Minesweeper")))
    capture("menu")
    tapLabel("CC-Royale")
    assert(position("VS BOT") and #running==1)
    tapLabel("Menu")
    tapLabel("Minesweeper")
    tapLabel("Dig mode")
    coroutine.yield("mouse_click",1,2,3)
    assert(position("TNT flags 1/10"))
    tapLabel("Flag mode")
    coroutine.yield("mouse_click",1,14,10)
    for row=0,7 do
        for col=0,7 do
            if not position("Hit TNT") and not position("Field cleared!") then
                coroutine.yield("mouse_click",1,2+3*col,3+2*row)
            end
        end
    end
    local labelled=0
    for line=2,18 do
        for col=2,23,3 do
            if rows[line]:sub(col,col+2)=="TNT" then
                assert(fgRows[line]:sub(col,col+2)=="fff" and bgRows[line]:sub(col,col+2)=="000")
                labelled=labelled+1
            end
        end
    end
    assert(labelled==10, "All ten TNT blocks must carry the readable TNT band")
    capture("mines")
    tapLabel("Menu")
    for c in pairs(mines.palette) do assert(getPalette(c)==0.1) end
    local writesBeforeNaga=paletteWrites
    tapLabel("Naga Snake")
    assert(paletteWrites==writesBeforeNaga+6 and getPalette(colors.purple)~=0.1)
    coroutine.yield("mouse_click",1,13,10)
    coroutine.yield("mouse_drag",1,14,10)
    assert(position("Swipe/Arrows"), "Short touch jitter must not start a run")
    coroutine.yield("mouse_drag",1,16,10)
    coroutine.yield("mouse_up",1,16,10)
    assert(position("Apples 0"), "Swiping the court must steer immediately")
    capture("naga")
    local oldTimer=serial
    assert(timers[oldTimer] and position("Pause"))
    w,h=18,12
    coroutine.yield("term_resize")
    assert(position("Need 22x14") and not timers[oldTimer])
    coroutine.yield("timer",oldTimer)
    w,h=22,14
    coroutine.yield("term_resize")
    local resumedTimer=serial
    assert(resumedTimer~=oldTimer and timers[resumedTimer])
    coroutine.yield("timer",resumedTimer)
    tapLabel("Pause")
    assert(position("Paused") and not timers[serial])
    coroutine.yield("key",keys.q)
    assert(position("CC-ARCADE"))
    for c in pairs(naga.palette) do
        local r,g,b=getPalette(c)
        assert(r==0.1 and g==0.2 and b==0.3, "Restore the player palette on exit")
    end
    tapLabel("Minesweeper")
    assert(position("TNT flags 0/10"))
    coroutine.yield("terminate")
    tapLabel("Exit to shell")
end)
os.pullEventRaw=function()
    local ok,name,a,b,c=coroutine.resume(events)
    assert(ok,name); assert(name,"Program failed to exit"); return name,a,b,c
end
dofile("main.lua")
shell=root
local arcade=require("lib.arcade")
local broken={palette=naga.palette, new=function() return {} end,
    draw=function() error("test drawing failure") end}
assert(not pcall(arcade.run,screen,broken))
for c in pairs(naga.palette) do assert(getPalette(c)==0.1, "Restore palette after a failed draw") end
assert(not next(rows),"Shell was not cleared")
print("Arcade launch, return, touch, resizing, timers, Minesweeper and Naga passed")
