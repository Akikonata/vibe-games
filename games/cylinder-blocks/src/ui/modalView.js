// games/cylinder-blocks/src/ui/modalView.js
// “差一点通关”黄金转化救援弹窗、胜利3D宝箱结算弹窗与3秒模拟广告弹窗

import { REVIVE_CONFIG, SHOP_BUNDLES } from '../core/constants.js';
import { openMockCheckout } from '../systems/mockPayment.js';

/**
 * “差一点通关”黄金救援弹窗
 */
export function openRescueModal({
  rescueInfo,
  store,
  audio,
  onCoinRevive,
  onPackRevive,
  onFreeAdRevive,
  onRetry,
}) {
  const overlay = document.createElement('div');
  overlay.className = 'modal-backdrop rescue-backdrop';

  const rescuePack = SHOP_BUNDLES.find((b) => b.id === 'rescue_pack') || SHOP_BUNDLES[1];
  const canAffordCoin = store.data.coins >= rescueInfo.reviveCoinCost;
  const pct = rescueInfo.progressPercent;

  overlay.innerHTML = `
    <div class="modal-card rescue-modal-card" role="dialog" aria-modal="true">
      <div class="rescue-pill-tag">${rescueInfo.isNearMiss ? '💔 差一点就通关了！' : '⏰ 步数耗尽'}</div>
      <h2 class="rescue-title">${rescueInfo.headline}</h2>
      <p class="rescue-sub">${rescueInfo.subline}</p>

      <div class="rescue-progress-box">
        <div class="rp-label">
          <span>本关已完成度</span>
          <strong>${pct}%</strong>
        </div>
        <div class="rp-bar">
          <div class="rp-fill" style="width:${pct}%"></div>
          <span class="rp-flag">🏁</span>
        </div>
      </div>

      <div class="rescue-offer-card">
        <div class="ro-badge">限时救急特惠 · 模拟支付</div>
        <div class="ro-head">
          <div>
            <div class="ro-title">${rescuePack.title}</div>
            <div class="ro-perks">立刻 <b>+${rescuePack.instantMoves} 步</b> + 🪙 500 + 🔨×2 + 🌈激光环×1</div>
          </div>
          <div class="ro-price">
            <strong>¥${rescuePack.priceCny}</strong>
            <del>¥${rescuePack.originalCny}</del>
          </div>
        </div>
        <button type="button" class="btn-ui btn-gold-ui rescue-pack-btn" id="btn-rescue-pack">
          ⚡ 模拟直购 ¥${rescuePack.priceCny} 立即续命通关
        </button>
      </div>

      <div class="rescue-secondary-actions">
        <button type="button" class="btn-ui btn-primary-ui" id="btn-rescue-coin">
          🪙 ${rescueInfo.reviveCoinCost} 金币续命 (+${REVIVE_CONFIG.extraMoves} 步${rescueInfo.failReason === 'top_out' ? '+清顶3层' : ''})
          ${canAffordCoin ? '' : '（余额不足）'}
        </button>

        ${rescueInfo.canFreeAdRevive ? `
          <button type="button" class="btn-ui btn-secondary-ui" id="btn-rescue-ad">
            🎬 看 3 秒模拟广告免费 +2 步（本关限1次）
          </button>
        ` : ''}

        <button type="button" class="rescue-giveup-link" id="btn-rescue-retry">放弃本次进度，免费重开本关</button>
      </div>
    </div>
  `;

  overlay.querySelector('#btn-rescue-pack').addEventListener('click', async () => {
    const res = await openMockCheckout(rescuePack, {
      store,
      audio,
      onSuccess: () => {
        overlay.remove();
        onPackRevive(rescuePack);
      },
    });
    if (res.ok) overlay.remove();
  });

  overlay.querySelector('#btn-rescue-coin').addEventListener('click', async () => {
    if (store.spendCoins(rescueInfo.reviveCoinCost)) {
      audio?.playPurchase();
      overlay.remove();
      onCoinRevive();
    } else {
      // 金币不足时自然引导首充/救急模拟包
      const starter = !store.data.purchasedOneTime.includes('starter_pack')
        ? SHOP_BUNDLES[0]
        : rescuePack;
      await openMockCheckout(starter, {
        store,
        audio,
        onSuccess: () => {
          if (store.spendCoins(rescueInfo.reviveCoinCost)) {
            overlay.remove();
            onCoinRevive();
          }
        },
      });
    }
  });

  const adBtn = overlay.querySelector('#btn-rescue-ad');
  if (adBtn) {
    adBtn.addEventListener('click', () => {
      adBtn.disabled = true;
      let sec = 3;
      adBtn.textContent = `🎬 趣味玩具展播中... ${sec}s`;
      const timer = setInterval(() => {
        sec--;
        if (sec <= 0) {
          clearInterval(timer);
          overlay.remove();
          onFreeAdRevive();
        } else {
          adBtn.textContent = `🎬 趣味玩具展播中... ${sec}s`;
        }
      }, 900);
    });
  }

  overlay.querySelector('#btn-rescue-retry').addEventListener('click', () => {
    overlay.remove();
    onRetry();
  });

  document.body.appendChild(overlay);
}

/**
 * 胜利结算弹窗（星级 + 金币大爆 + 下一关）
 */
export function openVictoryModal({ victoryInfo, onNextLevel, onReplay, onOpenMap }) {
  const overlay = document.createElement('div');
  overlay.className = 'modal-backdrop victory-backdrop';

  const starsHtml = [1, 2, 3].map((idx) => `
    <span class="v-star ${idx <= victoryInfo.stars ? 'lit' : ''}">★</span>
  `).join('');

  overlay.innerHTML = `
    <div class="modal-card victory-modal-card" role="dialog" aria-modal="true">
      <div class="victory-ribbon">
        ${victoryInfo.isFinal1000 ? '👑 千年黄金奇塔·全服登顶！' : victoryInfo.isBoss ? '👑 里程碑 Boss 塔通关！' : `🎉 第 ${victoryInfo.levelId} 关通关！`}
      </div>

      <div class="victory-stars">${starsHtml}</div>

      <div class="victory-chest-badge">${victoryInfo.isBoss ? '🎁' : '🧸'}</div>

      <div class="victory-stats-grid">
        <div class="vs-item">
          <span>本关得分</span>
          <strong>${victoryInfo.score.toLocaleString()}</strong>
        </div>
        <div class="vs-item">
          <span>剩余步数</span>
          <strong>+${victoryInfo.movesLeft}</strong>
        </div>
        <div class="vs-item">
          <span>最高连消</span>
          <strong>${victoryInfo.maxCombo}x</strong>
        </div>
      </div>

      <div class="victory-coin-banner">
        <span>通关奖励</span>
        <strong>+🪙 ${victoryInfo.totalCoins} 金币</strong>
      </div>

      <div class="victory-actions">
        ${victoryInfo.levelId < 1000 ? `
          <button type="button" class="btn-ui btn-primary-ui" id="btn-v-next">▶ 挑战第 ${victoryInfo.levelId + 1} 关</button>
        ` : `
          <button type="button" class="btn-ui btn-gold-ui" id="btn-v-map">🏆 查看 1000 关殿堂地图</button>
        `}
        <div class="victory-sub-btns">
          <button type="button" class="btn-ui btn-secondary-ui" id="btn-v-replay">重玩刷三星</button>
          <button type="button" class="btn-ui btn-secondary-ui" id="btn-v-openmap">千关地图</button>
        </div>
      </div>
    </div>
  `;

  overlay.querySelector('#btn-v-next')?.addEventListener('click', () => {
    overlay.remove();
    onNextLevel();
  });
  overlay.querySelector('#btn-v-map')?.addEventListener('click', () => {
    overlay.remove();
    onOpenMap();
  });
  overlay.querySelector('#btn-v-replay').addEventListener('click', () => {
    overlay.remove();
    onReplay();
  });
  overlay.querySelector('#btn-v-openmap').addEventListener('click', () => {
    overlay.remove();
    onOpenMap();
  });

  document.body.appendChild(overlay);
}
