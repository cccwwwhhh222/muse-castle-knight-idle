-- 全局数值与配置
local C = {}

C.DESIGN_W = 540
C.MIN_H = 960
C.TITLE = "暮色城堡：骑士挂机"

-- 主角基础属性
C.HERO = {
    hp = 150,
    atk = 30,
    atkSpeed = 1.0,   -- 次/秒
    block = 0.05,
    crit = 0.05,
    critDmg = 1.5,
    def = 0,
}

-- 每级成长
C.GROWTH = {
    atk = 0.06,       -- 每级 +6% 攻击（乘算）
    hp = 0.05,        -- 每级 +5% 生命（乘算）
    def = 3,          -- 每级 +3 防御
    atkSpeed = 0.03,  -- 每级 +3% 攻速
    block = 0.005,    -- 每级 +0.5% 格挡
}

C.BLOCK_CAP = 0.50

-- 升级消耗：cost = base * growth^level
C.UPGRADES = {
    { id = "atk",   name = "攻击力", icon = "icons_a_03", base = 50,  growth = 1.17, stat = "攻击 +6%" },
    { id = "hp",    name = "生命值", icon = "icons_a_02", base = 40,  growth = 1.15, stat = "生命 +5%" },
    { id = "def",   name = "防御力", icon = "icons_b_06", base = 60,  growth = 1.20, stat = "防御 +3" },
    { id = "spd",   name = "攻击速度", icon = "icons_a_07", base = 80,  growth = 1.22, stat = "攻速 +3%" },
    { id = "block", name = "格挡率", icon = "icons_a_04", base = 100, growth = 1.25, stat = "格挡 +0.5%" },
}

-- 怪物数值公式
C.ENEMY = {
    hp = 70,
    hpGrowth = 1.105,
    atk = 5,
    atkGrowth = 1.09,
    gold = 18,
    goldGrowth = 1.18,
    interval = 1.6,     -- 攻击间隔（秒）
    bossHpMul = 3.2,
    bossGoldMul = 10,
    eliteHpMul = 2.5,
}

-- 技能
C.SKILLS = {
    { id = "bash",  name = "盾击",     icon = "icons_a_04", cooldown = 12 },
    { id = "whirl", name = "旋风斩",   icon = "icons_a_03", cooldown = 15 },
    { id = "holy",  name = "圣光护体", icon = "icons_b_06", cooldown = 25 },
}
C.SKILL_CD = { bash = 12, whirl = 15, holy = 25 }
C.SKILL_COST = { bash = 40, whirl = 60, holy = 50 }
C.ENERGY_REGEN = 7
C.SKILL_HOLY_REDUCE = 0.4
C.SKILL_HOLY_TIME = 5
C.SKILL_MAX_LV = 10
C.SKILL_UPGRADE_BASE = 5      -- 魂：cost = base * growth^(lv-1)
C.SKILL_UPGRADE_GROWTH = 1.6

-- 装备品质
C.QUALITY = {
    { name = "普通", color = { 200, 200, 205 } },
    { name = "精良", color = { 120, 220, 120 } },
    { name = "稀有", color = { 110, 180, 255 } },
    { name = "史诗", color = { 200, 140, 255 } },
    { name = "传说", color = { 255, 190, 90 } },
}
C.QUALITY_MUL = { 1, 1.6, 2.4, 3.4, 4.6 }

-- 四件装备
C.EQUIP = {
    weapon = { name = "长剑",     icon = "icons_b_07", base = 6,    kind = "atk",   cost = 40 },
    shield = { name = "盾牌",     icon = "icons_a_04", base = 0.015, kind = "block", cost = 50 },
    armor  = { name = "铁甲",     icon = "icons_b_05", base = 5,    kind = "def",   cost = 55 },
    helmet = { name = "铁头盔",   icon = "icons_a_05", base = 25,   kind = "hp",    cost = 45 },
}
C.EQUIP_ORDER = { "weapon", "shield", "armor", "helmet" }
C.EQUIP_ENHANCE_GROWTH = 1.25
C.EQUIP_ENHANCE_STEP = 0.08
C.EQUIP_BOSS_DROP_CHANCE = 0.7

-- 楼层节奏
C.WAVES_MIN = 3
C.WAVES_MAX = 5
C.FLOOR_HEAL = 0.30   -- 过层回血比例
C.FLOOR_CLEAR_BONUS = 2.0   -- 通关一层额外金币（按该层单只怪金币的倍率）
C.WAVE_HEAL = 0.10    -- 过波回血比例
C.MAX_FLOOR = 100

-- 离线收益（挂机）
C.OFFLINE_RATE = 0.5        -- 离线金币按在线效率的 50% 计算
C.OFFLINE_SOUL_RATE = 0.15  -- 每次击杀折算的魂
C.OFFLINE_MAX_HOURS = 8     -- 最多累计 8 小时
C.OFFLINE_MIN_SECONDS = 120 -- 少于 2 分钟不弹窗
C.OFFLINE_FULL_SECONDS = 7200 -- 前 2 小时按全额效率计算，之后减半

-- 转生（永久加成，重置楼层/金币/属性/装备）
C.REBIRTH = {
    minFloor = 30,      -- 最高层达到 30 层才能转生
    soulBase = 30,      -- 基础魂奖励
    soulPer = 3,        -- 每超出 1 层额外魂
    soulPerBirth = 0.5, -- 每次转生后魂奖励 +50%
    dmgPer = 0.06,      -- 每次转生全局伤害 +6%
    hpPer = 0.04,       -- 每次转生全局生命 +4%
}

C.COLORS = {
    gold = { 255, 206, 84, 255 },
    soul = { 140, 210, 255, 255 },
    white = { 245, 245, 250, 255 },
    dim = { 170, 170, 185, 255 },
    hp = { 214, 62, 62, 255 },
    enemyHp = { 226, 74, 74, 255 },
    energy = { 84, 190, 255, 255 },
    good = { 126, 230, 126, 255 },
    bad = { 255, 120, 110, 255 },
}

return C
