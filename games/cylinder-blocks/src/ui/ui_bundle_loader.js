/**
 * Zero-hardcoding HTML5 / ES Modules runtime loader for `game-ui-pipeline` UI Bundles.
 *
 * Usage:
 *   import { loadUiBundle } from './ui_bundle_loader.js';
 *   const ui = await loadUiBundle('./assets/ui/cyber_arcade_fighting_ui');
 *   const btn = ui.createButton('btn_primary', 'START FIGHT', () => startGame());
 *   document.body.appendChild(btn);
 */

export async function loadUiBundle(bundleBaseUrl, { injectStylesheet = true, preloadImages = true } = {}) {
  const base = bundleBaseUrl.replace(/\/+$/, '');
  const runtimeUrl = `${base}/exports/ui_manifest_runtime.json`;
  const res = await fetch(runtimeUrl);
  if (!res.ok) {
    throw new Error(`[UiBundleLoader] Failed to load ${runtimeUrl} (HTTP ${res.status})`);
  }
  const runtime = await res.json();

  if (injectStylesheet && typeof document !== 'undefined') {
    const cssHref = `${base}/exports/ui_theme.css`;
    const linkId = `ui-bundle-css-${runtime.kit_id}`;
    if (!document.getElementById(linkId)) {
      const link = document.createElement('link');
      link.id = linkId;
      link.rel = 'stylesheet';
      link.href = cssHref;
      document.head.appendChild(link);
    }
  }

  const imageCache = new Map();
  if (preloadImages && typeof Image !== 'undefined') {
    const urls = new Set();
    for (const asset of Object.values(runtime.assets || {})) {
      urls.add(`${base}/${asset.path}`);
      if (asset.states) {
        for (const rel of Object.values(asset.states)) {
          urls.add(`${base}/${rel}`);
        }
      }
      if (asset.sliced_icons) {
        for (const ic of asset.sliced_icons) {
          urls.add(`${base}/${ic.path}`);
        }
      }
    }
    await Promise.all(
      [...urls].map(
        (url) =>
          new Promise((resolve) => {
            const img = new Image();
            img.onload = () => {
              imageCache.set(url, img);
              resolve();
            };
            img.onerror = () => resolve();
            img.src = url;
          })
      )
    );
  }

  function assetUrl(assetId, state = 'normal') {
    const asset = runtime.assets?.[assetId];
    if (!asset) return '';
    if (state !== 'normal' && asset.states?.[state]) {
      return `${base}/${asset.states[state]}`;
    }
    return `${base}/${asset.path}`;
  }

  function iconUrl(sheetAssetId, itemId) {
    const sheet = runtime.assets?.[sheetAssetId];
    const hit = sheet?.sliced_icons?.find((ic) => ic.item_id === itemId);
    return hit ? `${base}/${hit.path}` : '';
  }

  function assetClass(assetId) {
    return `ui-asset-${assetId.replaceAll('_', '-')}`;
  }

  function createPanel(assetId = 'panel_main_frame', contentNode = null) {
    const el = document.createElement('div');
    el.className = assetClass(assetId);
    if (contentNode) el.appendChild(contentNode);
    return el;
  }

  function createButton(assetId = 'btn_primary', label = '', onClick = null) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = assetClass(assetId);
    btn.textContent = label;
    btn.style.cursor = 'pointer';
    btn.style.color = 'var(--ui-text-on-accent, #ffffff)';
    btn.style.fontFamily = 'var(--ui-font-display, sans-serif)';
    btn.style.fontWeight = '700';
    if (onClick) btn.addEventListener('click', onClick);
    return btn;
  }

  return {
    kitId: runtime.kit_id,
    title: runtime.title,
    tokens: runtime.tokens,
    screens: runtime.screens,
    assets: runtime.assets,
    imageCache,
    assetUrl,
    iconUrl,
    assetClass,
    createPanel,
    createButton,
  };
}
