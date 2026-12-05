-- 渲染与界面
local Config = require "Game.Config"
local Assets = require "Game.Assets"
local Audio = require "Game.Audio"
local Save = require "Game.Save"
local Ads = require "Game.Ads"

local View = {}

local C = Config

View.VERSION = "1.2.1"
View.designW = 540
View.designH = 960
View.offX = 0
View.screenW = 540
View.panelOpen = false
View.panelTab = "attr"
View.title = true
View.paused = false
---@type number
View.safeTop = 52 -- 顶部安全区（设计像素），给刘海/水滴屏留位
View.offline = nil
View.rebirthArmT = 0
View.clearArmT = 0
View.toast = ""
View.toastT = 0

---@class Button
---@field id string
---@field x number
---@field y number
---@field w number
---@field h number
---@type Button[]
View.buttons = {}

--------------------------------------------------------------------------- helpers

local function ToColor(c)
    return nvgRGBA(c[1], c[2], c[3], c[4] or 255)
end

---@param vg NVGContextWrapper
---@param x number
---@param y number
---@param s string
---@param size number
---@param color integer[]
---@param align integer|nil
local function Text(vg, x, y, s, size, color, align)
    nvgFontFace(vg, "sans")
    nvgFontSize(vg, size)
    nvgTextAlign(vg, align or (NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE))
    nvgFillColor(vg, ToColor(color))
    nvgText(vg, x, y, s)
end

---@param vg NVGContextWrapper
---@param x number
---@param y number
---@param w number
---@param h number
---@param rgb integer[]
---@param alpha integer|nil
local function Rect(vg, x, y, w, h, rgb, alpha)
    nvgBeginPath(vg)
    nvgRect(vg, x, y, w, h)
    nvgFillColor(vg, nvgRGBA(rgb[1], rgb[2], rgb[3], alpha or 255))
    nvgFill(vg)
end

---@param vg NVGContextWrapper
---@param x number
---@param y number
---@param w number
---@param h number
---@param rgb integer[]
---@param alpha integer|nil
local function Frame(vg, x, y, w, h, rgb, alpha)
    nvgBeginPath(vg)
    nvgRect(vg, x + 0.5, y + 0.5, w - 1, h - 1)
    nvgStrokeWidth(vg, 2)
    nvgStrokeColor(vg, nvgRGBA(rgb[1], rgb[2], rgb[3], alpha or 255))
    nvgStroke(vg)
end

---@param vg NVGContextWrapper
---@param name string
---@param x number
---@param y number
---@param w number
---@param h number
---@param alpha number|nil
---@param tint integer[]|nil
local function Image(vg, name, x, y, w, h, alpha, tint)
    local a = Assets.Get(name)
    if a == nil then
        return
    end
    local paint
    if tint ~= nil then
        paint = nvgImagePatternTinted(vg, x, y, w, h, 0, a.id, ToColor(tint))
    else
        paint = nvgImagePattern(vg, x, y, w, h, 0, a.id, alpha or 1)
    end
    nvgBeginPath(vg)
    nvgRect(vg, x, y, w, h)
    nvgFillPaint(vg, paint)
    nvgFill(vg)
end

---@param vg NVGContextWrapper
---@param name string
---@param cx number
---@param bottom number
---@param drawH number
---@param alpha number|nil
---@param tint integer[]|nil
---@param flip boolean|nil 水平翻转
local function Sprite(vg, name, cx, bottom, drawH, alpha, tint, flip)
    local a = Assets.Get(name)
    if a == nil then
        return
    end
    local h = drawH
    local w = h * a.w / a.h
    if flip then
        nvgSave(vg)
        nvgTranslate(vg, cx, 0)
        nvgScale(vg, -1, 1)
        Image(vg, name, -w / 2, bottom - h, w, h, alpha, tint)
        nvgRestore(vg)
        return
    end
    Image(vg, name, cx - w / 2, bottom - h, w, h, alpha, tint)
end

---@param vg NVGContextWrapper
---@param name string
---@param x number
---@param y number
---@param w number
---@param h number
local function Cover(vg, name, x, y, w, h)
    local a = Assets.Get(name)
    if a == nil then
        return
    end
    local s = math.max(w / a.w, h / a.h)
    local dw, dh = a.w * s, a.h * s
    nvgSave(vg)
    nvgScissor(vg, x, y, w, h)
    Image(vg, name, x + (w - dw) * 0.5, y + (h - dh) * 0.5, dw, dh)
    nvgRestore(vg)
end

---@param vg NVGContextWrapper
---@param x number
---@param y number
---@param w number
---@param h number
---@param ratio number
---@param fill integer[]
local function Bar(vg, x, y, w, h, ratio, fill)
    ratio = math.max(0, math.min(1, ratio))
    Rect(vg, x, y, w, h, { 18, 16, 24 }, 230)
    Rect(vg, x + 3, y + 3, (w - 6) * ratio, h - 6, fill, 255)
    Rect(vg, x + 3, y + 3, (w - 6) * ratio, math.max(2, (h - 6) * 0.3), { 255, 255, 255 }, 46)
    Frame(vg, x, y, w, h, { 120, 116, 130 })
end

---@param id string
---@param x number
---@param y number
---@param w number
---@param h number
local function AddButton(id, x, y, w, h)
    View.buttons[#View.buttons + 1] = { id = id, x = x, y = y, w = w, h = h }
end

---@param n number
---@return string
function View.ShortNum(n)
    n = math.floor(n)
    if n >= 1000000 then
        return string.format("%.2fM", n / 1000000)
    elseif n >= 10000 then
        return string.format("%.1fK", n / 1000)
    end
    return tostring(n)
end

--------------------------------------------------------------------------- layout

---@param designW number
---@param designH number
---@param offX number
---@param screenW number
function View.SetLayout(designW, designH, offX, screenW)
    View.designW = designW
    View.designH = designH
    View.offX = offX
    View.screenW = screenW or designW
end

local function HudTop()
    return View.designH - 300
end

--------------------------------------------------------------------------- background

---@param vg NVGContextWrapper
---@param world World
local function DrawBackground(vg, world)
    local f = world.floor
    local name = "bg_hall"
    if f <= 20 then
        name = "bg_hall"
    elseif f <= 40 then
        name = "bg_wall"
    elseif f <= 60 then
        name = "bg_dungeon"
    else
        name = "bg_dungeon"
    end
    local left = -View.offX
    local wide = View.screenW
    Rect(vg, left, 0, wide, View.designH, { 12, 10, 16 }, 255)
    Cover(vg, name, left, 0, wide, View.designH)
    local dark = 0.22
    if f > 60 then
        dark = 0.38
    end
    Rect(vg, left, 0, wide, View.designH, { 6, 6, 12 }, math.floor(dark * 255))
    local top = nvgLinearGradient(vg, 0, 0, 0, 120, nvgRGBA(6, 6, 10, 220), nvgRGBA(6, 6, 10, 0))
    nvgBeginPath(vg)
    nvgRect(vg, left, 0, wide, 120)
    nvgFillPaint(vg, top)
    nvgFill(vg)
    if f % 10 == 0 then
        local pulse = 0.55 + 0.25 * math.sin(world.time * 3)
        local red = nvgLinearGradient(vg, 0, 0, 0, HudTop(), nvgRGBA(90, 12, 18, math.floor(120 * pulse)),
            nvgRGBA(90, 12, 18, 0))
        nvgBeginPath(vg)
        nvgRect(vg, left, 0, wide, HudTop())
        nvgFillPaint(vg, red)
        nvgFill(vg)
    end
    local h0 = HudTop()
    local bottom = nvgLinearGradient(vg, 0, h0 - 120, 0, h0 + 20, nvgRGBA(6, 6, 10, 0), nvgRGBA(8, 8, 14, 240))
    nvgBeginPath(vg)
    nvgRect(vg, left, h0 - 120, wide, 140)
    nvgFillPaint(vg, bottom)
    nvgFill(vg)
end

--------------------------------------------------------------------------- battle

---@param vg NVGContextWrapper
---@param world World
local function DrawBattle(vg, world)
    local groundY = HudTop() - 12
    local e = world.enemy
    -- 镜像构图：主角在右、怪物在左，双方贴图水平翻转（剑指向怪物一侧）
    local HERO_X = 158
    local ENEMY_X = 392

    nvgBeginPath(vg)
    nvgEllipse(vg, HERO_X, groundY + 4, 76, 14)
    nvgFillColor(vg, nvgRGBA(0, 0, 0, 130))
    nvgFill(vg)
    if e ~= nil then
        local boss = e.kind == "boss"
        nvgBeginPath(vg)
        nvgEllipse(vg, ENEMY_X, groundY + 4, boss and 96 or 72, boss and 17 or 13)
        nvgFillColor(vg, nvgRGBA(0, 0, 0, 130))
        nvgFill(vg)
    end

    -- 角色身后柔光
    local heroGlow = nvgRadialGradient(vg, HERO_X, groundY - 110, 24, 180,
        nvgRGBA(255, 226, 170, 46), nvgRGBA(255, 226, 170, 0))
    nvgBeginPath(vg)
    nvgCircle(vg, HERO_X, groundY - 110, 180)
    nvgFillPaint(vg, heroGlow)
    nvgFill(vg)
    if e ~= nil then
        local enemyGlow = nvgRadialGradient(vg, ENEMY_X, groundY - 120, 24, 190,
            nvgRGBA(255, 190, 180, 40), nvgRGBA(255, 190, 180, 0))
        nvgBeginPath(vg)
        nvgCircle(vg, ENEMY_X, groundY - 120, 190)
        nvgFillPaint(vg, enemyGlow)
        nvgFill(vg)
    end

    -- 圣光护体光晕
    if world.shieldT > 0 then
        local pulse = 0.55 + 0.25 * math.sin(world.time * 8)
        nvgBeginPath(vg)
        nvgEllipse(vg, HERO_X, groundY - 120, 96, 132)
        nvgFillColor(vg, nvgRGBA(255, 214, 120, math.floor(40 * pulse)))
        nvgFill(vg)
    end

    for _, f in ipairs(world.fx) do
        local k = f.t / f.dur
        local sz = 200 * f.size * (1.15 - 0.3 * k)
        Image(vg, f.name, f.x - sz / 2, f.y - sz / 2, sz, sz, math.min(0.88, k * 1.5))
    end

    local ATK_DUR = 0.34
    -- 主角贴图镜像：06/07 翻转后剑锋都指向右侧怪物
    local heroFrame = "knight_sheet_06"
    local heroLunge = 0
    if world.heroCastT > 0 then
        heroFrame = "knight_sheet_07"
        heroLunge = 14
    elseif world.heroAtkT > 0 then
        local p = 1 - world.heroAtkT / ATK_DUR
        heroFrame = (p < 0.62) and "knight_sheet_07" or "knight_sheet_06"
        heroLunge = 26 * math.sin(math.min(1, p / 0.7) * math.pi * 0.5)
    end
    local breath = 1 + 0.012 * math.sin(world.time * 2.2)
    local heroH = 240 * breath
    local bobY = math.sin(world.time * 2) * 2.5
    ---@type integer[]|nil
    local tint
    if world.heroHurtT > 0 then
        tint = { 255, 212, 212, 255 }
        heroLunge = heroLunge - 6
    end
    Sprite(vg, heroFrame, HERO_X + heroLunge, groundY + bobY, heroH, 1, tint, true)

    if e ~= nil then
        local spawn = 1 - math.min(1, e.spawnT / 0.3)
        local alpha = 0.2 + 0.8 * spawn
        local scaleIn = 0.86 + 0.14 * spawn
        local kind = e.kind
        local frame = "minion_sheet_01"
        local drawH = 220
        local elunge = 0
        ---@type integer[]|nil
        local etint
        if kind == "boss" or kind == "elite" then
            drawH = (kind == "boss") and 280 or 240
            if kind == "elite" then
                etint = { 255, 200, 200, 255 }
            end
            if e.atkT > 0 then
                local p = 1 - e.atkT / 0.4
                frame = "lord_sheet_a_08"
                elunge = -26 * math.sin(p * math.pi)
            else
                -- 注意：lord_sheet_a_04 / _06 是切图碎片（披风残片），不能当完整姿势用
                frame = (math.floor(world.time * 2) % 2 == 0) and "lord_sheet_a_03" or "lord_sheet_a_07"
                elunge = math.sin(world.time * 1.6) * 2
            end
        else
            if e.atkT > 0 then
                local p = 1 - e.atkT / 0.4
                frame = (p < 0.5) and "minion_sheet_06" or "minion_sheet_05"
                elunge = -18 * math.sin(p * math.pi)
            else
                local walk = { "minion_sheet_01", "minion_sheet_02", "minion_sheet_03", "minion_sheet_04" }
                frame = walk[math.floor(world.time * 5) % 4 + 1]
                elunge = math.sin(world.time * 2.4) * 3
            end
        end
        if e.hurtT > 0 then
            etint = { 255, 255, 255, 255 }
            elunge = elunge + math.sin(world.time * 90) * 3
        end
        local ebob = math.sin(world.time * 2.4 + 1) * 2
        Sprite(vg, frame, ENEMY_X - elunge, groundY + ebob, drawH * scaleIn, alpha, etint)

        local bw = 220
        local bx = ENEMY_X - bw / 2
        local by = groundY - drawH - 54
        local ratio = e.hp / e.maxHp
        Rect(vg, bx - 4, by - 4, bw + 8, 22, { 10, 9, 14 }, 220)
        Rect(vg, bx, by, bw * math.max(0, ratio), 14, { 226, 74, 74 }, 255)
        Rect(vg, bx, by, bw, 5, { 255, 255, 255 }, 40)
        Frame(vg, bx - 4, by - 4, bw + 8, 22, { 150, 140, 130 })
        local label = "吸血鬼仆从"
        if kind == "boss" then
            label = "吸血鬼伯爵"
        elseif kind == "elite" then
            label = "吸血鬼侍卫"
        end
        Text(vg, ENEMY_X, by - 22, label, 18, { 236, 220, 210, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        Text(vg, ENEMY_X, by + 7, string.format("%d / %d", math.max(0, math.floor(e.hp)), math.floor(e.maxHp)),
            16, { 255, 240, 235, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

        if e.stunT > 0 then
            Text(vg, ENEMY_X, by - 46, "眩晕", 18, { 160, 210, 255, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        end
    end

    if world.blockFx > 0 then
        local a = math.min(1, world.blockFx / 0.25)
        local sz = 90 + (1 - a) * 40
        Image(vg, "fx_sheet_02", 340 - sz / 2, groundY - 150 - sz / 2, sz, sz, a)
    end

    for _, n in ipairs(world.numbers) do
        local a = math.min(1, n.t / 0.35)
        local size = math.floor(22 * (n.size or 1))
        Text(vg, 540 - n.x, n.y, n.text, size, { n.color[1], n.color[2], n.color[3], math.floor(255 * a) },
            NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    end

    if world.bossSkillT > 0 then
        local a = math.min(1, world.bossSkillT / 0.5)
        Text(vg, ENEMY_X, 250, "伯爵·" .. world.bossSkillName, 22,
            { 255, 110, 110, math.floor(255 * a) }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    end

    if world.bannerT > 0 then
        local a = math.min(1, world.bannerT / 0.6)
        Rect(vg, 0, 128, View.designW, 66, { 6, 5, 10 }, math.floor(150 * a))
        Text(vg, 270, 161, world.banner, 38,
            { 255, 226, 150, math.floor(255 * a) }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    end
end

--------------------------------------------------------------------------- top bar

---@param vg NVGContextWrapper
---@param world World
local function DrawTopBar(vg, world)
    local oy = View.safeTop or 0
    local grad = nvgLinearGradient(vg, 0, 0, 0, 116 + oy, nvgRGBA(8, 7, 12, 235), nvgRGBA(8, 7, 12, 0))
    nvgBeginPath(vg)
    nvgRect(vg, -View.offX, 0, View.screenW, 116 + oy)
    nvgFillPaint(vg, grad)
    nvgFill(vg)

    local fw, fh = 176, 58
    local fx = (View.designW - fw) / 2
    local fy = 12 + oy
    local isBoss = world:IsBossFloor()
    Rect(vg, fx, fy, fw, fh, { 26, 21, 28 }, 240)
    Frame(vg, fx, fy, fw, fh, isBoss and { 224, 84, 84 } or { 196, 164, 102 })
    Text(vg, View.designW / 2, fy + 19, "第 " .. tostring(world.floor) .. " 层", 24,
        { 255, 226, 150, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    Text(vg, View.designW / 2, fy + 43, string.format("波次 %d/%d", world.wave, world.waveTotal), 15,
        { 186, 180, 194, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    local prog = (world.floor % 10) / 10
    if world.floor % 10 == 0 then
        prog = 1
    end
    Rect(vg, fx + 10, fy + fh - 7, fw - 20, 4, { 50, 42, 44 }, 255)
    Rect(vg, fx + 10, fy + fh - 7, (fw - 20) * prog, 4, isBoss and { 226, 74, 74 } or { 226, 178, 92 }, 255)

    -- 自动推层开关
    local pw2, ph2 = 126, 24
    local px2 = (View.designW - pw2) / 2
    local py2 = fy + fh + 6
    local on = world.autoAdvance
    Rect(vg, px2, py2, pw2, ph2, on and { 62, 58, 32 } or { 34, 40, 52 }, 220)
    Frame(vg, px2, py2, pw2, ph2, on and { 210, 190, 120 } or { 120, 150, 200 })
    Text(vg, px2 + pw2 / 2, py2 + ph2 / 2, on and "自动推层 开" or "自动推层 关", 14,
        on and { 245, 226, 170, 255 } or { 190, 210, 245, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("toggle_advance", px2, py2, pw2, ph2)

    Image(vg, "icons_a_01", 14, fy + 10, 40, 40, 1)
    Text(vg, 60, fy + 31, View.ShortNum(world.gold), 22, { 255, 206, 84, 255 })

    Image(vg, "icons_b_08", View.designW - 56, fy + 8, 44, 44, 1)
    Text(vg, View.designW - 62, fy + 31, View.ShortNum(world.souls), 22, { 170, 220, 255, 255 },
        NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
end

--------------------------------------------------------------------------- HUD

---@param vg NVGContextWrapper
---@param world World
local function DrawHud(vg, world)
    local top = HudTop()
    Rect(vg, -View.offX, top, View.screenW, View.designH - top, { 14, 12, 18 }, 255)
    Rect(vg, -View.offX, top, View.screenW, 3, { 120, 100, 70 }, 255)

    local mx = 16
    local mw = View.designW - mx * 2

    -- 血条
    local by = top + 14
    Bar(vg, mx, by, mw, 34, world.heroHp / world:HeroMaxHp(), C.COLORS.hp)
    Text(vg, mx + 14, by + 17, string.format("生命 %d/%d", math.floor(world.heroHp), math.floor(world:HeroMaxHp())),
        16, { 255, 238, 238, 255 }, NVG_ALIGN_LEFT + NVG_ALIGN_MIDDLE)
    Text(vg, mx + mw - 14, by + 17, string.format("DPS %d", math.floor(world:HeroDps())), 16,
        { 255, 232, 210, 255 }, NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)

    -- 能量条
    Bar(vg, mx, by + 42, mw, 12, world.energy / world.maxEnergy, C.COLORS.energy)

    -- 四列属性
    local stats = {
        string.format("攻击 %d", math.floor(world:HeroAtk())),
        string.format("攻速 %.2f/s", world:HeroAtkSpeed()),
        string.format("防御 %d", math.floor(world:HeroDef())),
        string.format("格挡 %d%%", math.floor(world:HeroBlock() * 100)),
    }
    local sy = by + 78
    for i = 1, 4 do
        local cx = mx + mw * (i - 0.5) / 4
        Text(vg, cx, sy, stats[i], 17, { 232, 218, 200, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    end

    -- 四个等宽按钮：三技能 + 升级
    local tw, th = 92, 96
    local gap = (mw - tw * 5) / 4
    local ty = top + 104
    for i = 1, #C.SKILLS do
        local skill = C.SKILLS[i]
        local x = mx + (i - 1) * (tw + gap)
        local cd = world.cd[skill.id] or 0
        local cost = C.SKILL_COST[skill.id] or 0
        local ready = cd <= 0 and world.energy >= cost and not world.dead
        Rect(vg, x, ty, tw, th, { 30, 26, 34 }, 255)
        if ready then
            -- 可释放时呼吸描边，提示玩家点击
            local glow = 150 + math.floor(105 * (0.5 + 0.5 * math.sin(world.time * 6)))
            Frame(vg, x, ty, tw, th, { 235, 196, 118 }, glow)
        else
            Frame(vg, x, ty, tw, th, { 104, 98, 104 })
        end
        Image(vg, skill.icon, x + 14, ty + 14, tw - 28, th - 28, ready and 1 or 0.35)
        if cd > 0 then
            local hh = (th - 8) * math.min(1, cd / (world:SkillCooldown(skill.id) or 10))
            Rect(vg, x + 4, ty + th - 4 - hh, tw - 8, hh, { 8, 8, 12 }, 170)
            Text(vg, x + tw / 2, ty + th / 2, string.format("%.0f", cd + 0.5), 24,
                { 235, 235, 245, 230 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        else
            Text(vg, x + tw - 8, ty + th - 12, tostring(cost), 14,
                ready and { 170, 220, 255, 255 } or { 150, 140, 140, 255 },
                NVG_ALIGN_RIGHT + NVG_ALIGN_MIDDLE)
        end
        Text(vg, x + tw / 2, ty + th + 14, skill.name, 15, { 210, 205, 215, 255 },
            NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        AddButton("skill_" .. skill.id, x, ty, tw, th)
    end

    local ux = mx + 3 * (tw + gap)
    Rect(vg, ux, ty, tw, th, { 40, 30, 24 }, 255)
    Frame(vg, ux, ty, tw, th, { 220, 180, 110 })
    Image(vg, "icons_a_07", ux + 18, ty + 18, tw - 36, th - 36, 1)
    Text(vg, ux + tw / 2, ty + th + 14, "升级", 15, { 255, 220, 150, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("upgrade", ux, ty, tw, th)

    -- 新手引导：还没加过点时，高亮升级按钮
    local totalLv = 0
    for _, up in ipairs(C.UPGRADES) do
        totalLv = totalLv + (world.levels[up.id] or 0)
    end
    if totalLv == 0 and not View.panelOpen and not world.dead then
        local pulse = 0.5 + 0.5 * math.sin(world.time * 5)
        local a = 150 + math.floor(105 * pulse)
        Frame(vg, ux - 3, ty - 3, tw + 6, th + 6, { 255, 226, 150 }, a)
        Text(vg, View.designW / 2, 122 + (View.safeTop or 0), "点「升级」花金币提升战力", 18,
            { 255, 226, 150, a }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    end

    local nmx = mx + 4 * (tw + gap)
    Rect(vg, nmx, ty, tw, th, { 32, 30, 34 }, 255)
    Frame(vg, nmx, ty, tw, th, { 180, 170, 160 })
    Text(vg, nmx + tw / 2, ty + th / 2 - 10, "≡", 40, { 235, 230, 220, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    Text(vg, nmx + tw / 2, ty + th / 2 + 24, "菜单", 14, { 210, 205, 215, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("menu", nmx, ty, tw, th)

    if world.dead then
        Rect(vg, 0, 0, View.designW, View.designH, { 0, 0, 0 }, 170)
        Text(vg, View.designW / 2, View.designH / 2 - 40, "你被击败了", 44, { 255, 120, 110, 255 },
            NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        local bwid, bhei = 196, 62
        local gap2 = 20
        local total2 = bwid * 2 + gap2
        local bx2 = (View.designW - total2) / 2
        local by2 = View.designH / 2 + 30
        Rect(vg, bx2, by2, bwid, bhei, { 60, 40, 30 }, 255)
        Frame(vg, bx2, by2, bwid, bhei, { 220, 180, 110 })
        Text(vg, bx2 + bwid / 2, by2 + bhei / 2, "重新挑战", 22, { 255, 230, 180, 255 },
            NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        AddButton("revive", bx2, by2, bwid, bhei)

        local rx = bx2 + bwid + gap2
        Rect(vg, rx, by2, bwid, bhei, { 40, 44, 60 }, 255)
        Frame(vg, rx, by2, bwid, bhei, { 150, 180, 230 })
        Text(vg, rx + bwid / 2, by2 + bhei / 2, "退回上一层", 22, { 220, 232, 255, 255 },
            NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        AddButton("retreat", rx, by2, bwid, bhei)
    end

    if View.toastT > 0 then
        local a = math.min(1, View.toastT / 0.5)
        Text(vg, View.designW / 2, View.designH - 146, View.toast, 22,
            { 255, 200, 120, math.floor(255 * a) }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    end
end

--------------------------------------------------------------------------- rebirth / pause

---@param vg NVGContextWrapper
---@param world World
---@param px number
---@param py number
---@param pw number
---@param ph number
local function DrawRebirthTab(vg, world, px, py, pw, ph)
    local can = world:CanRebirth()
    local gain = world:RebirthGain()
    local cx = View.designW / 2
    local top = py + ph * 0.335

    Text(vg, cx, top, string.format("历史最高：第 %d 层", world.bestFloor or world.maxFloor), 22,
        { 255, 238, 214, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    Text(vg, cx, top + 34, string.format("转生需要达到第 %d 层", C.REBIRTH.minFloor), 16,
        { 214, 198, 176, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    Text(vg, cx, top + 86, string.format("本次转生可获得  %d  魂", gain), 24,
        can and { 190, 175, 255, 255 } or { 140, 136, 146, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    Text(vg, cx, top + 126, string.format("永久加成：伤害 +%.0f%%   生命 +%.0f%%",
        world.rebirths * C.REBIRTH.dmgPer * 100,
        world.rebirths * C.REBIRTH.hpPer * 100), 17, { 235, 220, 190, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    Text(vg, cx, top + 152, string.format("当前转生次数：%d", world.rebirths), 15,
        { 200, 190, 180, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    local bw, bh = 260, 56
    local bx = (View.designW - bw) / 2
    local by = top + 168
    local armed = View.rebirthArmT > 0
    local bg = { 44, 40, 44 }
    if can then
        bg = armed and { 120, 40, 40 } or { 62, 46, 92 }
    end
    Rect(vg, bx, by, bw, bh, bg, 255)
    Frame(vg, bx, by, bw, bh, can and (armed and { 255, 120, 110 } or { 190, 160, 255 }) or { 110, 104, 110 })
    local label = "转生"
    if armed then
        label = "再点一次确认"
    elseif not can then
        label = "尚未达成"
    end
    Text(vg, View.designW / 2, by + bh / 2, label, 24,
        can and { 245, 238, 255, 255 } or { 150, 146, 150, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("rebirth", bx, by, bw, bh)

end

---@param vg NVGContextWrapper
local function DrawPauseOverlay(vg, world)
    Rect(vg, 0, 0, View.designW, View.designH, { 0, 0, 0 }, 190)

    local a = Assets.Get("ui_panels_02")
    local pw = 470
    local ph = 430
    if a ~= nil then
        ph = pw * a.h / a.w
        Image(vg, "ui_panels_02", (View.designW - pw) / 2, (View.designH - ph) / 2, pw, ph, 1)
    end
    local px = (View.designW - pw) / 2
    local py = (View.designH - ph) / 2

    local rows = 5
    local rowH = ph * 0.076
    local top = py + ph * 0.295
    local bw, bh = pw * 0.62, rowH * 0.8
    local bx = (View.designW - bw) / 2

    local adLabel = Ads.busy and "支持作者 · 加载中" or "支持作者 · 看广告"
    local items = {
        { id = "ad_support", label = adLabel, on = not Ads.busy },
        { id = "pm_music", label = Audio.musicOn and "音乐  开" or "音乐  关", on = Audio.musicOn },
        { id = "pm_sfx", label = Audio.sfxOn and "音效  开" or "音效  关", on = Audio.sfxOn },
        { id = "pm_clear", label = View.clearArmT > 0 and "再点一次清空存档" or "清空存档", on = false },
        { id = "resume", label = "继续游戏", on = true },
    }
    for i = 1, rows do
        local item = items[i]
        local y = top + (i - 1) * rowH
        Rect(vg, bx, y, bw, bh, item.on and { 70, 54, 30 } or { 36, 32, 38 }, 255)
        Frame(vg, bx, y, bw, bh, item.on and { 235, 196, 118 } or { 120, 112, 120 })
        Text(vg, View.designW / 2, y + bh / 2, item.label, 20,
            item.on and { 255, 232, 180, 255 } or { 206, 198, 206, 255 },
            NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        AddButton(item.id, bx, y, bw, bh)
    end

    local mins = math.floor(world.time / 60)
    local hours = math.floor(mins / 60)
    mins = mins % 60
    Text(vg, View.designW / 2, py + ph * 0.275,
        string.format("击杀 %d · 时长 %d:%02d · 最高 %d 层 · 转生 %d · v%s",
            world.totalKills, hours, mins, world.bestFloor or world.maxFloor, world.rebirths, View.VERSION), 12,
        { 255, 236, 200, 235 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
end

--------------------------------------------------------------------------- panel

---@param vg NVGContextWrapper
---@param x number
---@param y number
---@param w number
---@param h number
---@param label string
---@param active boolean
local function DrawTab(vg, id, x, y, w, h, label, active)
    Rect(vg, x, y, w, h, active and { 92, 66, 34 } or { 34, 30, 36 }, 255)
    Frame(vg, x, y, w, h, active and { 245, 200, 110 } or { 120, 112, 120 })
    Text(vg, x + w / 2, y + h / 2, label, 20,
        active and { 255, 232, 170, 255 } or { 190, 184, 196, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("tab_" .. id, x, y, w, h)
end

---@param vg NVGContextWrapper
---@param world World
---@param px number
---@param py number
---@param pw number
---@param ph number
local function DrawAttrTab(vg, world, px, py, pw, ph)
    local rowTop = py + ph * 0.345
    local rowH = ph * 0.105
    for i = 1, #C.UPGRADES do
        local up = C.UPGRADES[i]
        local y = rowTop + (i - 1) * rowH
        local lv = world.levels[up.id]
        local cost = world:UpgradeCost(up.id)
        local can = world.gold >= cost
        local rx = px + pw * 0.12
        local rw = pw * 0.74

        Image(vg, up.icon, rx, y + rowH * 0.08, rowH * 0.84, rowH * 0.84, 1)
        Text(vg, rx + rowH * 1.0, y + rowH * 0.22, up.name, 22, { 255, 238, 214, 255 })
        Text(vg, rx + rowH * 1.0, y + rowH * 0.6, string.format("Lv.%d  %s", lv, up.stat), 16,
            { 220, 200, 176, 255 })

        local bw, bh = 108, 38
        local bx = rx + rw - bw
        local by = y + (rowH - bh) / 2
        local bg = { 44, 40, 44 }
        if can then
            bg = { 92, 66, 34 }
        end
        Rect(vg, bx, by, bw, bh, bg, 255)
        Frame(vg, bx, by, bw, bh, can and { 245, 200, 110 } or { 110, 104, 110 })
        Text(vg, bx + bw / 2, by + bh / 2 - 6, View.ShortNum(cost), 20,
            can and { 255, 226, 150, 255 } or { 150, 146, 150, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        Text(vg, bx + bw / 2, by + bh / 2 + 11, "金币", 13,
            can and { 220, 190, 140, 255 } or { 130, 126, 130, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        AddButton("up_" .. up.id, bx, by, bw, bh)
    end
end

---@param vg NVGContextWrapper
---@param world World
---@param px number
---@param py number
---@param pw number
---@param ph number
local function DrawEquipTab(vg, world, px, py, pw, ph)
    local rowTop = py + ph * 0.33
    local rowH = ph * 0.108
    for i, slot in ipairs(C.EQUIP_ORDER) do
        local cfg = C.EQUIP[slot]
        local e = world.equip[slot]
        local y = rowTop + (i - 1) * rowH
        local rx = px + pw * 0.12
        local rw = pw * 0.74
        local q = C.QUALITY[e.q]
        local cost = world:EnhanceCost(slot)
        local can = world.gold >= cost

        Image(vg, cfg.icon, rx, y + rowH * 0.14, rowH * 0.7, rowH * 0.7, 1)
        Text(vg, rx + rowH * 1.0, y + rowH * 0.2, q.name .. "·" .. cfg.name, 22, q.color)
        local statText
        if cfg.kind == "atk" then
            statText = string.format("强化 +%d  攻击 +%d", e.lv, math.floor(world:EquipValue(slot)))
        elseif cfg.kind == "block" then
            statText = string.format("强化 +%d  格挡 +%.1f%%", e.lv, world:EquipValue(slot) * 100)
        elseif cfg.kind == "def" then
            statText = string.format("强化 +%d  防御 +%d", e.lv, math.floor(world:EquipValue(slot)))
        else
            statText = string.format("强化 +%d  生命 +%d", e.lv, math.floor(world:EquipValue(slot)))
        end
        Text(vg, rx + rowH * 1.0, y + rowH * 0.62, statText, 16, { 220, 200, 176, 255 })

        local bw, bh = 108, 38
        local bx = rx + rw - bw
        local by = y + (rowH - bh) / 2
        Rect(vg, bx, by, bw, bh, can and { 92, 66, 34 } or { 44, 40, 44 }, 255)
        Frame(vg, bx, by, bw, bh, can and { 245, 200, 110 } or { 110, 104, 110 })
        Text(vg, bx + bw / 2, by + bh / 2 - 6, View.ShortNum(cost), 20,
            can and { 255, 226, 150, 255 } or { 150, 146, 150, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        Text(vg, bx + bw / 2, by + bh / 2 + 11, "强化", 13,
            can and { 220, 190, 140, 255 } or { 130, 126, 130, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        AddButton("enh_" .. slot, bx, by, bw, bh)
    end
end

---@param vg NVGContextWrapper
---@param world World
---@param px number
---@param py number
---@param pw number
---@param ph number
local function DrawSkillTab(vg, world, px, py, pw, ph)
    local rowTop = py + ph * 0.345
    local rowH = ph * 0.135
    for i = 1, #C.SKILLS do
        local skill = C.SKILLS[i]
        local lv = world.skillLv[skill.id] or 1
        local cost = world:SkillUpgradeCost(skill.id)
        local maxed = lv >= C.SKILL_MAX_LV
        local can = (not maxed) and world.souls >= cost
        local y = rowTop + (i - 1) * rowH
        local rx = px + pw * 0.12
        local rw = pw * 0.74

        Image(vg, skill.icon, rx, y + rowH * 0.06, rowH * 0.72, rowH * 0.72, 1)
        Text(vg, rx + rowH * 0.9, y + rowH * 0.2, string.format("%s  Lv.%d", skill.name, lv), 22,
            { 255, 238, 214, 255 })
        local desc = ""
        if skill.id == "bash" then
            desc = string.format("伤害 %.0f%%  冷却 %.1fs", (1.5 + 0.12 * (lv - 1)) * 100, world:SkillCooldown(skill.id))
        elseif skill.id == "whirl" then
            desc = string.format("三段各 %.0f%%  冷却 %.1fs", (0.8 + 0.08 * (lv - 1)) * 100, world:SkillCooldown(skill.id))
        else
            desc = string.format("减伤 %.0f%%  %.1fs", math.min(0.7, 0.4 + 0.02 * (lv - 1)) * 100,
                C.SKILL_HOLY_TIME + 0.3 * (lv - 1))
        end
        Text(vg, rx + rowH * 0.9, y + rowH * 0.56, desc, 16, { 220, 200, 176, 255 })

        local bw, bh = 108, 38
        local bx = rx + rw - bw
        local by = y + (rowH - bh) / 2
        Rect(vg, bx, by, bw, bh, can and { 58, 52, 92 } or { 44, 40, 44 }, 255)
        Frame(vg, bx, by, bw, bh, can and { 190, 160, 255 } or { 110, 104, 110 })
        if maxed then
            Text(vg, bx + bw / 2, by + bh / 2, "满级", 18, { 150, 146, 150, 255 },
                NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        else
            Text(vg, bx + bw / 2, by + bh / 2 - 6, tostring(cost), 20,
                can and { 200, 180, 255, 255 } or { 150, 146, 150, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
            Text(vg, bx + bw / 2, by + bh / 2 + 11, "魂", 13,
                can and { 190, 170, 240, 255 } or { 130, 126, 130, 255 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
        end
        AddButton("skl_" .. skill.id, bx, by, bw, bh)
    end
end

---@param vg NVGContextWrapper
---@param world World
local function DrawPanel(vg, world)
    Rect(vg, 0, 0, View.designW, View.designH, { 0, 0, 0 }, 190)

    local a = Assets.Get("ui_panels_01")
    local pw = 500
    local ph = 470
    if a ~= nil then
        ph = pw * a.h / a.w
    end
    local px = (View.designW - pw) / 2
    local py = (View.designH - ph) / 2
    if a ~= nil then
        Image(vg, "ui_panels_01", px, py, pw, ph, 1)
    else
        Rect(vg, px, py, pw, ph, { 46, 32, 26 }, 255)
        Frame(vg, px, py, pw, ph, { 200, 170, 120 })
    end

    local tabW, tabH = 84, 36
    local gap = 10
    local total = tabW * 4 + gap * 3
    local tx = (View.designW - total) / 2
    local ty = py + ph * 0.225
    DrawTab(vg, "attr", tx, ty, tabW, tabH, "属性", View.panelTab == "attr")
    DrawTab(vg, "equip", tx + (tabW + gap), ty, tabW, tabH, "装备", View.panelTab == "equip")
    DrawTab(vg, "skill", tx + (tabW + gap) * 2, ty, tabW, tabH, "技能", View.panelTab == "skill")
    DrawTab(vg, "rebirth", tx + (tabW + gap) * 3, ty, tabW, tabH, "转生", View.panelTab == "rebirth")

    if View.panelTab == "equip" then
        DrawEquipTab(vg, world, px, py, pw, ph)
    elseif View.panelTab == "skill" then
        DrawSkillTab(vg, world, px, py, pw, ph)
    elseif View.panelTab == "rebirth" then
        DrawRebirthTab(vg, world, px, py, pw, ph)
    else
        DrawAttrTab(vg, world, px, py, pw, ph)
    end

    local cbw, cbh = 52, 52
    local cbx = px + pw - 58
    local cby = py + 16
    Rect(vg, cbx, cby, cbw, cbh, { 60, 40, 34 }, 255)
    Frame(vg, cbx, cby, cbw, cbh, { 220, 180, 110 })
    Text(vg, cbx + cbw / 2, cby + cbh / 2, "X", 24, { 255, 230, 200, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("close", cbx, cby, cbw, cbh)

    local foot = "点击卡片升级，金币来自击杀"
    if View.panelTab == "equip" then
        foot = "Boss 掉落品质提升，金币用于强化"
    elseif View.panelTab == "skill" then
        foot = "魂来自击杀，用于提升技能等级"
    elseif View.panelTab == "rebirth" then
        foot = "转生会重置楼层/金币/属性/装备，保留魂与技能"
    end
    Text(vg, View.designW / 2, py + ph * 0.9, foot, 14,
        { 250, 232, 206, 220 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
end

--------------------------------------------------------------------------- offline

---@param vg NVGContextWrapper
---@param world World
local function DrawOffline(vg, world)
    local data = View.offline
    if data == nil then
        return
    end
    Rect(vg, 0, 0, View.designW, View.designH, { 0, 0, 0 }, 195)

    local pw, ph = 430, 360
    local px = (View.designW - pw) / 2
    local py = (View.designH - ph) / 2
    Rect(vg, px, py, pw, ph, { 26, 22, 20 }, 250)
    Frame(vg, px, py, pw, ph, { 220, 180, 110 })
    Rect(vg, px + 6, py + 6, pw - 12, 3, { 120, 96, 60 }, 255)

    Text(vg, View.designW / 2, py + 44, "离线收益", 34, { 255, 226, 150, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    local minutes = math.floor(data.seconds / 60)
    local hours = math.floor(minutes / 60)
    minutes = minutes % 60
    local dur = string.format("%d 分钟", minutes)
    if hours > 0 then
        dur = string.format("%d 小时 %d 分钟", hours, minutes)
    end
    Text(vg, View.designW / 2, py + 92, "挂机 " .. dur, 18, { 220, 206, 186, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    Image(vg, "icons_a_01", px + 90, py + 128, 44, 44, 1)
    Text(vg, px + 148, py + 150, "+ " .. View.ShortNum(data.gold), 28, { 255, 206, 84, 255 })

    Image(vg, "icons_b_08", px + 92, py + 182, 42, 42, 1)
    Text(vg, px + 148, py + 203, "+ " .. View.ShortNum(data.souls), 28, { 170, 220, 255, 255 })

    local bw, bh = 220, 64
    local bx = (View.designW - bw) / 2
    local by = py + ph - 96
    Rect(vg, bx, by, bw, bh, { 72, 52, 30 }, 255)
    Frame(vg, bx, by, bw, bh, { 245, 200, 110 })
    Text(vg, bx + bw / 2, by + bh / 2, "领取", 26, { 255, 235, 190, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("claim_offline", bx, by, bw, bh)
end

--------------------------------------------------------------------------- title

function View.StartGame()
    if not View.title then
        return
    end
    View.title = false
    if View.onStart then
        View.onStart()
    end
end





---@param vg NVGContextWrapper
local function DrawTitle(vg)
    Cover(vg, "bg_castle", -View.offX, 0, View.screenW, View.designH)
    Rect(vg, 0, 0, View.designW, View.designH, { 5, 4, 10 }, 175)

    Text(vg, 270, View.designH * 0.28, "暮色城堡", 62, { 255, 226, 150, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    Text(vg, 270, View.designH * 0.28 + 52, "骑 士 挂 机", 24, { 226, 206, 176, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)

    local bw, bh = 240, 72
    local bx = (View.designW - bw) / 2
    local by = View.designH * 0.53
    Rect(vg, bx, by, bw, bh, { 62, 42, 26 }, 245)
    Frame(vg, bx, by, bw, bh, { 235, 196, 118 })
    Text(vg, View.designW / 2, by + bh / 2, "开始冒险", 28, { 255, 232, 180, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("start", bx, by, bw, bh)

    local tw2, th2 = 120, 44
    local gap = 24
    local total = tw2 * 2 + gap
    local tx = (View.designW - total) / 2
    local ty = View.designH * 0.69

    Rect(vg, tx, ty, tw2, th2, Audio.musicOn and { 70, 54, 30 } or { 34, 30, 36 }, 245)
    Frame(vg, tx, ty, tw2, th2, Audio.musicOn and { 235, 196, 118 } or { 110, 104, 110 })
    Text(vg, tx + tw2 / 2, ty + th2 / 2, Audio.musicOn and "音乐 开" or "音乐 关", 18,
        Audio.musicOn and { 255, 226, 160, 255 } or { 160, 154, 160, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("tg_music", tx, ty, tw2, th2)

    local sx = tx + tw2 + gap
    Rect(vg, sx, ty, tw2, th2, Audio.sfxOn and { 70, 54, 30 } or { 34, 30, 36 }, 245)
    Frame(vg, sx, ty, tw2, th2, Audio.sfxOn and { 235, 196, 118 } or { 110, 104, 110 })
    Text(vg, sx + tw2 / 2, ty + th2 / 2, Audio.sfxOn and "音效 开" or "音效 关", 18,
        Audio.sfxOn and { 255, 226, 160, 255 } or { 160, 154, 160, 255 },
        NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    AddButton("tg_sfx", sx, ty, tw2, th2)

    Text(vg, View.designW / 2, by + bh + 26, "点击任意处开始", 16,
        { 226, 210, 186, 210 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
    Text(vg, View.designW / 2, View.designH - 44, "自动战斗 · 自动存档 · 竖屏挂机", 14,
        { 200, 190, 180, 190 }, NVG_ALIGN_CENTER + NVG_ALIGN_MIDDLE)
end

--------------------------------------------------------------------------- entry

---@param vg NVGContextWrapper
---@param world World
function View.Draw(vg, world)
    View.buttons = {}
    if View.rebirthArmT > 0 then
        View.rebirthArmT = View.rebirthArmT - 1 / 60
    end
    if View.clearArmT > 0 then
        View.clearArmT = View.clearArmT - 1 / 60
    end
    if View.toastT > 0 then
        View.toastT = View.toastT - 1 / 60
    end

    nvgSave(vg)
    local sh = world.shake or 0
    if sh > 0 then
        local amp = sh * 30
        nvgTranslate(vg, (math.random() - 0.5) * amp, (math.random() - 0.5) * amp)
    end
    if View.title then
        DrawTitle(vg)
        nvgRestore(vg)
        return
    end
    DrawBackground(vg, world)
    DrawBattle(vg, world)
    DrawTopBar(vg, world)
    DrawHud(vg, world)
    if world.floorFlash and world.floorFlash > 0 then
        Rect(vg, 0, 0, View.designW, View.designH, { 255, 244, 220 }, math.floor(70 * (world.floorFlash / 0.35)))
    end
    if View.offline ~= nil then
        DrawOffline(vg, world)
    elseif View.paused then
        DrawPauseOverlay(vg, world)
    elseif View.panelOpen then
        local ok, err = pcall(DrawPanel, vg, world)
        if not ok then
            print("[View] panel draw failed: " .. tostring(err))
            View.panelOpen = false
            View.toast = "面板渲染出错，已自动关闭"
            View.toastT = 2
        end
    end
    nvgRestore(vg)
end

---@param world World
---@param x number
---@param y number
---@return boolean
function View.OnPointer(world, x, y)
    -- 标题页：点到开关就切开关，点其他任何地方都直接开始（容错，避免按钮没点准）
    if View.title then
        local hitToggle = false
        for i = #View.buttons, 1, -1 do
            local tb = View.buttons[i]
            if x >= tb.x and x <= tb.x + tb.w and y >= tb.y and y <= tb.y + tb.h then
                if tb.id == "tg_music" then
                    Audio.SetMusic(not Audio.musicOn)
                    hitToggle = true
                elseif tb.id == "tg_sfx" then
                    Audio.SetSfx(not Audio.sfxOn)
                    hitToggle = true
                end
                break
            end
        end
        if not hitToggle then
            View.StartGame()
        end
        return true
    end
    if View.offline ~= nil then
        for i = #View.buttons, 1, -1 do
            local ob = View.buttons[i]
            if ob.id == "claim_offline" and x >= ob.x and x <= ob.x + ob.w and y >= ob.y and y <= ob.y + ob.h then
                world.gold = world.gold + View.offline.gold
                world.souls = world.souls + View.offline.souls
                View.toast = string.format("+%d 金币  +%d 魂", View.offline.gold, View.offline.souls)
                View.toastT = 1.6
                View.offline = nil
                Audio.Play("coin")
                return true
            end
        end
        return true
    end
    for i = #View.buttons, 1, -1 do
        local b = View.buttons[i]
        if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then
            if b.id == "upgrade" then
                View.panelOpen = true
                View.panelTab = "attr"
                return true
            elseif b.id == "toggle_advance" then
                world.autoAdvance = not world.autoAdvance
                View.toast = world.autoAdvance and "自动推层：开" or "自动推层：关（在本层刷资源）"
                View.toastT = 1.2
                return true
            elseif b.id == "menu" then
                View.paused = true
                View.panelOpen = false
                return true
            elseif b.id == "resume" then
                View.paused = false
                return true
            elseif b.id == "ad_support" then
                Ads.Show(world, function(ok, msg)
                    if ok then
                        local gold, souls = world:GrantAdReward()
                        View.toast = string.format("感谢支持！+%d 金币  +%d 魂", gold, souls)
                        View.toastT = 2.4
                        Audio.Play("coin")
                    else
                        View.toast = msg
                        View.toastT = 2.0
                    end
                end)
                return true
            elseif b.id == "pm_music" then
                Audio.SetMusic(not Audio.musicOn)
                return true
            elseif b.id == "pm_sfx" then
                Audio.SetSfx(not Audio.sfxOn)
                return true
            elseif b.id == "pm_clear" then
                if View.clearArmT > 0 then
                    Save.Clear()
                    if View.onCleared then
                        View.onCleared()
                    end
                    View.clearArmT = 0
                    View.paused = false
                else
                    View.clearArmT = 3
                end
                return true
            elseif b.id == "rebirth" then
                if world:CanRebirth() then
                    if View.rebirthArmT > 0 then
                        world:TryRebirth()
                        View.rebirthArmT = 0
                    else
                        View.rebirthArmT = 3
                    end
                end
                return true
            elseif string.sub(b.id, 1, 4) == "tab_" then
                View.panelTab = string.sub(b.id, 5)
                return true
            elseif b.id == "close" then
                View.panelOpen = false
                return true
            elseif b.id == "revive" then
                world:Revive()
                View.panelOpen = false
                return true
            elseif b.id == "retreat" then
                world:Retreat()
                View.panelOpen = false
                return true
            elseif string.sub(b.id, 1, 4) == "enh_" then
                local slot = string.sub(b.id, 5)
                if world:TryEnhance(slot) then
                    View.toast = "强化成功"
                else
                    View.toast = "金币不足"
                end
                View.toastT = 0.9
                return true
            elseif string.sub(b.id, 1, 4) == "skl_" then
                local sid = string.sub(b.id, 5)
                if world:TryUpgradeSkill(sid) then
                    View.toast = "技能提升"
                elseif (world.skillLv[sid] or 1) >= C.SKILL_MAX_LV then
                    View.toast = "已经满级"
                else
                    View.toast = "魂不足"
                end
                View.toastT = 0.9
                return true
            elseif string.sub(b.id, 1, 3) == "up_" then
                local statId = string.sub(b.id, 4)
                if world:TryUpgrade(statId) then
                    View.toast = "升级成功"
                    View.toastT = 0.9
                else
                    View.toast = "金币不足"
                    View.toastT = 0.9
                end
                return true
            elseif string.sub(b.id, 1, 6) == "skill_" then
                local sid = string.sub(b.id, 7)
                if not world:TryCast(sid) then
                    if (world.cd[sid] or 0) > 0 then
                        View.toast = "技能冷却中"
                    elseif world.enemy == nil then
                        View.toast = "没有目标"
                    else
                        View.toast = "能量不足"
                    end
                    View.toastT = 1.0
                end
                return true
            end
        end
    end
    return false
end

return View
