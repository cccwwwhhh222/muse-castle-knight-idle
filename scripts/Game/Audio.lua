-- 音频播放（BGM + 音效）
local Audio = {}

Audio.musicOn = true
Audio.sfxOn = true

---@type Scene|nil
local scene_
---@type Sound|nil
local bgm_
---@type SoundSource|nil
local musicSource_
---@type table<string, Sound>
local sounds_ = {}
---@type table<string, SoundSource>
local sources_ = {}
local ready_ = false
local sfxCount_ = 0
local SFX_TOTAL = 6

local SFX_FILES = {
    hit = "Audio/sfx/sfx_hit.mp3",
    block = "Audio/sfx/sfx_block.mp3",
    coin = "Audio/sfx/sfx_coin.mp3",
    levelup = "Audio/sfx/sfx_levelup.mp3",
    skill = "Audio/sfx/sfx_skill.mp3",
    boss = "Audio/sfx/sfx_boss.mp3",
}

---@param name string
---@param path string
local function LoadSfx(name, path)
    if sounds_[name] ~= nil or scene_ == nil then
        return
    end
    local s = cache:GetResource("Sound", path)
    if s == nil then
        return
    end
    sounds_[name] = s
    local node = scene_:CreateChild("Sfx_" .. name)
    local src = node:CreateComponent("SoundSource")
    src.soundType = SOUND_EFFECT
    sources_[name] = src
    sfxCount_ = sfxCount_ + 1
end

function Audio.Init()
    if ready_ then
        return
    end
    scene_ = Scene()

    local bgm = cache:GetResource("Sound", "Audio/bgm_battle.mp3")
    if bgm ~= nil then
        bgm.looped = true
        bgm_ = bgm
        local node = scene_:CreateChild("Bgm")
        local src = node:CreateComponent("SoundSource")
        src.soundType = SOUND_MUSIC
        musicSource_ = src
    end

    for name, path in pairs(SFX_FILES) do
        LoadSfx(name, path)
    end

    ready_ = true
    print("[Audio] init bgm=" .. tostring(bgm_ ~= nil) .. " sfx=" .. tostring(sfxCount_))
end

-- 资源可能晚于 Start 才下载完，播放前补一次加载
function Audio.EnsureLoaded()
    if scene_ == nil then
        return
    end
    if bgm_ == nil then
        local bgm = cache:GetResource("Sound", "Audio/bgm_battle.mp3")
        if bgm ~= nil then
            bgm.looped = true
            bgm_ = bgm
            local node = scene_:CreateChild("Bgm")
            local src = node:CreateComponent("SoundSource")
            src.soundType = SOUND_MUSIC
            musicSource_ = src
        end
    end
    if sfxCount_ < SFX_TOTAL then
        for name, path in pairs(SFX_FILES) do
            LoadSfx(name, path)
        end
    end
end

function Audio.StartMusic()
    Audio.EnsureLoaded()
    if musicSource_ ~= nil and bgm_ ~= nil and Audio.musicOn then
        musicSource_:Play(bgm_, 0, 0.4)
    end
end

function Audio.StopMusic()
    if musicSource_ ~= nil then
        musicSource_:Stop()
    end
end

---@param name string
function Audio.Play(name)
    if not Audio.sfxOn then
        return
    end
    if sources_[name] == nil then
        Audio.EnsureLoaded()
    end
    local src = sources_[name]
    local s = sounds_[name]
    if src ~= nil and s ~= nil then
        src:Play(s, 0, 0.85)
    end
end

---@param on boolean
function Audio.SetMusic(on)
    Audio.musicOn = on
    if on then
        Audio.StartMusic()
    else
        Audio.StopMusic()
    end
end

---@param on boolean
function Audio.SetSfx(on)
    Audio.sfxOn = on
end

return Audio
