// games/cylinder-blocks/src/main.js
// 《旋木奇塔：3D 圆柱方块》主入口：串联 2D UI Bundle、9 个 Tripo 3D GLB、Three.js 场景与 1000 关核心引擎

import { showToast, vibrateLight } from '../../../shared/web-ui.js';
import { PROPS_CONFIG, SHOP_BUNDLES } from './core/constants.js';
import { GameController, GAME_STATES } from './core/gameController.js';
import { GlbAssetManager } from './render/glbAssetManager.js';
import { BASE_Y_OFFSET, SceneManager } from './render/sceneManager.js';
import { AudioManager } from './systems/audioManager.js';
import { openMockCheckout } from './systems/mockPayment.js';
import { StoreManager } from './systems/storeManager.js';
import { HudView } from './ui/hudView.js';
import { openLevelMapModal } from './ui/mapView.js';
import { openRescueModal, openVictoryModal } from './ui/modalView.js';
import { openShopModal } from './ui/shopView.js';
import { loadUiBundle } from './ui/ui_bundle_loader.js';

const appRoot = document.getElementById('app');
const canvasEl = document.getElementById('three-canvas');
const hudSlots = {
  top: document.getElementById('hud-top-slot'),
  overlay: document.getElementById('stage-overlay-slot'),
  bottom: document.getElementById('hud-bottom-slot'),
};
const splashEl = document.getElementById('splash-overlay');
const splashStatusEl = document.getElementById('splash-status');
const splashPlayBtn = document.getElementById('splash-play-btn');
const splashMapBtn = document.getElementById('splash-map-btn');
const splashShopBtn = document.getElementById('splash-shop-btn');

const store = new StoreManager();
const audio = new AudioManager();
audio.setSfx(store.data.sfxEnabled);
audio.setBgm(store.data.bgmEnabled);

const glbAssets = new GlbAssetManager('./assets/models');
let uiBundle = null;
let sceneMgr = null;
let controller = null;
let hud = null;
let isBusy = false;

function applyChapterTheme(level) {
  const ch = level.chapter;
  appRoot.style.setProperty('--bg-top', ch.bgTop);
  appRoot.style.setProperty('--bg-bottom', ch.bgBottom);
  appRoot.style.setProperty('--chapter-accent', ch.accentHex);
}

function applyUiAssetsStyling(bundle) {
  if (!bundle) return;
  const rootStyle = document.documentElement.style;
  const mapVar = (cssVar, assetId, state = 'normal') => {
    const url = bundle.assetUrl?.(assetId, state);
    if (url) {
      // 转为绝对 URL，避免写入 :root 后在 styles/main.css 中被按 styles/ 目录错误解析成 404
      const absUrl = new URL(url, document.baseURI).href;
      rootStyle.setProperty(cssVar, `url("${absUrl}")`);
    }
  };
  mapVar('--ui-btn-primary-bg', 'btn_primary', 'normal');
  mapVar('--ui-btn-primary-hover', 'btn_primary', 'hover');
  mapVar('--ui-btn-secondary-bg', 'btn_secondary', 'normal');
  mapVar('--ui-btn-gold-bg', 'btn_gold', 'normal');
  mapVar('--ui-round-btn-bg', 'btn_icon_round', 'normal');
  mapVar('--ui-panel-frame-bg', 'panel_main_frame', 'normal');
  mapVar('--ui-banner-bg', 'banner_header', 'normal');
}

function syncVisuals() {
  if (!controller || !sceneMgr || !hud) return;
  const snap = controller.getSnapshot();
  sceneMgr.syncGrid(controller.grid);
  sceneMgr.syncActiveAndGhost(snap.aimPreview, {
    showActive: snap.state === GAME_STATES.AIMING,
    feverReady: snap.feverReady,
  });
  hud.render(snap, store.data);
}

function startLevel(levelId) {
  isBusy = false;
  controller = new GameController(levelId);
  const lv = controller.level;
  applyChapterTheme(lv);

  sceneMgr.clearFocusHighlight();
  sceneMgr.refreshDecorModels({
    cols: lv.cols,
    rows: lv.rows,
    dangerRow: lv.dangerRow,
    coreHex: lv.chapter.coreHex,
    accentHex: lv.chapter.accentHex,
    isCrownPass: store.data.hasCrownPass,
  });
  sceneMgr.focusColumn(controller.anchorCol);
  syncVisuals();
}

function handlePostOutcome(result) {
  if (!result) return;
  const { summary, outcome, victoryInfo, rescueInfo } = result;

  if (summary) {
    // 播放 360° 消层粒子与音效（多层连消按 90ms 错峰绽放光环，清楚看清消了 1/2/3 行）
    if (summary.clearedRowsHistory?.length) {
      let fxIdx = 0;
      for (const rowsArr of summary.clearedRowsHistory) {
        for (const r of rowsArr) {
          const delay = fxIdx * 90;
          fxIdx++;
          setTimeout(() => {
            sceneMgr.fx.spawnRingClearFx(r, controller.level.cols, BASE_Y_OFFSET);
          }, delay);
        }
      }
      audio.playRingClear(summary.ringsCleared, controller.combo);
      sceneMgr.triggerImpactJuice({ ringsCleared: summary.ringsCleared });
      vibrateLight();

      const label =
        summary.ringsCleared >= 3 ? `🌟 惊天连消 ×${summary.ringsCleared} 圈！` :
        summary.ringsCleared === 2 ? `🔥 双圈爆裂 ×2 圈！` :
        controller.combo >= 2 ? `✨ 消除 1 圈 · 连消 ×${controller.combo}！` :
        '✨ 满圈消除 ×1 圈！';
      hud.spawnFloatingText(label, summary.ringsCleared >= 2 ? 'rainbow' : 'gold');
    } else {
      audio.playDrop();
      sceneMgr.triggerImpactJuice({ ringsCleared: 0 });
    }

    if (summary.bonusMoves > 0) {
      hud.spawnFloatingText(`🎁 礼盒惊喜 +${summary.bonusMoves} 步！`, 'mint');
      store.addCoins(summary.bonusCoins || 0);
    }

    // 木箱/糖霜/星光胶囊/发条石块击破时爆出专属粒子与飘字反馈
    if (summary.removedCells?.length) {
      const specialHits = summary.removedCells.filter((c) => c.type && c.type !== 'normal');
      for (const sc of specialHits) {
        const burstHex =
          sc.type === 'crate' ? '#D69A64' :
          sc.type === 'frost' ? '#9FE4FF' :
          sc.type === 'starpod' ? '#FFE066' : '#B8A8D8';
        sceneMgr.fx.spawnCellBurst(sc.row, sc.col, controller.level.cols, burstHex, 16, BASE_Y_OFFSET);
      }
      const crateHits = summary.destroyedByType?.crate || 0;
      const starHits = summary.destroyedByType?.starpod || 0;
      const frostHits = summary.destroyedByType?.frost || 0;
      const stoneHits = summary.destroyedByType?.stone || 0;
      if (crateHits > 0) {
        audio.playMallet();
        hud.spawnFloatingText(`📦 击破木箱 ×${crateHits}！`, 'gold');
      } else if (starHits > 0) {
        hud.spawnFloatingText(`⭐ 收集星胶囊 ×${starHits}！`, 'rainbow');
      } else if (frostHits > 0) {
        hud.spawnFloatingText(`❄️ 融化糖霜 ×${frostHits}！`, 'mint');
      } else if (stoneHits > 0) {
        hud.spawnFloatingText(`⚙️ 击碎发条石 ×${stoneHits}！`, 'gold');
      }
    }
  }

  syncVisuals();

  if (outcome === 'victory' && victoryInfo) {
    isBusy = true;
    store.recordLevelWin(
      victoryInfo.levelId,
      victoryInfo.stars,
      victoryInfo.totalCoins,
      summary?.ringsCleared || 0
    );
    audio.playVictory();
    sceneMgr.triggerImpactJuice({ ringsCleared: 3, bigHit: true });

    setTimeout(() => {
      openVictoryModal({
        victoryInfo,
        onNextLevel: () => startLevel(Math.min(1000, victoryInfo.levelId + 1)),
        onReplay: () => startLevel(victoryInfo.levelId),
        onOpenMap: () => openMap(),
      });
    }, 920);
  } else if (outcome === 'rescue' && rescueInfo) {
    isBusy = true;
    audio.playNearMiss();
    // 镜头自动平滑旋转并光柱锁定到最痛的那最后 1 个残余目标/缺口
    if (rescueInfo.focus) {
      sceneMgr.focusColumn(rescueInfo.focus.col, { highlightRow: rescueInfo.focus.row });
    }
    setTimeout(() => {
      openRescueModal({
        rescueInfo,
        store,
        audio,
        onCoinRevive: () => {
          sceneMgr.clearFocusHighlight();
          controller.applyRevive({ extraMoves: 5, clearTopRows: rescueInfo.failReason === 'top_out' ? 3 : 0 });
          hud.spawnFloatingText('⏳ 发条续命 +5 步！', 'gold');
          isBusy = false;
          syncVisuals();
        },
        onPackRevive: (pack) => {
          sceneMgr.clearFocusHighlight();
          controller.applyRevive({
            extraMoves: pack.instantMoves || 8,
            clearTopRows: rescueInfo.failReason === 'top_out' ? 3 : 0,
          });
          hud.spawnFloatingText(`⚡ 救急包生效 +${pack.instantMoves || 8} 步！`, 'rainbow');
          isBusy = false;
          syncVisuals();
        },
        onFreeAdRevive: () => {
          sceneMgr.clearFocusHighlight();
          controller.adReviveUsed = true;
          controller.applyRevive({ extraMoves: 2, clearTopRows: rescueInfo.failReason === 'top_out' ? 2 : 0 });
          hud.spawnFloatingText('🎬 免费续命 +2 步！', 'mint');
          isBusy = false;
          syncVisuals();
        },
        onRetry: () => startLevel(controller.level.id),
      });
    }, 520);
  }
}

function handleDropPiece() {
  if (isBusy || !controller || controller.state !== GAME_STATES.AIMING) return;
  const preview = controller.getAimPreview();
  if (!preview.valid) {
    // 直接触发封顶救援
    const res = controller.dropCurrentPiece();
    handlePostOutcome(res);
    return;
  }

  isBusy = true;
  const pieceSnapshot = {
    ...controller.currentPiece,
    cells: controller.currentPiece.cells.map(([c, r]) => [c, r]),
  };
  const anchorCol = controller.anchorCol;

  sceneMgr.playDropAnimation(pieceSnapshot, anchorCol, preview.dropRow, () => {
    const res = controller.dropCurrentPiece();
    isBusy = false;
    handlePostOutcome(res);
  });
}

function handleClickProp(propId) {
  if (isBusy || !controller) return;
  if (controller.state !== GAME_STATES.AIMING && controller.state !== GAME_STATES.TARGETING) return;

  const cfg = PROPS_CONFIG.find((p) => p.id === propId);
  if (!cfg) return;

  const count = store.getPropCount(propId);
  if (count <= 0) {
    // 库存为 0 时提供极速金币兑换或拉起模拟商城
    if (store.spendCoins(cfg.coinPrice)) {
      store.addProps({ [propId]: 1 });
      audio.playPurchase();
      showToast(`已用 🪙${cfg.coinPrice} 快捷补充 ${cfg.emoji}${cfg.name} ×1，再次点击使用！`);
      syncVisuals();
    } else {
      showToast(`「${cfg.name}」已用完且金币不足，打开马卡龙工坊一键补货~`);
      openShop();
    }
    return;
  }

  // 即时型道具：彩虹单格 / 发条回溯
  if (cfg.targetMode === 'instant') {
    if (propId === 'rainbow') {
      if (!controller.useRainbowProp()) {
        showToast('当前已经是 1×1 彩虹万能块啦！');
        return;
      }
      store.consumeProp('rainbow');
      audio.playRotate();
      hud.spawnFloatingText('✨ 彩虹 1×1 万能补洞块就绪！', 'rainbow');
      syncVisuals();
    } else if (propId === 'reroll') {
      const res = controller.useRerollOrUndoProp();
      if (!res) return;
      store.consumeProp('reroll');
      audio.playRotate();
      sceneMgr.focusColumn(controller.anchorCol);
      hud.spawnFloatingText(res.mode === 'undo' ? '⏳ 已回溯上一步！' : '🔄 已更换新积木！', 'mint');
      syncVisuals();
    }
    return;
  }

  // 点选目标型道具：重锤 / 炸弹 / 极光激光环
  const entered = controller.enterToolTargeting(propId);
  if (entered) {
    showToast(cfg.hint, 2200);
  }
  syncVisuals();
}

function handleTapCanvas(hitCell) {
  if (isBusy || !controller) return;

  if (controller.state === GAME_STATES.TARGETING && controller.activeTool) {
    const toolId = controller.activeTool;
    if (!hitCell) {
      showToast('请直接点击塔身上的方块来施放道具！');
      return;
    }
    const res = controller.executeTargetTool(toolId, hitCell.row, hitCell.col);
    if (!res) {
      showToast('该位置无法施放，请换一格试试');
      return;
    }
    store.consumeProp(toolId);

    // 播放专属 Tripo 3D 道具演出
    if (toolId === 'mallet') {
      audio.playMallet();
      sceneMgr.fx.playMalletStrike(hitCell.row, hitCell.col, controller.level.cols, BASE_Y_OFFSET);
      sceneMgr.triggerImpactJuice({ bigHit: true });
      hud.spawnFloatingText('🔨 咔嚓！重锤破甲！', 'gold');
    } else if (toolId === 'bomb') {
      audio.playBomb();
      sceneMgr.fx.playBombBlast(hitCell.row, hitCell.col, controller.level.cols, BASE_Y_OFFSET);
      sceneMgr.triggerImpactJuice({ bigHit: true });
      hud.spawnFloatingText('💣 糖果炸弹 3×3 爆破！', 'rainbow');
    } else if (toolId === 'laser') {
      audio.playLaser();
      sceneMgr.fx.playLaserSweep(hitCell.row, controller.level.cols, BASE_Y_OFFSET);
      sceneMgr.triggerImpactJuice({ ringsCleared: 2, bigHit: true });
      hud.spawnFloatingText('🌈 极光环 360° 整圈清空！', 'rainbow');
    }
    vibrateLight();
    handlePostOutcome(res);
    return;
  }

  // 普通瞄准态：轻点屏幕任意处直接干脆落块！
  handleDropPiece();
}

function openMap() {
  openLevelMapModal({
    store,
    currentLevelId: controller ? controller.level.id : store.data.currentLevel,
    onSelectLevel: (lv) => {
      splashEl.classList.add('hidden');
      startLevel(lv);
    },
  });
}

function openShop() {
  openShopModal({
    store,
    uiBundle,
    audio,
    onShopUpdated: (bundle) => {
      if (bundle?.isCrownPass && controller) {
        // 皇冠特权卡立即点亮 3D 金色塔冠！
        startLevel(controller.level.id);
      } else {
        syncVisuals();
      }
    },
  });
}

function bindKeyboard() {
  window.addEventListener('keydown', (e) => {
    if (!splashEl.classList.contains('hidden')) return;
    if (document.querySelector('.modal-backdrop')) return;
    if (!controller || isBusy) return;

    if (e.key === 'ArrowLeft' || e.key === 'a' || e.key === 'A') {
      e.preventDefault();
      controller.stepAnchorCol(1);
      sceneMgr.focusColumn(controller.anchorCol);
      audio.playTick();
      syncVisuals();
    } else if (e.key === 'ArrowRight' || e.key === 'd' || e.key === 'D') {
      e.preventDefault();
      controller.stepAnchorCol(-1);
      sceneMgr.focusColumn(controller.anchorCol);
      audio.playTick();
      syncVisuals();
    } else if (e.key === 'ArrowUp' || e.key === 'w' || e.key === 'W' || e.key === 'r' || e.key === 'R') {
      e.preventDefault();
      controller.rotateCurrentPiece();
      audio.playRotate();
      syncVisuals();
    } else if (e.key === ' ' || e.key === 'ArrowDown' || e.key === 's' || e.key === 'S') {
      e.preventDefault();
      handleDropPiece();
    } else if (e.key === 'Escape' && controller.activeTool) {
      controller.cancelToolTargeting();
      syncVisuals();
    }
  });
}

function installTouchAndSelectionGuards() {
  // 禁止全页文本选中、拖选与长按弹出复制菜单
  document.addEventListener('selectstart', (e) => e.preventDefault());
  document.addEventListener('dragstart', (e) => e.preventDefault());
  document.addEventListener('contextmenu', (e) => e.preventDefault());
  document.addEventListener('dblclick', (e) => e.preventDefault(), { passive: false });

  // 禁止 iOS Safari 双指捏合缩放与手势放大
  const blockGesture = (e) => e.preventDefault();
  document.addEventListener('gesturestart', blockGesture, { passive: false });
  document.addEventListener('gesturechange', blockGesture, { passive: false });
  document.addEventListener('gestureend', blockGesture, { passive: false });
  document.addEventListener(
    'touchstart',
    (e) => {
      if (e.touches && e.touches.length > 1) e.preventDefault();
    },
    { passive: false }
  );

  // 兜底拦截 300ms 内快速双击页面非滚动区触发的浏览器放大（不干扰按钮正常点击）
  let lastTouchEnd = 0;
  document.addEventListener(
    'touchend',
    (e) => {
      const now = Date.now();
      if (now - lastTouchEnd <= 300 && !e.target?.closest?.('.modal-card')) {
        // 按钮的连续点击仍正常触发 click，仅阻止默认双击缩放行为
        if (!e.target?.closest?.('button, a, input, label')) {
          e.preventDefault();
        }
      }
      lastTouchEnd = now;
    },
    { passive: false }
  );
}

installTouchAndSelectionGuards();

async function boot() {
  try {
    splashStatusEl.textContent = '正在加载马卡龙 UI 套件与 9 个 Tripo 3D 模型...';

    const [bundleRes, loadedGlbs] = await Promise.all([
      loadUiBundle('./assets/ui/macaron_tower_ui', { injectStylesheet: true, preloadImages: true })
        .catch((err) => {
          console.warn('[UI Bundle] Optional fallback:', err?.message);
          return null;
        }),
      glbAssets.preloadAll((done, total) => {
        splashStatusEl.textContent = `正在装配 3D 玩具模型 (${done}/${total})...`;
      }),
    ]);

    uiBundle = bundleRes;
    applyUiAssetsStyling(uiBundle);

    hud = new HudView(hudSlots, uiBundle, {
      onOpenMap: openMap,
      onOpenShop: openShop,
      onToggleAudio: () => {
        const next = !store.data.sfxEnabled;
        audio.setSfx(next);
        audio.setBgm(next);
        store.setAudioPrefs({ sfx: next, bgm: next });
        showToast(next ? '🔊 音效与治愈八音盒已开启' : '🔇 已静音');
        syncVisuals();
      },
      onRotatePiece: () => {
        if (isBusy || !controller) return;
        controller.rotateCurrentPiece();
        audio.playRotate();
        syncVisuals();
      },
      onDropPiece: handleDropPiece,
      onTurnStep: (dir) => {
        if (isBusy || !controller) return;
        controller.stepAnchorCol(dir);
        sceneMgr.focusColumn(controller.anchorCol);
        audio.playTick();
        syncVisuals();
      },
      onFocusGapCol: (col) => {
        if (isBusy || !controller) return;
        controller.setAnchorCol(col);
        sceneMgr.focusColumn(controller.anchorCol);
        audio.playTick();
        syncVisuals();
      },
      onClickProp: handleClickProp,
      onCancelTool: () => {
        controller?.cancelToolTargeting();
        syncVisuals();
      },
    });

    sceneMgr = new SceneManager(canvasEl, glbAssets, {
      onColumnChange: (col) => {
        if (!controller || isBusy) return;
        controller.setAnchorCol(col);
        audio.playTick();
        syncVisuals();
      },
      onRotatePiece: () => {
        if (!controller || isBusy) return;
        controller.rotateCurrentPiece();
        audio.playRotate();
        syncVisuals();
      },
      onTapCanvas: handleTapCanvas,
    });

    bindKeyboard();

    // HUD 挂载完毕后触发一次精确 resize，确保三段式中间 3D 视窗拿到最终像素高度
    sceneMgr.resize();

    // 预加载当前进度关作为开屏背景的活体 3D 塔！
    const initLv = Math.min(1000, Math.max(1, store.data.currentLevel || 1));
    startLevel(initLv);

    splashStatusEl.textContent = `已就绪 · 1000 关奇塔 · ${loadedGlbs} 个 Tripo 3D 模型在线`;
    splashPlayBtn.textContent = initLv > 1 ? `▶ 继续挑战第 ${initLv} 关` : '▶ 开始第 1 关冒险';
    splashPlayBtn.disabled = false;

    splashPlayBtn.addEventListener('click', () => {
      splashEl.classList.add('hidden');
      audio.playRotate();
    });
    splashMapBtn.addEventListener('click', () => openMap());
    splashShopBtn.addEventListener('click', () => openShop());

    // 如果玩家首次进入且未购新手礼，点击封面商店可直接体验 ¥1 模拟破冰包
    const splashStarterBtn = document.getElementById('splash-starter-btn');
    if (splashStarterBtn) {
      if (store.data.purchasedOneTime.includes('starter_pack')) {
        splashStarterBtn.classList.add('hidden');
      } else {
        splashStarterBtn.addEventListener('click', async () => {
          await openMockCheckout(SHOP_BUNDLES[0], {
            store,
            audio,
            onSuccess: () => {
              splashStarterBtn.classList.add('hidden');
              syncVisuals();
            },
          });
        });
      }
    }
  } catch (err) {
    console.error('[Boot Error]', err);
    splashStatusEl.textContent = `启动遇到异常：${err?.message || err}`;
  }
}

boot();
