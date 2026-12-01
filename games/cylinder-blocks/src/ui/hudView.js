// games/cylinder-blocks/src/ui/hudView.js
// 局内顶部 HUD（关卡、目标进度、步数心跳预警、Fever 虹光条）+ 底部操作区（旋块/落块/Next预览 + 5大局内道具栏）

import { showToast } from '../../../../shared/web-ui.js';
import { BLOCK_COLORS, PROPS_CONFIG, RAINBOW_COLOR } from '../core/constants.js';

const GOAL_META = {
  rings: {
    icon: '⭕',
    title: '消满整圈',
    help: '把同一层绕圆柱填满一圈即可消除 1 圈！',
  },
  crate: {
    icon: '📦',
    title: '击破木箱',
    help: '消除木箱所在层或上下相邻层，或用重锤/炸弹即可击碎木箱！',
  },
  frost: {
    icon: '❄️',
    title: '融化糖霜',
    help: '糖霜冰块有 2 层耐久，消除相邻层 2 次或用炸弹即可融化！',
  },
  starpod: {
    icon: '⭐',
    title: '收集星胶囊',
    help: '消除星光胶囊下方的积木让它落到最底层，或直接消除它所在层即可收集！',
  },
  stone: {
    icon: '⚙️',
    title: '击碎发条石',
    help: '发条石块较坚硬，填满整层震伤 2 次或使用重锤/炸弹/激光环可击碎！',
  },
};

export class HudView {
  constructor(slots, uiBundle, callbacks) {
    this.slots = slots;
    this.ui = uiBundle;
    this.cb = callbacks;
    this._buildDom();
  }

  _propIconHtml(prop) {
    const url = this.ui?.iconUrl?.('icon_sheet_props', prop.iconKey);
    if (url) {
      return `<img class="prop-icon-img" src="${url}" alt="${prop.name}" draggable="false" />`;
    }
    return `<span class="prop-icon-emoji">${prop.emoji}</span>`;
  }

  _buildDom() {
    this.slots.top.innerHTML = `
      <header class="hud-top">
        <div class="hud-top-row">
          <div class="hud-left-actions">
            <button type="button" class="hud-round-btn" id="btn-open-map" title="1000 关地图">🗺️</button>
            <button type="button" class="hud-round-btn" id="btn-audio-toggle" title="音效开关">🔊</button>
          </div>

          <div class="hud-level-pill" id="hud-level-pill">
            <span class="lvl-num" id="hud-level-num">第 1 关</span>
            <span class="lvl-badge" id="hud-level-badge">新手教学</span>
          </div>

          <div class="hud-right-actions">
            <button type="button" class="hud-coin-pill" id="btn-open-shop" title="马卡龙道具商城">
              <span class="coin-dot">🪙</span>
              <span id="hud-coin-val">280</span>
              <span class="coin-plus">+</span>
            </button>
          </div>
        </div>

        <div class="hud-status-bar">
          <div class="hud-moves-box" id="hud-moves-box">
            <span class="moves-label">剩余步数</span>
            <strong class="moves-val" id="hud-moves-val">14</strong>
          </div>

          <div class="hud-goals-panel">
            <span class="goals-panel-title">🎯 本关通关目标（点击看说明）</span>
            <div class="hud-goals-wrap" id="hud-goals-wrap"></div>
          </div>

          <div class="hud-next-box" title="下一块预览">
            <span class="next-label">下块</span>
            <canvas id="hud-next-canvas" width="46" height="46"></canvas>
          </div>
        </div>

        <div class="hud-fever-wrap">
          <div class="fever-label-row">
            <span id="hud-chapter-label">第1章 · 枫木糖果工坊</span>
            <span id="hud-fever-text">🌈 虹光充能 0%</span>
          </div>
          <div class="fever-track">
            <div class="fever-fill" id="hud-fever-fill" style="width:0%"></div>
          </div>
        </div>
      </header>
    `;

    this.slots.overlay.innerHTML = `
      <div class="hud-center-banners">
        <div class="clear-preview-toast hidden" id="hud-clear-preview">✨ 满圈消层就绪！轻点直落</div>
        <div class="tool-targeting-banner hidden" id="hud-tool-banner">
          <span id="hud-tool-banner-text">点击塔上任意方块使用道具</span>
          <button type="button" class="tool-cancel-btn" id="btn-cancel-tool">取消</button>
        </div>
        <div class="near-full-radar" id="hud-near-full-radar"></div>
        <div class="combo-float-layer" id="hud-float-layer"></div>
      </div>
    `;

    this.slots.bottom.innerHTML = `
      <footer class="hud-bottom">
        <div class="hud-controls-row">
          <button type="button" class="btn-ui btn-secondary-ui ctrl-rotate-btn" id="btn-rotate-piece">↻ 旋转积木</button>
          <button type="button" class="btn-ui btn-primary-ui ctrl-drop-btn" id="btn-drop-piece">⬇ 轻点落块</button>
        </div>

        <div class="hud-props-bar" id="hud-props-bar">
          ${PROPS_CONFIG.map((p) => `
            <button type="button" class="prop-slot-btn" data-prop="${p.id}" title="${p.name}：${p.desc}">
              <div class="prop-icon-wrap">${this._propIconHtml(p)}</div>
              <span class="prop-name">${p.shortName}</span>
              <span class="prop-count" id="prop-count-${p.id}">0</span>
            </button>
          `).join('')}
        </div>
      </footer>
    `;

    const q = (sel) =>
      this.slots.top.querySelector(sel) ||
      this.slots.overlay.querySelector(sel) ||
      this.slots.bottom.querySelector(sel);

    q('#btn-open-map').addEventListener('click', () => this.cb.onOpenMap?.());
    q('#hud-level-pill').addEventListener('click', () => this.cb.onOpenMap?.());
    q('#btn-open-shop').addEventListener('click', () => this.cb.onOpenShop?.());
    q('#btn-audio-toggle').addEventListener('click', () => this.cb.onToggleAudio?.());
    q('#btn-rotate-piece').addEventListener('click', () => this.cb.onRotatePiece?.());
    q('#btn-drop-piece').addEventListener('click', () => this.cb.onDropPiece?.());
    q('#btn-cancel-tool').addEventListener('click', () => this.cb.onCancelTool?.());

    this.slots.bottom.querySelectorAll('.prop-slot-btn').forEach((btn) => {
      btn.addEventListener('click', () => this.cb.onClickProp?.(btn.dataset.prop));
    });

    this.elLevelNum = q('#hud-level-num');
    this.elLevelBadge = q('#hud-level-badge');
    this.elCoinVal = q('#hud-coin-val');
    this.elMovesBox = q('#hud-moves-box');
    this.elMovesVal = q('#hud-moves-val');
    this.elGoalsWrap = q('#hud-goals-wrap');
    this.elNextCanvas = q('#hud-next-canvas');
    this.elChapterLabel = q('#hud-chapter-label');
    this.elFeverText = q('#hud-fever-text');
    this.elFeverFill = q('#hud-fever-fill');
    this.elClearPreview = q('#hud-clear-preview');
    this.elToolBanner = q('#hud-tool-banner');
    this.elToolBannerText = q('#hud-tool-banner-text');
    this.elNearFullRadar = q('#hud-near-full-radar');
    this.elFloatLayer = q('#hud-float-layer');
    this.elAudioBtn = q('#btn-audio-toggle');
  }

  render(snapshot, storeData) {
    const { level, movesLeft, goals, fever, feverReady, activeTool, aimPreview, nextQueue } = snapshot;

    this.elLevelNum.textContent = `第 ${level.id} 关`;
    this.elLevelBadge.textContent = level.pinBadge.label;
    this.elLevelBadge.className = `lvl-badge tone-${level.pinBadge.tone}`;
    this.elChapterLabel.textContent = `${level.chapter.badge} 第${level.chapterId}章 · ${level.chapter.name} (${level.cols}列)`;
    this.elCoinVal.textContent = storeData.coins.toLocaleString();
    this.elAudioBtn.textContent = storeData.sfxEnabled ? '🔊' : '🔇';

    // 步数与临门一脚低步数红金脉冲警告
    this.elMovesVal.textContent = String(movesLeft);
    const isUrgent = movesLeft <= 4;
    this.elMovesBox.classList.toggle('urgent', isUrgent);

    // 目标芯片：明确写出中文动作+进度，点击弹出通俗解释
    this.elGoalsWrap.innerHTML = goals.map((g) => {
      const meta = GOAL_META[g.type] || { icon: '🎯', title: g.label || '完成目标', help: '达成全部目标即可过关！' };
      const done = g.current >= g.target;
      const rem = Math.max(0, g.target - g.current);
      return `
        <button type="button" class="goal-chip ${done ? 'done' : ''} ${!done && rem === 1 && isUrgent ? 'almost' : ''}" data-goal-type="${g.type}" title="${meta.help}">
          <span class="goal-icon">${meta.icon}</span>
          <span class="goal-meta">
            <span class="goal-title">${meta.title}</span>
            <strong class="goal-text">${done ? '✓ 已达成' : `${g.current} / ${g.target}`}</strong>
          </span>
        </button>
      `;
    }).join('');

    this.elGoalsWrap.querySelectorAll('.goal-chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        const meta = GOAL_META[chip.dataset.goalType];
        if (meta) showToast(`${meta.icon} ${meta.title}：${meta.help}`, 2600);
      });
    });

    // Fever 虹光条
    this.elFeverFill.style.width = `${Math.min(100, fever)}%`;
    this.elFeverFill.classList.toggle('ready', feverReady);
    this.elFeverText.textContent = feverReady
      ? '✨ 黄金震障已就绪！下块附带破障波'
      : `🌈 虹光充能 ${fever}%`;

    // 满圈流光预警条（同步预告即将击破的木箱/障碍数量）
    const clearN = aimPreview?.previewClearRows?.length || 0;
    const hitObsCount = aimPreview?.previewAffectedObstacles?.length || 0;
    if (clearN > 0 && !activeTool) {
      const obsTip = hitObsCount > 0 ? ` ＋ 击破 ${hitObsCount} 个目标障碍！` : '';
      this.elClearPreview.textContent = clearN >= 2
        ? `🔥 超级连消！轻点直落连消 ${clearN} 圈${obsTip}`
        : `✨ 满圈就绪！轻点直落消 1 圈${obsTip}`;
      this.elClearPreview.classList.remove('hidden');
    } else {
      this.elClearPreview.classList.add('hidden');
    }

    // 道具瞄准提示条
    if (activeTool) {
      const cfg = PROPS_CONFIG.find((p) => p.id === activeTool);
      this.elToolBannerText.textContent = `${cfg?.emoji || ''} ${cfg?.hint || '点击目标方块'}`;
      this.elToolBanner.classList.remove('hidden');
    } else {
      this.elToolBanner.classList.add('hidden');
    }

    // 背面缺口雷达：显示最接近满圈的 1~3 层还差几格，点击可一键把圆柱转到该缺口正前方
    const nearRows = snapshot.nearFullRows || [];
    if (nearRows.length > 0 && !activeTool) {
      this.elNearFullRadar.innerHTML = nearRows.map((nr) => {
        const arrow = nr.dir === 'left' ? '◀' : nr.dir === 'right' ? '▶' : '●';
        return `
          <button type="button" class="radar-chip ${nr.missing === 1 ? 'hot' : ''}" data-gap-col="${nr.gapCol}" title="点击转到第 ${nr.row + 1} 层缺口处">
            <span>第${nr.row + 1}层</span>
            <strong>差${nr.missing}格</strong>
            <span class="radar-dir">${arrow}</span>
          </button>
        `;
      }).join('');
      this.elNearFullRadar.querySelectorAll('.radar-chip').forEach((btn) => {
        btn.addEventListener('click', () => {
          this.cb.onFocusGapCol?.(Number(btn.dataset.gapCol));
        });
      });
    } else {
      this.elNearFullRadar.innerHTML = '';
    }

    // 渲染 Next 方块小图
    this._drawNextPiece(nextQueue?.[0]);

    // 底部 5 大局内道具栏数量与智能推荐脉动
    const suggestProp = isUrgent && snapshot.progressPercent >= 55
      ? (clearN === 0 ? 'rainbow' : 'mallet')
      : null;

    this.slots.bottom.querySelectorAll('.prop-slot-btn').forEach((btn) => {
      const pid = btn.dataset.prop;
      const count = storeData.props[pid] || 0;
      const badge = btn.querySelector('.prop-count');
      badge.textContent = count > 0 ? String(count) : '+';
      badge.classList.toggle('empty', count <= 0);
      btn.classList.toggle('active', activeTool === pid);
      btn.classList.toggle('suggest-pulse', suggestProp === pid && !activeTool);
    });
  }

  _drawNextPiece(piece) {
    const canvas = this.elNextCanvas;
    if (!canvas || !piece) return;
    const ctx = canvas.getContext('2d');
    ctx.clearRect(0, 0, canvas.width, canvas.height);

    const cells = piece.cells;
    let minC = Infinity, maxC = -Infinity, minR = Infinity, maxR = -Infinity;
    for (const [c, r] of cells) {
      if (c < minC) minC = c;
      if (c > maxC) maxC = c;
      if (r < minR) minR = r;
      if (r > maxR) maxR = r;
    }
    const w = maxC - minC + 1;
    const h = maxR - minR + 1;
    const sz = Math.min(13, Math.floor(42 / Math.max(w, h)));
    const ox = (canvas.width - w * sz) / 2;
    const oy = (canvas.height - h * sz) / 2;

    const col = piece.isRainbow
      ? RAINBOW_COLOR
      : (BLOCK_COLORS[piece.colorId % BLOCK_COLORS.length] || BLOCK_COLORS[0]);

    for (const [c, r] of cells) {
      const x = ox + (c - minC) * sz;
      const y = oy + (maxR - r) * sz;
      ctx.fillStyle = col.hex;
      ctx.strokeStyle = col.rimHex;
      ctx.lineWidth = 1.5;
      ctx.beginPath();
      ctx.roundRect(x + 1, y + 1, sz - 2, sz - 2, 3);
      ctx.fill();
      ctx.stroke();
    }
  }

  spawnFloatingText(text, tone = 'gold') {
    const el = document.createElement('div');
    el.className = `float-callout tone-${tone}`;
    el.textContent = text;
    this.elFloatLayer.appendChild(el);
    setTimeout(() => el.remove(), 1250);
  }
}
