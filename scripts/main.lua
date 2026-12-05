-- 《暮色城堡：骑士挂机》单机 2D 挂机游戏入口
local Config = require "Game.Config"
local Assets = require "Game.Assets"
local World = require "Game.World"
local View = require "Game.View"
local Save = require "Game.Save"
local Audio = require "Game.Audio"

local CONTENT_W = 540
local MIN_H = 960

---@type NVGContextWrapper|nil
local vg
---@type World
local world
local logicalW, logicalH, dpr = 0, 0, 1
local scale = 1
local offX = 0
local lastPhysW, lastPhysH = 0, 0
local saveTimer = 0

local function RecalcLayout()
    local physW = graphics:GetWidth()
    local physH = graphics:GetHeight()
    lastPhysW, lastPhysH = physW, physH
    dpr = graphics:GetDPR()
    if dpr <= 0 then
        dpr = 1
    end
    logicalW = physW / dpr
    logicalH = physH / dpr
    scale = math.min(logicalW / CONTENT_W, logicalH / MIN_H)
    if scale <= 0 then
        scale = 1
    end
    local screenW = logicalW / scale
    local designH = logicalH / scale
    offX = (screenW - CONTENT_W) / 2
    View.SetLayout(CONTENT_W, designH, offX, screenW)
end

---@param px number
---@param py number
local function OnPointer(px, py)
    if world == nil then
        return
    end
    local x = px / dpr / scale - offX
    local y = py / dpr / scale
    clickCount_ = (clickCount_ or 0) + 1
    local hit = View.OnPointer(world, x, y)
    if clickCount_ <= 5 then
        print(string.format("[click] raw=%d,%d dpr=%.1f scale=%.2f design=%.0f,%.0f hit=%s",
            px, py, dpr, scale, x, y, tostring(hit)))
    end -- CLICK_DEBUG
end

function Start()
    graphics.windowTitle = Config.TITLE

    vg = nvgCreate(1)
    if vg == nil then
        print("[main] ERROR: nvgCreate failed")
        return
    end

    local fontPath = "Fonts/FusionPixel-12px-Prop-zh_hans.ttf"
    if nvgCreateFont(vg, "sans", fontPath) == -1 then
        print("[main] ERROR: font load failed " .. fontPath)
    end
    nvgCreateFont(vg, "sans", "Fonts/MiSans-Regular.ttf")

    Assets.Load(vg)
    Audio.Init()
    world = World.new()
    View.onStart = function()
        Audio.StartMusic()
        if pendingOffline_ ~= nil then
            View.offline = pendingOffline_
            pendingOffline_ = nil
        end
    end
    View.onCleared = function()
        world = World.new()
    end
    local data = Save.Read()
    if data ~= nil then
        local savedAt = tonumber(data.savedAt) or 0
        local ok, err = pcall(world.ApplySave, world, data)
        if ok then
            print("[Save] loaded floor=" .. tostring(world.floor) .. " gold=" .. tostring(world.gold))
            local elapsed = os.time() - savedAt
            if savedAt > 0 and elapsed >= Config.OFFLINE_MIN_SECONDS then
                elapsed = math.min(elapsed, Config.OFFLINE_MAX_HOURS * 3600)
                local g, so, kills = world:OfflineGain(elapsed)
                if g > 0 then
                    -- 先挂起，等玩家点掉标题页再弹出，避免和标题页互相挡住
                    pendingOffline_ = { gold = g, souls = so, seconds = elapsed, kills = kills }
                end
            end
        else
            print("[Save] apply failed: " .. tostring(err))
        end
    end
    RecalcLayout()

    SubscribeToEvent(vg, "NanoVGRender", "HandleRender")
    SubscribeToEvent("Update", "HandleUpdate")
    SubscribeToEvent("MouseButtonDown", "HandlePointerDown")
    SubscribeToEvent("TouchBegin", "HandlePointerDown")
    SubscribeToEvent("ScreenMode", "HandleScreenMode")
    SubscribeToEvent("KeyDown", "HandleKeyDown")

    print(string.format("[main] 暮色城堡 v%s started, screen %.0fx%.0f", View.VERSION, logicalW, logicalH))
end

function Stop()
    if world ~= nil then
        Save.Write(world)
    end
    if vg ~= nil then
        nvgDelete(vg)
        vg = nil
    end
end

---@param eventType string
---@param eventData UpdateEventData
function HandleUpdate(eventType, eventData)
    if world == nil then
        return
    end
    -- 窗口在首帧后被系统改尺寸时，引擎不一定补发 ScreenMode，这里兜底检测
    local pw = graphics:GetWidth()
    local ph = graphics:GetHeight()
    if pw ~= lastPhysW or ph ~= lastPhysH then
        RecalcLayout()
    end
    if View.title or View.paused or View.offline ~= nil then
        return
    end
    local dt = eventData["TimeStep"]:GetFloat()
    Audio.EnsureLoaded()
    world:Update(dt)
    saveTimer = saveTimer + dt
    if saveTimer >= Save.INTERVAL then
        saveTimer = 0
        Save.Write(world)
    end
end

---@param eventType string
---@param eventData NanoVGRenderEventData
function HandleRender(eventType, eventData)
    if vg == nil or world == nil then
        return
    end
    nvgBeginFrame(vg, logicalW, logicalH, dpr)
    nvgScale(vg, scale, scale)
    nvgTranslate(vg, offX, 0)
    local ok, err = pcall(View.Draw, vg, world)
    if not ok then
        drawErr_ = (drawErr_ or 0) + 1
        if drawErr_ <= 3 then
            print("[draw] failed: " .. tostring(err))
        end
    end
    nvgEndFrame(vg)

end

---@param eventType string
---@param eventData MouseButtonDownEventData|TouchBeginEventData
function HandlePointerDown(eventType, eventData)
    local x = eventData["X"]:GetInt()
    local y = eventData["Y"]:GetInt()
    OnPointer(x, y)
end

---@param eventType string
---@param eventData KeyDownEventData
function HandleKeyDown(eventType, eventData)
    if View.title then
        View.StartGame()
    end
end

---@param eventType string
---@param eventData ScreenModeEventData
function HandleScreenMode(eventType, eventData)
    RecalcLayout()
end
