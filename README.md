# 暮色城堡：骑士挂机

> 16 位像素风中世纪放置挂机小游戏 —— 竖屏，零操作自动战斗，骑士自己挥剑、格挡、往上爬城堡。

![暮色城堡：骑士挂机](screenshots/store_v2/promo_16x9.png)

## 在线试玩（网页版）

**https://cccwwwhhh222.github.io/muse-castle-knight-idle/**

<img src="docs/qr.png" width="200" alt="扫码试玩">

手机浏览器直接打开就能玩，不用装 App；存档存在本机（localStorage），关掉页面也会按离线收益结算。

> GitHub Pages 跑不了 UrhoX / Lua 引擎，所以 `docs/` 里是按原作数值、贴图和动画移植的 HTML5 版本：自动战斗、100 层、精英与 Boss、装备强化、技能、转生、离线收益、本地存档都在。TapTap 上的原作仍由 Maker 工程（`scripts/`）构建。

## 玩法

- **自动战斗**：骑士自动挥剑推层，每层 3 波小怪（3~5 波随机），怪物随楼层成长。
- **100 层城堡**：每 5 层精英（红披风侍卫），每 10 层 Boss —— 吸血鬼伯爵会放蝙蝠群、吸血、翅膀冲击。
- **成长**：金币升属性（攻击 / 生命 / 防御 / 攻速 / 格挡），Boss 掉装备，魂升技能。
- **装备**：长剑 / 盾牌 / 铁甲 / 铁头盔，5 档品质（普通 → 传说），可花金币强化。
- **技能**：盾击（150% 伤害 + 眩晕）、旋风斩（3 段）、圣光护体（减伤 40%），能量满了由玩家点击释放。
- **转生**：本轮推到 30 层解锁，重置进度换永久加成，下一轮更强。
- **离线收益**：最多累计 8 小时；前 2 小时按 50% 效率，之后效率减半。
- **三块区域**：1-20 层城堡大厅 / 21-40 层城墙 / 41+ 层地牢。
- **存档**：本地自动存档（12 秒一次 + 退出时），设置里可清档。

## 截图

| 标题页 | 战斗 | Boss |
|---|---|---|
| ![](screenshots/store/01_title.png) | ![](screenshots/store/02_battle.png) | ![](screenshots/store/03_boss.png) |

| 装备 | 转生 | 离线收益 |
|---|---|---|
| ![](screenshots/store/04_equip.png) | ![](screenshots/store/05_rebirth.png) | ![](screenshots/store/06_offline.png) |

## 目录结构

```text
.
├─ scripts/              游戏源码（Lua 5.4，TapTap Maker / UrhoX）
│  ├─ main.lua           入口：全局 Start()
│  └─ Game/
│     ├─ Config.lua      数值与楼层配置
│     ├─ World.lua       战斗、波次、Boss、掉落
│     ├─ View.lua        画面与 HUD 绘制（NanoVG）
│     ├─ Save.lua        本地存档与离线收益
│     ├─ Audio.lua       音乐与音效
│     ├─ Ads.lua         激励视频（TapTap 广告）
│     └─ Assets.lua      资源加载
├─ docs/                 网页版（GitHub Pages）
│  ├─ index.html         页面骨架
│  ├─ game.js            移植的战斗 / 数值 / 渲染逻辑
│  ├─ style.css          像素风界面
│  ├─ qr.png             在线试玩二维码
│  └─ assets/            网页版用到的贴图、音频、字体
├─ assets/               运行时素材：纹理、字体、音频、商店图
├─ .project/             工程配置（project.json / settings.json / i18n）
├─ art-source/           原始美术素材（不打进包）
├─ screenshots/          QA 截图、商店素材、版本说明
├─ icon.png              应用图标（512×512）
├─ PUBLISH.md            发布说明（项目信息、素材清单、上线检查表）
└─ .gitignore
```

## 技术栈

- 原作：UrhoX（TapTap Maker 定制引擎，Lua 5.4）+ NanoVG 2D 绘制
- 网页版：原生 JavaScript + Canvas 2D + CSS，零依赖、零构建，直接静态托管
- 发布平台：TapTap 小游戏 / Android / iOS（竖屏）

## 运行

网页版不需要构建，任意静态服务器都能跑：

```bash
cd docs
python -m http.server 8080
# 打开 http://127.0.0.1:8080
```

Lua 原作要在 TapTap Maker 绑定的工程里打开（引擎库 `urhox-libs/`、文档、开发套件由 Maker 提供，见 `.gitignore`）：

```bash
taptap-maker preview start --target-dir <项目路径>
taptap-maker build --target-dir <项目路径> --json
```

## 项目信息

| 项目 | 值 |
|---|---|
| Maker 项目 ID | `a17de210-e777-493f-98f1-6e1f8045bf99` |
| 工程内 ID | `m_9kah` |
| 小游戏 ID | `tapmcvhpfkxgh9qa2c` |
| App ID / Developer ID | 1104632 / 555802 |
| 屏幕方向 | 竖屏（portrait） |
| 分类 | casual |

## 版本记录

- [v1.2.1 更新说明](screenshots/update_notes_1.2.1.md)
- [开发者的话](screenshots/developer_message.md)
- 更完整的发布清单见 [PUBLISH.md](PUBLISH.md)

## 说明

美术为 16 位像素风，图标与部分原画由 AI 生成后手工切图；音乐音效为 AI 生成。
代码与素材版权归作者所有；引擎与工具链版权归 TapTap 所有。字体为开源的 FusionPixel 12px。
