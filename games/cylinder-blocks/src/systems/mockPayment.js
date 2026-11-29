// games/cylinder-blocks/src/systems/mockPayment.js
// 仿真模拟收银台（演示用假支付，明确提示不产生真实扣费，完整走通支付方式选择、处理动效与发货回调）

import { PROPS_CONFIG } from '../core/constants.js';

const PAY_METHODS = [
  { id: 'wechat', label: '微信模拟支付', badge: '微', color: '#2DC100' },
  { id: 'alipay', label: '支付宝模拟支付', badge: '支', color: '#1677FF' },
  { id: 'apple',  label: 'Apple Pay 模拟', badge: '', color: '#222222' },
];

export function formatBundleItems(bundle) {
  const parts = [];
  if (bundle.instantMoves) parts.push(`本局立刻 +${bundle.instantMoves} 步`);
  if (bundle.coins) parts.push(`🪙 ${bundle.coins} 金币`);
  for (const p of PROPS_CONFIG) {
    const n = bundle.props?.[p.id];
    if (n > 0) parts.push(`${p.emoji} ${p.shortName} ×${n}`);
  }
  if (bundle.isCrownPass) parts.push('👑 专属黄金塔冠皮肤');
  return parts;
}

export function openMockCheckout(bundle, { store, audio, onSuccess } = {}) {
  return new Promise((resolve) => {
    const overlay = document.createElement('div');
    overlay.className = 'modal-backdrop mock-pay-backdrop';

    let selectedMethod = PAY_METHODS[0];
    const itemsHtml = formatBundleItems(bundle)
      .map((t) => `<span class="pay-reward-chip">${t}</span>`)
      .join('');

    overlay.innerHTML = `
      <div class="modal-card mock-pay-card" role="dialog" aria-modal="true">
        <div class="demo-ribbon">🧪 模拟支付演示 · 不会产生任何真实扣费</div>
        <div class="pay-header">
          <div>
            <div class="pay-title">${bundle.title}</div>
            <div class="pay-sub">${bundle.desc}</div>
          </div>
          <div class="pay-price-box">
            <span class="pay-price-now">¥${bundle.priceCny}</span>
            ${bundle.originalCny ? `<span class="pay-price-old">¥${bundle.originalCny}</span>` : ''}
          </div>
        </div>

        <div class="pay-rewards-wrap">${itemsHtml}</div>

        <div class="pay-methods-label">选择模拟支付方式</div>
        <div class="pay-methods">
          ${PAY_METHODS.map((m, idx) => `
            <button type="button" class="pay-method-btn ${idx === 0 ? 'selected' : ''}" data-method="${m.id}">
              <span class="pm-icon" style="background:${m.color}">${m.badge}</span>
              <span class="pm-name">${m.label}</span>
              <span class="pm-radio"></span>
            </button>
          `).join('')}
        </div>

        <div class="pay-actions">
          <button type="button" class="btn-ui btn-secondary-ui pay-cancel">稍后再说</button>
          <button type="button" class="btn-ui btn-gold-ui pay-confirm">立即模拟支付 ¥${bundle.priceCny}</button>
        </div>
      </div>
    `;

    const methodBtns = overlay.querySelectorAll('.pay-method-btn');
    methodBtns.forEach((btn) => {
      btn.addEventListener('click', () => {
        methodBtns.forEach((b) => b.classList.remove('selected'));
        btn.classList.add('selected');
        selectedMethod = PAY_METHODS.find((m) => m.id === btn.dataset.method) || PAY_METHODS[0];
      });
    });

    const close = (result) => {
      overlay.remove();
      resolve(result);
    };

    overlay.querySelector('.pay-cancel').addEventListener('click', () => close({ ok: false }));
    overlay.addEventListener('click', (e) => {
      if (e.target === overlay) close({ ok: false });
    });

    const confirmBtn = overlay.querySelector('.pay-confirm');
    confirmBtn.addEventListener('click', () => {
      confirmBtn.disabled = true;
      confirmBtn.innerHTML = `<span class="spinner-dot"></span> 模拟支付确认中...`;
      setTimeout(() => {
        const order = store.recordMockPurchase(bundle, selectedMethod.label);
        audio?.playPurchase();
        const card = overlay.querySelector('.mock-pay-card');
        card.innerHTML = `
          <div class="pay-success-view">
            <div class="pay-success-icon">🎉</div>
            <h3>模拟支付成功！</h3>
            <p class="pay-order-no">订单号：${order.id}（演示假单，¥0 实付）</p>
            <div class="pay-rewards-wrap">${itemsHtml}</div>
            <button type="button" class="btn-ui btn-primary-ui pay-done-btn">太棒了，立即生效！</button>
          </div>
        `;
        card.querySelector('.pay-done-btn').addEventListener('click', () => {
          onSuccess?.(bundle, order);
          close({ ok: true, order });
        });
      }, 680);
    });

    document.body.appendChild(overlay);
  });
}
