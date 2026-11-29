// games/cylinder-blocks/src/render/sceneManager.js
// Three.js 治愈马卡龙棚拍场景：可阻尼旋转的原木圆柱塔、Tripo 3D 塔基/塔冠/小熊工匠/障碍块、幽灵落点流光投影、点选/拖拽分离手势

import * as THREE from 'three';
import { CELL_TYPES } from '../core/constants.js';
import { wrapCol } from '../core/cylinderGrid.js';
import {
  BLOCK_DEPTH,
  CELL_HEIGHT,
  createNormalCellMesh,
  createUnifiedObstacleMesh,
  getTowerRadius,
} from './blockGeometry.js';
import { FxManager } from './fxManager.js';

const BASE_Y_OFFSET = 0.62; // 圆柱底层贴合原木底座台面的高度

export class SceneManager {
  constructor(canvas, glbAssets, callbacks = {}) {
    this.canvas = canvas;
    this.glbAssets = glbAssets;
    this.callbacks = callbacks;

    this.cols = 12;
    this.rows = 14;
    this.dangerRow = 12;

    this.currentAngle = 0; // 圆柱当前 Y 旋转角（弧度）
    this.targetAngle = 0;
    this.isDragging = false;
    this.dragMoved = false;
    this.pointerStartX = 0;
    this.pointerStartY = 0;
    this.pointerLastX = 0;
    this.lastSnappedCol = 0;

    this.shakeTime = 0;
    this.shakeIntensity = 0;
    this.crownSpinBoost = 0;
    this.mascotCheerTimer = 0;
    this.elapsed = 0;
    this.dropAnim = null;
    this.focusPulseRing = null;

    this.raycaster = new THREE.Raycaster();
    this.pointerNdc = new THREE.Vector2();

    this._initRendererAndScene();
    this._initTowerGroups();
    this._bindInteractions();
    this._startLoop();
  }

  _initRendererAndScene() {
    this.renderer = new THREE.WebGLRenderer({
      canvas: this.canvas,
      antialias: true,
      alpha: true,
      powerPreference: 'high-performance',
    });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    this.renderer.outputColorSpace = THREE.SRGBColorSpace;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.08;

    this.scene = new THREE.Scene();

    this.camera = new THREE.PerspectiveCamera(36, 1, 0.1, 100);
    this.baseCamPos = new THREE.Vector3(0, 6.8, 19.6);
    this.camLookY = 4.65;
    this.camera.position.copy(this.baseCamPos);
    this.camera.lookAt(0, this.camLookY, 0);

    // 治愈马卡龙棚拍三点布光
    const hemi = new THREE.HemisphereLight('#FFFDF8', '#F2D2BE', 1.15);
    this.scene.add(hemi);

    const keyLight = new THREE.DirectionalLight('#FFF6E8', 1.45);
    keyLight.position.set(6.5, 13.5, 9.5);
    keyLight.castShadow = true;
    keyLight.shadow.mapSize.set(1024, 1024);
    keyLight.shadow.camera.near = 2;
    keyLight.shadow.camera.far = 30;
    keyLight.shadow.camera.left = -7;
    keyLight.shadow.camera.right = 7;
    keyLight.shadow.camera.top = 12;
    keyLight.shadow.camera.bottom = -3;
    keyLight.shadow.bias = -0.0005;
    this.scene.add(keyLight);

    const rimLight = new THREE.DirectionalLight('#FFD1E6', 0.62);
    rimLight.position.set(-8, 7, -6);
    this.scene.add(rimLight);

    const bounceLight = new THREE.PointLight('#FFE8B8', 0.45, 22);
    bounceLight.position.set(0, 2.2, 6.5);
    this.scene.add(bounceLight);

    // 柔和工作台面阴影接收圆盘
    const floor = new THREE.Mesh(
      new THREE.CircleGeometry(7.2, 48),
      new THREE.ShadowMaterial({ opacity: 0.13 })
    );
    floor.rotation.x = -Math.PI / 2;
    floor.position.y = -0.02;
    floor.receiveShadow = true;
    this.scene.add(floor);

    this.resize();
    window.addEventListener('resize', () => this.resize());
  }

  _initTowerGroups() {
    // 整个可旋转的圆柱塔主体
    this.towerRoot = new THREE.Group();
    this.scene.add(this.towerRoot);

    this.staticDecorGroup = new THREE.Group();
    this.towerRoot.add(this.staticDecorGroup);

    this.gridGroup = new THREE.Group();
    this.towerRoot.add(this.gridGroup);

    this.ghostGroup = new THREE.Group();
    this.towerRoot.add(this.ghostGroup);

    this.activePieceGroup = new THREE.Group();
    this.towerRoot.add(this.activePieceGroup);

    this.dropAnimGroup = new THREE.Group();
    this.towerRoot.add(this.dropAnimGroup);

    this.fx = new FxManager(this.towerRoot, this.glbAssets);

    // 底座旁边加油的小熊工匠（不随塔疯狂旋转，始终留在左下角温暖陪伴）
    this.mascotGroup = new THREE.Group();
    this.scene.add(this.mascotGroup);
    this.refreshDecorModels({ cols: 12, rows: 14, dangerRow: 12, coreHex: '#EED6BC', accentHex: '#FF8FA3', isCrownPass: false });
  }

  refreshDecorModels({ cols, rows, dangerRow, coreHex = '#EED6BC', accentHex = '#FF8FA3', isCrownPass = false }) {
    this.cols = cols;
    this.rows = rows;
    this.dangerRow = dangerRow;

    const r = getTowerRadius(cols);
    const towerH = rows * CELL_HEIGHT;

    this._clearGroup(this.staticDecorGroup);
    this._clearGroup(this.mascotGroup);

    // 1. 圆柱核心温润原木柱芯（含竖向木格刻线 + 横向层线，让 360° 槽位清晰可读）
    const coreGeo = new THREE.CylinderGeometry(r - 0.02, r - 0.02, towerH + 0.15, cols, 1);
    const coreMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(coreHex),
      roughness: 0.62,
      metalness: 0.04,
    });
    const coreMesh = new THREE.Mesh(coreGeo, coreMat);
    coreMesh.position.y = BASE_Y_OFFSET + towerH * 0.5;
    coreMesh.receiveShadow = true;
    this.staticDecorGroup.add(coreMesh);

    // 柔和清晰的竖向列槽导向线 + 横向层环刻线，让 360° 网格对齐一眼可读
    const vLineMat = new THREE.LineBasicMaterial({ color: '#9E6E47', transparent: true, opacity: 0.42 });
    for (let c = 0; c < cols; c++) {
      const a = ((c + 0.5) / cols) * Math.PI * 2;
      const pts = [
        new THREE.Vector3(Math.sin(a) * (r + 0.008), BASE_Y_OFFSET, Math.cos(a) * (r + 0.008)),
        new THREE.Vector3(Math.sin(a) * (r + 0.008), BASE_Y_OFFSET + towerH, Math.cos(a) * (r + 0.008)),
      ];
      this.staticDecorGroup.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), vLineMat));
    }
    const hLineMat = new THREE.LineBasicMaterial({ color: '#A87850', transparent: true, opacity: 0.26 });
    const ringSegs = Math.max(36, cols * 3);
    for (let row = 1; row < rows; row++) {
      const y = BASE_Y_OFFSET + row * CELL_HEIGHT;
      const pts = [];
      for (let i = 0; i <= ringSegs; i++) {
        const a = (i / ringSegs) * Math.PI * 2;
        pts.push(new THREE.Vector3(Math.sin(a) * (r + 0.008), y, Math.cos(a) * (r + 0.008)));
      }
      this.staticDecorGroup.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), hLineMat));
    }

    // 顶部警戒红线环（dangerRow）
    const dangerRing = new THREE.Mesh(
      new THREE.TorusGeometry(r + BLOCK_DEPTH + 0.08, 0.032, 10, 56),
      new THREE.MeshStandardMaterial({
        color: '#FF5E7E',
        emissive: '#FF3B66',
        emissiveIntensity: 0.5,
        transparent: true,
        opacity: 0.72,
      })
    );
    dangerRing.rotation.x = Math.PI / 2;
    dangerRing.position.y = BASE_Y_OFFSET + dangerRow * CELL_HEIGHT;
    this.staticDecorGroup.add(dangerRing);
    this.dangerRing = dangerRing;

    // 2. Tripo 3D 原木旋转圆盘底座
    const baseModel = this.glbAssets.instantiate('tower_base', (r + BLOCK_DEPTH) * 2.38);
    baseModel.position.y = 0;
    this.staticDecorGroup.add(baseModel);

    // 3. 顶部原木封盖 + Tripo 3D 发条风车皇冠雕塑
    const cap = new THREE.Mesh(
      new THREE.CylinderGeometry(r + 0.16, r + 0.22, 0.24, 36),
      new THREE.MeshStandardMaterial({
        color: isCrownPass ? '#FFD166' : '#E2B686',
        roughness: isCrownPass ? 0.25 : 0.45,
        metalness: isCrownPass ? 0.35 : 0.05,
      })
    );
    cap.position.y = BASE_Y_OFFSET + towerH + 0.12;
    cap.castShadow = true;
    this.staticDecorGroup.add(cap);

    this.crownNode = this.glbAssets.instantiate('tower_crown', isCrownPass ? 2.5 : 2.1);
    this.crownNode.position.y = BASE_Y_OFFSET + towerH + 0.2;
    if (isCrownPass) {
      // 皇冠特权卡金色微光环
      const halo = new THREE.Mesh(
        new THREE.TorusGeometry(r * 0.72, 0.055, 10, 36),
        new THREE.MeshStandardMaterial({ color: '#FFE066', emissive: '#FFAA00', emissiveIntensity: 0.65 })
      );
      halo.rotation.x = Math.PI / 2;
      halo.position.y = 0.28;
      this.crownNode.add(halo);
    }
    this.staticDecorGroup.add(this.crownNode);

    // 4. 底座旁边的 Tripo 3D 小熊工匠吉祥物
    this.mascotNode = this.glbAssets.instantiate('mascot_bear', 1.95);
    this.mascotGroup.position.set(-(r + BLOCK_DEPTH + 0.85), 0.05, 1.5);
    this.mascotGroup.rotation.y = 0.48;
    this.mascotGroup.add(this.mascotNode);

    // 自适应相机距离：让粗壮可爱的圆柱占据画面中央 C 位（约 55%~60% 宽），同时避开上下 HUD 遮挡
    this._updateCameraFraming();
  }

  _updateCameraFraming() {
    const aspect = this.camera ? this.camera.aspect : 0.55;
    const baseZ = this.cols >= 24 ? 20.6 : this.cols >= 22 ? 19.4 : 18.2;
    const narrowBoost = aspect < 0.56 ? (0.56 - aspect) * 14.0 : 0;
    this.baseCamPos.set(0, 6.4, baseZ + narrowBoost);
    this.camLookY = 4.35;
  }

  /**
   * 同步整个圆柱网格上的所有 3D 方块与 Tripo 障碍模型
   */
  syncGrid(grid) {
    this._clearGroup(this.gridGroup);
    const cols = grid.cols;
    const r = getTowerRadius(cols);

    for (let row = 0; row < grid.rows; row++) {
      for (let col = 0; col < cols; col++) {
        const cell = grid.cells[row][col];
        if (!cell) continue;

        const angle = (col / cols) * Math.PI * 2;
        const y = BASE_Y_OFFSET + (row + 0.5) * CELL_HEIGHT;
        let node;

        if (cell.type === CELL_TYPES.NORMAL) {
          node = createNormalCellMesh(cols, cell.colorId, { isRainbow: cell.isRainbow });
        } else {
          // 所有障碍/目标块统一采用与普通积木严丝合缝的弧形方砖基座 + 立体装饰与目标动态光效
          node = createUnifiedObstacleMesh(cols, cell.type, cell.hp, this.glbAssets);
        }
        node.position.y = y;
        node.rotation.y = angle;

        // 标记网格坐标，供重锤 / 炸弹 / 激光环 Raycaster 精准点选
        node.traverse((ch) => {
          ch.userData.gridCell = { row, col, type: cell.type };
        });
        this.gridGroup.add(node);
      }
    }
  }

  _wrapGlbInCell(modelKey, innerR, angle, y, scale) {
    const holder = new THREE.Group();
    const model = this.glbAssets.instantiate(modelKey, scale, { centerY: true });
    const midR = innerR + BLOCK_DEPTH * 0.52;
    model.position.set(0, 0, midR);
    holder.add(model);
    holder.position.y = y;
    holder.rotation.y = angle;
    return holder;
  }

  /**
   * 同步正前方顶部悬停积木 + 高对比圆柱曲面幽灵落点投影 + 垂直瞄准光轨
   */
  syncActiveAndGhost(aimPreview, { showActive = true, feverReady = false } = {}) {
    this._clearGroup(this.activePieceGroup);
    this._clearGroup(this.ghostGroup);
    if (!showActive || !aimPreview || !aimPreview.piece) return;

    const { piece, anchorCol, dropRow, previewClearRows, valid } = aimPreview;
    const isClearHighlight = previewClearRows.length > 0;
    // 将悬停积木放在塔身上部清晰视野内（绝不顶出顶部 HUD），方便一眼对比悬停块与下方落点
    const hoverBaseRow = Math.min(this.dangerRow - 1.2, Math.max((dropRow >= 0 ? dropRow : 0) + 4.2, 8.2));
    this._lastHoverBaseRow = hoverBaseRow;

    const guideOuterR = getTowerRadius(this.cols) + BLOCK_DEPTH * 0.55;
    const guideBeamMat = new THREE.MeshBasicMaterial({
      color: new THREE.Color(isClearHighlight ? '#FFB703' : '#FF7F9E'),
      transparent: true,
      opacity: isClearHighlight ? 0.34 : 0.22,
      depthWrite: false,
    });
    const beamedCols = new Set();

    for (const [dc, dr] of piece.cells) {
      const col = wrapCol(anchorCol + dc, this.cols);
      const angle = (col / this.cols) * Math.PI * 2;

      // 悬停实体块
      const activeMesh = createNormalCellMesh(this.cols, piece.colorId, {
        isRainbow: piece.isRainbow || feverReady,
      });
      activeMesh.position.y = BASE_Y_OFFSET + (hoverBaseRow + dr + 0.5) * CELL_HEIGHT;
      activeMesh.rotation.y = angle;
      this.activePieceGroup.add(activeMesh);

      // 高对比度落点幽灵投影
      if (valid && dropRow >= 0) {
        const ghostMesh = createNormalCellMesh(this.cols, piece.colorId, {
          isGhost: true,
          isClearHighlight,
          isRainbow: piece.isRainbow,
        });
        ghostMesh.position.y = BASE_Y_OFFSET + (dropRow + dr + 0.5) * CELL_HEIGHT;
        ghostMesh.rotation.y = angle;
        ghostMesh.userData.ghostPulse = true;
        this.ghostGroup.add(ghostMesh);

        // 每列添加一条清晰垂直瞄准光轨，从悬停块直指下方落点
        if (!beamedCols.has(col)) {
          beamedCols.add(col);
          const topY = BASE_Y_OFFSET + (hoverBaseRow + 0.2) * CELL_HEIGHT;
          const botY = BASE_Y_OFFSET + (dropRow + 0.5) * CELL_HEIGHT;
          const beamH = Math.max(0.2, topY - botY);
          const beam = new THREE.Mesh(new THREE.BoxGeometry(0.14, beamH, 0.08), guideBeamMat);
          beam.position.set(
            Math.sin(angle) * (guideOuterR + 0.26),
            botY + beamH * 0.5,
            Math.cos(angle) * (guideOuterR + 0.26)
          );
          beam.rotation.y = angle;
          this.ghostGroup.add(beam);
        }
      }
    }

    // 若本次落点将直接触发满圈消除，在对应整圈高度上加一道亮金预览光环！
    // 同时对将被震碎/击破的木箱与障碍块套上醒目的红金脉冲锁定光框！
    if (isClearHighlight) {
      const r = getTowerRadius(this.cols) + BLOCK_DEPTH + 0.12;
      for (const clearRow of previewClearRows) {
        const previewRing = new THREE.Mesh(
          new THREE.TorusGeometry(r, 0.07, 10, 56),
          new THREE.MeshBasicMaterial({
            color: '#FFB703',
            transparent: true,
            opacity: 0.95,
          })
        );
        previewRing.rotation.x = Math.PI / 2;
        previewRing.position.y = BASE_Y_OFFSET + (clearRow + 0.5) * CELL_HEIGHT;
        previewRing.userData.pulse = true;
        this.ghostGroup.add(previewRing);
      }

      const affected = aimPreview.previewAffectedObstacles || [];
      for (const ob of affected) {
        const obAngle = (ob.col / this.cols) * Math.PI * 2;
        const lockMesh = createNormalCellMesh(this.cols, 2, { isGhost: true, isClearHighlight: true });
        lockMesh.position.y = BASE_Y_OFFSET + (ob.row + 0.5) * CELL_HEIGHT;
        lockMesh.rotation.y = obAngle;
        lockMesh.scale.setScalar(1.045);
        lockMesh.userData.ghostPulse = true;
        this.ghostGroup.add(lockMesh);
      }
    }
  }

  /**
   * 干脆利落的 160ms 下落动画，结束后回调落地结算
   */
  playDropAnimation(piece, anchorCol, dropRow, onDone) {
    this._clearGroup(this.activePieceGroup);
    this._clearGroup(this.ghostGroup);
    this._clearGroup(this.dropAnimGroup);

    const startRow = this._lastHoverBaseRow ?? (this.dangerRow - 1.2);
    const holder = new THREE.Group();
    for (const [dc, dr] of piece.cells) {
      const col = wrapCol(anchorCol + dc, this.cols);
      const angle = (col / this.cols) * Math.PI * 2;
      const m = createNormalCellMesh(this.cols, piece.colorId, { isRainbow: piece.isRainbow });
      m.position.y = dr * CELL_HEIGHT;
      m.rotation.y = angle;
      holder.add(m);
    }
    const startY = BASE_Y_OFFSET + (startRow + 0.5) * CELL_HEIGHT;
    const endY = BASE_Y_OFFSET + (dropRow + 0.5) * CELL_HEIGHT;
    holder.position.y = startY;
    this.dropAnimGroup.add(holder);

    this.dropAnim = {
      holder,
      startY,
      endY,
      life: 0,
      duration: 0.155,
      onDone,
    };
  }

  /**
   * 将圆柱平滑旋转，使指定列 col 朝向镜头正前方（+Z）
   */
  focusColumn(col, { highlightRow = -1 } = {}) {
    const wc = wrapCol(col, this.cols);
    const desired = -(wc / this.cols) * Math.PI * 2;
    // 最短旋转路径
    let diff = desired - this.targetAngle;
    while (diff > Math.PI) diff -= Math.PI * 2;
    while (diff < -Math.PI) diff += Math.PI * 2;
    this.targetAngle += diff;
    this.lastSnappedCol = wc;

    if (this.focusPulseRing) {
      this.towerRoot.remove(this.focusPulseRing);
      this.focusPulseRing = null;
    }
    if (highlightRow >= 0) {
      const r = getTowerRadius(this.cols) + BLOCK_DEPTH + 0.14;
      const ring = new THREE.Mesh(
        new THREE.TorusGeometry(r, 0.065, 10, 48),
        new THREE.MeshBasicMaterial({ color: '#FF5E7E', transparent: true, opacity: 0.9 })
      );
      ring.rotation.x = Math.PI / 2;
      ring.position.y = BASE_Y_OFFSET + (highlightRow + 0.5) * CELL_HEIGHT;
      this.towerRoot.add(ring);
      this.focusPulseRing = ring;
    }
  }

  clearFocusHighlight() {
    if (this.focusPulseRing) {
      this.towerRoot.remove(this.focusPulseRing);
      this.focusPulseRing = null;
    }
  }

  triggerImpactJuice({ ringsCleared = 0, bigHit = false } = {}) {
    if (ringsCleared > 0 || bigHit) {
      this.shakeTime = 0.22;
      this.shakeIntensity = ringsCleared >= 2 || bigHit ? 0.18 : 0.09;
      this.crownSpinBoost = 8.0 + ringsCleared * 4.5;
      this.mascotCheerTimer = 0.85;
    } else {
      this.shakeTime = 0.08;
      this.shakeIntensity = 0.035;
    }
  }

  getFrontColumnFromAngle(angle) {
    const step = (Math.PI * 2) / this.cols;
    return wrapCol(Math.round(-angle / step), this.cols);
  }

  _bindInteractions() {
    const el = this.canvas;
    el.style.touchAction = 'none';

    const onPointerDown = (e) => {
      if (e.button === 2) {
        this.callbacks.onRotatePiece?.();
        return;
      }
      this.isDragging = true;
      this.dragMoved = false;
      this.pointerStartX = e.clientX;
      this.pointerStartY = e.clientY;
      this.pointerLastX = e.clientX;
      el.setPointerCapture?.(e.pointerId);
    };

    const onPointerMove = (e) => {
      if (!this.isDragging) return;
      const dxTotal = e.clientX - this.pointerStartX;
      const dyTotal = e.clientY - this.pointerStartY;
      if (Math.hypot(dxTotal, dyTotal) > 10) {
        this.dragMoved = true;
      }
      if (this.dragMoved) {
        const dx = e.clientX - this.pointerLastX;
        this.targetAngle += dx * 0.0115;
        const col = this.getFrontColumnFromAngle(this.targetAngle);
        if (col !== this.lastSnappedCol) {
          this.lastSnappedCol = col;
          this.callbacks.onColumnChange?.(col);
        }
      }
      this.pointerLastX = e.clientX;
    };

    const onPointerUp = (e) => {
      if (!this.isDragging) return;
      this.isDragging = false;
      el.releasePointerCapture?.(e.pointerId);

      if (this.dragMoved) {
        // 松手后轻轻吸附到最近的整数列
        const col = this.getFrontColumnFromAngle(this.targetAngle);
        const step = (Math.PI * 2) / this.cols;
        const snapped = -Math.round(-this.targetAngle / step) * step;
        this.targetAngle = snapped;
        if (col !== this.lastSnappedCol) {
          this.lastSnappedCol = col;
          this.callbacks.onColumnChange?.(col);
        }
        return;
      }

      // 短按轻点（Tap）：若处于道具选格态则执行射线拾取，否则直接落块！
      const hitCell = this._raycastGridCell(e.clientX, e.clientY);
      this.callbacks.onTapCanvas?.(hitCell);
    };

    el.addEventListener('pointerdown', onPointerDown);
    el.addEventListener('pointermove', onPointerMove);
    el.addEventListener('pointerup', onPointerUp);
    el.addEventListener('pointercancel', onPointerUp);
    el.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  _raycastGridCell(clientX, clientY) {
    const rect = this.canvas.getBoundingClientRect();
    this.pointerNdc.x = ((clientX - rect.left) / rect.width) * 2 - 1;
    this.pointerNdc.y = -((clientY - rect.top) / rect.height) * 2 + 1;
    this.raycaster.setFromCamera(this.pointerNdc, this.camera);
    const hits = this.raycaster.intersectObjects(this.gridGroup.children, true);
    for (const h of hits) {
      if (h.object?.userData?.gridCell) {
        return h.object.userData.gridCell;
      }
    }
    return null;
  }

  resize() {
    const parent = this.canvas.parentElement;
    if (!parent) return;
    const w = Math.max(240, parent.clientWidth);
    const h = Math.max(320, parent.clientHeight);
    this.renderer.setSize(w, h, false);
    this.camera.aspect = w / h;
    this.camera.updateProjectionMatrix();
    this._updateCameraFraming();
  }

  _clearGroup(group) {
    while (group.children.length > 0) {
      group.remove(group.children[0]);
    }
  }

  _startLoop() {
    let lastTime = performance.now();
    const tick = (now) => {
      requestAnimationFrame(tick);
      const dt = Math.min(0.05, (now - lastTime) / 1000);
      lastTime = now;
      this.elapsed += dt;

      // 1. 圆柱平滑阻尼旋转
      this.currentAngle += (this.targetAngle - this.currentAngle) * Math.min(1, dt * 16);
      this.towerRoot.rotation.y = this.currentAngle;

      // 2. 顶部风车皇冠常驻慢转 + 消层欢快狂转
      if (this.crownNode) {
        this.crownSpinBoost = Math.max(0, this.crownSpinBoost - dt * 10);
        this.crownNode.rotation.y += (0.55 + this.crownSpinBoost) * dt;
      }

      // 3. 小熊工匠闲置呼吸 & 消层欢呼起跳
      if (this.mascotNode) {
        if (this.mascotCheerTimer > 0) {
          this.mascotCheerTimer = Math.max(0, this.mascotCheerTimer - dt);
          const hop = Math.abs(Math.sin(this.mascotCheerTimer * 14)) * 0.45;
          this.mascotNode.position.y = hop;
          this.mascotNode.rotation.z = Math.sin(this.mascotCheerTimer * 20) * 0.16;
        } else {
          this.mascotNode.position.y = Math.sin(this.elapsed * 2.4) * 0.04;
          this.mascotNode.rotation.z = Math.sin(this.elapsed * 1.5) * 0.03;
        }
      }

      // 4. 顶部悬停积木轻微悬浮呼吸
      if (this.activePieceGroup.children.length > 0) {
        this.activePieceGroup.position.y = Math.sin(this.elapsed * 4.2) * 0.06;
      }

      // 5. 障碍块目标光效呼吸（木箱金扣脉动 + 发条齿轮转动 + 星光胶囊内部自转）
      this.gridGroup.traverse((obj) => {
        if (obj.userData.cratePulse) {
          const s = 1 + Math.sin(this.elapsed * 4.5) * 0.16;
          obj.scale.set(s, s, 0.55);
          obj.rotation.z = Math.sin(this.elapsed * 2.5) * 0.25;
        } else if (obj.userData.crateGlowEdge && obj.material) {
          obj.material.opacity = 0.48 + (Math.sin(this.elapsed * 4.0) * 0.5 + 0.5) * 0.5;
        } else if (obj.userData.spinZ) {
          obj.rotation.z += dt * 1.4;
        } else if (obj.userData.spinY) {
          obj.rotation.y += dt * 1.8;
        }
      });
      for (const ch of this.ghostGroup.children) {
        if (ch.userData.pulse) {
          const s = 1 + Math.sin(this.elapsed * 8) * 0.028;
          ch.scale.set(s, 1, s);
        } else if (ch.userData.ghostPulse) {
          const s = 1 + Math.sin(this.elapsed * 5.5) * 0.018;
          ch.scale.setScalar(s);
        }
      }
      if (this.focusPulseRing) {
        const s = 1 + Math.sin(this.elapsed * 7) * 0.04;
        this.focusPulseRing.scale.set(s, 1, s);
      }

      // 6. 落块加速下落动画
      if (this.dropAnim) {
        const a = this.dropAnim;
        a.life += dt;
        const p = Math.min(1, a.life / a.duration);
        const eased = p * p; // 重力加速落感
        a.holder.position.y = a.startY + (a.endY - a.startY) * eased;
        if (p >= 1) {
          const cb = a.onDone;
          this.dropAnim = null;
          this._clearGroup(this.dropAnimGroup);
          cb?.();
        }
      }

      // 7. 粒子与道具特效更新
      this.fx.update(dt);

      // 8. 轻柔冲击震动
      if (this.shakeTime > 0) {
        this.shakeTime = Math.max(0, this.shakeTime - dt);
        const amp = this.shakeIntensity * (this.shakeTime / 0.22);
        this.camera.position.set(
          this.baseCamPos.x + (Math.random() - 0.5) * amp,
          this.baseCamPos.y + (Math.random() - 0.5) * amp,
          this.baseCamPos.z
        );
      } else {
        this.camera.position.lerp(this.baseCamPos, Math.min(1, dt * 8));
      }
      this.camera.lookAt(0, this.camLookY ?? 4.65, 0);

      this.renderer.render(this.scene, this.camera);
    };
    requestAnimationFrame(tick);
  }
}

export { BASE_Y_OFFSET };
