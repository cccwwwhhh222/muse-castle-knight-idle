-- 纹理加载（NanoVG 图片句柄）
local Assets = {}

---@type table<string, { id: integer, w: integer, h: integer }>
Assets.img = {}
---@type string[]
Assets.missing = {}

local function LoadOne(vg, name, path)
    local id = nvgCreateImage(vg, path, NVG_IMAGE_NEAREST)
    if id == nil or id == -1 then
        Assets.missing[#Assets.missing + 1] = path
        return
    end
    local w, h = nvgImageSize(vg, id)
    Assets.img[name] = { id = id, w = w, h = h }
end

---@param vg NVGContextWrapper
---@param prefix string
---@param path string
---@param count integer
local function LoadSeries(vg, prefix, path, count)
    for i = 1, count do
        LoadOne(vg, string.format("%s_%02d", prefix, i), string.format("%s/%s_%02d.png", path, prefix, i))
    end
end

---@param vg NVGContextWrapper
function Assets.Load(vg)
    Assets.img = {}
    Assets.missing = {}

    LoadSeries(vg, "knight_sheet", "Textures/Units/knight_sheet", 12)
    LoadSeries(vg, "minion_sheet", "Textures/Units/minion_sheet", 12)
    LoadSeries(vg, "lord_sheet_a", "Textures/Units/lord_sheet_a", 8)
    LoadSeries(vg, "fx_sheet", "Textures/FX/fx_sheet", 4)
    LoadSeries(vg, "ui_panels", "Textures/UI/ui_panels", 2)
    LoadSeries(vg, "icons_a", "Textures/UI/icons_a", 8)
    LoadSeries(vg, "icons_b", "Textures/UI/icons_b", 12)

    LoadOne(vg, "bg_castle", "Textures/Backgrounds/bg_castle.jpg")
    LoadOne(vg, "bg_hall", "Textures/Backgrounds/bg_hall.jpg")
    LoadOne(vg, "bg_wall", "Textures/Backgrounds/bg_wall.jpg")
    LoadOne(vg, "bg_dungeon", "Textures/Backgrounds/bg_dungeon.jpg")

    if #Assets.missing > 0 then
        print("[Assets] missing " .. tostring(#Assets.missing) .. " textures, first: " .. Assets.missing[1])
    else
        print("[Assets] all textures loaded")
    end
end

---@param name string
---@return { id: integer, w: integer, h: integer }|nil
function Assets.Get(name)
    return Assets.img[name]
end

return Assets
