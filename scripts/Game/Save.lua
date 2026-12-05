-- 本地存档（引擎 File + cjson，自动按项目/用户隔离）
local Save = {}

Save.PATH = "save.json"
Save.INTERVAL = 12

---@param world World
---@return boolean
function Save.Write(world)
    local file = File(Save.PATH, FILE_WRITE)
    if file == nil or not file:IsOpen() then
        print("[Save] open for write failed")
        return false
    end
    local ok, encoded = pcall(cjson.encode, world:ToSave())
    if ok then
        file:WriteString(encoded)
    else
        print("[Save] encode failed")
    end
    file:Close()
    if ok and not Save.reported then
        Save.reported = true
        print("[Save] write ok, path=" .. Save.PATH)
    end
    return ok
end

---@return table|nil
function Save.Read()
    if not fileSystem:FileExists(Save.PATH) then
        return nil
    end
    local file = File(Save.PATH, FILE_READ)
    if file == nil or not file:IsOpen() then
        return nil
    end
    local text = file:ReadString()
    file:Close()
    local ok, data = pcall(cjson.decode, text)
    if ok and type(data) == "table" then
        return data
    end
    print("[Save] decode failed")
    return nil
end

--- 删除本地存档
function Save.Clear()
    if fileSystem:FileExists(Save.PATH) then
        fileSystem:Delete(Save.PATH)
        print("[Save] cleared")
    end
end

return Save
