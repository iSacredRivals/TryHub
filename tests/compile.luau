-- Compile every shipped Lua/Luau file with the actual Luau compiler.
local fs,luau=require('@lune/fs'),require('@lune/luau')
local count=0
local function visit(directory)
    local entries=fs.readDir(directory)
    table.sort(entries)
    for _,name in ipairs(entries) do
        local path=directory..'/'..name
        if fs.isDir(path) then visit(path)
        elseif name:match('%.lua[u]?$') then
            local ok,result=pcall(luau.compile,fs.readFile(path))
            assert(ok,'Compilation failed for '..path..': '..tostring(result))
            count+=1
        end
    end
end
for _,directory in ipairs({'src','dist','examples','tests','preview'}) do visit(directory) end
print(string.format('PASS Luau compilation: %d files',count))
