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

local s = naga.new()
naga.input(s,4)
assert(s.phase=="ready" and not naga.delay(s))
s.apple = 30
naga.input(s,2)
naga.step(s)
assert(s.body[1]==30 and #s.body==4 and s.score==1)
for _, index in ipairs(s.body) do assert(index ~= s.apple) end
naga.input(s,1); naga.input(s,3); naga.input(s,4)
naga.step(s); assert(s.body[1]==22)
naga.step(s); assert(s.body[1]==21)
naga.input(s,"pause"); naga.step(s); assert(s.body[1]==21 and not naga.delay(s))
naga.input(s,"new")
s.body, s.direction, s.phase, s.apple = {1,2,10,9}, 3, "playing", 64
naga.step(s); assert(s.body[1]==9 and s.phase=="playing", "The moving tail must be safe")
s.body, s.direction = {1,2,10,9}, 2
naga.step(s); assert(s.phase=="lost", "Body collision")
naga.input(s,"new")
s.body, s.direction, s.phase = {1,2,3}, 4, "playing"
naga.step(s); assert(s.phase=="lost", "Wall collision")
s.body, s.direction, s.phase, s.apple = {}, 2, "playing", 64
for i=63,1,-1 do s.body[#s.body+1]=i end
naga.step(s); assert(s.phase=="won" and #s.body==64 and not s.apple)

local w,h,x,y = 26,20,1,1
local rows, fgRows, bgRows = {},{},{}
local function clear() rows,fgRows,bgRows={},{},{} end
local screen = {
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
    capture("mines")
    tapLabel("Menu")
    tapLabel("Naga Snake")
    capture("naga")
    tapLabel("Play")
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
assert(not next(rows),"Shell was not cleared")
print("Arcade launch, return, touch, resizing, timers, Minesweeper and Naga passed")
