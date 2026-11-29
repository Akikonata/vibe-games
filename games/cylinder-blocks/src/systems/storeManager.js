// games/cylinder-blocks/src/systems/storeManager.js
// 本地持久化存档：1000关进度、星级、金币、6大道具库存、皇冠月卡、模拟付费账单流水与音效设置

import { createStorage } from '../../../../shared/web-ui.js';
import { PROPS_CONFIG, TOTAL_LEVELS } from '../core/constants.js';

const storage = createStorage('macaron-cylinder-blocks-v1');

function createDefaultState() {
  const props = {};
  for (const p of PROPS_CONFIG) {
    props[p.id] = p.starterCount;
  }
  return {
    highestUnlocked: 1,
    currentLevel: 1,
    starsByLevel: {},       // { "1": 3, "2": 2, ... }
    coins: 280,             // 新手初始金币（恰好够体验 1 次续命或 2 个重锤）
    props,                  // { mallet, bomb, laser, rainbow, reroll }
    purchasedOneTime: [],   // ['starter_pack', 'crown_pass']
    hasCrownPass: false,
    lastDailyClaimDate: '',
    mockOrders: [],         // [{ id, title, priceCny, method, time }]
    sandboxUnlockAll: false,// 试玩跳关器开关（开启可任选 1~1000 关体验）
    sfxEnabled: true,
    bgmEnabled: false,
    totalRingsCleared: 0,
  };
}

export class StoreManager {
  constructor() {
    const saved = storage.get('save', null);
    this.data = this._mergeDefaults(saved);
    this.listeners = new Set();
  }

  _mergeDefaults(saved) {
    const def = createDefaultState();
    if (!saved || typeof saved !== 'object') return def;
    return {
      ...def,
      ...saved,
      props: { ...def.props, ...(saved.props || {}) },
      starsByLevel: { ...(saved.starsByLevel || {}) },
      purchasedOneTime: Array.isArray(saved.purchasedOneTime) ? saved.purchasedOneTime : [],
      mockOrders: Array.isArray(saved.mockOrders) ? saved.mockOrders : [],
    };
  }

  save() {
    storage.set('save', this.data);
    for (const fn of this.listeners) fn(this.data);
  }

  subscribe(fn) {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  resetAll() {
    this.data = createDefaultState();
    this.save();
  }

  getTotalStars() {
    return Object.values(this.data.starsByLevel).reduce((s, n) => s + Number(n || 0), 0);
  }

  getClearedCount() {
    return Object.keys(this.data.starsByLevel).length;
  }

  getPropCount(propId) {
    return Math.max(0, Number(this.data.props[propId] || 0));
  }

  addCoins(amount) {
    this.data.coins = Math.max(0, this.data.coins + amount);
    this.save();
  }

  spendCoins(amount) {
    if (this.data.coins < amount) return false;
    this.data.coins -= amount;
    this.save();
    return true;
  }

  addProps(propMap) {
    for (const [k, v] of Object.entries(propMap || {})) {
      if (this.data.props[k] === undefined) this.data.props[k] = 0;
      this.data.props[k] += Number(v || 0);
    }
    this.save();
  }

  consumeProp(propId) {
    if (this.getPropCount(propId) <= 0) return false;
    this.data.props[propId] -= 1;
    this.save();
    return true;
  }

  recordLevelWin(levelId, stars, rewardCoins, ringsCleared = 0) {
    const prev = this.data.starsByLevel[levelId] || 0;
    this.data.starsByLevel[levelId] = Math.max(prev, stars);
    if (levelId >= this.data.highestUnlocked && levelId < TOTAL_LEVELS) {
      this.data.highestUnlocked = levelId + 1;
    }
    this.data.currentLevel = Math.min(TOTAL_LEVELS, levelId + 1);
    this.data.coins += rewardCoins;
    this.data.totalRingsCleared += ringsCleared;
    this.save();
  }

  recordMockPurchase(bundle, methodLabel) {
    if (bundle.oneTime && !this.data.purchasedOneTime.includes(bundle.id)) {
      this.data.purchasedOneTime.push(bundle.id);
    }
    if (bundle.isCrownPass) {
      this.data.hasCrownPass = true;
    }
    if (bundle.coins) this.data.coins += bundle.coins;
    if (bundle.props) {
      for (const [k, v] of Object.entries(bundle.props)) {
        this.data.props[k] = (this.data.props[k] || 0) + v;
      }
    }
    const order = {
      id: `MOCK-${Date.now().toString(36).toUpperCase()}`,
      bundleId: bundle.id,
      title: bundle.title,
      priceCny: bundle.priceCny,
      method: methodLabel,
      time: new Date().toLocaleTimeString('zh-CN', { hour12: false }),
    };
    this.data.mockOrders.unshift(order);
    if (this.data.mockOrders.length > 30) this.data.mockOrders.length = 30;
    this.save();
    return order;
  }

  claimCrownDailySupply() {
    if (!this.data.hasCrownPass) return false;
    this.data.coins += 500;
    this.data.props.mallet = (this.data.props.mallet || 0) + 1;
    this.data.props.rainbow = (this.data.props.rainbow || 0) + 1;
    this.data.lastDailyClaimDate = new Date().toISOString().slice(0, 10);
    this.save();
    return true;
  }

  setSandboxUnlockAll(flag) {
    this.data.sandboxUnlockAll = Boolean(flag);
    this.save();
  }

  setAudioPrefs({ sfx, bgm }) {
    if (typeof sfx === 'boolean') this.data.sfxEnabled = sfx;
    if (typeof bgm === 'boolean') this.data.bgmEnabled = bgm;
    this.save();
  }
}
