-- Pocket install profile: a pocket computer must receive every module its
-- runtime can load, must not download desktop-only tools, and must remove
-- desktop-only files that an older full install left behind. Arena
-- computers must still receive the complete file list.
colors={white=1,black=32768}
package.path="./?.lua;./?/init.lua;"..package.path

local function read(path)
    local handle=assert(io.open(path,"r"),"Missing file: "..path)
    local body=handle:read("*a")
    handle:close()
    return body
end

local installer=read("install.lua")
local listBody=assert(installer:match("local files%s*=%s*{(.-)\n}"),"file list")
local desktopBody=assert(installer:match("local DESKTOP_ONLY_FILES%s*=%s*{(.-)\n}"),"desktop list")

local all,allSet={},{}
for path in listBody:gmatch('"([^"]+)"') do all[#all+1]=path; allSet[path]=true end
local desktop={}
for path in desktopBody:gmatch('%["([^"]+)"%]') do
    assert(allSet[path],"Desktop-only path is not in the file list: "..path)
    desktop[path]=true
end

-- 1) Static closure of the pocket runtime never needs a desktop-only file.
-- main.lua picks src.pocket_render on a pocket, so src.render is skipped.
local visited={}
local function scan(path)
    if visited[path] then return end
    visited[path]=true
    assert(allSet[path],"Pocket runtime needs unmanaged file "..path)
    assert(not desktop[path],"Pocket runtime needs desktop-only file "..path)
    local body=read(path)
    if path=="main.lua" then
        body=body:gsub('or require%("src%.render"%)',"")
    end
    for _,name in body:gmatch([=[require%s*%(%s*(["'])(.-)%1%s*%)]=]) do
        scan((name:gsub("%.","/"))..".lua")
    end
end
for _,entry in ipairs({"startup.lua","main.lua","src/console.lua",
    "games/minesweeper.lua","games/naga.lua","games/tower.lua","games/flappy.lua"}) do scan(entry) end

-- 2) Run the installer against a fake filesystem.
local function runInstaller(isPocket,stored)
    local oldFs,oldHttp,oldTextutils,oldWrite,oldPrint,oldPocket=
        fs,http,textutils,write,print,pocket
    local downloads={}
    fs={
        exists=function(p)return stored[p]~=nil end,
        isDir=function()return false end,
        getDir=function(p)return p:match("^(.*)/[^/]+$") or "" end,
        makeDir=function()end,
        delete=function(p)stored[p]=nil end,
        open=function(p,mode)
            if mode=="r" then
                if stored[p]==nil then return nil end
                return {readAll=function()return stored[p]end,close=function()end}
            end
            local buffer=""
            return {
                write=function(v)buffer=buffer..tostring(v)end,
                close=function()stored[p]=buffer end,
            }
        end,
    }
    http={
        get=function(opts)
            local url=type(opts)=="table" and opts.url or opts
            local body
            if url:find("/commits/pocket-vs-bot",1,true) then
                body="FAKE_JSON"
            else
                local path=url:match("/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/(.+)$")
                downloads[#downloads+1]=path
                body="return '"..path.."'"
            end
            return {
                getResponseCode=function()return 200 end,
                readAll=function()return body end,
                close=function()end,
            }
        end,
    }
    textutils={unserializeJSON=function()
        return {sha="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}
    end}
    write=function()end
    print=function()end
    pocket=isPocket and {} or nil
    local ok,err=pcall(dofile,"install.lua")
    fs,http,textutils,write,print,pocket=
        oldFs,oldHttp,oldTextutils,oldWrite,oldPrint,oldPocket
    assert(ok,"installer failed: "..tostring(err))
    return downloads
end

-- Arena: full download.
do
    local stored={}
    local downloads=runInstaller(false,stored)
    assert(#downloads==#all,"arena must download every file")
    for _,path in ipairs(all) do assert(stored[path],"arena missing "..path) end
end

-- Pocket upgrading from an older full install: desktop-only files go away,
-- unrelated user files stay.
do
    local stored={["my_notes.txt"]="KEEP",["startup.lua"]="-- CC-MINECRAFT-ROYALE-MANAGED-STARTUP\n"}
    local managed={}
    for _,path in ipairs(all) do
        stored[path]=stored[path] or "OLD"
        managed[#managed+1]=path
    end
    stored[".cc_royale_managed"]=table.concat(managed,"\n").."\n"

    local downloads=runInstaller(true,stored)
    for _,path in ipairs(downloads) do
        assert(not desktop[path],"pocket downloaded desktop-only "..path)
    end
    for _,path in ipairs(all) do
        if desktop[path] then
            assert(stored[path]==nil,"pocket kept desktop-only "..path)
        else
            assert(stored[path]=="return '"..path.."'","pocket missing "..path)
        end
    end
    assert(stored["my_notes.txt"]=="KEEP","user file must survive")
    for path in stored[".cc_royale_managed"]:gmatch("[^\n]+") do
        assert(not desktop[path],"manifest still lists "..path)
    end
    assert(stored[".cc_royale_installing"]==nil,"marker must be removed")
end

-- Upgrade order: desktop-only files are freed before the first runtime write,
-- so a full pocket regains space first. A failed write still restores them.
do
    local stored={["startup.lua"]="-- CC-MINECRAFT-ROYALE-MANAGED-STARTUP\n"}
    local managed={}
    for _,path in ipairs(all) do
        stored[path]=stored[path] or "OLD"
        managed[#managed+1]=path
    end
    stored[".cc_royale_managed"]=table.concat(managed,"\n").."\n"
    local original={}
    for path,body in pairs(stored) do original[path]=body end

    local realDofile=dofile
    local leftover,failOn
    dofile=function(path)
        local open=fs.open
        fs.open=function(p,mode)
            if mode=="w" and allSet[p] and not desktop[p] then
                if leftover==nil then
                    leftover=false
                    for d in pairs(desktop) do
                        if stored[d] then leftover=d end
                    end
                end
                if p==failOn then failOn=nil; error("Out of space") end
            end
            return open(p,mode)
        end
        return realDofile(path)
    end
    local downloads=runInstaller(true,stored)
    assert(#downloads>0 and leftover==false,
        "desktop-only file still on disk at first write: "..tostring(leftover))

    for path,body in pairs(original) do stored[path]=body end
    for path in pairs(stored) do if original[path]==nil then stored[path]=nil end end
    failOn="src/game.lua"
    local ok=pcall(runInstaller,true,stored)
    dofile=realDofile
    assert(not ok,"a failed write must abort the update")
    for path,body in pairs(original) do
        assert(stored[path]==body,"rollback did not restore "..path)
    end
end

print("Pocket install profile tests passed")
