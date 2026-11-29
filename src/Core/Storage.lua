local Storage = {}
Storage.__index = Storage
function Storage.new(adapter)
    if adapter then
        assert(type(adapter.Read) == 'function' and type(adapter.Write) == 'function', 'Storage requires Read and Write methods')
        return adapter
    end
    local self = setmetatable({Memory = {}, Persistent = type(readfile) == 'function' and type(writefile) == 'function'}, Storage)
    return self
end
function Storage:Read(name)
    if self.Persistent then local ok, result = pcall(readfile, 'SweetUI/' .. name .. '.json'); if ok then return result end; return nil, tostring(result) end
    return self.Memory[name], 'No profile in this session'
end
function Storage:Write(name, data)
    if self.Persistent then
        if type(makefolder) == 'function' then pcall(makefolder, 'SweetUI') end
        local ok, err = pcall(writefile, 'SweetUI/' .. name .. '.json', data)
        if not ok then return false, tostring(err) end
        return true, 'Profile saved to disk'
    end
    self.Memory[name] = data
    return true, 'Profile saved in memory for this session'
end
function Storage.ValidName(name) return type(name) == 'string' and #name > 0 and #name <= 80 and name:match('^[%w_-]+$') ~= nil end
return Storage
