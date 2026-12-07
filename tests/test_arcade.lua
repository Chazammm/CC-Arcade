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

local s = naga.new()
local W,H = s.W,s.H
assert(W==12 and H==15, "Default Pocket courtyard")
local start, length = s.body[1], #s.body
assert(length==3 and s.direction==2 and s.apple and s.apple~=start)
naga.input(s,4)
assert(s.phase=="playing" and #s.turns==0, "Reversing starts the run without turning back")
naga.input(s,"new")
assert(s.phase=="ready" and not naga.delay(s))
s.apple = start+1
naga.input(s,2)
assert(s.phase=="playing" and naga.delay(s)==0.25)
naga.step(s)
assert(s.body[1]==start+1 and #s.body==length+1 and s.score==1)
assert(naga.delay(s)<0.25, "Each apple speeds the Naga up")
for _, index in ipairs(s.body) do assert(index ~= s.apple) end
naga.input(s,1); naga.input(s,3); naga.input(s,4)
assert(#s.turns==2, "Queue at most two turns and ignore a reversal")
naga.step(s); assert(s.body[1]==start+1-W)
naga.step(s); assert(s.body[1]==start-W)
naga.input(s,"pause"); naga.step(s); assert(s.body[1]==start-W and not naga.delay(s))
naga.input(s,"pause"); assert(s.phase=="playing")
naga.input(s,"new")
s.body, s.direction, s.phase, s.apple = {1,2,W+2,W+1}, 3, "playing", W*H
naga.step(s); assert(s.body[1]==W+1 and s.phase=="playing", "The moving tail must be safe")
s.body, s.direction = {1,2,W+2,W+1}, 2
s.best = 0; s.score = 4
naga.step(s); assert(s.phase=="lost" and s.best==4 and s.newBest, "Body collision records the best run")
naga.input(s,3); assert(s.phase=="lost", "Arrows wait for Retry after a loss")
naga.input(s,"pause"); assert(s.phase=="ready" and s.score==0 and s.best==4, "Space restarts")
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
local redInk={e=true, ["2"]=true, ["1"]=true}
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

-- Every half cell is one glyph: sprites must keep two inks per glyph so the
-- Pocket shows them exactly. Check the displayed pixels of each cell.
local function cellInks(frame,state,index)
    local x,y=(index-1)%state.W,math.floor((index-1)/state.W)
    local left=1+math.floor((frame.width-2*state.W)/2)
    local px,py=(left+2*x-1)*2+1,(y+1)*3+1
    local out={}
    for dy=0,2 do
        local row={}
        for dx=0,3 do row[#row+1]=displayed(frame,px+dx,py+dy) end
        out[#out+1]=table.concat(row)
    end
    return table.concat(out,"/")
end
for _,size in ipairs({{22,14},{26,20},{45,27},{51,19}}) do
    local state=naga.new(true)
    local frame=drawNaga(state,nil,size[1],size[2])
    assert(state.W==math.floor((size[1]-2)/2) and state.W*2+2<=size[1])
    assert(state.H+2+1+(size[2]>=16 and 2 or 1)==size[2], "Courtyard fills the space between the bars")
    for d=1,4 do
        state.phase,state.direction="playing",d
        local mid=math.floor(state.H/2)*state.W+math.floor(state.W/2)+1
        local step=({-state.W,1,state.W,-1})[d]
        state.body={mid,mid-step,mid-2*step,mid-3*step}
        state.apple=1
        frame=drawNaga(state,frame,size[1],size[2])
        assert(cellInks(frame,state,1):find("e"),"Apple visible in the corner")
        local head=cellInks(frame,state,mid)
        assert(head:find("9") and (d%2==1 or head:find("0")),"Head shows red eyes and fangs")
        for i=2,4 do
            local cell=cellInks(frame,state,state.body[i])
            assert(cell:find("3") and not cell:find("e"),"Scaled segment")
        end
    end
end
-- The art itself: every glyph of every sprite holds at most two colours.
local src=assert(io.open("games/naga.lua")):read("*a")
for rows in src:gmatch('{(%"[^}]-)}') do
    local list={}
    for r in rows:gmatch('"([0-9a-fg]+)"') do list[#list+1]=r end
    if #list==3 and #list[1]==4 then
        for half=0,1 do
            local inks={}
            for _,r in ipairs(list) do
                for c=1,2 do inks[r:sub(half*2+c,half*2+c)]=true end
            end
            local n=0 for _ in pairs(inks) do n=n+1 end
            assert(n<=2,"Sprite glyph with more than two inks: "..rows)
        end
    end
end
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
    local nagaInks=0
    for _ in pairs(naga.palette) do nagaInks=nagaInks+1 end
    assert(paletteWrites==writesBeforeNaga+nagaInks and getPalette(colors.purple)~=0.1)
    coroutine.yield("mouse_click",1,13,10)
    coroutine.yield("mouse_drag",1,14,10)
    assert(position("Swipe or tap arrows"), "Short touch jitter must not start a run")
    coroutine.yield("mouse_drag",1,16,10)
    coroutine.yield("mouse_up",1,16,10)
    assert(position("Apples 0") and not position("Swipe or tap") and position("Pause"),
        "Swiping the court must start the run immediately")
    capture("naga")
    local oldTimer=serial
    assert(timers[oldTimer] and position("Pause"))
    w,h=18,12
    coroutine.yield("term_resize")
    assert(position("Need 22x14") and not timers[oldTimer])
    coroutine.yield("timer",oldTimer)
    w,h=22,14
    coroutine.yield("term_resize")
    assert(position("Swipe or tap arrows"), "A smaller courtyard starts a fresh round")
    tapLabel("Play")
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
