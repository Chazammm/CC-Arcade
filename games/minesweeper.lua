local arcade = require("lib.arcade")
local game = {rightClick=true, palette={
    [colors.magenta]=0xf36b4c, [colors.pink]=0x9b2829,
}}
local SIDE, MINES = 8, 10
local grass = {"55555d","5dd55d","cc1ccc","cc1ccc","c1cc1c","cccccc"}
local stone = {"888888","888888","888888","888888","888887","777777"}
local flag = {"55ee5d","55eee5","d70ecc","c70ccc","c70c1c","c777cc"}
-- Pixel columns in the upper cap suggest the bundled sticks and dark fuse.
-- The cream paper and bottom crimp sit on the side face of the block.
local tnt = {"2e67e6","ee6ee6","000008","fffff8","000008","e6e2e6"}
local numberColors = {colors.blue, colors.green, colors.red, colors.purple,
    colors.brown, colors.cyan, colors.black, colors.gray}

local function reset(s)
    s.open, s.flags, s.count, s.flagsUsed = {}, {}, 0, 0
    s.mines, s.numbers, s.result, s.flagMode = nil, nil, nil, false
    return s
end

function game.new(customPalette) return reset({customPalette=customPalette}) end

local function neighbours(index, visit)
    local x, y = (index - 1) % SIDE, math.floor((index - 1) / SIDE)
    for row = math.max(0, y - 1), math.min(SIDE - 1, y + 1) do
        for col = math.max(0, x - 1), math.min(SIDE - 1, x + 1) do
            local other = row * SIDE + col + 1
            if other ~= index then visit(other) end
        end
    end
end

local function placeMines(s, first)
    local safe = {[first]=true}
    neighbours(first, function(i) safe[i] = true end)
    local pool = {}
    s.mines, s.numbers = {}, {}
    for i = 1, SIDE * SIDE do
        if not safe[i] then pool[#pool + 1] = i end
        s.numbers[i] = 0
    end
    for i = 1, MINES do
        local pick = math.random(i, #pool)
        pool[i], pool[pick] = pool[pick], pool[i]
        s.mines[pool[i]] = true
        neighbours(pool[i], function(n) s.numbers[n] = s.numbers[n] + 1 end)
    end
end

-- Reveal all the seeds in one flood. A chord with misplaced flags can
-- expose TNT, just like digging the mined cell directly.
local function reveal(s, seeds)
    local queue = {}
    local function enqueue(i)
        if not s.flags[i] and not s.open[i] then
            if s.mines[i] then s.result = "Hit TNT"; return end
            s.open[i] = true
            queue[#queue+1] = i
        end
    end
    for _, i in ipairs(seeds) do enqueue(i) end
    local at = 1
    while at <= #queue do
        local index = queue[at]
        at, s.count = at+1, s.count+1
        if s.numbers[index] == 0 then neighbours(index, enqueue) end
    end
    if not s.result and s.count == SIDE*SIDE-MINES then s.result = "Field cleared!" end
end

function game.input(s, action, right)
    if action == "new" then
        reset(s)
    elseif action == "mode" and not s.result then
        s.flagMode = not s.flagMode
    elseif type(action) == "number" and not s.result then
        if s.open[action] then
            local number = s.numbers[action]
            if right or s.flagMode or number == 0 then return nil, false end
            local marked, hidden = 0, {}
            neighbours(action, function(i)
                if s.flags[i] then marked = marked+1
                elseif not s.open[i] then hidden[#hidden+1] = i end
            end)
            if marked ~= number or #hidden == 0 then return nil, false end
            reveal(s, hidden)
        elseif right or s.flagMode then
            if s.flags[action] then
                s.flags[action], s.flagsUsed = nil, s.flagsUsed-1
            elseif s.flagsUsed < MINES then
                s.flags[action], s.flagsUsed = true, s.flagsUsed+1
            end
        elseif not s.flags[action] then
            if not s.mines then placeMines(s, action) end
            reveal(s, {action})
        end
    end
end

-- Centre the paper band on a native character row. The terminal row
-- between two labels is shared by the red base above and the cap below.
local function boardLayout(f)
    local columns=math.min(6,math.floor(f.width/SIDE))
    local rows=math.min(4,math.floor((f.height-4)/SIDE))
    local spare=f.height-3-rows*SIDE
    return {cw=columns,ch=rows,x=1+math.floor((f.width-columns*SIDE)/2),
        y=2+math.floor((spare-1)/2)}
end

local tiles={}
local function stamp(box,x,y,w,h,art,customPalette)
    local key=w.."/"..h..(customPalette and "/custom" or "")
    tiles[art]=tiles[art] or {}
    local pixels=tiles[art][key]
    if not pixels then
        pixels={}
        for py=0,h-1 do
            local row=art[1+math.floor((py+0.5)*6/h)]
            pixels[py]={}
            for px=0,w-1 do
                local col=1+math.floor((px+0.5)*6/w)
                local colour=2^tonumber(row:sub(col,col),16)
                if art==tnt and not customPalette then
                    if colour==colors.magenta then colour=colors.red
                    elseif colour==colors.pink then colour=colors.brown end
                end
                pixels[py][px]=colour
            end
        end
        tiles[art][key]=pixels
    end
    for py=0,h-1 do
        local dest=box.canvas[y+py]
        for px=0,w-1 do dest[x+px]=pixels[py][px] end
    end
end

-- Each spacer glyph crosses a tile boundary. Reserve one ink for the base
-- of the upper tile and one for the top of the lower one, so adjacent dirt
-- or stone cannot erase a TNT block's lower red lip during encoding.
local function capStrip(box,px,py,width,top,bottom,custom)
    local dark=custom and colors.pink or colors.brown
    local light=custom and colors.magenta or colors.red
    for x=px,px+width-1,2 do
        local col=math.floor((x-px)/2)
        local base=box.canvas[py][x]
        local cap=box.canvas[py+2][x]
        if top then base=col%3==2 and dark or colors.red end
        if bottom then
            if col%3==0 then cap=light
            elseif col%3==1 then cap=dark
            else cap=colors.red end
        end
        for offset=0,1 do
            box.canvas[py][x+offset]=base
            box.canvas[py+1][x+offset]=cap
            box.canvas[py+2][x+offset]=cap
        end
        if bottom and col%3==1 then
            -- A recessed fuse interrupts the top ribs; its tip also makes
            -- the cap distinct where two blocks touch vertically.
            local fuse=top and dark or colors.gray
            box.canvas[py][x],box.canvas[py][x+1]=fuse,fuse
            box.canvas[py+1][x],box.canvas[py+1][x+1]=colors.red,fuse
            box.canvas[py+2][x],box.canvas[py+2][x+1]=colors.red,colors.red
        end
    end
end

local function label(f,x,y,text,fg,bg)
    local row=f.blitRows[y]
    local first,last=x-1,x+#text
    row[1]=row[1]:sub(1,first)..text..row[1]:sub(last)
    row[2]=row[2]:sub(1,first)..string.rep(colors.toBlit(fg),#text)..row[2]:sub(last)
    row[3]=row[3]:sub(1,first)..string.rep(colors.toBlit(bg),#text)..row[3]:sub(last)
end

function game.draw(s, frame)
    arcade.button(frame,1,1,5,1,"back","Menu",colors.gray)
    arcade.text(frame,7,1,s.result or ("TNT flags "..s.flagsUsed.."/"..MINES),colors.yellow)
    local grid=boardLayout(frame)
    local box=arcade.canvas(frame,2,frame.height-3)
    -- The canvas outlives a round. TNT caps also paint the pixel rows above
    -- and below the field, which no tile stamp overwrites on a new field.
    box:clear(colors.black)
    local pixelWidth,pixelHeight=grid.cw*2,grid.ch*3
    local labels={}
    for index=1,SIDE*SIDE do
        local x=grid.x+(index-1)%SIDE*grid.cw
        local y=grid.y+math.floor((index-1)/SIDE)*grid.ch
        local px=(x-1)*2+1
        local py=(y-2)*3+1+(grid.ch>=2 and 1 or 0)
        local art=grass
        if s.result and s.mines[index] then art=tnt
        elseif s.flags[index] then art=flag
        elseif s.open[index] then art=stone end
        stamp(box,px,py,pixelWidth,pixelHeight,art,s.customPalette)
        if art==tnt and grid.ch>=2 and grid.cw>=3 then
            local middle=y+math.floor(grid.ch/2)
            labels[#labels+1]={x+math.floor((grid.cw-3)/2),middle,"TNT",colors.black,colors.white}
        elseif art==tnt and grid.ch==1 then
            -- All three horizontal bands share a character on compact screens.
            for col=px,px+pixelWidth-1 do
                box.canvas[py][col]=colors.red
                box.canvas[py+1][col]=colors.white
                box.canvas[py+2][col]=colors.red
            end
        elseif s.open[index] and s.numbers[index]>0 then
            local n=s.numbers[index]
            labels[#labels+1]={x+math.floor(grid.cw/2),y+math.floor(grid.ch/2),
                tostring(n),numberColors[n],colors.lightGray}
        end
        arcade.zone(frame,x,y,grid.cw,grid.ch,index)
    end
    if s.result and grid.ch>=2 then
        for seam=0,SIDE do
            for col=1,SIDE do
                local above=seam>0 and s.mines[(seam-1)*SIDE+col]
                local below=seam<SIDE and s.mines[seam*SIDE+col]
                if above or below then
                    local px=(grid.x-1)*2+1+(col-1)*pixelWidth
                    local py=(grid.y-2)*3+1+seam*pixelHeight
                    capStrip(box,px,py,pixelWidth,above,below,s.customPalette)
                end
            end
        end
    end
    box:render()
    for _,l in ipairs(labels) do label(frame,l[1],l[2],l[3],l[4],l[5]) end
    local mid=math.floor(frame.width/2)
    arcade.button(frame,1,frame.height-1,mid,2,"mode",s.flagMode and "Flag mode" or "Dig mode",
        s.flagMode and colors.red or colors.green)
    arcade.button(frame,mid+1,frame.height-1,frame.width-mid,2,"new","New field",colors.blue)
end

return game
