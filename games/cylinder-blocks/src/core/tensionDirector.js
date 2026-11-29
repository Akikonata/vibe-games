// games/cylinder-blocks/src/core/tensionDirector.js
// 紧张度感知发牌器：保证开局顺手 + 可解性底线 + 卡点关后段（70%~95%）制造“差1块就满圈”的可控张力

import { BLOCK_COLORS, PIECE_SHAPES, RAINBOW_COLOR } from './constants.js';
import { createPRNG, pickWeighted } from './prng.js';

export class TensionDirector {
  constructor(levelDef) {
    this.level = levelDef;
    this.rng = createPRNG(levelDef.id * 31337 + 99991);
    this.presetQueue = Array.isArray(levelDef.presetQueue) ? [...levelDef.presetQueue] : [];
    this.turnIndex = 0;
    this.lastShapeId = null;
  }

  _nextColorId() {
    return Math.floor(this.rng() * BLOCK_COLORS.length);
  }

  makePiece(shapeId, colorId = null) {
    const def = PIECE_SHAPES[shapeId] || PIECE_SHAPES.O;
    const isRainbow = Boolean(def.isRainbow);
    return {
      shapeId: def.id,
      cells: def.cells.map(([c, r]) => [c, r]),
      rotation: 0,
      colorId: isRainbow ? RAINBOW_COLOR.id : (colorId ?? this._nextColorId()),
      isRainbow,
    };
  }

  /**
   * 抽下一块积木：结合当前棋盘、目标进度和关卡紧张度动态微调权重
   */
  drawNext(grid, progressRatio = 0, movesLeft = 10) {
    this.turnIndex++;

    if (this.presetQueue.length > 0) {
      const nextId = this.presetQueue.shift();
      this.lastShapeId = nextId;
      return this.makePiece(nextId);
    }

    const pool = this.level.piecePool;
    const tension = this.level.tension ?? 0.3;

    // 评估每个候选块在当前圆柱上的放置质量
    const scored = [];
    for (const shapeId of pool) {
      const def = PIECE_SHAPES[shapeId];
      if (!def) continue;
      const evalRes = grid.evaluateBestPlacement(shapeId);
      if (!evalRes.valid) continue;

      let w = def.weight || 1.0;

      // 防连续完全相同形状过多
      if (shapeId === this.lastShapeId) w *= 0.42;

      // 1) 开局蜜月期（前 3 步）或爽关：提高“容易消圈/契合缺口”块权重，拉满正反馈
      if (this.turnIndex <= 3 || this.level.pinType === 'relax' || this.level.pinType === 'tutorial') {
        if (evalRes.bestClear > 0) w *= 2.4;
        else if (evalRes.bestScore > -6) w *= 1.35;
      }
      // 2) 卡点关临门一脚区间（进度 65%~96% 或 剩余步数 <= 5）：
      //    仍保证 100% 可放置（绝不发死局），但适度降低“一键白送消圈”权重、提高需要转塔思考的 S/Z/T/L 权重
      //    从而自然制造“缺个 I 块 / 缺个 1×1 就过关！”的强烈道具购买冲动
      else if (tension >= 0.6 && (progressRatio >= 0.65 || movesLeft <= 5)) {
        if (evalRes.bestClear > 0) {
          w *= Math.max(0.28, 1.0 - tension * 0.72);
        } else if (shapeId === 'S' || shapeId === 'Z' || shapeId === 'T' || shapeId === 'U5' || shapeId === 'P5') {
          w *= 1.55;
        }
      }
      // 3) 常规关轻微动态平衡
      else if (evalRes.bestClear > 0) {
        w *= 1.25;
      }

      scored.push({ shapeId, weight: Math.max(0.05, w) });
    }

    if (scored.length === 0) {
      // 极端拥挤时的兜底保护（依然遵循规则）
      return this.makePiece('O');
    }

    const picked = pickWeighted(this.rng, scored);
    this.lastShapeId = picked.shapeId;
    return this.makePiece(picked.shapeId);
  }
}
