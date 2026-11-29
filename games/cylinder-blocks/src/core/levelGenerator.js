// games/cylinder-blocks/src/core/levelGenerator.js
// 1000 关确定性关卡生成器：10 大章节 × 100 关 + 锯齿波浪卡点曲线（*5 困难卡点 / *9 超级卡点 / *0 Boss 塔）

import { BLOCK_COLORS, CELL_TYPES, CHAPTERS, TOTAL_LEVELS } from './constants.js';
import { createPRNG, randInt, shuffleInPlace } from './prng.js';

export function getChapterForLevel(levelId) {
  const clamped = Math.max(1, Math.min(TOTAL_LEVELS, Math.floor(levelId)));
  const idx = Math.floor((clamped - 1) / 100);
  return CHAPTERS[Math.min(idx, CHAPTERS.length - 1)];
}

export function getPinType(levelId) {
  if (levelId === 1) return 'tutorial';
  if (levelId === TOTAL_LEVELS) return 'boss';
  const mod = levelId % 10;
  if (mod === 0) return 'boss';
  if (mod === 9) return 'super_pin';
  if (mod === 5) return 'hard_pin';
  if (mod === 1 || mod === 2 || mod === 3) return 'relax';
  return 'normal';
}

export function getPinBadge(pinType) {
  switch (pinType) {
    case 'tutorial': return { label: '新手教学', short: '教学', tone: 'mint' };
    case 'relax':    return { label: '爽快连消', short: '爽关', tone: 'sky' };
    case 'normal':   return { label: '策略挑战', short: '常规', tone: 'butter' };
    case 'hard_pin': return { label: '困难卡点', short: '🔥难', tone: 'coral' };
    case 'super_pin':return { label: '极难卡点', short: '⚡极难', tone: 'peach' };
    case 'boss':     return { label: '里程碑塔王', short: '👑王', tone: 'gold' };
    default:         return { label: '标准关', short: '', tone: 'butter' };
  }
}

function chooseCols(levelId, chapterId, pinType) {
  // 默认 24 列/圈（1:1 严格方形且圆柱更粗壮，正面多展示两列），高阶章节涵盖 22 / 24 / 26 / 28 列
  if (levelId <= 500) return 24;
  if (chapterId === 6) {
    return (levelId % 2 === 0) ? 26 : 22;
  }
  if (chapterId === 7 || chapterId === 8) {
    return (pinType === 'boss' || levelId % 3 === 0) ? 26 : 24;
  }
  if (chapterId === 9) {
    return (pinType === 'boss' || pinType === 'super_pin') ? 28 : 26;
  }
  // Chapter 10 (901-1000)
  if (levelId === 1000) return 28;
  if (pinType === 'boss') return 26;
  return (levelId % 4 === 0) ? 26 : 24;
}

export function generateLevel(levelId) {
  const id = Math.max(1, Math.min(TOTAL_LEVELS, Math.floor(levelId)));
  const chapter = getChapterForLevel(id);
  const chapterId = chapter.id;
  const inChapter = ((id - 1) % 100) + 1;
  const pinType = getPinType(id);
  const rng = createPRNG(id * 7919 + 104729);

  const cols = chooseCols(id, chapterId, pinType);
  const rows = 16;
  const dangerRow = 14;

  // 允许的方块池
  const basePieces = ['I', 'O', 'T', 'L', 'J', 'S', 'Z'];
  const piecePool = [...basePieces];
  if (pinType === 'tutorial' || pinType === 'relax') {
    piecePool.push('MINI3', 'CORNER3');
  }
  if (chapterId >= 5 && (pinType === 'hard_pin' || pinType === 'super_pin' || pinType === 'boss')) {
    piecePool.push('U5', 'P5');
  }

  // 障碍物可用表（按章节逐步解锁）
  const initialCells = []; // { row, col, type, colorId, hp }
  const occupied = new Set();
  const keyOf = (r, c) => `${r},${c}`;
  const putCell = (r, c, type, colorId, hp = 1) => {
    const wc = ((c % cols) + cols) % cols;
    if (r < 0 || r >= dangerRow - 2) return false;
    const k = keyOf(r, wc);
    if (occupied.has(k)) return false;
    occupied.add(k);
    initialCells.push({ row: r, col: wc, type, colorId, hp });
    return true;
  };

  // 第 1 关：精心编排的新手爽关（预置 3 排丰满底盘，落 1 块立刻触发 360° 满圈爆裂！）
  if (id === 1) {
    for (let c = 0; c < cols; c++) {
      if (c !== 0 && c !== 1) {
        putCell(0, c, CELL_TYPES.NORMAL, c % BLOCK_COLORS.length, 1);
      }
    }
    for (let c = 0; c < cols; c++) {
      if (c !== 0 && c !== 1 && c !== 8 && c !== 9) {
        putCell(1, c, CELL_TYPES.NORMAL, (c + 2) % BLOCK_COLORS.length, 1);
      }
    }
    for (let c = 2; c < cols - 2; c++) {
      if (c % 5 !== 0) {
        putCell(2, c, CELL_TYPES.NORMAL, (c + 4) % BLOCK_COLORS.length, 1);
      }
    }
    return {
      id,
      chapterId,
      chapter,
      inChapter,
      pinType,
      pinBadge: getPinBadge(pinType),
      cols,
      rows,
      dangerRow,
      maxMoves: 16,
      goals: [{ type: 'rings', target: 2, label: '消除整圈' }],
      initialCells,
      piecePool: ['O', 'I', 'L', 'T', 'MINI3', 'CORNER3'],
      presetQueue: ['O', 'I', 'O', 'T'],
      tension: 0.05,
      rewardCoins: 60,
      starThresholds: [9, 6, 1],
      tip: '左右滑动转动原木圆柱，对齐金色发光缺口后轻点屏幕直接落块！',
    };
  }

  // 第 2 关：教学锁链木箱
  if (id === 2) {
    for (let c = 0; c < cols; c++) {
      if (c === 4 || c === 13) {
        putCell(0, c, CELL_TYPES.CRATE, 0, 1);
      } else if (c !== 0 && c !== 1) {
        putCell(0, c, CELL_TYPES.NORMAL, c % BLOCK_COLORS.length, 1);
      }
    }
    for (let c = 0; c < cols; c++) {
      if (c >= 4 && c <= 14) {
        putCell(1, c, CELL_TYPES.NORMAL, (c + 1) % BLOCK_COLORS.length, 1);
      }
    }
    return {
      id,
      chapterId,
      chapter,
      inChapter,
      pinType: 'relax',
      pinBadge: getPinBadge('relax'),
      cols,
      rows,
      dangerRow,
      maxMoves: 18,
      goals: [
        { type: 'rings', target: 2, label: '消除整圈' },
        { type: 'crate', target: 2, label: '击破木箱' },
      ],
      initialCells,
      piecePool: ['O', 'I', 'T', 'L', 'J', 'MINI3'],
      presetQueue: ['O', 'I', 'T', 'L'],
      tension: 0.12,
      rewardCoins: 70,
      starThresholds: [10, 6, 1],
      tip: '消除木箱所在圈或相邻圈，即可击碎锁链木箱！也可使用下方木匠重锤直接敲碎。',
    };
  }

  // ---- 常规 & 高阶 3 ~ 1000 关确定性构建 ----
  const progression = Math.min(1, (id - 1) / 999);

  // 预置基础地形层数（比原先多加 1~2 排，底盘更有厚重积木塔层次感且严格落地无悬空）
  let baseRows = 4;
  if (pinType === 'relax') baseRows = 3;
  else if (pinType === 'normal') baseRows = id > 120 ? 4 : 3;
  else if (pinType === 'hard_pin') baseRows = id > 200 ? 5 : 4;
  else if (pinType === 'super_pin') baseRows = id > 100 ? 5 : 4;
  else if (pinType === 'boss') baseRows = id >= 500 ? 6 : 5;

  // 在底层 0..baseRows-1 放置预置方块：
  // 爽关/常规关采用「连续友好缺口」，让玩家旋转圆柱一眼找到嵌槽爽感；
  // 卡点关（*5 / *9）则故意夹带 1 处错位小缺口，制造“差1格补洞/敲掉就满圈”的高张力体验！
  const columnHeights = new Array(cols).fill(0);
  const clusterStart = Math.floor(rng() * cols);
  for (let r = 0; r < baseRows; r++) {
    const gapCount =
      pinType === 'relax' ? randInt(rng, 2, 3) :
      pinType === 'normal' ? randInt(rng, 3, 4) :
      randInt(rng, 4, Math.min(6, Math.floor(cols / 3.2)));

    const gapSet = new Set();
    if (pinType === 'relax' || pinType === 'normal' || r === 0) {
      // 底层与爽关/常规关采用连续成簇缺口，让玩家开局迅速推进至 70%+ 建立强烈通关预期
      const start = (clusterStart + (r % 2)) % cols;
      for (let g = 0; g < gapCount; g++) {
        gapSet.add((start + g) % cols);
      }
    } else {
      // 卡点关/Boss关上层：主缺口 + 对面 1 个精妙错位孤洞（精准卡在收尾临门一脚！）
      const mainStart = (clusterStart + r) % cols;
      for (let g = 0; g < Math.max(3, gapCount - 1); g++) {
        gapSet.add((mainStart + g) % cols);
      }
      gapSet.add((mainStart + Math.floor(cols / 2)) % cols);
    }

    for (let c = 0; c < cols; c++) {
      if (gapSet.has(c)) continue;
      if (r > 0 && columnHeights[c] < r && chapterId !== 8) continue;
      const colorId = Math.floor(rng() * BLOCK_COLORS.length);
      putCell(r, c, CELL_TYPES.NORMAL, colorId, 1);
      columnHeights[c] = Math.max(columnHeights[c], r + 1);
    }
  }

  // 把部分预置普通块升级为对应章节的障碍物 / 目标物
  const candidates = initialCells.filter((cell) => cell.type === CELL_TYPES.NORMAL);
  shuffleInPlace(rng, candidates);

  let crateCount = 0;
  let frostCount = 0;
  let starpodCount = 0;
  let stoneCount = 0;
  let giftCount = 0;

  const difficultyScale =
    pinType === 'relax' ? 0.65 :
    pinType === 'normal' ? 1.0 :
    pinType === 'hard_pin' ? 1.35 :
    pinType === 'super_pin' ? 1.55 : 1.7;

  // 分配目标与障碍数量
  const wantCrates = id >= 3 ? Math.max(2, Math.round((2 + progression * 4) * difficultyScale)) : 0;
  const wantFrost = chapterId >= 2 ? Math.max(2, Math.round((2 + progression * 3.5) * difficultyScale)) : 0;
  const wantStarpods = chapterId >= 3 && (id % 2 === 1 || pinType === 'boss' || pinType === 'super_pin')
    ? Math.max(1, Math.min(4, Math.round((1.5 + progression * 2) * (pinType === 'boss' ? 1.4 : 1))))
    : 0;
  const wantStones = chapterId >= 4 && (pinType === 'hard_pin' || pinType === 'super_pin' || pinType === 'boss' || id % 3 === 0)
    ? Math.max(1, Math.min(5, Math.round((1.2 + progression * 2.5) * difficultyScale)))
    : 0;
  const wantGifts = chapterId >= 7 ? randInt(rng, 1, 2) : (id % 15 === 0 ? 1 : 0);

  let cursor = 0;
  // 先放星光胶囊（尽量放在 r >= 1 的较高层，让玩家有“挖通护送落地”的乐趣）
  const upperCandidates = candidates.filter((c) => c.row >= 1);
  for (let i = 0; i < wantStarpods && i < upperCandidates.length; i++) {
    upperCandidates[i].type = CELL_TYPES.STARPOD;
    upperCandidates[i].hp = 1;
    starpodCount++;
  }

  const normalPool = candidates.filter((c) => c.type === CELL_TYPES.NORMAL);
  // 放锁链木箱
  for (let i = 0; i < wantCrates && cursor < normalPool.length; i++, cursor++) {
    normalPool[cursor].type = CELL_TYPES.CRATE;
    normalPool[cursor].hp = 1;
    crateCount++;
  }
  // 放糖霜冰块
  for (let i = 0; i < wantFrost && cursor < normalPool.length; i++, cursor++) {
    normalPool[cursor].type = CELL_TYPES.FROST;
    normalPool[cursor].hp = 2;
    frostCount++;
  }
  // 放发条石块
  for (let i = 0; i < wantStones && cursor < normalPool.length; i++, cursor++) {
    normalPool[cursor].type = CELL_TYPES.STONE;
    normalPool[cursor].hp = 2;
    stoneCount++;
  }
  // 放丝带礼盒
  for (let i = 0; i < wantGifts && cursor < normalPool.length; i++, cursor++) {
    normalPool[cursor].type = CELL_TYPES.GIFT;
    normalPool[cursor].hp = 1;
    giftCount++;
  }

  // 消圈目标数量（精准控制在“单局 1~2 分钟、易达 80% 临门一脚”的黄金长度）
  const baseRingTarget =
    pinType === 'relax' ? 2 :
    pinType === 'normal' ? randInt(rng, 2, 3) :
    pinType === 'hard_pin' ? randInt(rng, 3, 4) :
    pinType === 'super_pin' ? randInt(rng, 4, 5) :
    (id === TOTAL_LEVELS ? 7 : randInt(rng, 5, 6));

  const ringTarget = Math.min(8, baseRingTarget + Math.floor(progression * 1.4));

  // 组装关卡目标清单（每关 1~3 个清晰目标，不给玩家认知过载）
  const goals = [];
  goals.push({ type: 'rings', target: ringTarget, label: '消除整圈' });
  if (starpodCount > 0) {
    goals.push({ type: 'starpod', target: starpodCount, label: '收集星光胶囊' });
  }
  if (crateCount > 0 && goals.length < 3) {
    goals.push({ type: 'crate', target: crateCount, label: '击破木箱' });
  }
  if (frostCount > 0 && goals.length < 3) {
    goals.push({ type: 'frost', target: frostCount, label: '融化糖霜' });
  }
  if (stoneCount > 0 && goals.length < 3) {
    goals.push({ type: 'stone', target: stoneCount, label: '击碎发条石' });
  }

  // ---- 步数预算（适配 22–28 列大圆柱 + 丰满 3–6 排预置底盘）----
  const prefilledCredit = Math.floor(initialCells.length * 0.56);
  const effectiveCellsNeeded = Math.max(
    cols * 1.8,
    ringTarget * cols - prefilledCredit + frostCount * 1.4 + stoneCount * 2.0 + starpodCount * 1.6
  );
  const idealMoves = Math.ceil(effectiveCellsNeeded / 2.45);

  // 锯齿波浪乘数：爽关畅快连消，常规关顺手有挑战，*5 / *9 卡点关精准卡在临门一脚
  const budgetMult =
    pinType === 'relax' ? 1.56 :
    pinType === 'normal' ? 1.32 :
    pinType === 'hard_pin' ? 1.06 :
    pinType === 'super_pin' ? 0.98 :
    1.12;

  const maxMoves = Math.max(
    18,
    Math.min(74, Math.round(idealMoves * budgetMult))
  );

  // 紧张度参数（供 tensionDirector 控制发牌心理落差）
  const tension =
    pinType === 'relax' ? 0.12 :
    pinType === 'normal' ? 0.35 :
    pinType === 'hard_pin' ? 0.68 :
    pinType === 'super_pin' ? 0.82 :
    0.72;

  const rewardCoins =
    pinType === 'boss' ? (id === TOTAL_LEVELS ? 1000 : 180 + chapterId * 15) :
    pinType === 'super_pin' ? 120 + chapterId * 8 :
    pinType === 'hard_pin' ? 95 + chapterId * 6 :
    60 + chapterId * 4;

  const starThresholds = [
    Math.max(4, Math.floor(maxMoves * 0.32)),
    Math.max(2, Math.floor(maxMoves * 0.14)),
    0,
  ];

  // 针对卡点关给出精准战术提示
  let tip = `第 ${id} 关 · ${chapter.name}`;
  if (pinType === 'hard_pin') {
    tip = '🔥 困难卡点关：步数紧张！善用一落双圈与重锤/彩虹单格抢占先机。';
  } else if (pinType === 'super_pin') {
    tip = '⚡ 极难卡点关：障碍密集！盯紧金色满圈投影，关键时刻果断上激光环！';
  } else if (pinType === 'boss') {
    tip = id === TOTAL_LEVELS
      ? '👑 第 1000 关「千年黄金奇塔」终极挑战！登顶即可加冕殿堂皇冠！'
      : `👑 第 ${id} 关里程碑 Boss 塔！通关立享多倍金币与宝箱奖励！`;
  } else if (pinType === 'relax') {
    tip = '✨ 爽快连消关：预置半满福利层，找准缺口爽爆多连消赚金币！';
  }

  return {
    id,
    chapterId,
    chapter,
    inChapter,
    pinType,
    pinBadge: getPinBadge(pinType),
    cols,
    rows,
    dangerRow,
    maxMoves,
    goals,
    initialCells,
    piecePool,
    presetQueue: null,
    tension,
    rewardCoins,
    starThresholds,
    tip,
  };
}
