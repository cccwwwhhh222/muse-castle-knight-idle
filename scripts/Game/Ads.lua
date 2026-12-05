-- 激励视频广告封装：只走引擎文档里的 sdk:ShowRewardVideoAd
-- 规则：必须玩家主动点击、成功才发奖、失败不阻塞游戏、成功后进入冷却
local Ads = {}

Ads.busy = false

---@return boolean
function Ads.Available()
    return sdk ~= nil and type(sdk.ShowRewardVideoAd) == "function"
end

---@param world World
---@param onDone fun(ok: boolean, msg: string)
function Ads.Show(world, onDone)
    if Ads.busy then
        onDone(false, "广告正在加载，请稍候")
        return
    end
    if not Ads.Available() then
        onDone(false, "当前环境不支持广告")
        return
    end

    Ads.busy = true
    local finished = false
    local callbackFired = false

    local function finish(result)
        if finished then
            return
        end
        finished = true
        Ads.busy = false
        if result and result.success then
            onDone(true, "success")
        else
            local code = result and result.code
            local msg = result and result.msg or "广告暂不可用"
            print("[Ads] rewarded failed code=" .. tostring(code) .. " msg=" .. tostring(msg))
            if msg == "embed manual close" then
                onDone(false, "需完整观看才能获得奖励")
            else
                onDone(false, "广告暂不可用，请稍后再试")
            end
        end
    end

    local accepted = false
    local ok, err = pcall(function()
        accepted = sdk:ShowRewardVideoAd(function(result)
            callbackFired = true
            finish(result)
        end)
    end)
    if not ok then
        print("[Ads] ShowRewardVideoAd error: " .. tostring(err))
        finish({ success = false, msg = "调用失败" })
        return
    end
    if accepted == false and not callbackFired then
        finish({ success = false, msg = "广告暂不可用" })
    end
end

return Ads
