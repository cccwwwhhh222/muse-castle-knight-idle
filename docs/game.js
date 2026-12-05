/* 暮色城堡：骑士挂机 —— 网页版
 * 由原作 UrhoX/Lua 版本移植：同样的数值、贴图与玩法。
 */
(() => {
'use strict';

// ---------------------------------------------------------------- 基础
const W = 540, H = 960, BATTLE_H = 660, GROUND = 648;
const $ = (id) => document.getElementById(id);
const floorNum = (n) => Math.floor(n);
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const rnd = (a, b) => a + Math.random() * (b - a);

function shortNum(n) {
  n = Math.floor(n);
  if (n >= 1e6) return (n / 1e6).toFixed(2) + 'M';
  if (n >= 1e4) return (n / 1e3).toFixed(1) + 'K';
  return String(n);
}
function fmtInt(n) { return String(Math.floor(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ','); }

// ---------------------------------------------------------------- 配置（同 Config.lua）
const C = {
  DESIGN_W: W,
  HERO: { hp: 150, atk: 30, atkSpeed: 1.0, block: 0.05, crit: 0.05, critDmg: 1.5, def: 0 },
  GROWTH: { atk: 0.06, hp: 0.05, def: 3, atkSpeed: 0.03, block: 0.005 },
  BLOCK_CAP: 0.50,
  UPGRADES: [
    { id: 'atk',   name: '攻击力',   icon: 'icons_a_03', base: 50,  growth: 1.17, stat: '攻击 +6%' },
    { id: 'hp',    name: '生命值',   icon: 'icons_a_02', base: 40,  growth: 1.15, stat: '生命 +5%' },
    { id: 'def',   name: '防御力',   icon: 'icons_b_06', base: 60,  growth: 1.20, stat: '防御 +3' },
    { id: 'spd',   name: '攻击速度', icon: 'icons_a_07', base: 80,  growth: 1.22, stat: '攻速 +3%' },
    { id: 'block', name: '格挡率',   icon: 'icons_a_04', base: 100, growth: 1.25, stat: '格挡 +0.5%' },
  ],
  ENEMY: { hp: 70, hpGrowth: 1.105, atk: 5, atkGrowth: 1.09, gold: 18, goldGrowth: 1.18,
           interval: 1.6, bossHpMul: 3.2, bossGoldMul: 10, eliteHpMul: 2.5 },
  SKILLS: [
    { id: 'bash',  name: '盾击',     icon: 'icons_a_04', cooldown: 12 },
    { id: 'whirl', name: '旋风斩',   icon: 'icons_a_03', cooldown: 15 },
    { id: 'holy',  name: '圣光护体', icon: 'icons_b_06', cooldown: 25 },
  ],
  SKILL_CD: { bash: 12, whirl: 15, holy: 25 },
  SKILL_COST: { bash: 40, whirl: 60, holy: 50 },
  ENERGY_REGEN: 7,
  SKILL_HOLY_REDUCE: 0.4,
  SKILL_HOLY_TIME: 5,
  SKILL_MAX_LV: 10,
  SKILL_UPGRADE_BASE: 5,
  SKILL_UPGRADE_GROWTH: 1.6,
  QUALITY: [
    { name: '普通', color: '#c8c8cd', cls: 'q1' },
    { name: '精良', color: '#78dc78', cls: 'q2' },
    { name: '稀有', color: '#6eb4ff', cls: 'q3' },
    { name: '史诗', color: '#c88cff', cls: 'q4' },
    { name: '传说', color: '#ffbe5a', cls: 'q5' },
  ],
  QUALITY_MUL: [1, 1.6, 2.4, 3.4, 4.6],
  EQUIP: {
    weapon: { name: '长剑',   icon: 'icons_b_07', base: 6,     kind: 'atk',   cost: 40 },
    shield: { name: '盾牌',   icon: 'icons_a_04', base: 0.015, kind: 'block', cost: 50 },
    armor:  { name: '铁甲',   icon: 'icons_b_05', base: 5,     kind: 'def',   cost: 55 },
    helmet: { name: '铁头盔', icon: 'icons_a_05', base: 25,    kind: 'hp',    cost: 45 },
  },
  EQUIP_ORDER: ['weapon', 'shield', 'armor', 'helmet'],
  EQUIP_ENHANCE_GROWTH: 1.25,
  EQUIP_ENHANCE_STEP: 0.08,
  EQUIP_BOSS_DROP_CHANCE: 0.7,
  WAVES_MIN: 3,
  WAVES_MAX: 5,
  FLOOR_HEAL: 0.30,
  FLOOR_CLEAR_BONUS: 2.0,
  WAVE_HEAL: 0.10,
  MAX_FLOOR: 100,
  OFFLINE_RATE: 0.5,
  OFFLINE_SOUL_RATE: 0.15,
  OFFLINE_MAX_HOURS: 8,
  OFFLINE_MIN_SECONDS: 120,
  OFFLINE_FULL_SECONDS: 7200,
  REBIRTH: { minFloor: 30, soulBase: 30, soulPer: 3, soulPerBirth: 0.5, dmgPer: 0.06, hpPer: 0.04 },
};

// ---------------------------------------------------------------- 资源
const IMAGES = {};
const IMG_LIST = [];
function addSeries(prefix, dir, count) {
  for (let i = 1; i <= count; i++) {
    const n = String(i).padStart(2, '0');
    IMG_LIST.push([prefix + '_' + n, dir + '/' + prefix + '_' + n + '.png']);
  }
}
addSeries('knight_sheet', 'assets/Textures/Units/knight_sheet', 12);
addSeries('minion_sheet', 'assets/Textures/Units/minion_sheet', 12);
addSeries('lord_sheet_a', 'assets/Textures/Units/lord_sheet_a', 8);
addSeries('fx_sheet', 'assets/Textures/FX/fx_sheet', 4);
addSeries('ui_panels', 'assets/Textures/UI/ui_panels', 2);
addSeries('icons_a', 'assets/Textures/UI/icons_a', 8);
addSeries('icons_b', 'assets/Textures/UI/icons_b', 12);
IMG_LIST.push(['bg_castle', 'assets/Textures/Backgrounds/bg_castle.jpg']);
IMG_LIST.push(['bg_hall', 'assets/Textures/Backgrounds/bg_hall.jpg']);
IMG_LIST.push(['bg_wall', 'assets/Textures/Backgrounds/bg_wall.jpg']);
IMG_LIST.push(['bg_dungeon', 'assets/Textures/Backgrounds/bg_dungeon.jpg']);

function loadImages(onDone) {
  let left = IMG_LIST.length, failed = 0;
  if (!left) return onDone(0);
  IMG_LIST.forEach(([name, src]) => {
    const img = new Image();
    img.onload = img.onerror = () => {
      if (img.naturalWidth) IMAGES[name] = img; else failed++;
      if (--left === 0) onDone(failed);
    };
    img.src = src;
  });
}

// ---------------------------------------------------------------- 音频
const AudioSys = {
  musicOn: true, sfxOn: true, music: null, ready: false,
  init() {
    this.music = new Audio('assets/Audio/bgm_battle.mp3');
    this.music.loop = true;
    this.music.volume = 0.42;
    this.ready = true;
  },
  play(name) {
    if (!this.sfxOn) return;
    const a = new Audio('assets/Audio/sfx/sfx_' + name + '.mp3');
    a.volume = 0.6;
    a.play().catch(() => {});
  },
  startMusic() {
    if (!this.ready) this.init();
    if (!this.musicOn) return;
    this.music.play().catch(() => {});
  },
  setMusic(on) {
    if (!this.ready) this.init();
    this.musicOn = on;
    if (!on) this.music.pause();
    else this.music.play().catch(() => {});
  },
  setSfx(on) { this.sfxOn = on; },
};

// ---------------------------------------------------------------- 世界（移植 World.lua）
class World {
  constructor() {
    this.floor = 1; this.rebirths = 0; this.maxFloor = 1; this.bestFloor = 1;
    this.autoAdvance = true; this.wave = 1; this.waveTotal = 4;
    this.gold = 0; this.souls = 0;
    this.levels = { atk: 0, hp: 0, def: 0, spd: 0, block: 0 };
    this.equip = {
      weapon: { q: 0, lv: 0 }, shield: { q: 0, lv: 0 },
      armor: { q: 0, lv: 0 }, helmet: { q: 0, lv: 0 },
    };
    this.skillLv = { bash: 1, whirl: 1, holy: 1 };
    this.enemy = null;
    this.dead = false; this.deathTimer = 0;
    this.heroAtkTimer = 0.6; this.spawnTimer = 0.4; this.time = 0;
    this.heroAtkT = 0; this.heroHurtT = 0; this.heroCastT = 0;
    this.shake = 0; this.energy = 0; this.maxEnergy = 100;
    this.shieldT = 0; this.holyReduce = C.SKILL_HOLY_REDUCE;
    this.blockFx = 0; this.dropText = ''; this.dropT = 0; this.floorFlash = 0;
    this.cd = { bash: 0, whirl: 0, holy: 0 };
    this.numbers = []; this.fx = [];
    this.banner = ''; this.bannerT = 0; this.totalKills = 0;
    this.bossSkillName = ''; this.bossSkillT = 0;
    this.heroHp = this.heroMaxHp();
    this.rollWaveCount();
    this.spawnEnemy();
  }

  equipValue(slot) {
    const cfg = C.EQUIP[slot], e = this.equip[slot];
    if (!cfg || !e) return 0;
    return cfg.base * C.QUALITY_MUL[e.q] * (1 + C.EQUIP_ENHANCE_STEP * e.lv);
  }
  enhanceCost(slot) {
    const cfg = C.EQUIP[slot], e = this.equip[slot];
    return Math.floor(cfg.cost * Math.pow(C.EQUIP_ENHANCE_GROWTH, e.lv) * (e.q + 1));
  }
  tryEnhance(slot) {
    const cost = this.enhanceCost(slot);
    if (this.gold < cost) return false;
    this.gold -= cost;
    const oldMax = this.heroMaxHp();
    this.equip[slot].lv++;
    AudioSys.play('levelup');
    if (slot === 'helmet') this.heroHp += this.heroMaxHp() - oldMax;
    return true;
  }
  skillUpgradeCost(id) {
    const lv = this.skillLv[id] || 1;
    return Math.floor(C.SKILL_UPGRADE_BASE * Math.pow(C.SKILL_UPGRADE_GROWTH, lv - 1));
  }
  tryUpgradeSkill(id) {
    const lv = this.skillLv[id] || 1;
    if (lv >= C.SKILL_MAX_LV) return false;
    const cost = this.skillUpgradeCost(id);
    if (this.souls < cost) return false;
    this.souls -= cost; this.skillLv[id] = lv + 1;
    AudioSys.play('levelup');
    return true;
  }
  skillCooldown(id) {
    const lv = (this.skillLv[id] || 1) - 1;
    return Math.max(4, C.SKILL_CD[id] - 0.4 * lv);
  }
  globalDmgMul() { return 1 + C.REBIRTH.dmgPer * this.rebirths; }
  globalHpMul() { return 1 + C.REBIRTH.hpPer * this.rebirths; }
  heroMaxHp() {
    const base = C.HERO.hp + this.equipValue('helmet');
    return base * Math.pow(1 + C.GROWTH.hp, this.levels.hp) * this.globalHpMul();
  }
  heroAtk() {
    const base = C.HERO.atk + this.equipValue('weapon');
    return base * Math.pow(1 + C.GROWTH.atk, this.levels.atk) * this.globalDmgMul();
  }
  heroDef() { return C.HERO.def + C.GROWTH.def * this.levels.def + this.equipValue('armor'); }
  heroAtkSpeed() { return C.HERO.atkSpeed * (1 + C.GROWTH.atkSpeed * this.levels.spd); }
  heroBlock() { return Math.min(C.BLOCK_CAP, C.HERO.block + C.GROWTH.block * this.levels.block + this.equipValue('shield')); }
  atkInterval() { return 1 / this.heroAtkSpeed(); }
  defReduction() {
    const def = this.heroDef();
    return def / (def + 100 + this.floor * 20);
  }
  heroDps() {
    const crit = 1 + C.HERO.crit * (C.HERO.critDmg - 1);
    return this.heroAtk() * this.heroAtkSpeed() * crit;
  }
  upgradeCost(id) {
    const up = C.UPGRADES.find((u) => u.id === id);
    return up ? Math.floor(up.base * Math.pow(up.growth, this.levels[id])) : 0;
  }
  tryUpgrade(id) {
    const cost = this.upgradeCost(id);
    if (this.gold < cost) return false;
    this.gold -= cost;
    const oldMax = this.heroMaxHp();
    this.levels[id]++;
    if (id === 'hp') this.heroHp += this.heroMaxHp() - oldMax;
    AudioSys.play('levelup');
    return true;
  }

  rollWaveCount() {
    if (this.isBossFloor()) { this.waveTotal = 1; return; }
    this.waveTotal = C.WAVES_MIN + Math.floor(Math.random() * (C.WAVES_MAX - C.WAVES_MIN + 1));
  }
  isBossFloor() { return this.floor % 10 === 0; }
  isEliteFloor() { return this.floor % 5 === 0 && !this.isBossFloor(); }
  spawnEnemy() {
    const f = this.floor;
    let hp = C.ENEMY.hp * Math.pow(C.ENEMY.hpGrowth, f - 1);
    let atk = C.ENEMY.atk * Math.pow(C.ENEMY.atkGrowth, f - 1);
    let gold = C.ENEMY.gold * Math.pow(C.ENEMY.goldGrowth, f - 1);
    let kind = 'minion';
    if (this.isBossFloor()) {
      hp *= C.ENEMY.bossHpMul; gold *= C.ENEMY.bossGoldMul; atk *= 1.3; kind = 'boss';
    } else if (this.isEliteFloor() && this.wave === this.waveTotal) {
      hp *= C.ENEMY.eliteHpMul; gold *= 2; atk *= 1.15; kind = 'elite';
    }
    this.enemy = {
      kind, hp: floorNum(hp), maxHp: floorNum(hp), atk: floorNum(atk),
      interval: C.ENEMY.interval, atkTimer: 1.4, gold: floorNum(gold),
      souls: kind === 'boss' ? 10 : (kind === 'elite' ? 3 : 1),
      hurtT: 0, atkT: 0, spawnT: 0.3, stunT: 0, skillT: 5.0,
    };
  }

  addNumber(amount, x, y, color, scale) {
    this.numbers.push({
      x: x + rnd(-15, 15), y, text: String(Math.floor(amount + 0.5)),
      t: 0.85, color, size: scale || 1,
    });
  }
  addFx(name, x, y, dur, size) {
    this.fx.push({ name, x, y, t: dur, dur, size: size || 1 });
  }

  heroStrike() {
    const e = this.enemy;
    if (!e) return;
    let dmg = this.heroAtk();
    const crit = Math.random() < C.HERO.crit;
    if (crit) dmg *= C.HERO.critDmg;
    dmg *= rnd(0.9, 1.1);
    e.hp -= dmg; e.hurtT = 0.12; this.heroAtkT = 0.34;
    this.addFx('fx_sheet_01', 380, 470, 0.22, 0.38);
    AudioSys.play('hit');
    const col = crit ? '255,226,120,255' : '255,240,235,255';
    this.addNumber(dmg, 400, 330, col, crit ? 1.35 : 1);
    if (crit) this.shake = 0.12;
    if (e.hp <= 0) this.onEnemyDeath();
  }

  onEnemyDeath() {
    const e = this.enemy;
    if (!e) return;
    this.gold += e.gold; this.souls += e.souls;
    AudioSys.play('coin');
    this.totalKills++;
    this.energy = Math.min(this.maxEnergy, this.energy + 6);
    this.addNumber(e.gold, 300, 300, '255,206,84,255', 1);
    this.addFx('fx_sheet_03', 392, 500, 0.5, 0.5);
    if (e.kind === 'boss') {
      this.addFx('fx_sheet_04', 392, 480, 0.8, 1.2);
      this.onBossDrop();
    }
    this.enemy = null;
    this.spawnTimer = 0.4;
    if (this.wave < this.waveTotal) {
      this.wave++;
      this.heroHp = Math.min(this.heroMaxHp(), this.heroHp + this.heroMaxHp() * C.WAVE_HEAL);
    } else {
      this.nextFloor();
    }
  }

  onBossDrop() {
    const pool = [];
    for (const slot of C.EQUIP_ORDER) if (this.equip[slot].q < 4) pool.push(slot);
    if (pool.length && Math.random() < C.EQUIP_BOSS_DROP_CHANCE) {
      const slot = pool[Math.floor(Math.random() * pool.length)];
      this.equip[slot].q++;
      const q = C.QUALITY[this.equip[slot].q];
      this.dropText = q.name + '·' + C.EQUIP[slot].name;
      this.dropT = 3.0;
      this.banner = '获得 ' + this.dropText;
      this.bannerT = 1.8;
    } else {
      this.souls += 20;
    }
  }

  nextFloor() {
    this.maxFloor = Math.max(this.maxFloor, this.floor);
    this.bestFloor = Math.max(this.bestFloor || 1, this.floor);
    const bonus = Math.floor(C.ENEMY.gold * Math.pow(C.ENEMY.goldGrowth, this.floor - 1) * C.FLOOR_CLEAR_BONUS);
    this.gold += bonus;
    this.heroHp = Math.min(this.heroMaxHp(), this.heroHp + this.heroMaxHp() * C.FLOOR_HEAL);
    if (!this.autoAdvance) {
      this.wave = 1; this.rollWaveCount();
      this.banner = '继续刷第 ' + this.floor + ' 层  +' + shortNum(bonus) + ' 金币';
      this.bannerT = 1.4; this.spawnTimer = 0.4; this.enemy = null; this.floorFlash = 0.2;
      return;
    }
    if (this.floor >= C.MAX_FLOOR) {
      this.floor = C.MAX_FLOOR; this.wave = this.waveTotal;
      this.banner = '已抵达城堡顶层';
    } else {
      this.floor++; this.wave = 1; this.rollWaveCount();
      this.banner = this.floor % 10 === 0
        ? 'BOSS · 吸血鬼伯爵'
        : '通关 ' + (this.floor - 1) + ' 层  +' + shortNum(bonus) + ' 金币';
    }
    this.bannerT = 1.8;
    AudioSys.play('levelup');
    this.spawnTimer = 0.5; this.enemy = null; this.floorFlash = 0.35;
  }

  mitigate(raw) {
    let dmg = raw * (1 - this.defReduction());
    const blocked = Math.random() < this.heroBlock();
    if (blocked) {
      dmg *= 0.5; this.blockFx = 0.25;
      AudioSys.play('block');
    }
    if (this.shieldT > 0) dmg *= (1 - (this.holyReduce || C.SKILL_HOLY_REDUCE));
    return [Math.max(1, dmg), blocked];
  }

  enemyStrike() {
    const e = this.enemy;
    if (!e) return;
    const [dmg, blocked] = this.mitigate(e.atk * rnd(0.9, 1.1));
    this.heroHp -= dmg; this.heroHurtT = 0.14; this.shake = 0.16;
    let col = '255,110,100,255';
    if (blocked) col = '150,200,255,255';
    else if (this.shieldT > 0) col = '255,220,140,255';
    this.addNumber(dmg, 150, 330, col, blocked ? 1.15 : 1);
    if (this.heroHp <= 0) {
      this.heroHp = 0; this.dead = true;
      this.banner = '被击败了'; this.bannerT = 2.0;
    }
  }

  bossStrike(name, dmg) {
    const e = this.enemy;
    if (!e) return;
    const [final, blocked] = this.mitigate(dmg);
    this.heroHp -= final; this.heroHurtT = 0.2; this.shake = 0.3;
    let col = '255,90,90,255';
    if (blocked) col = '150,200,255,255';
    this.addNumber(final, 150, 320, col, 1.3);
    this.bossSkillName = name; this.bossSkillT = 1.2;
    if (this.heroHp <= 0) {
      this.heroHp = 0; this.dead = true;
      this.banner = '被击败了'; this.bannerT = 2.0;
    }
  }

  skillReady(id) {
    return (this.cd[id] || 0) <= 0 && this.energy >= (C.SKILL_COST[id] || 0);
  }

  tryCast(id) {
    const e = this.enemy;
    if (!e || this.dead || !this.skillReady(id)) return false;
    const cost = C.SKILL_COST[id] || 0;
    this.energy -= cost; this.cd[id] = this.skillCooldown(id); this.heroCastT = 0.35;
    AudioSys.play('skill');
    const slv = (this.skillLv[id] || 1) - 1;
    if (id === 'bash') {
      const dmg = this.heroAtk() * (1.5 + 0.12 * slv);
      e.hp -= dmg; e.hurtT = 0.15; e.stunT = 1.0;
      e.atkTimer = Math.max(e.atkTimer, 1.0);
      this.shake = 0.2;
      this.addNumber(dmg, 400, 330, '200,220,255,255', 1.4);
      this.addFx('fx_sheet_02', 382, 470, 0.35, 0.75);
    } else if (id === 'whirl') {
      let total = 0;
      for (let i = 1; i <= 3; i++) {
        const dmg = this.heroAtk() * (0.8 + 0.08 * slv);
        total += dmg;
        this.addNumber(dmg, 400 + (i - 2) * 26, 330 + (i - 1) * 18, '255,230,190,255', 1.1);
      }
      e.hp -= total; e.hurtT = 0.2; this.shake = 0.22;
      this.addFx('fx_sheet_01', 360, 460, 0.4, 0.8);
    } else if (id === 'holy') {
      this.shieldT = C.SKILL_HOLY_TIME + 0.3 * slv;
      this.holyReduce = Math.min(0.7, C.SKILL_HOLY_REDUCE + 0.02 * slv);
      this.addFx('fx_sheet_02', 158, 500, 0.6, 0.85);
    }
    if (e.hp <= 0) this.onEnemyDeath();
    return true;
  }

  retreat() {
    if (this.floor > 1) this.floor--;
    this.wave = 1; this.rollWaveCount();
    this.heroHp = this.heroMaxHp(); this.dead = false; this.enemy = null;
    this.spawnTimer = 0.5; this.energy = Math.max(this.energy, 30);
    this.banner = '退回第 ' + this.floor + ' 层'; this.bannerT = 1.5;
  }

  revive() {
    this.dead = false; this.heroHp = this.heroMaxHp();
    this.wave = 1; this.rollWaveCount(); this.enemy = null;
    this.spawnTimer = 0.5; this.energy = 40;
    this.banner = '重新挑战第 ' + this.floor + ' 层'; this.bannerT = 1.5;
  }

  update(dt) {
    if (dt > 0.1) dt = 0.1;
    this.time += dt;
    const dec = (k) => { if (this[k] > 0) this[k] = Math.max(0, this[k] - dt); };
    ['shake', 'heroAtkT', 'heroHurtT', 'heroCastT', 'bannerT', 'floorFlash', 'blockFx', 'bossSkillT', 'shieldT'].forEach(dec);
    for (const k of ['bash', 'whirl', 'holy']) {
      if (this.cd[k] > 0) this.cd[k] = Math.max(0, this.cd[k] - dt);
    }
    if (this.dropT > 0) this.dropT -= dt;

    if (this.dead) { this.deathTimer += dt; this.updateNumbers(dt); return; }

    this.energy = Math.min(this.maxEnergy, this.energy + C.ENERGY_REGEN * dt);
    let e = this.enemy;
    if (e) {
      if (e.spawnT > 0) {
        e.spawnT -= dt;
      } else {
        if (e.stunT > 0) e.stunT -= dt;
        else if (e.atkT > 0) e.atkT -= dt;

        this.heroAtkTimer -= dt;
        if (this.heroAtkTimer <= 0) {
          this.heroAtkTimer = this.atkInterval();
          this.heroStrike();
          e = this.enemy;
        }
        if (e) {
          if (e.hurtT > 0) e.hurtT -= dt;
          if (e.stunT <= 0) {
            e.atkTimer -= dt;
            if (e.atkTimer <= 0) {
              e.atkTimer = e.interval; e.atkT = 0.4; this.enemyStrike();
            }
          }
          if (e.kind === 'boss' && e.stunT <= 0) {
            e.skillT -= dt;
            if (e.skillT <= 0) {
              e.skillT = 6.5;
              AudioSys.play('boss');
              const pick = 1 + Math.floor(Math.random() * 3);
              if (pick === 1) {
                this.bossStrike('蝙蝠群', e.atk * 2.0);
                this.addFx('fx_sheet_04', 392, 430, 0.7, 1.0);
              } else if (pick === 2) {
                this.bossStrike('血之吮吸', e.atk * 1.4);
                e.hp = Math.min(e.maxHp, e.hp + e.maxHp * 0.08);
                this.addNumber(e.maxHp * 0.08, 430, 300, '120,235,140,255', 1);
              } else {
                this.bossStrike('翅膀冲击', e.atk * 1.7);
                this.shake = 0.35;
              }
            }
          }
        }
      }
    } else {
      this.spawnTimer -= dt;
      if (this.spawnTimer <= 0) this.spawnEnemy();
    }
    this.updateNumbers(dt);
  }

  updateNumbers(dt) {
    for (let i = this.numbers.length - 1; i >= 0; i--) {
      const n = this.numbers[i];
      n.t -= dt; n.y -= dt * 42;
      if (n.t <= 0) this.numbers.splice(i, 1);
    }
    for (let i = this.fx.length - 1; i >= 0; i--) {
      const f = this.fx[i];
      f.t -= dt;
      if (f.t <= 0) this.fx.splice(i, 1);
    }
  }

  wavesLeft() { return this.waveTotal - this.wave + 1; }

  rebirthGain() {
    if (this.maxFloor < C.REBIRTH.minFloor) return 0;
    return Math.floor((C.REBIRTH.soulBase + (this.maxFloor - C.REBIRTH.minFloor) * C.REBIRTH.soulPer)
      * (1 + C.REBIRTH.soulPerBirth * this.rebirths));
  }
  canRebirth() { return this.maxFloor >= C.REBIRTH.minFloor && this.rebirthGain() > 0; }
  tryRebirth() {
    if (!this.canRebirth()) return false;
    const gain = this.rebirthGain();
    this.souls += gain; this.rebirths++; this.floor = 1; this.maxFloor = 1; this.wave = 1;
    this.gold = 0; this.levels = { atk: 0, hp: 0, def: 0, spd: 0, block: 0 };
    for (const slot of C.EQUIP_ORDER) { this.equip[slot].q = 0; this.equip[slot].lv = 0; }
    this.energy = 0; this.autoAdvance = true; this.enemy = null; this.spawnTimer = 0.5;
    this.dead = false; this.shieldT = 0;
    this.rollWaveCount();
    this.heroHp = this.heroMaxHp();
    this.banner = '转生完成  +' + gain + ' 魂'; this.bannerT = 2.2; this.floorFlash = 0.5;
    AudioSys.play('levelup');
    return true;
  }

  offlineGain(seconds) {
    const f = Math.max(1, this.floor);
    const ehp = C.ENEMY.hp * Math.pow(C.ENEMY.hpGrowth, f - 1);
    const goldPer = C.ENEMY.gold * Math.pow(C.ENEMY.goldGrowth, f - 1);
    const dps = Math.max(1, this.heroDps());
    const killTime = Math.max(2.5, Math.min(45, ehp / dps));
    let eff = seconds;
    if (seconds > C.OFFLINE_FULL_SECONDS) eff = C.OFFLINE_FULL_SECONDS + (seconds - C.OFFLINE_FULL_SECONDS) * 0.5;
    const kills = Math.floor(eff / (killTime + 1.2));
    return [Math.floor(goldPer * kills * C.OFFLINE_RATE), Math.floor(kills * C.OFFLINE_SOUL_RATE), kills];
  }

  toSave() {
    return {
      v: 1, floor: this.floor, wave: this.wave, waveTotal: this.waveTotal,
      gold: this.gold, souls: this.souls, levels: { ...this.levels },
      equip: JSON.parse(JSON.stringify(this.equip)), skillLv: { ...this.skillLv },
      kills: this.totalKills, playtime: Math.floor(this.time), savedAt: Math.floor(Date.now() / 1000),
      rebirths: this.rebirths, maxFloor: this.maxFloor, bestFloor: this.bestFloor,
      autoAdvance: this.autoAdvance,
    };
  }

  applySave(d) {
    if (!d || typeof d !== 'object') return false;
    this.floor = clamp(Math.floor(d.floor || 1), 1, C.MAX_FLOOR);
    this.wave = Math.max(1, Math.floor(d.wave || 1));
    this.gold = Math.max(0, Math.floor(d.gold || 0));
    this.souls = Math.max(0, Math.floor(d.souls || 0));
    this.totalKills = Math.max(0, Math.floor(d.kills || 0));
    this.rebirths = Math.max(0, Math.floor(d.rebirths || 0));
    if (d.autoAdvance != null) this.autoAdvance = !!d.autoAdvance;
    this.maxFloor = Math.max(1, Math.floor(d.maxFloor || 1));
    this.bestFloor = Math.max(this.maxFloor, Math.floor(d.bestFloor || 0));
    this.time = Math.max(0, Number(d.playtime) || 0);
    if (d.levels) for (const up of C.UPGRADES) this.levels[up.id] = Math.max(0, Math.floor(d.levels[up.id] || 0));
    if (d.equip) for (const slot of C.EQUIP_ORDER) {
      const e = d.equip[slot];
      if (e && typeof e === 'object') {
        this.equip[slot].q = clamp(Math.floor(e.q || 0), 0, 4);
        this.equip[slot].lv = Math.max(0, Math.floor(e.lv || 0));
      }
    }
    if (d.skillLv) for (const s of C.SKILLS) {
      this.skillLv[s.id] = clamp(Math.floor(d.skillLv[s.id] || 1), 1, C.SKILL_MAX_LV);
    }
    this.rollWaveCount();
    this.heroHp = this.heroMaxHp();
    this.enemy = null; this.spawnTimer = 0.4; this.dead = false;
    this.banner = '欢迎回来 · 第 ' + this.floor + ' 层'; this.bannerT = 2.0;
    return true;
  }
}

// ---------------------------------------------------------------- 状态与存档
const SAVE_KEY = 'muse-castle-save-v1';
const AUDIO_KEY = 'muse-castle-audio-v1';

const App = {
  world: null,
  title: true,
  paused: false,
  panelOpen: false,
  panelTab: 'attr',
  offline: null,
  toastT: 0,
  saveTimer: 0,
  rebirthArmT: 0,
  clearArmT: 0,
  hiddenAt: 0,
  lastUI: 0,
  lastPanel: 0,
  loaded: false,
};

function readSave() {
  try { const s = localStorage.getItem(SAVE_KEY); return s ? JSON.parse(s) : null; } catch (e) { return null; }
}
function writeSave(world) {
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(world.toSave())); } catch (e) {}
}
function clearSave() {
  try { localStorage.removeItem(SAVE_KEY); } catch (e) {}
}

// ---------------------------------------------------------------- 渲染
const canvas = $('scene');
const ctx = canvas.getContext('2d');
let DPR = 1;

function setupCanvas() {
  DPR = Math.min(window.devicePixelRatio || 1, 2);
  canvas.width = W * DPR;
  canvas.height = BATTLE_H * DPR;
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  ctx.imageSmoothingEnabled = false;
}

function rgba(str, a) {
  const p = str.split(',');
  return 'rgba(' + p[0] + ',' + p[1] + ',' + p[2] + ',' + (a == null ? (p[3] || 255) : a * (p[3] || 255)) + ')';
}

function drawCover(img, x, y, w, h) {
  if (!img) return;
  const s = Math.max(w / img.width, h / img.height);
  const dw = img.width * s, dh = img.height * s;
  ctx.drawImage(img, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh);
}

function sprite(name, cx, bottomY, h, flip, alpha, flash) {
  const img = IMAGES[name];
  if (!img) return;
  const s = h / img.height, w = img.width * s;
  ctx.save();
  ctx.globalAlpha = alpha == null ? 1 : alpha;
  ctx.translate(cx, bottomY);
  if (flip) ctx.scale(-1, 1);
  if (flash) ctx.filter = 'brightness(2) saturate(.35)';
  ctx.drawImage(img, -w / 2, -h, w, h);
  ctx.restore();
}

function text(str, x, y, size, color, alpha, align) {
  ctx.save();
  ctx.globalAlpha = alpha == null ? 1 : alpha;
  ctx.font = size + 'px FusionPixel, "PingFang SC", "Microsoft YaHei", monospace';
  ctx.textAlign = align || 'center';
  ctx.textBaseline = 'middle';
  ctx.shadowColor = 'rgba(0,0,0,.9)';
  ctx.shadowOffsetY = 2;
  ctx.fillStyle = color;
  ctx.fillText(str, x, y);
  ctx.restore();
}

function fitText(str, x, y, size, color, alpha, maxW) {
  ctx.save();
  ctx.font = size + 'px FusionPixel, "PingFang SC", "Microsoft YaHei", monospace';
  let s = size;
  while (s > 12 && ctx.measureText(str).width > maxW) {
    s -= 2;
    ctx.font = s + 'px FusionPixel, "PingFang SC", "Microsoft YaHei", monospace';
  }
  ctx.restore();
  text(str, x, y, s, color, alpha);
}

function render(world) {
  ctx.clearRect(0, 0, W, BATTLE_H);
  const f = world.floor;
  const bgName = f <= 20 ? 'bg_hall' : (f <= 40 ? 'bg_wall' : 'bg_dungeon');

  ctx.save();
  if (world.shake > 0) {
    ctx.translate(rnd(-1, 1) * world.shake * 18, rnd(-1, 1) * world.shake * 9);
  }

  // 背景
  ctx.fillStyle = '#0c0a10';
  ctx.fillRect(0, 0, W, BATTLE_H);
  drawCover(IMAGES[bgName], 0, 0, W, BATTLE_H);
  ctx.fillStyle = f > 60 ? 'rgba(6,6,12,.38)' : 'rgba(6,6,12,.22)';
  ctx.fillRect(0, 0, W, BATTLE_H);

  // 顶部压暗
  let g = ctx.createLinearGradient(0, 0, 0, 120);
  g.addColorStop(0, 'rgba(6,6,10,.86)');
  g.addColorStop(1, 'rgba(6,6,10,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, W, 120);

  // Boss 层红光
  if (f % 10 === 0) {
    const pulse = 0.55 + 0.25 * Math.sin(world.time * 3);
    g = ctx.createLinearGradient(0, 0, 0, 660);
    g.addColorStop(0, 'rgba(90,12,18,' + (0.47 * pulse) + ')');
    g.addColorStop(1, 'rgba(90,12,18,0)');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, W, 660);
  }

  // 底部渐隐到 HUD
  g = ctx.createLinearGradient(0, 540, 0, 660);
  g.addColorStop(0, 'rgba(8,8,14,0)');
  g.addColorStop(1, 'rgba(8,8,14,.94)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 540, W, 120);

  const HERO_X = 158, ENEMY_X = 392;
  const e = world.enemy;

  // 地面阴影
  ctx.fillStyle = 'rgba(0,0,0,.5)';
  ctx.beginPath(); ctx.ellipse(HERO_X, GROUND + 4, 76, 14, 0, 0, Math.PI * 2); ctx.fill();
  if (e) {
    const boss = e.kind === 'boss';
    ctx.beginPath();
    ctx.ellipse(ENEMY_X, GROUND + 4, boss ? 96 : 72, boss ? 17 : 13, 0, 0, Math.PI * 2);
    ctx.fill();
  }

  // 柔光
  let rg = ctx.createRadialGradient(HERO_X, GROUND - 110, 24, HERO_X, GROUND - 110, 180);
  rg.addColorStop(0, 'rgba(255,226,170,.18)');
  rg.addColorStop(1, 'rgba(255,226,170,0)');
  ctx.fillStyle = rg;
  ctx.beginPath(); ctx.arc(HERO_X, GROUND - 110, 180, 0, Math.PI * 2); ctx.fill();
  if (e) {
    rg = ctx.createRadialGradient(ENEMY_X, GROUND - 120, 24, ENEMY_X, GROUND - 120, 190);
    rg.addColorStop(0, 'rgba(255,190,180,.16)');
    rg.addColorStop(1, 'rgba(255,190,180,0)');
    ctx.fillStyle = rg;
    ctx.beginPath(); ctx.arc(ENEMY_X, GROUND - 120, 190, 0, Math.PI * 2); ctx.fill();
  }

  // 圣光护体
  if (world.shieldT > 0) {
    const pulse = 0.55 + 0.25 * Math.sin(world.time * 8);
    ctx.fillStyle = 'rgba(255,214,120,' + (0.16 * pulse) + ')';
    ctx.beginPath(); ctx.ellipse(HERO_X, GROUND - 120, 96, 132, 0, 0, Math.PI * 2); ctx.fill();
  }

  // 特效
  for (const fx of world.fx) {
    const k = fx.t / fx.dur;
    const sz = 200 * fx.size * (1.15 - 0.3 * k);
    const img = IMAGES[fx.name];
    if (!img) continue;
    ctx.save();
    ctx.globalAlpha = Math.min(0.88, k * 1.5);
    ctx.drawImage(img, fx.x - sz / 2, fx.y - sz / 2, sz, sz);
    ctx.restore();
  }

  // 主角
  const ATK_DUR = 0.34;
  let heroFrame = 'knight_sheet_06', lunge = 0;
  if (world.heroCastT > 0) {
    heroFrame = 'knight_sheet_07'; lunge = 14;
  } else if (world.heroAtkT > 0) {
    const p = 1 - world.heroAtkT / ATK_DUR;
    heroFrame = p < 0.62 ? 'knight_sheet_07' : 'knight_sheet_06';
    lunge = 26 * Math.sin(Math.min(1, p / 0.7) * Math.PI * 0.5);
  }
  const breath = 1 + 0.012 * Math.sin(world.time * 2.2);
  const bobY = Math.sin(world.time * 2) * 2.5;
  let flash = false;
  if (world.heroHurtT > 0) { flash = true; lunge -= 6; }
  sprite(heroFrame, HERO_X + lunge, GROUND + bobY, 220 * breath, true, 1, flash);

  // 敌人
  if (e) {
    const spawn = 1 - Math.min(1, e.spawnT / 0.3);
    const alpha = 0.2 + 0.8 * spawn;
    const scaleIn = 0.86 + 0.14 * spawn;
    let frame = 'minion_sheet_01', drawH = 190, elunge = 0, eflash = false;
    if (e.kind === 'boss' || e.kind === 'elite') {
      drawH = e.kind === 'boss' ? 255 : 215;
      if (e.atkT > 0) {
        const p = 1 - e.atkT / 0.4;
        frame = 'lord_sheet_a_08';
        elunge = -26 * Math.sin(p * Math.PI);
      } else {
        frame = Math.floor(world.time * 2) % 2 === 0 ? 'lord_sheet_a_03' : 'lord_sheet_a_07';
        elunge = Math.sin(world.time * 1.6) * 2;
      }
    } else if (e.atkT > 0) {
      const p = 1 - e.atkT / 0.4;
      frame = p < 0.5 ? 'minion_sheet_06' : 'minion_sheet_05';
      elunge = -18 * Math.sin(p * Math.PI);
    } else {
      const walk = ['minion_sheet_01', 'minion_sheet_02', 'minion_sheet_03', 'minion_sheet_04'];
      frame = walk[Math.floor(world.time * 5) % 4];
      elunge = Math.sin(world.time * 2.4) * 3;
    }
    if (e.hurtT > 0) { eflash = true; elunge += Math.sin(world.time * 90) * 3; }
    const ebob = Math.sin(world.time * 2.4 + 1) * 2;
    sprite(frame, ENEMY_X - elunge, GROUND + ebob, drawH * scaleIn, false, alpha, eflash);

    // 血条
    const bw = 220, bx = ENEMY_X - bw / 2, by = GROUND - drawH - 60;
    const ratio = clamp(e.hp / e.maxHp, 0, 1);
    ctx.fillStyle = 'rgba(10,9,14,.86)';
    ctx.fillRect(bx - 4, by - 4, bw + 8, 22);
    ctx.fillStyle = '#e24a4a';
    ctx.fillRect(bx, by, bw * ratio, 14);
    ctx.fillStyle = 'rgba(255,255,255,.16)';
    ctx.fillRect(bx, by, bw, 5);
    ctx.strokeStyle = 'rgba(150,140,130,.9)';
    ctx.lineWidth = 2;
    ctx.strokeRect(bx - 4, by - 4, bw + 8, 22);
    const label = e.kind === 'boss' ? '吸血鬼伯爵' : (e.kind === 'elite' ? '吸血鬼侍卫' : '吸血鬼仆从');
    text(label, ENEMY_X, by - 22, 18, 'rgba(236,220,210,1)');
    text(Math.max(0, Math.floor(e.hp)) + ' / ' + Math.floor(e.maxHp), ENEMY_X, by + 7, 16, '#fff0eb');
    if (e.stunT > 0) text('眩晕', ENEMY_X, by - 46, 18, '#a0d2ff');
  }

  // 格挡特效
  if (world.blockFx > 0) {
    const a = Math.min(1, world.blockFx / 0.25);
    const sz = 90 + (1 - a) * 40;
    const img = IMAGES['fx_sheet_02'];
    if (img) {
      ctx.save(); ctx.globalAlpha = a;
      ctx.drawImage(img, 340 - sz / 2, GROUND - 150 - sz / 2, sz, sz);
      ctx.restore();
    }
  }

  // 飘字（原作按镜像坐标绘制）
  for (const n of world.numbers) {
    const a = Math.min(1, n.t / 0.35);
    text(n.text, W - n.x, n.y, Math.floor(22 * (n.size || 1)), rgba(n.color, a));
  }

  if (world.bossSkillT > 0) {
    const a = Math.min(1, world.bossSkillT / 0.5);
    text('伯爵·' + world.bossSkillName, ENEMY_X, 250, 22, rgba('255,110,110,255', a));
  }

  if (world.bannerT > 0) {
    const a = Math.min(1, world.bannerT / 0.6);
    ctx.fillStyle = 'rgba(6,5,10,' + (0.6 * a) + ')';
    ctx.fillRect(0, 128, W, 66);
    fitText(world.banner, W / 2, 161, 38, 'rgba(255,226,150,1)', a, W - 40);
  }

  ctx.restore();
}

// ---------------------------------------------------------------- DOM 引用
const el = {};
function cacheEls() {
  ['gold', 'floor', 'wavetext', 'wavefill', 'waves', 'adv', 'hint', 'hud',
   'hpfill', 'hptext', 'dps', 'energyfill', 'stat-atk', 'stat-spd', 'stat-def', 'stat-block',
   'panel', 'pbody', 'pfoot', 'p-gold', 'p-souls', 'tabs', 'pause', 'share', 'offline',
   'off-time', 'off-gold', 'off-souls', 'death', 'title', 'start', 'loading', 'toast',
   'pm-music', 'pm-sfx', 'tg-music', 'tg-sfx', 'pm-clear'].forEach((id) => { el[id] = $(id); });
}

function showToast(msg, dur) {
  el.toast.textContent = msg;
  el.toast.classList.add('show');
  App.toastT = dur || 1.6;
}

function updateAudioLabels() {
  const m = AudioSys.musicOn ? '开' : '关';
  const s = AudioSys.sfxOn ? '开' : '关';
  el['pm-music'].textContent = m;
  el['pm-sfx'].textContent = s;
  el['tg-music'].textContent = m;
  el['tg-sfx'].textContent = s;
}

// ---------------------------------------------------------------- UI 刷新
function updateUI(world) {
  el.gold.textContent = shortNum(world.gold);
  el.floor.textContent = '第 ' + world.floor + ' 层';
  el.wavetext.textContent = '波次 ' + world.wave + '/' + world.waveTotal;
  el.wavefill.style.width = clamp(world.wave / world.waveTotal * 100, 0, 100) + '%';
  el.waves.textContent = world.wavesLeft();

  const maxHp = world.heroMaxHp();
  const hp = clamp(world.heroHp, 0, maxHp);
  el.hpfill.style.width = (hp / maxHp * 100) + '%';
  el.hptext.textContent = '生命 ' + Math.ceil(hp) + '/' + Math.floor(maxHp);
  el.dps.textContent = shortNum(world.heroDps());
  el.energyfill.style.width = clamp(world.energy / world.maxEnergy * 100, 0, 100) + '%';

  el['stat-atk'].textContent = shortNum(world.heroAtk());
  el['stat-spd'].textContent = world.heroAtkSpeed().toFixed(2) + '/s';
  el['stat-def'].textContent = shortNum(world.heroDef());
  el['stat-block'].textContent = Math.round(world.heroBlock() * 100) + '%';

  el.adv.textContent = '自动推层 ' + (world.autoAdvance ? '开' : '关');
  el.adv.classList.toggle('off', !world.autoAdvance);

  let totalLv = 0;
  for (const up of C.UPGRADES) totalLv += world.levels[up.id] || 0;
  const showHint = totalLv === 0 && !App.panelOpen && !world.dead && !App.title;
  el.hint.classList.toggle('show', showHint);

  document.querySelectorAll('.act').forEach((b) => {
    const id = b.dataset.act;
    if (!['bash', 'whirl', 'holy'].includes(id)) return;
    const ready = world.skillReady(id) && !world.dead;
    b.classList.toggle('ready', ready);
    b.classList.toggle('disabled', !ready);
    const costEl = b.querySelector('.cost');
    if (world.cd[id] > 0.05) {
      costEl.textContent = world.cd[id].toFixed(1);
    } else {
      costEl.textContent = C.SKILL_COST[id];
    }
  });

  el.death.classList.toggle('hidden', !world.dead);
  if (App.panelOpen) {
    el['p-gold'].textContent = fmtInt(world.gold);
    el['p-souls'].textContent = fmtInt(world.souls);
  }
}

// ---------------------------------------------------------------- 面板
function iconPath(icon) {
  const g = icon.split('_').slice(0, 2).join('_');
  return 'assets/Textures/UI/' + g + '/' + icon + '.png';
}

function effectText(slot) {
  const w = App.world;
  const v = w.equipValue(slot);
  if (slot === 'weapon') return '攻击 +' + Math.floor(v);
  if (slot === 'shield') return '格挡 +' + (v * 100).toFixed(1) + '%';
  if (slot === 'armor') return '防御 +' + Math.floor(v);
  return '生命 +' + Math.floor(v);
}

function renderPanel() {
  const w = App.world;
  el['p-gold'].textContent = fmtInt(w.gold);
  el['p-souls'].textContent = fmtInt(w.souls);
  let html = '';
  if (App.panelTab === 'attr') {
    el.pfoot.textContent = '金币升属性，等级越高越贵';
    for (const up of C.UPGRADES) {
      const lv = w.levels[up.id] || 0;
      const cost = w.upgradeCost(up.id);
      const can = w.gold >= cost;
      html += '<div class="row">' +
        '<div class="ricon"><img src="' + iconPath(up.icon) + '" alt=""></div>' +
        '<div class="rmain"><div class="rname">' + up.name + ' <em>Lv.' + lv + '</em></div>' +
        '<div class="rdesc">' + up.stat + ' / 级</div></div>' +
        '<button data-act="up_' + up.id + '"' + (can ? '' : ' disabled') + '><b>' + shortNum(cost) + '</b><small>金币</small></button>' +
        '</div>';
    }
  } else if (App.panelTab === 'equip') {
    el.pfoot.textContent = 'Boss 掉落提升品质，金币用于强化';
    for (const slot of C.EQUIP_ORDER) {
      const cfg = C.EQUIP[slot], e = w.equip[slot];
      const q = C.QUALITY[e.q];
      const cost = w.enhanceCost(slot);
      const can = w.gold >= cost;
      html += '<div class="row">' +
        '<div class="ricon"><img src="' + iconPath(cfg.icon) + '" alt=""></div>' +
        '<div class="rmain"><div class="rname"><span class="' + q.cls + '">' + q.name + '·' + cfg.name + '</span>' +
        ' <em>强化 +' + e.lv + '</em></div>' +
        '<div class="rdesc">' + effectText(slot) + '</div></div>' +
        '<button data-act="enh_' + slot + '"' + (can ? '' : ' disabled') + '><b>' + shortNum(cost) + '</b><small>强化</small></button>' +
        '</div>';
    }
  } else if (App.panelTab === 'skill') {
    el.pfoot.textContent = '魂来自 Boss、转生与离线收益';
    const desc = {
      bash: '150% 伤害并眩晕 1 秒',
      whirl: '三段共 240% 伤害',
      holy: '5 秒内减伤 40%',
    };
    for (const s of C.SKILLS) {
      const lv = w.skillLv[s.id] || 1;
      const max = lv >= C.SKILL_MAX_LV;
      const cost = w.skillUpgradeCost(s.id);
      const can = !max && w.souls >= cost;
      html += '<div class="row">' +
        '<div class="ricon"><img src="' + iconPath(s.icon) + '" alt=""></div>' +
        '<div class="rmain"><div class="rname">' + s.name + ' <em>Lv.' + lv + '/' + C.SKILL_MAX_LV + '</em></div>' +
        '<div class="rdesc">' + desc[s.id] + ' · 冷却 ' + w.skillCooldown(s.id).toFixed(1) + 's</div></div>' +
        '<button data-act="skl_' + s.id + '"' + (can ? '' : ' disabled') + '><b>' + (max ? '满级' : shortNum(cost)) + '</b><small>' + (max ? '' : '魂') + '</small></button>' +
        '</div>';
    }
  } else {
    el.pfoot.textContent = '转生会清空进度，换取永久加成';
    const can = w.canRebirth();
    const gain = w.rebirthGain();
    const armed = App.rebirthArmT > 0;
    html += '<div class="rebirth">' +
      '<p class="big">历史最高：第 ' + (w.bestFloor || w.maxFloor) + ' 层</p>' +
      '<p class="mid">转生需要达到第 ' + C.REBIRTH.minFloor + ' 层</p>' +
      '<p class="gain' + (can ? '' : ' no') + '">本次转生可获得 ' + gain + ' 魂</p>' +
      '<p class="mid">永久加成：伤害 +' + Math.round(w.rebirths * C.REBIRTH.dmgPer * 100) + '% · 生命 +' +
      Math.round(w.rebirths * C.REBIRTH.hpPer * 100) + '%</p>' +
      '<p class="mid" style="font-size:14px;margin-top:6px;color:#a99a86">当前转生次数：' + w.rebirths + '</p>' +
      '<button data-act="rebirth"' + (can ? '' : ' disabled') + ' class="' + (armed && can ? 'armed' : '') + '">' +
      (armed && can ? '再点一次确认' : (can ? '转生' : '尚未达成')) + '</button>' +
      '</div>';
    App.lastPanel = performance.now();
  }
  el.pbody.innerHTML = html;
}

function setTab(tab) {
  App.panelTab = tab;
  document.querySelectorAll('#tabs button').forEach((b) => b.classList.toggle('on', b.dataset.tab === tab));
  renderPanel();
}

function openPanel(tab) {
  App.panelOpen = true;
  el.panel.classList.remove('hidden');
  setTab(tab || 'attr');
}

function closePanel() {
  App.panelOpen = false;
  el.panel.classList.add('hidden');
}

function openPause() {
  App.paused = true;
  updateAudioLabels();
  el['pm-clear'].textContent = '';
  el.pause.classList.remove('hidden');
}

function closePause() {
  App.paused = false;
  App.clearArmT = 0;
  el.pause.classList.add('hidden');
}

function openShare() {
  el.share.classList.remove('hidden');
}

// ---------------------------------------------------------------- 离线
function applyOffline() {
  const pending = App.offline;
  if (!pending) return;
  App.world.gold += pending.gold;
  App.world.souls += pending.souls;
  showToast('+' + shortNum(pending.gold) + ' 金币  +' + pending.souls + ' 魂', 2);
  AudioSys.play('coin');
  App.offline = null;
  el.offline.classList.add('hidden');
}

function showOffline(pending) {
  App.offline = pending;
  const mins = Math.floor(pending.seconds / 60);
  el['off-time'].textContent = mins >= 60
    ? Math.floor(mins / 60) + ' 小时 ' + (mins % 60) + ' 分钟'
    : mins + ' 分钟';
  el['off-gold'].textContent = shortNum(pending.gold);
  el['off-souls'].textContent = pending.souls;
  el.offline.classList.remove('hidden');
}

// ---------------------------------------------------------------- 交互
function startGame() {
  if (!App.loaded) return;
  App.title = false;
  el.title.classList.add('hidden');
  el.loading.classList.add('hidden');
  AudioSys.startMusic();
  if (App.offline) showOffline(App.offline);
}

function resetWorld(fresh) {
  App.world = new World();
  if (fresh) { clearSave(); }
  App.panelOpen = false;
  App.paused = false;
  el.panel.classList.add('hidden');
  el.pause.classList.add('hidden');
  el.death.classList.add('hidden');
  renderPanel();
}

function handleAction(act, node) {
  const w = App.world;

  if (act === 'music') { AudioSys.setMusic(!AudioSys.musicOn); updateAudioLabels(); persistAudio(); return; }
  if (act === 'sfx') { AudioSys.setSfx(!AudioSys.sfxOn); updateAudioLabels(); persistAudio(); return; }
  if (act === 'resume') { closePause(); return; }
  if (act === 'close') { closePanel(); return; }
  if (act === 'close-share') { el.share.classList.add('hidden'); return; }
  if (act === 'share') { openShare(); return; }
  if (act === 'claim') { applyOffline(); return; }
  if (act === 'revive') { w.revive(); el.death.classList.add('hidden'); return; }
  if (act === 'retreat') { w.retreat(); el.death.classList.add('hidden'); return; }
  if (act === 'upgrade') { openPanel('attr'); return; }
  if (act === 'menu') { openPause(); return; }
  if (act === 'taptap') { window.open('https://www.taptap.cn/app/1104632', '_blank'); return; }
  if (act === 'copy') {
    const url = location.href;
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(url).then(() => showToast('链接已复制', 1.2)).catch(() => {});
    } else {
      showToast('链接：' + url, 3);
    }
    return;
  }
  if (act === 'clear') {
    if (App.clearArmT > 0) {
      App.clearArmT = 0;
      closePause();
      resetWorld(true);
      showToast('存档已清空', 1.6);
      return;
    }
    App.clearArmT = 3;
    el['pm-clear'].textContent = '（再点一次确认）';
    showToast('3 秒内再点一次清空存档', 1.4);
    return;
  }

  if (['bash', 'whirl', 'holy'].includes(act)) {
    if (App.title) return;
    const ok = w.tryCast(act);
    if (!ok) {
      if (w.dead) return;
      if (w.energy < C.SKILL_COST[act]) showToast('能量不足', 0.9);
      else if (w.cd[act] > 0) showToast('冷却中', 0.9);
      else showToast('现在放不出来', 0.9);
    }
    return;
  }

  if (act.startsWith('up_')) {
    const id = act.slice(3);
    if (w.tryUpgrade(id)) { renderPanel(); }
    else showToast('金币不足', 0.9);
    return;
  }
  if (act.startsWith('enh_')) {
    const slot = act.slice(4);
    if (w.tryEnhance(slot)) { renderPanel(); }
    else showToast('金币不足', 0.9);
    return;
  }
  if (act.startsWith('skl_')) {
    const id = act.slice(4);
    if (w.tryUpgradeSkill(id)) { renderPanel(); }
    else if ((w.skillLv[id] || 1) >= C.SKILL_MAX_LV) showToast('已经满级', 0.9);
    else showToast('魂不足', 0.9);
    return;
  }
  if (act === 'rebirth') {
    if (!w.canRebirth()) return;
    if (App.rebirthArmT > 0) {
      w.tryRebirth();
      App.rebirthArmT = 0;
      renderPanel();
      showToast('转生完成，永久加成已生效', 2);
    } else {
      App.rebirthArmT = 3;
      renderPanel();
    }
    return;
  }
}

function persistAudio() {
  try {
    localStorage.setItem(AUDIO_KEY, JSON.stringify({ music: AudioSys.musicOn, sfx: AudioSys.sfxOn }));
  } catch (e) {}
}
function restoreAudio() {
  try {
    const a = JSON.parse(localStorage.getItem(AUDIO_KEY) || '{}');
    if (typeof a.music === 'boolean') AudioSys.musicOn = a.music;
    if (typeof a.sfx === 'boolean') AudioSys.sfxOn = a.sfx;
  } catch (e) {}
}

document.addEventListener('click', (ev) => {
  const tab = ev.target.closest('[data-tab]');
  if (tab) { setTab(tab.dataset.tab); return; }
  const btn = ev.target.closest('[data-act]');
  if (btn) {
    ev.preventDefault();
    handleAction(btn.dataset.act, btn);
  }
});


document.addEventListener('keydown', (ev) => {
  if (ev.key === 'Enter' || ev.key === ' ') {
    if (App.title) { ev.preventDefault(); startGame(); }
  } else if (ev.key === 'Escape') {
    if (!el.share.classList.contains('hidden')) el.share.classList.add('hidden');
    else if (App.panelOpen) closePanel();
    else if (App.paused) closePause();
  }
});

// ---------------------------------------------------------------- 布局与启动
function resize() {
  const s = Math.min(window.innerWidth / W, window.innerHeight / H);
  const stage = document.getElementById('stage');
  const x = Math.round((window.innerWidth - W * s) / 2);
  const y = Math.round((window.innerHeight - H * s) / 2);
  stage.style.transform = 'scale(' + s + ')';
  stage.style.left = x + 'px';
  stage.style.top = y + 'px';
}
window.addEventListener('resize', resize);
window.addEventListener('orientationchange', () => setTimeout(resize, 150));

function tick(now) {
  const dt = Math.min(0.1, (now - App.last) / 1000 || 0);
  App.last = now;
  const w = App.world;
  if (!App.title && !App.paused && !App.offline && w) w.update(dt);
  if (w) render(w);

  if (now - App.lastUI > 100) {
    App.lastUI = now;
    if (w) updateUI(w);
    if (App.toastT > 0) {
      App.toastT -= 0.1;
      if (App.toastT <= 0) el.toast.classList.remove('show');
    }
  }
  if (App.panelOpen && now - App.lastPanel > 500) {
    App.lastPanel = now;
    renderPanel();
  }
  if (App.rebirthArmT > 0) {
    App.rebirthArmT -= dt;
    if (App.rebirthArmT <= 0 && App.panelOpen && App.panelTab === 'rebirth') renderPanel();
  }
  if (App.clearArmT > 0) {
    App.clearArmT -= dt;
    if (App.clearArmT <= 0) el['pm-clear'].textContent = '';
  }

  App.saveTimer += dt;
  if (App.saveTimer > 12 && w) { App.saveTimer = 0; writeSave(w); }
  requestAnimationFrame(tick);
}

function boot() {
  cacheEls();
  el.start.addEventListener('click', startGame);
  restoreAudio();
  updateAudioLabels();
  setupCanvas();
  resize();
  loadImages((failed) => {
    App.loaded = true;
    el.loading.textContent = failed ? '部分素材未加载（仍可游玩）' : '';
    setTimeout(() => { if (App.loaded) el.loading.textContent = ''; }, 1200);

    const world = new World();
    const saved = readSave();
    if (saved) {
      try {
        world.applySave(saved);
        const elapsed = Math.floor(Date.now() / 1000) - (saved.savedAt || 0);
        if (saved.savedAt > 0 && elapsed >= C.OFFLINE_MIN_SECONDS) {
          const capped = Math.min(elapsed, C.OFFLINE_MAX_HOURS * 3600);
          const [g, s, kills] = world.offlineGain(capped);
          if (g > 0) App.offline = { gold: g, souls: s, seconds: capped, kills };
        }
      } catch (e) { /* 存档损坏则按新玩家处理 */ }
    }
    App.world = world;
    App.last = performance.now();
    // 方便调试/自动化测试：只读入口
    window.__mc = { App, C, get world() { return App.world; } };

    // 方便分享/调试：?play=1 直接开局，?panel=equip 打开对应页签
    const qs = new URLSearchParams(location.search);
    if (qs.get('play') === '1') {
      startGame();
      const p = qs.get('panel');
      if (p) openPanel(p);
    }

    requestAnimationFrame(tick);
  });

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      App.hiddenAt = Date.now();
      if (App.world && !App.title) writeSave(App.world);
    } else if (App.hiddenAt && App.world && !App.title && !App.offline) {
      const elapsed = Math.floor((Date.now() - App.hiddenAt) / 1000);
      App.hiddenAt = 0;
      if (elapsed >= C.OFFLINE_MIN_SECONDS) {
        const capped = Math.min(elapsed, C.OFFLINE_MAX_HOURS * 3600);
        const [g, s, kills] = App.world.offlineGain(capped);
        if (g > 0) showOffline({ gold: g, souls: s, seconds: capped, kills });
      }
    }
  });
  window.addEventListener('pagehide', () => { if (App.world && !App.title) writeSave(App.world); });
}

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
else boot();
})();

