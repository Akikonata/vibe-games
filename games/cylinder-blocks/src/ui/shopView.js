// games/cylinder-blocks/src/ui/shopView.js
// 马卡龙玩具商城：金币单买道具 + 5 档模拟直购礼包 + 皇冠月卡补给 + 模拟消费流水与存档管理

import { showToast } from '../../../../shared/web-ui.js';
import { PROPS_CONFIG, SHOP_BUNDLES } from '../core/constants.js';
import { formatBundleItems, openMockCheckout } from '../systems/mockPayment.js';

export function openShopModal({ store, uiBundle, audio, onShopUpdated }) {
  const overlay = document.createElement('div');
  overlay.className = 'modal-backdrop';

  function render() {
    const coins = store.data.coins;
    const bundlesHtml = SHOP_BUNDLES.map((b) => {
      const bought = b.oneTime && store.data.purchasedOneTime.includes(b.id);
      const chips = formatBundleItems(b).map((t) => `<span class="shop-chip">${t}</span>`).join('');
      return `
        <div class="shop-bundle-card accent-${b.accent} ${bought ? 'sold-out' : ''}">
          <div class="sb-top">
            <div>
              <span class="sb-badge">${b.badge}</span>
              <h3 class="sb-title">${b.title}</h3>
            </div>
            <div class="sb-price">
              <strong>¥${b.priceCny}</strong>
              <del>¥${b.originalCny}</del>
            </div>
          </div>
          <p class="sb-desc">${b.desc}</p>
          <div class="sb-chips">${chips}</div>
          <button type="button" class="btn-ui ${b.accent === 'gold' ? 'btn-gold-ui' : 'btn-primary-ui'} sb-buy-btn"
            data-bundle="${b.id}" ${bought ? 'disabled' : ''}>
            ${bought ? '✓ 已拥有' : `模拟直购 ¥${b.priceCny}`}
          </button>
        </div>
      `;
    }).join('');

    const propsHtml = PROPS_CONFIG.map((p) => {
      const iconUrl = uiBundle?.iconUrl?.('icon_sheet_props', p.iconKey);
      const count = store.getPropCount(p.id);
      return `
        <div class="shop-prop-card">
          <div class="sp-icon">
            ${iconUrl ? `<img src="${iconUrl}" alt="${p.name}" />` : `<span>${p.emoji}</span>`}
          </div>
          <div class="sp-info">
            <div class="sp-name">${p.name} <small>持有 ${count}</small></div>
            <div class="sp-desc">${p.desc}</div>
          </div>
          <button type="button" class="btn-ui btn-secondary-ui sp-buy-btn" data-prop="${p.id}">
            🪙 ${p.coinPrice}
          </button>
        </div>
      `;
    }).join('');

    const ordersHtml = store.data.mockOrders.length
      ? store.data.mockOrders.slice(0, 6).map((o) => `
          <div class="order-row">
            <span>${o.title}（${o.method}）</span>
            <strong>¥${o.priceCny} · ${o.time}</strong>
          </div>
        `).join('')
      : '<div class="order-empty">暂无模拟支付记录</div>';

    overlay.innerHTML = `
      <div class="modal-card shop-modal-card" role="dialog" aria-modal="true">
        <div class="modal-head">
          <div>
            <h2>🛍️ 马卡龙道具工坊</h2>
            <p class="modal-sub">当前余额：🪙 <strong>${coins.toLocaleString()}</strong> 金币 · 付费礼包均为模拟演示</p>
          </div>
          <button type="button" class="modal-close-btn" id="shop-close">✕</button>
        </div>

        ${store.data.hasCrownPass ? `
          <div class="crown-supply-bar">
            <span>👑 皇冠工匠特权已激活（金色塔冠已穿戴）</span>
            <button type="button" class="btn-ui btn-gold-ui" id="btn-claim-crown">免费领 500 金币+2道具</button>
          </div>
        ` : ''}

        <div class="shop-section-title">💎 超值模拟礼包（演示假支付 · 零真实扣费）</div>
        <div class="shop-bundles-list">${bundlesHtml}</div>

        <div class="shop-section-title">🔨 金币单购救场道具</div>
        <div class="shop-props-list">${propsHtml}</div>

        <div class="shop-section-title">🧾 模拟支付流水</div>
        <div class="shop-orders-box">${ordersHtml}</div>
      </div>
    `;

    overlay.querySelector('#shop-close').addEventListener('click', () => overlay.remove());

    const claimBtn = overlay.querySelector('#btn-claim-crown');
    if (claimBtn) {
      claimBtn.addEventListener('click', () => {
        store.claimCrownDailySupply();
        audio?.playPurchase();
        showToast('👑 已领取 500 金币 + 重锤×1 + 彩虹单格×1！');
        onShopUpdated?.();
        render();
      });
    }

    overlay.querySelectorAll('.sb-buy-btn').forEach((btn) => {
      btn.addEventListener('click', async () => {
        const bundle = SHOP_BUNDLES.find((x) => x.id === btn.dataset.bundle);
        if (!bundle) return;
        const res = await openMockCheckout(bundle, {
          store,
          audio,
          onSuccess: () => {
            onShopUpdated?.(bundle);
            render();
          },
        });
        if (res.ok) render();
      });
    });

    overlay.querySelectorAll('.sp-buy-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const prop = PROPS_CONFIG.find((x) => x.id === btn.dataset.prop);
        if (!prop) return;
        if (store.spendCoins(prop.coinPrice)) {
          store.addProps({ [prop.id]: 1 });
          audio?.playPurchase();
          showToast(`已兑换 ${prop.emoji} ${prop.name} ×1！`);
          onShopUpdated?.();
          render();
        } else {
          showToast('金币不足！可点击上方「模拟礼包」秒充体验~');
        }
      });
    });
  }

  overlay.addEventListener('click', (e) => {
    if (e.target === overlay) overlay.remove();
  });

  render();
  document.body.appendChild(overlay);
}
