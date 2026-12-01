// games/cylinder-blocks/src/core/gameController.js
// 单局核心状态机：无实时倒计时、轻点直落、连消 Fever 虹光、6大道具、精确战损结算与救援续命

import { CELL_TYPES, REVIVE_CONFIG } from './constants.js';
import { CylinderGrid, rotateShapeCells, wrapCol } from './cylinderGrid.js';
import { generateLevel } from './levelGenerator.js';
import { TensionDirector } from './tensionDirector.js';

export const GAME_STATES = {
  READY: 'ready',
  AIMING: 'aiming',
  DROPPING: 'dropping',
  TARGETING: 'targeting', // 重锤 / 炸弹 / 激光环 选目标态
  VICTORY: 'victory',
  RESCUE: 'rescue',       // “差一点通关”黄金救援态
  DEFEAT: 'defeat',
};

export class GameController {
  constructor(levelId) {
    this.loadLevel(levelId);
  }

  loadLevel(levelId) {
    this.level = generateLevel(levelId);
    this.grid = new CylinderGrid(this.level.cols, this.level.rows, this.level.dangerRow);
    this.grid.loadInitialCells(this.level.initialCells);

    this.director = new TensionDirector(this.level);

    this.state = GAME_STATES.AIMING;
    this.movesLeft = this.level.maxMoves;
    this.movesUsed = 0;
    this.score = 0;
    this.combo = 0;
    this.maxCombo = 0;
    this.fever = 0;            // 0..100，满 100 下一块附带黄金震障冲击波
    this.feverReady = false;
    this.adReviveUsed = false; // 每关限 1 次免费模拟广告 +2 步
    this.reviveCount = 0;
    this.activeTool = null;    // 'mallet' | 'bomb' | 'laser' | null
    this.failReason = null;    // 'out_of_moves' | 'top_out' | null
    this.anchorCol = 0;

    this.goals = this.level.goals.map((g) => ({
      ...g,
      current: 0,
    }));

    this.historyStack = []; // 发条回溯快照栈

    this.currentPiece = this.director.drawNext(this.grid, 0, this.movesLeft);
    this.nextQueue = [
      this.director.drawNext(this.grid, 0, this.movesLeft),
      this.director.drawNext(this.grid, 0, this.movesLeft),
    ];

    // 自动帮玩家把初始瞄准列对准第 1 关的最佳落点（零门槛第一印象爽爆）
    if (this.level.id === 1) {
      this.anchorCol = 0;
    }

    return this.getSnapshot();
  }

  getProgressRatio() {
    if (!this.goals.length) return 0;
    let sum = 0;
    for (const g of this.goals) {
      sum += Math.min(1, g.current / Math.max(1, g.target));
    }
    return sum / this.goals.length;
  }

  isVictory() {
    return this.goals.every((g) => g.current >= g.target);
  }

  setAnchorCol(col) {
    this.anchorCol = wrapCol(Math.round(col), this.level.cols);
    return this.getAimPreview();
  }

  stepAnchorCol(delta) {
    return this.setAnchorCol(this.anchorCol + delta);
  }

  rotateCurrentPiece() {
    if (this.state !== GAME_STATES.AIMING || !this.currentPiece) return null;
    if (this.currentPiece.isRainbow) return this.getAimPreview();
    this.currentPiece.cells = rotateShapeCells(this.currentPiece.cells, 1);
    this.currentPiece.rotation = (this.currentPiece.rotation + 1) % 4;
    return this.getAimPreview();
  }

  getAimPreview() {
    if (!this.currentPiece) {
      return { valid: false, dropRow: -1, previewClearRows: [], anchorCol: this.anchorCol };
    }
    const dropRow = this.grid.computeDropRow(this.currentPiece.cells, this.anchorCol);
    const previewClearRows = dropRow >= 0
      ? this.grid.previewClearRows(this.currentPiece.cells, this.anchorCol, dropRow)
      : [];
    const previewAffectedObstacles = this.grid.previewAffectedObstacles(previewClearRows);
    return {
      valid: dropRow >= 0,
      dropRow,
      previewClearRows,
      previewAffectedObstacles,
      anchorCol: this.anchorCol,
      piece: this.currentPiece,
    };
  }

  _pushUndoSnapshot() {
    this.historyStack.push({
      grid: this.grid.clone(),
      movesLeft: this.movesLeft,
      movesUsed: this.movesUsed,
      score: this.score,
      combo: this.combo,
      fever: this.fever,
      feverReady: this.feverReady,
      goals: this.goals.map((g) => ({ ...g })),
      currentPiece: {
        ...this.currentPiece,
        cells: this.currentPiece.cells.map(([c, r]) => [c, r]),
      },
      nextQueue: this.nextQueue.map((p) => ({
        ...p,
        cells: p.cells.map(([c, r]) => [c, r]),
      })),
      anchorCol: this.anchorCol,
    });
    if (this.historyStack.length > 6) this.historyStack.shift();
  }

  /**
   * 玩家轻点屏幕：瞬间落块并结算
   */
  dropCurrentPiece() {
    if (this.state !== GAME_STATES.AIMING || !this.currentPiece) return null;

    const preview = this.getAimPreview();
    if (!preview.valid) {
      // 顶部被完全堵死 -> 进入救援状态
      this.failReason = 'top_out';
      this.state = GAME_STATES.RESCUE;
      return {
        placed: false,
        outcome: 'rescue',
        rescueInfo: this.getRescueInfo(),
      };
    }

    this._pushUndoSnapshot();

    const piece = this.currentPiece;
    const feverBlast = this.feverReady;
    if (feverBlast) {
      this.feverReady = false;
      this.fever = 0;
    }

    const summary = this.grid.commitPiece(piece.cells, this.anchorCol, piece.colorId, {
      isRainbow: piece.isRainbow,
      feverBlast,
    });

    this.movesLeft = Math.max(0, this.movesLeft - 1) + (summary.bonusMoves || 0);
    this.movesUsed += 1;

    // 应用目标增量与连消计分
    this._applySummaryToProgress(summary);

    // 推进下一块
    this.currentPiece = this.nextQueue.shift();
    this.nextQueue.push(
      this.director.drawNext(this.grid, this.getProgressRatio(), this.movesLeft)
    );

    const outcome = this._evaluatePostActionState(summary.topOut);
    return {
      placed: true,
      piece,
      anchorCol: this.anchorCol,
      feverBlast,
      summary,
      outcome,
      victoryInfo: outcome === 'victory' ? this.getVictoryInfo() : null,
      rescueInfo: outcome === 'rescue' ? this.getRescueInfo() : null,
      snapshot: this.getSnapshot(),
    };
  }

  _applySummaryToProgress(summary) {
    for (const g of this.goals) {
      if (g.type === 'rings') {
        g.current = Math.min(g.target, g.current + (summary.ringsCleared || 0));
      } else {
        const delta = summary.destroyedByType?.[g.type] || 0;
        g.current = Math.min(g.target, g.current + delta);
      }
    }

    if ((summary.ringsCleared || 0) > 0) {
      this.combo += 1;
      this.maxCombo = Math.max(this.maxCombo, this.combo);
      const ringScore = summary.ringsCleared * 120 * (1 + (this.combo - 1) * 0.45);
      this.score += Math.round(ringScore);

      // 虹光充能（单消 +35，双消 +75，三消直满！）
      const feverGain = summary.ringsCleared === 1 ? 35 : summary.ringsCleared === 2 ? 75 : 100;
      this.fever = Math.min(100, this.fever + feverGain);
      if (this.fever >= 100) this.feverReady = true;
    } else {
      this.combo = 0;
      this.score += 15;
    }

    const obstacleHits =
      (summary.destroyedByType?.[CELL_TYPES.CRATE] || 0) +
      (summary.destroyedByType?.[CELL_TYPES.FROST] || 0) +
      (summary.destroyedByType?.[CELL_TYPES.STARPOD] || 0) +
      (summary.destroyedByType?.[CELL_TYPES.STONE] || 0) +
      (summary.destroyedByType?.[CELL_TYPES.GIFT] || 0);
    this.score += obstacleHits * 80;
  }

  _evaluatePostActionState(topOut = false) {
    if (this.isVictory()) {
      this.state = GAME_STATES.VICTORY;
      this.activeTool = null;
      return 'victory';
    }
    if (topOut) {
      this.failReason = 'top_out';
      this.state = GAME_STATES.RESCUE;
      this.activeTool = null;
      return 'rescue';
    }
    if (this.movesLeft <= 0) {
      this.failReason = 'out_of_moves';
      this.state = GAME_STATES.RESCUE;
      this.activeTool = null;
      return 'rescue';
    }
    this.state = GAME_STATES.AIMING;
    return 'continue';
  }

  // ---- 6 大核心道具执行接口 ----

  enterToolTargeting(toolId) {
    if (this.state !== GAME_STATES.AIMING && this.state !== GAME_STATES.TARGETING) return false;
    if (this.activeTool === toolId) {
      this.activeTool = null;
      this.state = GAME_STATES.AIMING;
      return false;
    }
    this.activeTool = toolId;
    this.state = GAME_STATES.TARGETING;
    return true;
  }

  cancelToolTargeting() {
    this.activeTool = null;
    if (this.state === GAME_STATES.TARGETING) {
      this.state = GAME_STATES.AIMING;
    }
  }

  executeTargetTool(toolId, row, col) {
    let summary = null;
    if (toolId === 'mallet') {
      summary = this.grid.applyMallet(row, col);
    } else if (toolId === 'bomb') {
      summary = this.grid.applyBomb(row, col);
    } else if (toolId === 'laser') {
      summary = this.grid.applyRingLaser(row);
    }
    if (!summary) return null;

    this.activeTool = null;
    this._applySummaryToProgress(summary);
    const outcome = this._evaluatePostActionState(false);

    return {
      toolId,
      summary,
      outcome,
      victoryInfo: outcome === 'victory' ? this.getVictoryInfo() : null,
      rescueInfo: outcome === 'rescue' ? this.getRescueInfo() : null,
      snapshot: this.getSnapshot(),
    };
  }

  useRainbowProp() {
    if (this.state !== GAME_STATES.AIMING || !this.currentPiece) return false;
    if (this.currentPiece.isRainbow) return false;
    this.currentPiece = this.director.makePiece('RAINBOW_1');
    return true;
  }

  useRerollOrUndoProp() {
    if (this.state !== GAME_STATES.AIMING) return null;
    if (this.historyStack.length > 0) {
      const prev = this.historyStack.pop();
      this.grid = prev.grid;
      this.movesLeft = prev.movesLeft;
      this.movesUsed = prev.movesUsed;
      this.score = prev.score;
      this.combo = prev.combo;
      this.fever = prev.fever;
      this.feverReady = prev.feverReady;
      this.goals = prev.goals;
      this.currentPiece = prev.currentPiece;
      this.nextQueue = prev.nextQueue;
      this.anchorCol = prev.anchorCol;
      return { mode: 'undo', snapshot: this.getSnapshot() };
    }
    // 开局尚未落子 -> 免费刷新当前和预览方块
    this.currentPiece = this.director.drawNext(this.grid, this.getProgressRatio(), this.movesLeft);
    return { mode: 'reroll', snapshot: this.getSnapshot() };
  }

  /**
   * 救援复活（金币 / 模拟直购救急包 / 3秒模拟广告）
   */
  applyRevive({ extraMoves = REVIVE_CONFIG.extraMoves, clearTopRows = 0 } = {}) {
    if (this.state !== GAME_STATES.RESCUE && this.state !== GAME_STATES.DEFEAT) return null;
    this.reviveCount += 1;
    this.movesLeft += extraMoves;
    let clearedSummary = null;
    if (this.failReason === 'top_out' || clearTopRows > 0) {
      clearedSummary = this.grid.applyReviveClearTop(Math.max(3, clearTopRows));
    }
    this.failReason = null;
    this.state = GAME_STATES.AIMING;
    return {
      extraMoves,
      clearedSummary,
      snapshot: this.getSnapshot(),
    };
  }

  getVictoryInfo() {
    const [s3, s2] = this.level.starThresholds;
    const stars = this.movesLeft >= s3 ? 3 : this.movesLeft >= s2 ? 2 : 1;
    const moveBonusCoins = this.movesLeft * 4;
    const totalCoins = this.level.rewardCoins + moveBonusCoins;
    return {
      levelId: this.level.id,
      stars,
      score: this.score + this.movesLeft * 50,
      movesLeft: this.movesLeft,
      maxCombo: this.maxCombo,
      baseCoins: this.level.rewardCoins,
      moveBonusCoins,
      totalCoins,
      isBoss: this.level.pinType === 'boss',
      isFinal1000: this.level.id === 1000,
    };
  }

  getRescueInfo() {
    const pct = Math.min(99, Math.max(12, Math.round(this.getProgressRatio() * 100)));
    const focus = this.grid.findMostPainfulFocus(this.goals);

    // 精准构造“差一点就过”痛点文案
    const remainingParts = [];
    for (const g of this.goals) {
      const rem = Math.max(0, g.target - g.current);
      if (rem > 0) {
        remainingParts.push(`${rem} 个${g.label.replace(/^消除|^击破|^收集|^融化|^击碎/, '')}`);
      }
    }
    const remainingText = remainingParts.join('、') || '最后 1 步';
    const isNearMiss = pct >= 70;

    let headline = this.failReason === 'top_out'
      ? '塔身触顶告急！'
      : (isNearMiss ? `太可惜了！进度已达 ${pct}%！` : `步数耗尽（进度 ${pct}%）`);

    let subline = this.failReason === 'top_out'
      ? `就差 ${remainingText} 就能通关！削平顶层 3 圈即可绝地翻盘！`
      : `距离通关仅差 ${remainingText}！再加几步稳稳拿下！`;

    return {
      failReason: this.failReason,
      progressPercent: pct,
      isNearMiss,
      headline,
      subline,
      remainingText,
      focus,
      canFreeAdRevive: !this.adReviveUsed,
      reviveCoinCost: REVIVE_CONFIG.coinPrice,
    };
  }

  /**
   * 计算各层接近满圈的状态（解决 28 列圆柱背面缺口盲区：告诉玩家哪层还差几格、缺口在左还是在右）
   */
  getNearFullRows() {
    const cols = this.grid.cols;
    const list = [];
    for (let r = 0; r < this.grid.rows; r++) {
      let filled = 0;
      let firstGapCol = -1;
      let bestDist = Infinity;
      let bestSignedDiff = 0;

      for (let c = 0; c < cols; c++) {
        const cell = this.grid.cells[r][c];
        if (cell) {
          filled++;
        } else {
          // 找离当前正前方 anchorCol 最近的缺口及旋转方向
          let diff = c - this.anchorCol;
          while (diff > cols / 2) diff -= cols;
          while (diff < -cols / 2) diff += cols;
          const dist = Math.abs(diff);
          if (dist < bestDist) {
            bestDist = dist;
            firstGapCol = c;
            bestSignedDiff = diff;
          }
        }
      }
      const missing = cols - filled;
      if (filled > 0 && missing > 0 && missing <= 5) {
        // diff > 0 表示缺口在柱子右侧（需向左滑转过来），diff < 0 表示在左侧
        const dir = bestDist <= 2 ? 'center' : (bestSignedDiff > 0 ? 'right' : 'left');
        list.push({ row: r, filled, cols, missing, gapCol: firstGapCol, dir });
      }
    }
    // 优先展示最接近满圈的最多 3 层
    return list.sort((a, b) => a.missing - b.missing || a.row - b.row).slice(0, 3);
  }

  getSnapshot() {
    return {
      level: this.level,
      state: this.state,
      movesLeft: this.movesLeft,
      movesUsed: this.movesUsed,
      score: this.score,
      combo: this.combo,
      fever: this.fever,
      feverReady: this.feverReady,
      activeTool: this.activeTool,
      anchorCol: this.anchorCol,
      goals: this.goals.map((g) => ({ ...g })),
      progressPercent: Math.round(this.getProgressRatio() * 100),
      currentPiece: this.currentPiece,
      nextQueue: this.nextQueue,
      aimPreview: this.getAimPreview(),
      nearFullRows: this.getNearFullRows(),
      highestRow: this.grid.getHighestOccupiedRow(),
      canUndo: this.historyStack.length > 0,
    };
  }
}
