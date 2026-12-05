-- 战斗与成长模拟
local Config = require "Game.Config"
local Audio = require "Game.Audio"

local C = Config

---@param n number
---@return string
local function FormatNum(n)
    n = math.floor(n)
    if n >= 10000 then
        return string.format("%.1fK", n / 1000)
    end
    return tostring(n)
end

---@class Enemy
---@field kind string
---@field hp number
---@field maxHp number
---@field atk number
---@field interval number
---@field atkTimer number
---@field gold integer
---@field souls integer
---@field hurtT number
---@field atkT number
---@field spawnT number
---@field stunT number
---@field skillT number

---@class DamageNumber
---@field x number
---@field y number
---@field text string
---@field t number
---@field color integer[]
---@field size number

---@class Fx
---@field name string
---@field x number
---@field y number
---@field t number
---@field dur number
---@field size number

---@class World
local World = {}
World.__index = World

---@return World
function World.new()
    local self = setmetatable({}, World)
    self.floor = 1
    self.rebirths = 0
    self.maxFloor = 1
    self.bestFloor = 1
    self.autoAdvance = true
    self.wave = 1
    self.waveTotal = 4
    self.gold = 0
    self.souls = 0
    ---@type table<string, integer>
    self.levels = { atk = 0, hp = 0, def = 0, spd = 0, block = 0 }
    ---@type table<string, { q: integer, lv: integer }>
    self.equip = {
        weapon = { q = 1, lv = 0 },
        shield = { q = 1, lv = 0 },
        armor = { q = 1, lv = 0 },
        helmet = { q = 1, lv = 0 },
    }
    ---@type table<string, integer>
    self.skillLv = { bash = 1, whirl = 1, holy = 1 }
    self.heroHp = 150
    self.enemy = nil
    self.dead = false
    self.deathTimer = 0
    self.heroAtkTimer = 0.6
    self.spawnTimer = 0.4
    self.time = 0
    self.heroAtkT = 0
    self.heroHurtT = 0
    self.heroCastT = 0
    self.shake = 0
    self.energy = 0
    self.maxEnergy = 100
    self.shieldT = 0
    self.holyReduce = C.SKILL_HOLY_REDUCE
    self.blockFx = 0
    self.dropText = ""
    self.dropT = 0
    self.floorFlash = 0
    ---@type table<string, number>
    self.cd = { bash = 0, whirl = 0, holy = 0 }
    ---@type DamageNumber[]
    self.numbers = {}
    ---@type Fx[]
    self.fx = {}
    self.banner = ""
    self.bannerT = 0
    self.totalKills = 0
    self.bossSkillName = ""
    self.bossSkillT = 0
    self.heroHp = self:HeroMaxHp()
    self:RollWaveCount()
    self:SpawnEnemy()
    return self
end

--------------------------------------------------------------------------- stats

---@param slot string
---@return number
function World:EquipValue(slot)
    local cfg = C.EQUIP[slot]
    local e = self.equip[slot]
    if cfg == nil or e == nil then
        return 0
    end
    return cfg.base * C.QUALITY_MUL[e.q] * (1 + C.EQUIP_ENHANCE_STEP * e.lv)
end

---@param slot string
---@return integer
function World:EnhanceCost(slot)
    local cfg = C.EQUIP[slot]
    local e = self.equip[slot]
    return math.floor(cfg.cost * C.EQUIP_ENHANCE_GROWTH ^ e.lv * e.q)
end

---@param slot string
---@return boolean
function World:TryEnhance(slot)
    local cost = self:EnhanceCost(slot)
    if self.gold < cost then
        return false
    end
    self.gold = self.gold - cost
    local oldMax = self:HeroMaxHp()
    self.equip[slot].lv = self.equip[slot].lv + 1
    Audio.Play("levelup")
    if slot == "helmet" then
        self.heroHp = self.heroHp + (self:HeroMaxHp() - oldMax)
    end
    return true
end

---@param id string
---@return integer
function World:SkillUpgradeCost(id)
    local lv = self.skillLv[id] or 1
    return math.floor(C.SKILL_UPGRADE_BASE * C.SKILL_UPGRADE_GROWTH ^ (lv - 1))
end

---@param id string
---@return boolean
function World:TryUpgradeSkill(id)
    local lv = self.skillLv[id] or 1
    if lv >= C.SKILL_MAX_LV then
        return false
    end
    local cost = self:SkillUpgradeCost(id)
    if self.souls < cost then
        return false
    end
    self.souls = self.souls - cost
    self.skillLv[id] = lv + 1
    Audio.Play("levelup")
    return true
end

---@param id string
---@return number
function World:SkillCooldown(id)
    local lv = (self.skillLv[id] or 1) - 1
    return math.max(4, C.SKILL_CD[id] - 0.4 * lv)
end

---@param id string
---@return number
function World:GlobalDmgMul()
    return 1 + C.REBIRTH.dmgPer * self.rebirths
end

---@return number
function World:GlobalHpMul()
    return 1 + C.REBIRTH.hpPer * self.rebirths
end

---@return number
function World:HeroMaxHp()
    local base = C.HERO.hp + self:EquipValue("helmet")
    return base * (1 + C.GROWTH.hp) ^ self.levels.hp * self:GlobalHpMul()
end

---@return number
function World:HeroAtk()
    local base = C.HERO.atk + self:EquipValue("weapon")
    return base * (1 + C.GROWTH.atk) ^ self.levels.atk * self:GlobalDmgMul()
end

---@return number
function World:HeroDef()
    return C.HERO.def + C.GROWTH.def * self.levels.def + self:EquipValue("armor")
end

---@return number
function World:HeroAtkSpeed()
    return C.HERO.atkSpeed * (1 + C.GROWTH.atkSpeed * self.levels.spd)
end

---@return number
function World:HeroBlock()
    return math.min(C.BLOCK_CAP, C.HERO.block + C.GROWTH.block * self.levels.block + self:EquipValue("shield"))
end

---@return number
function World:AtkInterval()
    return 1 / self:HeroAtkSpeed()
end

---@return number
function World:DefReduction()
    local def = self:HeroDef()
    return def / (def + 100 + self.floor * 20)
end

---@return number
function World:HeroDps()
    local crit = 1 + C.HERO.crit * (C.HERO.critDmg - 1)
    return self:HeroAtk() * self:HeroAtkSpeed() * crit
end

---@param id string
---@return integer
function World:UpgradeCost(id)
    for _, up in ipairs(C.UPGRADES) do
        if up.id == id then
            return math.floor(up.base * up.growth ^ self.levels[id])
        end
    end
    return 0
end

---@param id string
---@return boolean
function World:TryUpgrade(id)
    local cost = self:UpgradeCost(id)
    if self.gold < cost then
        return false
    end
    self.gold = self.gold - cost
    local oldMax = self:HeroMaxHp()
    self.levels[id] = self.levels[id] + 1
    if id == "hp" then
        self.heroHp = self.heroHp + (self:HeroMaxHp() - oldMax)
    end
    Audio.Play("levelup")
    return true
end

--------------------------------------------------------------------------- enemies

function World:RollWaveCount()
    if self:IsBossFloor() then
        self.waveTotal = 1
        return
    end
    self.waveTotal = C.WAVES_MIN + math.random(0, C.WAVES_MAX - C.WAVES_MIN)
end

---@return boolean
function World:IsBossFloor()
    return self.floor % 10 == 0
end

---@return boolean
function World:IsEliteFloor()
    return self.floor % 5 == 0 and not self:IsBossFloor()
end

function World:SpawnEnemy()
    local f = self.floor
    local hp = C.ENEMY.hp * C.ENEMY.hpGrowth ^ (f - 1)
    local atk = C.ENEMY.atk * C.ENEMY.atkGrowth ^ (f - 1)
    local gold = C.ENEMY.gold * C.ENEMY.goldGrowth ^ (f - 1)
    local kind = "minion"
    if self:IsBossFloor() then
        hp = hp * C.ENEMY.bossHpMul
        gold = gold * C.ENEMY.bossGoldMul
        atk = atk * 1.3
        kind = "boss"
    elseif self:IsEliteFloor() and self.wave == self.waveTotal then
        hp = hp * C.ENEMY.eliteHpMul
        gold = gold * 2
        atk = atk * 1.15
        kind = "elite"
    end
    ---@type Enemy
    local e = {
        kind = kind,
        hp = math.floor(hp),
        maxHp = math.floor(hp),
        atk = math.floor(atk),
        interval = C.ENEMY.interval,
        atkTimer = 1.4,
        gold = math.floor(gold),
        souls = (kind == "boss") and 10 or (kind == "elite" and 3 or 1),
        hurtT = 0,
        atkT = 0,
        spawnT = 0.3,
        stunT = 0,
        skillT = 5.0,
    }
    self.enemy = e
end

--------------------------------------------------------------------------- feedback

---@param amount number
---@param x number
---@param y number
---@param color integer[]
---@param scale number|nil
function World:AddNumber(amount, x, y, color, scale)
    self.numbers[#self.numbers + 1] = {
        x = x + (math.random() - 0.5) * 30,
        y = y,
        text = tostring(math.floor(amount + 0.5)),
        t = 0.85,
        color = color,
        size = scale or 1,
    }
end

---@param name string
---@param x number
---@param y number
---@param dur number
---@param size number|nil
function World:AddFx(name, x, y, dur, size)
    self.fx[#self.fx + 1] = { name = name, x = x, y = y, t = dur, dur = dur, size = size or 1 }
end

--------------------------------------------------------------------------- combat

function World:HeroStrike()
    local e = self.enemy
    if e == nil then
        return
    end
    local dmg = self:HeroAtk()
    local crit = math.random() < C.HERO.crit
    if crit then
        dmg = dmg * C.HERO.critDmg
    end
    dmg = dmg * (0.9 + math.random() * 0.2)
    e.hp = e.hp - dmg
    e.hurtT = 0.12
    self.heroAtkT = 0.34
    self:AddFx("fx_sheet_01", 380, 470, 0.22, 0.38)
    Audio.Play("hit")
    ---@type integer[]
    local col = { 255, 240, 235, 255 }
    if crit then
        col = { 255, 226, 120, 255 }
    end
    self:AddNumber(dmg, 400, 330, col, crit and 1.35 or 1.0)
    if crit then
        self.shake = 0.12
    end
    if e.hp <= 0 then
        self:OnEnemyDeath()
    end
end

function World:OnEnemyDeath()
    local e = self.enemy
    if e == nil then
        return
    end
    self.gold = self.gold + e.gold
    self.souls = self.souls + e.souls
    Audio.Play("coin")
    self.totalKills = self.totalKills + 1
    self.energy = math.min(self.maxEnergy, self.energy + 6)
    self:AddNumber(e.gold, 300, 300, { 255, 206, 84, 255 }, 1.0)
    self:AddFx("fx_sheet_03", 392, 500, 0.5, 0.5)
    if e.kind == "boss" then
        self:AddFx("fx_sheet_04", 392, 480, 0.8, 1.2)
        self:OnBossDrop()
    end
    self.enemy = nil
    self.spawnTimer = 0.4

    if self.wave < self.waveTotal then
        self.wave = self.wave + 1
        self.heroHp = math.min(self:HeroMaxHp(), self.heroHp + self:HeroMaxHp() * C.WAVE_HEAL)
    else
        self:NextFloor()
    end
end

function World:OnBossDrop()
    ---@type string[]
    local pool = {}
    for _, slot in ipairs(C.EQUIP_ORDER) do
        if self.equip[slot].q < 5 then
            pool[#pool + 1] = slot
        end
    end
    if #pool > 0 and math.random() < C.EQUIP_BOSS_DROP_CHANCE then
        local slot = pool[math.random(1, #pool)]
        self.equip[slot].q = self.equip[slot].q + 1
        local q = C.QUALITY[self.equip[slot].q]
        self.dropText = q.name .. "·" .. C.EQUIP[slot].name
        self.dropT = 3.0
        self.banner = "获得 " .. self.dropText
        self.bannerT = 1.8
    else
        self.souls = self.souls + 20
    end
end

function World:NextFloor()
    self.maxFloor = math.max(self.maxFloor, self.floor)
    self.bestFloor = math.max(self.bestFloor or 1, self.floor)
    -- 通关当前层的额外奖励
    local bonus = math.floor(C.ENEMY.gold * C.ENEMY.goldGrowth ^ (self.floor - 1) * C.FLOOR_CLEAR_BONUS)
    self.gold = self.gold + bonus
    self.heroHp = math.min(self:HeroMaxHp(), self.heroHp + self:HeroMaxHp() * C.FLOOR_HEAL)
    if not self.autoAdvance then
        -- 停在当前层反复刷资源
        self.wave = 1
        self:RollWaveCount()
        self.banner = "继续刷第 " .. tostring(self.floor) .. " 层  +" .. FormatNum(bonus) .. " 金币"
        self.bannerT = 1.4
        self.spawnTimer = 0.4
        self.enemy = nil
        self.floorFlash = 0.2
        return
    end
    if self.floor >= C.MAX_FLOOR then
        self.floor = C.MAX_FLOOR
        self.wave = self.waveTotal
        self.banner = "已抵达城堡顶层"
    else
        self.floor = self.floor + 1
        self.wave = 1
        self:RollWaveCount()
        if self.floor % 10 == 0 then
            self.banner = "BOSS · 吸血鬼伯爵"
        else
            self.banner = "通关 " .. tostring(self.floor - 1) .. " 层  +" .. FormatNum(bonus) .. " 金币"
        end
    end
    self.bannerT = 1.8
    Audio.Play("levelup")
    self.spawnTimer = 0.5
    self.enemy = nil
    self.floorFlash = 0.35
end

---@param raw number
---@return number, boolean
function World:Mitigate(raw)
    local dmg = raw * (1 - self:DefReduction())
    local blocked = math.random() < self:HeroBlock()
    if blocked then
        dmg = dmg * 0.5
        self.blockFx = 0.25
        Audio.Play("block")
    end
    if self.shieldT > 0 then
        dmg = dmg * (1 - (self.holyReduce or C.SKILL_HOLY_REDUCE))
    end
    return math.max(1, dmg), blocked
end

function World:EnemyStrike()
    local e = self.enemy
    if e == nil then
        return
    end
    local dmg, blocked = self:Mitigate(e.atk * (0.9 + math.random() * 0.2))
    self.heroHp = self.heroHp - dmg
    self.heroHurtT = 0.14
    self.shake = 0.16
    ---@type integer[]
    local col = { 255, 110, 100, 255 }
    if blocked then
        col = { 150, 200, 255, 255 }
    elseif self.shieldT > 0 then
        col = { 255, 220, 140, 255 }
    end
    self:AddNumber(dmg, 150, 330, col, blocked and 1.15 or 1.0)
    if self.heroHp <= 0 then
        self.heroHp = 0
        self.dead = true
        self.banner = "被击败了"
        self.bannerT = 2.0
    end
end

---@param name string
---@param dmg number
function World:BossStrike(name, dmg)
    local e = self.enemy
    if e == nil then
        return
    end
    local final, blocked = self:Mitigate(dmg)
    self.heroHp = self.heroHp - final
    self.heroHurtT = 0.2
    self.shake = 0.3
    ---@type integer[]
    local col = { 255, 90, 90, 255 }
    if blocked then
        col = { 150, 200, 255, 255 }
    end
    self:AddNumber(final, 150, 320, col, 1.3)
    self.bossSkillName = name
    self.bossSkillT = 1.2
    if self.heroHp <= 0 then
        self.heroHp = 0
        self.dead = true
        self.banner = "被击败了"
        self.bannerT = 2.0
    end
end

--------------------------------------------------------------------------- skills

---@param id string
---@return boolean
function World:SkillReady(id)
    return (self.cd[id] or 0) <= 0 and self.energy >= (C.SKILL_COST[id] or 0)
end

---@param id string
---@return boolean
function World:TryCast(id)
    local e = self.enemy
    if e == nil or self.dead then
        return false
    end
    if not self:SkillReady(id) then
        return false
    end
    local cost = C.SKILL_COST[id] or 0
    self.energy = self.energy - cost
    self.cd[id] = self:SkillCooldown(id)
    self.heroCastT = 0.35
    Audio.Play("skill")
    local slv = (self.skillLv[id] or 1) - 1

    if id == "bash" then
        local dmg = self:HeroAtk() * (1.5 + 0.12 * slv)
        e.hp = e.hp - dmg
        e.hurtT = 0.15
        e.stunT = 1.0
        e.atkTimer = math.max(e.atkTimer, 1.0)
        self.shake = 0.2
        self:AddNumber(dmg, 400, 330, { 200, 220, 255, 255 }, 1.4)
        self:AddFx("fx_sheet_02", 382, 470, 0.35, 0.75)
    elseif id == "whirl" then
        local total = 0
        for i = 1, 3 do
            local dmg = self:HeroAtk() * (0.8 + 0.08 * slv)
            total = total + dmg
            self:AddNumber(dmg, 400 + (i - 2) * 26, 330 + (i - 1) * 18, { 255, 230, 190, 255 }, 1.1)
        end
        e.hp = e.hp - total
        e.hurtT = 0.2
        self.shake = 0.22
        self:AddFx("fx_sheet_01", 360, 460, 0.4, 0.8)
    elseif id == "holy" then
        self.shieldT = C.SKILL_HOLY_TIME + 0.3 * slv
        self.holyReduce = math.min(0.7, C.SKILL_HOLY_REDUCE + 0.02 * slv)
        self:AddFx("fx_sheet_02", 158, 500, 0.6, 0.85)
    end

    if e.hp <= 0 then
        self:OnEnemyDeath()
    end
    return true
end

function World:Retreat()
    if self.floor > 1 then
        self.floor = self.floor - 1
    end
    self.wave = 1
    self:RollWaveCount()
    self.heroHp = self:HeroMaxHp()
    self.dead = false
    self.enemy = nil
    self.spawnTimer = 0.5
    self.energy = math.max(self.energy, 30)
    self.banner = "退回第 " .. tostring(self.floor) .. " 层"
    self.bannerT = 1.5
end

function World:Revive()
    self.dead = false
    self.heroHp = self:HeroMaxHp()
    self.wave = 1
    self:RollWaveCount()
    self.enemy = nil
    self.spawnTimer = 0.5
    self.energy = 40
    self.banner = "重新挑战第 " .. tostring(self.floor) .. " 层"
    self.bannerT = 1.5
end

--------------------------------------------------------------------------- update

---@param dt number
function World:Update(dt)
    if dt > 0.1 then
        dt = 0.1
    end
    self.time = self.time + dt
    if self.shake > 0 then self.shake = self.shake - dt end
    if self.heroAtkT > 0 then self.heroAtkT = self.heroAtkT - dt end
    if self.heroHurtT > 0 then self.heroHurtT = self.heroHurtT - dt end
    if self.heroCastT > 0 then self.heroCastT = self.heroCastT - dt end
    if self.bannerT > 0 then self.bannerT = self.bannerT - dt end
    if self.floorFlash > 0 then self.floorFlash = self.floorFlash - dt end
    if self.blockFx > 0 then self.blockFx = self.blockFx - dt end
    if self.bossSkillT > 0 then self.bossSkillT = self.bossSkillT - dt end
    if self.shieldT > 0 then self.shieldT = self.shieldT - dt end
    for k, v in pairs(self.cd) do
        if v > 0 then
            self.cd[k] = math.max(0, v - dt)
        end
    end

    if self.dead then
        self.deathTimer = self.deathTimer + dt
        self:UpdateNumbers(dt)
        return
    end

    self.energy = math.min(self.maxEnergy, self.energy + C.ENERGY_REGEN * dt)

    local e = self.enemy
    if e ~= nil then
        if e.spawnT > 0 then
            e.spawnT = e.spawnT - dt
        else
            if e.stunT > 0 then
                e.stunT = e.stunT - dt
            elseif e.atkT > 0 then
                e.atkT = e.atkT - dt
            end

            self.heroAtkTimer = self.heroAtkTimer - dt
            if self.heroAtkTimer <= 0 then
                self.heroAtkTimer = self:AtkInterval()
                self:HeroStrike()
                e = self.enemy
            end

            if e ~= nil then
                if e.hurtT > 0 then e.hurtT = e.hurtT - dt end
                if e.stunT <= 0 then
                    e.atkTimer = e.atkTimer - dt
                    if e.atkTimer <= 0 then
                        e.atkTimer = e.interval
                        e.atkT = 0.4
                        self:EnemyStrike()
                    end
                end
                if e.kind == "boss" and e.stunT <= 0 then
                    e.skillT = e.skillT - dt
                    if e.skillT <= 0 then
                        e.skillT = 6.5
                        Audio.Play("boss")
                        local pick = math.random(1, 3)
                        if pick == 1 then
                            self:BossStrike("蝙蝠群", e.atk * 2.0)
                            self:AddFx("fx_sheet_04", 392, 430, 0.7, 1.0)
                        elseif pick == 2 then
                            self:BossStrike("血之吮吸", e.atk * 1.4)
                            e.hp = math.min(e.maxHp, e.hp + e.maxHp * 0.08)
                            self:AddNumber(e.maxHp * 0.08, 430, 300, { 120, 235, 140, 255 }, 1.0)
                        else
                            self:BossStrike("翅膀冲击", e.atk * 1.7)
                            self.shake = 0.35
                        end
                    end
                end
            end
        end
    else
        self.spawnTimer = self.spawnTimer - dt
        if self.spawnTimer <= 0 then
            self:SpawnEnemy()
        end
    end

-- 技能只由玩家点击释放（不再自动施放）

    self:UpdateNumbers(dt)
end

---@param dt number
function World:UpdateNumbers(dt)
    for i = #self.numbers, 1, -1 do
        local n = self.numbers[i]
        n.t = n.t - dt
        n.y = n.y - dt * 42
        if n.t <= 0 then
            table.remove(self.numbers, i)
        end
    end
    for i = #self.fx, 1, -1 do
        local f = self.fx[i]
        f.t = f.t - dt
        if f.t <= 0 then
            table.remove(self.fx, i)
        end
    end
end

---@return integer
function World:WavesLeft()
    return self.waveTotal - self.wave + 1
end

--------------------------------------------------------------------------- rebirth

---@return integer
function World:RebirthGain()
    if self.maxFloor < C.REBIRTH.minFloor then
        return 0
    end
    return math.floor((C.REBIRTH.soulBase + (self.maxFloor - C.REBIRTH.minFloor) * C.REBIRTH.soulPer) *
        (1 + C.REBIRTH.soulPerBirth * self.rebirths))
end

---@return boolean
function World:CanRebirth()
    return self.maxFloor >= C.REBIRTH.minFloor and self:RebirthGain() > 0
end

---@return boolean
function World:TryRebirth()
    if not self:CanRebirth() then
        return false
    end
    local gain = self:RebirthGain()
    self.souls = self.souls + gain
    self.rebirths = self.rebirths + 1
    self.floor = 1
    self.maxFloor = 1
    self.wave = 1
    self.gold = 0
    self.levels = { atk = 0, hp = 0, def = 0, spd = 0, block = 0 }
    for _, slot in ipairs(C.EQUIP_ORDER) do
        self.equip[slot].q = 1
        self.equip[slot].lv = 0
    end
    self.heroHp = self:HeroMaxHp()
    self.energy = 0
    self.autoAdvance = true
    self.enemy = nil
    self.spawnTimer = 0.5
    self.dead = false
    self.shieldT = 0
    self:RollWaveCount()
    self.banner = "转生完成  +" .. tostring(gain) .. " 魂"
    self.bannerT = 2.2
    self.floorFlash = 0.5
    Audio.Play("levelup")
    return true
end

--------------------------------------------------------------------------- ads

---@return integer, integer
function World:AdReward()
    local f = math.max(1, self.floor)
    local goldPer = C.ENEMY.gold * C.ENEMY.goldGrowth ^ (f - 1)
    local gold = math.max(300, math.floor(goldPer * 25))
    local souls = 2 + math.floor(f / 10)
    return gold, souls
end

---@return integer, integer
function World:GrantAdReward()
    local gold, souls = self:AdReward()
    self.gold = self.gold + gold
    self.souls = self.souls + souls
    return gold, souls
end

--------------------------------------------------------------------------- offline

---@param seconds number
---@return integer, integer, integer
function World:OfflineGain(seconds)
    local f = math.max(1, self.floor)
    local ehp = C.ENEMY.hp * C.ENEMY.hpGrowth ^ (f - 1)
    local goldPer = C.ENEMY.gold * C.ENEMY.goldGrowth ^ (f - 1)
    local dps = math.max(1, self:HeroDps())
    local killTime = math.max(2.5, math.min(45, ehp / dps))
    -- 前 2 小时按 50% 效率，超出部分效率减半，避免离线一晚直接跳过大量内容
    local eff = seconds
    if seconds > C.OFFLINE_FULL_SECONDS then
        eff = C.OFFLINE_FULL_SECONDS + (seconds - C.OFFLINE_FULL_SECONDS) * 0.5
    end
    local kills = math.floor(eff / (killTime + 1.2))
    local g = math.floor(goldPer * kills * C.OFFLINE_RATE)
    local s = math.floor(kills * C.OFFLINE_SOUL_RATE)
    return g, s, kills
end

--------------------------------------------------------------------------- save

---@return table
function World:ToSave()
    return {
        v = 1,
        floor = self.floor,
        wave = self.wave,
        waveTotal = self.waveTotal,
        gold = self.gold,
        souls = self.souls,
        levels = self.levels,
        equip = self.equip,
        skillLv = self.skillLv,
        kills = self.totalKills,
        playtime = math.floor(self.time),
        savedAt = os.time(),
        rebirths = self.rebirths,
        maxFloor = self.maxFloor,
        bestFloor = self.bestFloor or self.maxFloor,
        autoAdvance = self.autoAdvance,
    }
end

---@param d table|nil
---@return boolean
function World:ApplySave(d)
    if type(d) ~= "table" then
        return false
    end
    self.floor = math.max(1, math.min(C.MAX_FLOOR, math.floor(tonumber(d.floor) or 1)))
    self.wave = math.max(1, math.floor(tonumber(d.wave) or 1))
    self.gold = math.max(0, math.floor(tonumber(d.gold) or 0))
    self.souls = math.max(0, math.floor(tonumber(d.souls) or 0))
    self.totalKills = math.max(0, math.floor(tonumber(d.kills) or 0))
    self.rebirths = math.max(0, math.floor(tonumber(d.rebirths) or 0))
    if d.autoAdvance ~= nil then
        self.autoAdvance = d.autoAdvance and true or false
    end
    self.maxFloor = math.max(1, math.floor(tonumber(d.maxFloor) or 1))
    self.bestFloor = math.max(self.maxFloor, math.floor(tonumber(d.bestFloor) or 0))
    self.time = math.max(0, tonumber(d.playtime) or 0)
    if type(d.levels) == "table" then
        for _, up in ipairs(C.UPGRADES) do
            self.levels[up.id] = math.max(0, math.floor(tonumber(d.levels[up.id]) or 0))
        end
    end
    if type(d.equip) == "table" then
        for _, slot in ipairs(C.EQUIP_ORDER) do
            local e = d.equip[slot]
            if type(e) == "table" then
                self.equip[slot].q = math.max(1, math.min(5, math.floor(tonumber(e.q) or 1)))
                self.equip[slot].lv = math.max(0, math.floor(tonumber(e.lv) or 0))
            end
        end
    end
    if type(d.skillLv) == "table" then
        for _, s in ipairs(C.SKILLS) do
            self.skillLv[s.id] = math.max(1, math.min(C.SKILL_MAX_LV, math.floor(tonumber(d.skillLv[s.id]) or 1)))
        end
    end
    self:RollWaveCount()
    self.heroHp = self:HeroMaxHp()
    self.enemy = nil
    self.spawnTimer = 0.4
    self.dead = false
    self.banner = "欢迎回来 · 第 " .. tostring(self.floor) .. " 层"
    self.bannerT = 2.0
    return true
end

return World
