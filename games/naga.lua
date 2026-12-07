local arcade = require("lib.arcade")
local game = {width=40, height=32}

-- These inks distinguish the Naga and fruit at Pocket resolution.
-- The launcher restores the player's palette on exit.
game.palette = {
    [colors.purple] = 0x30472e,    -- shadow between the blocks
    [colors.magenta] = 0x52753a,   -- mossy scales
    [colors.cyan] = 0xbfce75,      -- olive highlights
    [colors.pink] = 0x688071,      -- weathered spots
    [colors.orange] = 0xc53546,    -- red iris
    [colors.red] = 0xef5047,       -- fruit in the overview
}
local fallbackInk = {
    [colors.purple]=colors.brown, [colors.magenta]=colors.green,
    [colors.cyan]=colors.lime, [colors.pink]=colors.lightGray, [colors.orange]=colors.red,
}

local W, H = game.width, game.height
local dx, dy = {0, 1, 0, -1}, {-1, 0, 1, 0}

local function coords(index)
    return (index - 1) % W, math.floor((index - 1) / W)
end

local function plantApple(s)
    local occupied,free={},{}
    for _,part in ipairs(s.body) do occupied[part]=true end
    for i=1,W*H do
        if not occupied[i] then free[#free+1]=i end
    end
    if #free==0 then s.phase,s.apple="won",nil
    else s.apple=free[math.random(#free)] end
end

local function reset(s)
    local middle = math.floor(H / 2) * W + math.floor(W / 2)
    s.body, s.direction, s.turns = {middle, middle-1, middle-2, middle-3, middle-4}, 2, {}
    s.score, s.phase = 0, "ready"
    s.travel, s.destination = 0, nil
    plantApple(s)
    return s
end

function game.new(customPalette)
    return reset({customPalette=customPalette})
end
game.keys = { [keys.up]=1, [keys.right]=2, [keys.down]=3, [keys.left]=4, [keys.space]="pause" }

function game.input(s, action)
    if action == "new" then reset(s)
    elseif action == "pause" then
        if s.phase == "playing" then s.phase = "paused"
        elseif s.phase == "paused" or s.phase == "ready" then s.phase = "playing" end
    elseif type(action) == "number" and (s.phase == "ready" or s.phase == "playing") then
        local last = s.turns[#s.turns] or s.direction
        if math.abs(action - last) == 2 then return nil, false end
        if action ~= last and #s.turns < 2 then s.turns[#s.turns + 1] = action end
        local starting = s.phase == "ready"
        s.phase = "playing"
        return nil, starting
    end
end

function game.swipe(dxCells, dyCells)
    -- Terminal characters are taller than they are wide.
    local x, y = dxCells*2, dyCells*3
    if math.max(math.abs(x), math.abs(y)) < 3 then return end
    if math.abs(x) > math.abs(y) then return x > 0 and 2 or 4 end
    return y > 0 and 3 or 1
end

function game.delay(s)
    if s.phase == "playing" then return 0.05 end
end

-- Keep the committed body and fruit in place while the head approaches.
-- Growth, scoring and the next spawn happen together on arrival.
local function beginMove(s)
    s.direction = table.remove(s.turns, 1) or s.direction
    local x, y = coords(s.body[1])
    x, y = x + dx[s.direction], y + dy[s.direction]
    if x < 0 or y < 0 or x >= W or y >= H then s.phase = "lost"; return end
    local destination = 1 + x + y*W
    local solid = destination == s.apple and #s.body or #s.body-1
    for i = 1, solid do
        if s.body[i] == destination then s.phase = "lost"; return end
    end
    s.destination = destination
end

local function arrive(s)
    local destination = s.destination
    local grow = destination == s.apple
    if not grow then table.remove(s.body) end
    table.insert(s.body, 1, destination)
    s.destination = nil
    if grow then
        s.score = s.score+1
        plantApple(s)
    end
end

function game.step(s)
    if s.phase ~= "playing" then return end
    if not s.destination then beginMove(s) end
    if s.destination then arrive(s) end
    s.travel = 0
end

function game.tick(s, elapsed)
    if s.phase ~= "playing" then return false end
    if not s.destination then beginMove(s) end
    if not s.destination then return true end
    local duration = math.max(0.15, 0.26-s.score*0.005)
    s.travel = s.travel + math.min(elapsed, 0.15)/duration
    if s.travel >= 1 then
        arrive(s)
        s.travel = s.travel-1
    end
    return true
end

-- Directional art is sampled inside a cell on displays with room for it.
local function bake(rows, sideRows)
    local art = {size=#rows}
    for direction = 1,4 do
        local sideView = sideRows and (direction==2 or direction==4)
        local pixels = sideView and sideRows or rows
        local pattern = {}
        for y, row in ipairs(pixels) do
            for x=1,#row do
                local u,v=x-1,y-1
                if sideView then
                    if direction==4 then u=#rows-1-u end
                elseif direction==1 then u,v=#rows-1-u,#rows-1-v
                elseif direction==2 then u,v=v,#rows-1-u
                elseif direction==4 then u,v=#rows-1-v,u end
                local digit=tonumber(row:sub(x,x),16)
                if digit then pattern[v*#rows+u+1]=2^digit end
            end
        end
        art[direction]=pattern
    end
    return art
end

-- Original Pocket interpretation of the Twilight Forest 1.21.1 textures.
-- The front shows both eyes and the two long outer fangs. In profile the
-- eye stays above the jaw even when reversing the direction of the sprite.
local headArt = bake({
    " a2222222a ",
    "a292229229a",
    "a229669222a",
    "22aa222aa22",
    "20811211802",
    "20811211802",
    "a22fffff22a",
    "a00f00ff00a",
    "a00fffff00a",
    "aaf0ff0ffaa",
    " aa22222aa ",
}, {
    "  aa2222aa ",
    " a22992922a",
    "a229222662a",
    "a292222a222",
    "a2292288112",
    "aa222288112",
    "aa2222aa112",
    "a2aa2fffffa",
    " aa200f0f00",
    "  aa00fff00",
    "   aa222a0 ",
})
local plateArt = bake({
    " a222 ",
    "a9922a",
    "22966a",
    "22262a",
    "a222aa",
    " aaaa ",
})
local jointArt = bake({" a ","a2a"," a "})
local endArt = bake({"a22a","2992","a22a"," aaa"})
local appleArt = bake({"   c55", "   c55", " eeeee", "e00eee", "eeeeee", " ee e "})

local function ink(s, colour)
    if not s.customPalette then return fallbackInk[colour] or colour end
    return colour
end

-- Map both axes with the same scale. The smallest supported Pocket still
-- has at least one subpixel per cell and a separate border on every side.
local function layout(box)
    local scale = math.min((box.width-2)/W, (box.height-2)/H)
    local function edges(count, extent)
        local line = {}
        local origin = 1 + math.floor((extent-math.floor(count*scale+0.5))/2)
        for i=0,count do line[i] = origin+math.floor(i*scale+0.5) end
        return line
    end
    return {x=edges(W,box.width), y=edges(H,box.height)}
end

local function fill(box, x, y, w, h, colour)
    for py=y,y+h-1 do
        local line=box.canvas[py]
        for px=x,x+w-1 do line[px]=colour end
    end
end

local function bounds(grid, index)
    local x,y=coords(index)
    return grid.x[x],grid.y[y],grid.x[x+1]-grid.x[x],grid.y[y+1]-grid.y[y]
end

local function interpolate(a, b, travel)
    local amount = math.floor(math.abs(b-a)*travel)
    return b>=a and a+amount or a-amount
end

local function drawPart(s, box, grid, index, nextIndex, kind, facing)
    local x,y,w,h=bounds(grid,index)
    if nextIndex and nextIndex~=index and math.min(w,h)>=3 then
        local tx,ty,tw,th=bounds(grid,nextIndex)
        local right=interpolate(x+w,tx+tw,s.travel)
        local bottom=interpolate(y+h,ty+th,s.travel)
        x,y=interpolate(x,tx,s.travel),interpolate(y,ty,s.travel)
        w,h=right-x,bottom-y
    end
    local size = math.min(w,h)
    if size < 4 then
        local colour
        if kind==appleArt then colour=colors.red
        elseif kind==headArt then colour=ink(s,colors.cyan)
        else colour=ink(s,colors.magenta) end
        if size<3 and kind~=headArt and kind~=appleArt then
            -- One shade per native glyph keeps even a one-pixel scale visible
            -- against the floor when its neighbour uses the other shade.
            for py=y,y+h-1 do
                for px=x,x+w-1 do
                    local stripe=math.floor((px-1)/2)+math.floor((py-1)/3)
                    box.canvas[py][px]=stripe%2==0 and colors.green or colour
                end
            end
        else
            fill(box,x,y,w,h,colour)
        end
        if size>=3 then
            if kind==appleArt then box.canvas[y][x+w-1]=colors.lime
            elseif kind==headArt then
                box.canvas[y+1+dy[facing]][x+1+dx[facing]]=colors.white
            else box.canvas[y][x]=ink(s,colors.cyan) end
        end
        return x,y,w,h
    end
    local pattern=kind[facing]
    for py=0,h-1 do
        local row=math.floor((py+0.5)*kind.size/h)*kind.size
        for px=0,w-1 do
            local colour=pattern[row+math.floor((px+0.5)*kind.size/w)+1]
            if colour then box.canvas[y+py][x+px]=ink(s,colour) end
        end
    end
end

-- On the Pocket an apple can be a single subpixel. A terminal character
-- has just two inks. Keep the red silhouette exact even beside other colours.
local function protectFruit(box, x, y, w, h, headInk)
    for top=1+3*math.floor((y-1)/3),y+h-1,3 do
        for left=1+2*math.floor((x-1)/2),x+w-1,2 do
            local counts, best, most={},colors.black,0
            for py=top,top+2 do
                for px=left,left+1 do
                    local colour=box.canvas[py][px]
                    if colour~=colors.red then
                        counts[colour]=(counts[colour] or 0)+1
                        if counts[colour]>most then best,most=colour,counts[colour] end
                    end
                end
            end
            -- When the two markers share one character, keep both visible.
            if counts[headInk] then best=headInk end
            for py=top,top+2 do
                for px=left,left+1 do
                    if box.canvas[py][px]~=colors.red then box.canvas[py][px]=best end
                end
            end
        end
    end
end

local function paintWorld(s, box)
    local grid = box.courtGrid
    if not grid then grid=layout(box); box.courtGrid=grid end
    fill(box,1,1,box.width,box.height,colors.black)
    local x,y=grid.x[0]-1,grid.y[0]-1
    local w,h=grid.x[W]-x+1,grid.y[H]-y+1
    fill(box,x,y,w,1,colors.gray)
    fill(box,x,y+h-1,w,1,colors.gray)
    fill(box,x,y,1,h,colors.gray)
    fill(box,x+w-1,y,1,h,colors.gray)
    for i=#s.body,2,-1 do
        local index,front=s.body[i],s.body[i-1]
        local delta=front-index
        local facing=delta==-W and 1 or delta==W and 3 or delta==-1 and 4 or 2
        local art=i==#s.body and endArt or i%2==1 and plateArt or jointArt
        drawPart(s,box,grid,index,s.destination and front,art,facing)
    end
    -- The tail stays occupied throughout a growing move.
    if s.destination and s.destination==s.apple then
        drawPart(s,box,grid,s.body[#s.body],nil,endArt,s.direction)
    end
    local hx,hy,hw,hh=drawPart(s,box,grid,s.body[1],s.destination,headArt,s.direction)
    if hx and math.min(hw,hh)<3 then
        -- A single terminal glyph may contain the head, neck and floor.
        -- Share one highlight between adjoining scales to retain the outline.
        local bodyInk,headInk=ink(s,colors.magenta),ink(s,colors.cyan)
        for py=1+3*math.floor((hy-1)/3),3*math.ceil((hy+hh-1)/3) do
            for px=1+2*math.floor((hx-1)/2),2*math.ceil((hx+hw-1)/2) do
                local adjacent=box.canvas[py][px]
                if adjacent==bodyInk or adjacent==colors.green then box.canvas[py][px]=headInk end
            end
        end
    end
    if s.apple then
        drawPart(s,box,grid,s.apple,nil,appleArt,3)
        local ax,ay,aw,ah=bounds(grid,s.apple)
        if math.min(aw,ah)<3 then
            -- Subtle ticks on the outer wall help locate a one-pixel fruit.
            local marker=ink(s,colors.pink)
            box.canvas[y][ax]=marker
            box.canvas[ay][x]=marker
            protectFruit(box,ax,ay,aw,ah,ink(s,colors.cyan))
        end
    end
    box:render()
end

local status = {ready="Swipe/Arrows", paused="Paused", lost="Lost", won="Won!"}
local buttons = {{4,"<"}, {1,"^"}, {3,"v"}, {2,">"}}
local portrait = {"292292","229922","112211","22ff22","00ff00","a0aa0a"}
local fallbackPortrait = {"cd55dc","dd5ddd","ee55ee","ddffdd","00ff00","d0dd0d"}

function game.draw(s, f)
    local tall = f.height>=18
    local header = tall and 2 or 1
    local controls = f.height>=16 and 2 or 1
    local rows = f.height-header-controls
    local box = arcade.canvas(f,header+1,rows)
    paintWorld(s,box)
    arcade.zone(f,1,header+1,f.width,rows,"swipe")
    arcade.button(f,1,1,4,header,"back","Menu",colors.gray)
    local over=s.phase=="lost" or s.phase=="won"
    local label=over and "Retry" or s.phase=="playing" and "Pause" or "Play"
    local info=status[s.phase] or ("Apples "..s.score)
    if over then info=info.." "..s.score end
    local hasPortrait=tall and f.width>=25
    if hasPortrait then arcade.tile(f,5,1,3,2,s.customPalette and portrait or fallbackPortrait) end
    arcade.text(f,hasPortrait and 9 or 6,1,info,s.phase=="playing" and colors.lime or colors.yellow)
    arcade.button(f,f.width-4,1,5,header,over and "new" or "pause",label,colors.blue)
    for i,button in ipairs(buttons) do
        local left=math.floor((i-1)*f.width/4)+1
        arcade.button(f,left,f.height-controls+1,math.floor(i*f.width/4)-left+1,controls,
            button[1],button[2],i%2==0 and colors.green or colors.gray)
    end
end

return game
