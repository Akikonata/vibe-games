// games/cylinder-blocks/src/ui/mapView.js
// 1000 关十章节选关地图 + 一键试玩跳关器（方便直接体验第 5、9、100、500、1000 关）

import { CHAPTERS, TOTAL_LEVELS } from '../core/constants.js';
import { getPinBadge, getPinType } from '../core/levelGenerator.js';

export function openLevelMapModal({ store, currentLevelId, onSelectLevel }) {
  const overlay = document.createElement('div');
  overlay.className = 'modal-backdrop';

  let activeChapter = Math.floor((currentLevelId - 1) / 100) + 1;

  function render() {
    const ch = CHAPTERS[activeChapter - 1];
    const [startLv, endLv] = ch.range;
    const unlocked = store.data.highestUnlocked;
    const sandbox = store.data.sandboxUnlockAll;

    const tabsHtml = CHAPTERS.map((c) => `
      <button type="button" class="chapter-tab ${c.id === activeChapter ? 'active' : ''}" data-ch="${c.id}">
        <span>${c.badge}</span>
        <span>第${c.id}章</span>
      </button>
    `).join('');

    const gridButtons = [];
    for (let lv = startLv; lv <= endLv; lv++) {
      const stars = store.data.starsByLevel[lv] || 0;
      const isUnlocked = sandbox || lv <= unlocked;
      const pinType = getPinType(lv);
      const badge = getPinBadge(pinType);
      const isCurrent = lv === currentLevelId;
      const pinMark =
        pinType === 'boss' ? '👑' :
        pinType === 'super_pin' ? '⚡' :
        pinType === 'hard_pin' ? '🔥' : '';

      gridButtons.push(`
        <button type="button"
          class="map-lv-btn ${isUnlocked ? 'unlocked' : 'locked'} ${isCurrent ? 'current' : ''} pin-${pinType}"
          data-lv="${lv}" ${isUnlocked ? '' : 'disabled'}>
          ${pinMark ? `<span class="lv-pin-tag" title="${badge.label}">${pinMark}</span>` : ''}
          <span class="lv-id">${lv}</span>
          <span class="lv-stars">${stars > 0 ? '★'.repeat(stars) + '☆'.repeat(3 - stars) : (isUnlocked ? '•••' : '🔒')}</span>
        </button>
      `);
    }

    overlay.innerHTML = `
      <div class="modal-card map-modal-card" role="dialog" aria-modal="true">
        <div class="modal-head">
          <div>
            <h2>🗺️ 千关奇塔地图（1 – ${TOTAL_LEVELS} 关）</h2>
            <p class="modal-sub">已通关 ${store.getClearedCount()} / ${TOTAL_LEVELS} 关 · 累计 ${store.getTotalStars()} ★</p>
          </div>
          <button type="button" class="modal-close-btn" id="map-close">✕</button>
        </div>

        <div class="sandbox-bar">
          <label class="sandbox-toggle">
            <input type="checkbox" id="sandbox-chk" ${sandbox ? 'checked' : ''} />
            <span>🚀 试玩跳关器（解锁全部 1000 关自由体验）</span>
          </label>
          <div class="quick-jump-chips">
            <button type="button" class="qj-btn" data-jump="5">Lv.5 🔥卡点</button>
            <button type="button" class="qj-btn" data-jump="9">Lv.9 ⚡极难</button>
            <button type="button" class="qj-btn" data-jump="205">Lv.205 胶囊</button>
            <button type="button" class="qj-btn" data-jump="505">Lv.505 26列</button>
            <button type="button" class="qj-btn" data-jump="1000">Lv.1000 👑</button>
          </div>
        </div>

        <div class="chapter-tabs">${tabsHtml}</div>

        <div class="chapter-banner" style="background:linear-gradient(135deg, ${ch.bgTop}, ${ch.bgBottom}); border-color:${ch.accentHex}55;">
          <div class="ch-b-title">${ch.badge} 第 ${ch.id} 章：${ch.name}（Lv.${startLv}–${endLv}）</div>
          <div class="ch-b-desc">${ch.desc}</div>
        </div>

        <div class="map-levels-grid">${gridButtons.join('')}</div>
      </div>
    `;

    overlay.querySelector('#map-close').addEventListener('click', () => overlay.remove());
    overlay.querySelector('#sandbox-chk').addEventListener('change', (e) => {
      store.setSandboxUnlockAll(e.target.checked);
      render();
    });

    overlay.querySelectorAll('.qj-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const lv = Number(btn.dataset.jump);
        if (!store.data.sandboxUnlockAll && lv > store.data.highestUnlocked) {
          store.setSandboxUnlockAll(true);
        }
        overlay.remove();
        onSelectLevel(lv);
      });
    });

    overlay.querySelectorAll('.chapter-tab').forEach((btn) => {
      btn.addEventListener('click', () => {
        activeChapter = Number(btn.dataset.ch);
        render();
      });
    });

    overlay.querySelectorAll('.map-lv-btn.unlocked').forEach((btn) => {
      btn.addEventListener('click', () => {
        const lv = Number(btn.dataset.lv);
        overlay.remove();
        onSelectLevel(lv);
      });
    });
  }

  overlay.addEventListener('click', (e) => {
    if (e.target === overlay) overlay.remove();
  });

  render();
  document.body.appendChild(overlay);
}
