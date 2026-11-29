// games/cylinder-blocks/src/core/cylinderGrid.js
// 圆柱环形拓扑逻辑网格：模 C 环绕碰撞、旋转 Kick、Ghost 落点预测、满圈消层、障碍击破、星光胶囊护送与重力坍塌

import { CELL_TYPES, PIECE_SHAPES } from './constants.js';

let _nextUid = 1;
function nextUid() {
  return _nextUid++;
}

export function wrapCol(col, cols) {
  return ((col % cols) + cols) % cols;
}

export function rotateShapeCells(cells, times = 1) {
  let out = cells.map(([dc, dr]) => [dc, dr]);
  const steps = ((times % 4) + 4) % 4;
  for (let s = 0; s < steps; s++) {
    // 顺时针 90°: (dc, dr) -> (dr, -dc)
    out = out.map(([dc, dr]) => [dr, -dc]);
    // 归一化使最小 dr == 0 且 dc 围绕 0 居中
    let minR = Infinity;
    let minC = Infinity;
    let maxC = -Infinity;
    for (const [c, r] of out) {
      if (r < minR) minR = r;
      if (c < minC) minC = c;
      if (c > maxC) maxC = c;
    }
    const shiftC = Math.floor((minC + maxC) / 2);
    out = out.map(([c, r]) => [c - shiftC, r - minR]);
  }
  return out;
}

export class CylinderGrid {
  constructor(cols, rows, dangerRow = 12) {
    this.cols = cols;
    this.rows = rows;
    this.dangerRow = dangerRow;
    this.cells = Array.from({ length: rows }, () => Array(cols).fill(null));
  }

  clone() {
    const copy = new CylinderGrid(this.cols, this.rows, this.dangerRow);
    for (let r = 0; r < this.rows; r++) {
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (cell) copy.cells[r][c] = { ...cell };
      }
    }
    return copy;
  }

  loadInitialCells(initialCells) {
    for (let r = 0; r < this.rows; r++) {
      this.cells[r].fill(null);
    }
    for (const item of initialCells) {
      const wc = wrapCol(item.col, this.cols);
      if (item.row >= 0 && item.row < this.rows) {
        this.cells[item.row][wc] = {
          uid: nextUid(),
          type: item.type || CELL_TYPES.NORMAL,
          colorId: item.colorId ?? 0,
          hp: item.hp ?? 1,
        };
      }
    }
  }

  get(row, col) {
    if (row < 0 || row >= this.rows) return undefined;
    return this.cells[row][wrapCol(col, this.cols)];
  }

  set(row, col, cellObj) {
    if (row < 0 || row >= this.rows) return;
    this.cells[row][wrapCol(col, this.cols)] = cellObj;
  }

  getHighestOccupiedRow() {
    for (let r = this.rows - 1; r >= 0; r--) {
      for (let c = 0; c < this.cols; c++) {
        if (this.cells[r][c]) return r;
      }
    }
    return -1;
  }

  canPlace(shapeCells, anchorCol, anchorRow) {
    for (const [dc, dr] of shapeCells) {
      const r = anchorRow + dr;
      const c = wrapCol(anchorCol + dc, this.cols);
      if (r < 0 || r >= this.rows) return false;
      if (this.cells[r][c] !== null) return false;
    }
    return true;
  }

  /**
   * 计算悬停积木从顶部笔直下落的最终落点行号；若顶部被完全堵死返回 -1
   */
  computeDropRow(shapeCells, anchorCol) {
    let maxDr = 0;
    for (const [, dr] of shapeCells) {
      if (dr > maxDr) maxDr = dr;
    }
    const startRow = this.rows - 1 - maxDr;
    if (!this.canPlace(shapeCells, anchorCol, startRow)) {
      return -1;
    }
    let dropRow = startRow;
    while (dropRow > 0 && this.canPlace(shapeCells, anchorCol, dropRow - 1)) {
      dropRow--;
    }
    return dropRow;
  }

  /**
   * 预判落下后哪些行会立刻满圈消除（用于金色流光投影预警）
   */
  previewClearRows(shapeCells, anchorCol, dropRow) {
    if (dropRow < 0) return [];
    const addedByRow = new Map();
    for (const [dc, dr] of shapeCells) {
      const r = dropRow + dr;
      const c = wrapCol(anchorCol + dc, this.cols);
      if (!addedByRow.has(r)) addedByRow.set(r, new Set());
      addedByRow.get(r).add(c);
    }
    const fullRows = [];
    for (const [r, addedCols] of addedByRow.entries()) {
      if (r < 0 || r >= this.rows) continue;
      let full = true;
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (!cell && !addedCols.has(c)) {
          full = false;
          break;
        }
        // 发条石块不可直接靠填满一次就消除（但当行填满时会被震伤 -1 hp，若 hp == 1 则同行消除）
        if (cell && cell.type === CELL_TYPES.STONE && cell.hp > 1) {
          full = false;
          break;
        }
      }
      if (full) fullRows.push(r);
    }
    return fullRows.sort((a, b) => a - b);
  }

  /**
   * 预判本次满圈消除将会直接击破或震伤的障碍坐标（用于木箱/障碍高亮锁定预警）
   */
  previewAffectedObstacles(previewClearRows) {
    if (!previewClearRows || previewClearRows.length === 0) return [];
    const affectedRows = new Set();
    for (const r of previewClearRows) {
      affectedRows.add(r);
      if (r - 1 >= 0) affectedRows.add(r - 1);
      if (r + 1 < this.rows) affectedRows.add(r + 1);
    }
    const list = [];
    for (const r of affectedRows) {
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (cell && cell.type !== CELL_TYPES.NORMAL) {
          list.push({ row: r, col: c, type: cell.type });
        }
      }
    }
    return list;
  }

  /**
   * 检查是否有一整圈已满（不含未破甲的高血量发条石块）
   */
  findFullRows() {
    const fullRows = [];
    for (let r = 0; r < this.rows; r++) {
      let filled = true;
      let hasHardStone = false;
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (!cell) {
          filled = false;
          break;
        }
        if (cell.type === CELL_TYPES.STONE && cell.hp > 1) {
          hasHardStone = true;
        }
      }
      if (filled && !hasHardStone) {
        fullRows.push(r);
      }
    }
    return fullRows;
  }

  /**
   * 检查是否有被填满但卡在发条石块（hp>1）上的行，给予石块一次强力震伤
   */
  damageStonesInFilledRows(summary) {
    let damagedAny = false;
    for (let r = 0; r < this.rows; r++) {
      let filled = true;
      let hardStones = [];
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (!cell) {
          filled = false;
          break;
        }
        if (cell.type === CELL_TYPES.STONE && cell.hp > 1) {
          hardStones.push({ r, c, cell });
        }
      }
      if (filled && hardStones.length > 0) {
        for (const s of hardStones) {
          s.cell.hp -= 1;
          summary.damagedCells.push({ row: s.r, col: s.c, type: s.cell.type, hpLeft: s.cell.hp });
          damagedAny = true;
        }
      }
    }
    return damagedAny;
  }

  /**
   * 落下一块积木并执行完整的消除、破障、收集星光胶囊、重力坍塌与连消结算
   */
  commitPiece(shapeCells, anchorCol, colorId, { isRainbow = false, feverBlast = false } = {}) {
    const dropRow = this.computeDropRow(shapeCells, anchorCol);
    if (dropRow < 0) {
      return { placed: false, topOut: true };
    }

    const placedCoords = [];
    for (const [dc, dr] of shapeCells) {
      const r = dropRow + dr;
      const c = wrapCol(anchorCol + dc, this.cols);
      this.cells[r][c] = {
        uid: nextUid(),
        type: CELL_TYPES.NORMAL,
        colorId,
        hp: 1,
        isRainbow,
      };
      placedCoords.push({ row: r, col: c });
    }

    const summary = {
      placed: true,
      dropRow,
      placedCoords,
      ringsCleared: 0,
      clearedRowsHistory: [],
      cascadeCount: 0,
      destroyedByType: {
        [CELL_TYPES.CRATE]: 0,
        [CELL_TYPES.FROST]: 0,
        [CELL_TYPES.STARPOD]: 0,
        [CELL_TYPES.STONE]: 0,
        [CELL_TYPES.GIFT]: 0,
      },
      damagedCells: [],
      removedCells: [],
      bonusMoves: 0,
      bonusCoins: 0,
      topOut: false,
    };

    // 彩虹万能块或 Fever 黄金落块：落地瞬间震伤四周相邻障碍 1 点耐久
    if (isRainbow || feverBlast) {
      const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]];
      const visited = new Set();
      for (const p of placedCoords) {
        for (const [dr, dc] of dirs) {
          const nr = p.row + dr;
          const nc = wrapCol(p.col + dc, this.cols);
          const k = `${nr},${nc}`;
          if (visited.has(k) || nr < 0 || nr >= this.rows) continue;
          visited.add(k);
          this._damageObstacleAt(nr, nc, 1, summary);
        }
      }
    }

    // 循环结算：满圈消除 -> 邻接破障 -> 星光胶囊落地收集 -> 悬空孤块重力坍塌 -> 检查二次连消
    this._resolveBoardLoops(summary);

    // 检查是否触碰红线封顶（任何方块位于 row >= dangerRow）
    if (this.getHighestOccupiedRow() >= this.dangerRow) {
      summary.topOut = true;
    }

    return summary;
  }

  _damageObstacleAt(r, c, dmg, summary) {
    const wc = wrapCol(c, this.cols);
    if (r < 0 || r >= this.rows) return false;
    const cell = this.cells[r][wc];
    if (!cell || cell.type === CELL_TYPES.NORMAL) return false;

    if (cell.type === CELL_TYPES.STARPOD) {
      // 星光胶囊被满圈直接包裹时也算成功解救收集
      return false;
    }

    cell.hp -= dmg;
    if (cell.hp <= 0) {
      this.cells[r][wc] = null;
      summary.removedCells.push({ row: r, col: wc, type: cell.type, colorId: cell.colorId });
      if (summary.destroyedByType[cell.type] !== undefined) {
        summary.destroyedByType[cell.type] += 1;
      }
      if (cell.type === CELL_TYPES.GIFT) {
        summary.bonusMoves += 2;
        summary.bonusCoins += 25;
      }
      return true;
    } else {
      summary.damagedCells.push({ row: r, col: wc, type: cell.type, hpLeft: cell.hp });
      return false;
    }
  }

  _collectBottomStarpods(summary) {
    let collected = 0;
    for (let c = 0; c < this.cols; c++) {
      const cell = this.cells[0][c];
      if (cell && cell.type === CELL_TYPES.STARPOD) {
        this.cells[0][c] = null;
        summary.destroyedByType[CELL_TYPES.STARPOD] += 1;
        summary.removedCells.push({ row: 0, col: c, type: CELL_TYPES.STARPOD, colorId: cell.colorId });
        collected++;
      }
    }
    return collected;
  }

  _applyLocalGravity() {
    // 仅对 STARPOD 胶囊与被下方整空拖坠的单列局部下落，保留经典俄罗斯方块塔形又制造爽快连锁
    let moved = false;
    for (let r = 1; r < this.rows; r++) {
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (!cell) continue;
        if (cell.type === CELL_TYPES.STARPOD && this.cells[r - 1][c] === null) {
          let targetR = r - 1;
          while (targetR > 0 && this.cells[targetR - 1][c] === null) {
            targetR--;
          }
          this.cells[targetR][c] = cell;
          this.cells[r][c] = null;
          moved = true;
        }
      }
    }
    return moved;
  }

  _resolveBoardLoops(summary) {
    let safety = 0;
    while (safety++ < 12) {
      let changed = false;

      // 先处理卡在高耐久发条石块上的满行（对石块造成震伤）
      if (this.damageStonesInFilledRows(summary)) {
        changed = true;
      }

      const fullRows = this.findFullRows();
      if (fullRows.length > 0) {
        summary.cascadeCount += 1;
        summary.ringsCleared += fullRows.length;
        summary.clearedRowsHistory.push([...fullRows]);

        const fullSet = new Set(fullRows);
        // 1. 邻接行障碍物受到消层冲击（上下相邻行）
        const adjacentRows = new Set();
        for (const r of fullRows) {
          if (r - 1 >= 0 && !fullSet.has(r - 1)) adjacentRows.add(r - 1);
          if (r + 1 < this.rows && !fullSet.has(r + 1)) adjacentRows.add(r + 1);
        }
        for (const ar of adjacentRows) {
          for (let c = 0; c < this.cols; c++) {
            const cell = this.cells[ar][c];
            if (cell && (cell.type === CELL_TYPES.CRATE || cell.type === CELL_TYPES.FROST || cell.type === CELL_TYPES.GIFT || cell.type === CELL_TYPES.STONE)) {
              this._damageObstacleAt(ar, c, 1, summary);
            }
          }
        }

        // 2. 清除满圈行（行内若含高耐久糖霜则先破一层留余？为了极度爽感，满圈直接整圈清空并计入全破！）
        for (const r of fullRows) {
          for (let c = 0; c < this.cols; c++) {
            const cell = this.cells[r][c];
            if (!cell) continue;
            summary.removedCells.push({ row: r, col: c, type: cell.type, colorId: cell.colorId });
            if (summary.destroyedByType[cell.type] !== undefined) {
              summary.destroyedByType[cell.type] += 1;
            }
            if (cell.type === CELL_TYPES.GIFT) {
              summary.bonusMoves += 2;
              summary.bonusCoins += 25;
            }
          }
        }

        // 3. 移除满行并让上方整层平滑下移
        const nextRows = [];
        for (let r = 0; r < this.rows; r++) {
          if (!fullSet.has(r)) nextRows.push(this.cells[r]);
        }
        while (nextRows.length < this.rows) {
          nextRows.push(Array(this.cols).fill(null));
        }
        this.cells = nextRows;
        changed = true;
      }

      // 4. 星光胶囊局部重力下坠与触底收集
      if (this._applyLocalGravity()) changed = true;
      if (this._collectBottomStarpods(summary) > 0) changed = true;

      if (!changed) break;
    }
  }

  // ---- 6 大核心道具原子操作 ----

  applyMallet(row, col) {
    const wc = wrapCol(col, this.cols);
    const cell = this.get(row, wc);
    if (!cell) return null;

    const summary = this._emptyToolSummary('mallet', { row, col: wc });
    this.cells[row][wc] = null;
    summary.removedCells.push({ row, col: wc, type: cell.type, colorId: cell.colorId });
    if (summary.destroyedByType[cell.type] !== undefined) {
      summary.destroyedByType[cell.type] += 1;
    }
    if (cell.type === CELL_TYPES.GIFT) {
      summary.bonusMoves += 2;
      summary.bonusCoins += 25;
    }
    this._resolveBoardLoops(summary);
    return summary;
  }

  applyBomb(centerRow, centerCol) {
    const wc = wrapCol(centerCol, this.cols);
    const summary = this._emptyToolSummary('bomb', { row: centerRow, col: wc });
    let hit = 0;
    for (let dr = -1; dr <= 1; dr++) {
      const r = centerRow + dr;
      if (r < 0 || r >= this.rows) continue;
      for (let dc = -1; dc <= 1; dc++) {
        const c = wrapCol(wc + dc, this.cols);
        const cell = this.cells[r][c];
        if (!cell) continue;
        this.cells[r][c] = null;
        summary.removedCells.push({ row: r, col: c, type: cell.type, colorId: cell.colorId });
        if (summary.destroyedByType[cell.type] !== undefined) {
          summary.destroyedByType[cell.type] += 1;
        }
        if (cell.type === CELL_TYPES.GIFT) {
          summary.bonusMoves += 2;
          summary.bonusCoins += 25;
        }
        hit++;
      }
    }
    if (hit === 0) return null;
    this._resolveBoardLoops(summary);
    return summary;
  }

  applyRingLaser(targetRow) {
    if (targetRow < 0 || targetRow >= this.rows) return null;
    let hasAny = false;
    for (let c = 0; c < this.cols; c++) {
      if (this.cells[targetRow][c]) {
        hasAny = true;
        break;
      }
    }
    if (!hasAny) return null;

    const summary = this._emptyToolSummary('laser', { row: targetRow, col: 0 });
    for (let c = 0; c < this.cols; c++) {
      const cell = this.cells[targetRow][c];
      if (!cell) continue;
      summary.removedCells.push({ row: targetRow, col: c, type: cell.type, colorId: cell.colorId });
      if (summary.destroyedByType[cell.type] !== undefined) {
        summary.destroyedByType[cell.type] += 1;
      }
      if (cell.type === CELL_TYPES.GIFT) {
        summary.bonusMoves += 2;
        summary.bonusCoins += 25;
      }
    }
    // 整层蒸发并计入消圈进度 + 上方整体下移
    this.cells.splice(targetRow, 1);
    this.cells.push(Array(this.cols).fill(null));
    summary.ringsCleared += 1;
    summary.clearedRowsHistory.push([targetRow]);
    this._resolveBoardLoops(summary);
    return summary;
  }

  applyReviveClearTop(count = 3) {
    const highest = this.getHighestOccupiedRow();
    const summary = this._emptyToolSummary('revive', { row: highest, col: 0 });
    if (highest < 0) return summary;
    const minRow = Math.max(0, highest - count + 1);
    for (let r = highest; r >= minRow; r--) {
      for (let c = 0; c < this.cols; c++) {
        const cell = this.cells[r][c];
        if (!cell) continue;
        // 保护未收集的星光胶囊不被误删，仅清理顶部冗余普通块和障碍
        if (cell.type === CELL_TYPES.STARPOD) continue;
        this.cells[r][c] = null;
        summary.removedCells.push({ row: r, col: c, type: cell.type, colorId: cell.colorId });
      }
    }
    this._resolveBoardLoops(summary);
    return summary;
  }

  /**
   * 寻找最接近通关的关键残余目标或最满一层的最后缺口（用于失败救援镜头聚焦）
   */
  findMostPainfulFocus(goalsState) {
    // 1. 优先聚焦剩余特殊障碍目标
    for (const g of goalsState) {
      if (g.type !== 'rings' && g.current < g.target) {
        for (let r = 0; r < this.rows; r++) {
          for (let c = 0; c < this.cols; c++) {
            const cell = this.cells[r][c];
            if (cell && cell.type === g.type) {
              return { row: r, col: c, reason: g.type };
            }
          }
        }
      }
    }
    // 2. 否则聚焦最接近满圈的那一层的空白缺口
    let bestRow = 0;
    let bestFilled = -1;
    let gapCol = 0;
    for (let r = 0; r < this.rows; r++) {
      let filled = 0;
      let firstGap = 0;
      for (let c = 0; c < this.cols; c++) {
        if (this.cells[r][c]) filled++;
        else firstGap = c;
      }
      if (filled > bestFilled && filled < this.cols) {
        bestFilled = filled;
        bestRow = r;
        gapCol = firstGap;
      }
    }
    return { row: bestRow, col: gapCol, reason: 'rings', missingCount: this.cols - bestFilled };
  }

  /**
   * 统计所有可放置的形状与最高收益（供 tensionDirector 与自动化验证使用）
   */
  evaluateBestPlacement(shapeId) {
    const base = PIECE_SHAPES[shapeId]?.cells;
    if (!base) return { bestClear: 0, bestFill: 0, valid: false };
    let bestScore = -Infinity;
    let bestClear = 0;
    let bestCol = 0;
    let bestRot = 0;
    let bestRow = -1;

    for (let rot = 0; rot < 4; rot++) {
      const cells = rotateShapeCells(base, rot);
      for (let col = 0; col < this.cols; col++) {
        const dropRow = this.computeDropRow(cells, col);
        if (dropRow < 0) continue;
        const clears = this.previewClearRows(cells, col, dropRow).length;
        // 计算落点紧实度（越低越好、消层越多越好、产生下方悬空洞越少越好）
        let holes = 0;
        let touches = 0;
        for (const [dc, dr] of cells) {
          const r = dropRow + dr;
          const c = wrapCol(col + dc, this.cols);
          if (r === 0 || this.cells[r - 1][c]) touches++;
          else holes++;
          if (this.cells[r][wrapCol(c - 1, this.cols)]) touches += 0.5;
          if (this.cells[r][wrapCol(c + 1, this.cols)]) touches += 0.5;
        }
        const score = clears * 100 - dropRow * 4.5 - holes * 9 + touches * 2.2;
        if (score > bestScore) {
          bestScore = score;
          bestClear = clears;
          bestCol = col;
          bestRot = rot;
          bestRow = dropRow;
        }
      }
    }
    return {
      valid: bestRow >= 0,
      bestScore,
      bestClear,
      bestCol,
      bestRot,
      bestRow,
    };
  }

  _emptyToolSummary(toolId, origin) {
    return {
      toolId,
      origin,
      ringsCleared: 0,
      clearedRowsHistory: [],
      cascadeCount: 0,
      destroyedByType: {
        [CELL_TYPES.CRATE]: 0,
        [CELL_TYPES.FROST]: 0,
        [CELL_TYPES.STARPOD]: 0,
        [CELL_TYPES.STONE]: 0,
        [CELL_TYPES.GIFT]: 0,
      },
      damagedCells: [],
      removedCells: [],
      bonusMoves: 0,
      bonusCoins: 0,
      topOut: false,
    };
  }
}
