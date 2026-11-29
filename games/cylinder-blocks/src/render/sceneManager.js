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

    this.cols = 28;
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

    this.camera = new THREE.PerspectiveCamera(38, 1, 0.1, 100);
    this.baseCamPos = new THREE.Vector3(0, 6.2, 18.2);
    this.camLookY = 5.0;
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

    this.refreshDecorModels({ cols: 28, rows: 14, dangerRow: 12, coreHex: '#EED6BC', accentHex: '#FF8FA3', isCrownPass: false });
  }

  refreshDecorModels({ cols, rows, dangerRow, coreHex = '#EED6BC', accentHex = '#FF8FA3', isCrownPass = false }) {
    this.cols = cols;
    this.rows = rows;
    this.dangerRow = dangerRow;

    const r = getTowerRadius(cols);
    const towerH = rows * CELL_HEIGHT;

    this._clearGroup(this.staticDecorGroup);

    // 1. 开放式不封顶原木柱芯（顶端紧贴虚拟上限面略上方开放，彻底省掉上方冗余柱身）
    const visibleCoreH = (dangerRow + 0.65) * CELL_HEIGHT;
    const coreGeo = new THREE.CylinderGeometry(r - 0.02, r - 0.02, visibleCoreH, cols, 1, false);
    const coreMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(coreHex),
      roughness: 0.62,
      metalness: 0.04,
    });
    const coreMesh = new THREE.Mesh(coreGeo, coreMat);
    coreMesh.position.y = BASE_Y_OFFSET + visibleCoreH * 0.5;
    coreMesh.receiveShadow = true;
    this.staticDecorGroup.add(coreMesh);

    // 柔和清晰的竖向列槽导向线 + 横向层环刻线
    const vLineMat = new THREE.LineBasicMaterial({ color: '#9E6E47', transparent: true, opacity: 0.42 });
    for (let c = 0; c < cols; c++) {
      const a = ((c + 0.5) / cols) * Math.PI * 2;
      const pts = [
        new THREE.Vector3(Math.sin(a) * (r + 0.008), BASE_Y_OFFSET, Math.cos(a) * (r + 0.008)),
        new THREE.Vector3(Math.sin(a) * (r + 0.008), BASE_Y_OFFSET + visibleCoreH, Math.cos(a) * (r + 0.008)),
      ];
      this.staticDecorGroup.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), vLineMat));
    }
    const hLineMat = new THREE.LineBasicMaterial({ color: '#A87850', transparent: true, opacity: 0.25 });
    const ringSegs = Math.max(48, cols * 3);
    for (let row = 1; row <= dangerRow; row++) {
      const y = BASE_Y_OFFSET + row * CELL_HEIGHT;
      const pts = [];
      for (let i = 0; i <= ringSegs; i++) {
        const a = (i / ringSegs) * Math.PI * 2;
        pts.push(new THREE.Vector3(Math.sin(a) * (r + 0.008), y, Math.cos(a) * (r + 0.008)));
      }
      this.staticDecorGroup.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), hLineMat));
    }

    // 2. 虚拟上限警戒面（开放式不封顶，仅用晶莹半透明全息警戒环面 + 虚线光环标示封顶高度）
    const ceilingY = BASE_Y_OFFSET + dangerRow * CELL_HEIGHT;
    const outerR = r + BLOCK_DEPTH;
    const ceilingGroup = new THREE.Group();
    ceilingGroup.position.y = ceilingY;

    // 极淡半透明全息上限圆环面（标出虚拟上限平面）
    const limitDisc = new THREE.Mesh(
      new THREE.RingGeometry(r - 0.02, outerR + 0.14, 64),
      new THREE.MeshBasicMaterial({
        color: isCrownPass ? '#FFD166' : '#FF7F9E',
        transparent: true,
        opacity: 0.16,
        side: THREE.DoubleSide,
        depthWrite: false,
      })
    );
    limitDisc.rotation.x = -Math.PI / 2;
    ceilingGroup.add(limitDisc);

    // 精致虚线发光上限环（围绕外圈一格一格闪烁）
    const dashCount = cols;
    const dashGeo = new THREE.BoxGeometry((outerR * 2 * Math.PI) / cols * 0.56, 0.036, 0.045);
    const dashMat = new THREE.MeshBasicMaterial({
      color: isCrownPass ? '#FFBE0B' : '#FF5E7E',
      transparent: true,
      opacity: 0.86,
    });
    for (let i = 0; i < dashCount; i++) {
      const a = (i / dashCount) * Math.PI * 2;
      const dash = new THREE.Mesh(dashGeo, dashMat);
      dash.position.set(Math.sin(a) * (outerR + 0.1), 0, Math.cos(a) * (outerR + 0.1));
      dash.rotation.y = a;
      ceilingGroup.add(dash);
    }

    // 细内发光环
    const innerGlowRing = new THREE.Mesh(
      new THREE.TorusGeometry(outerR + 0.1, 0.018, 8, 64),
      new THREE.MeshBasicMaterial({
        color: isCrownPass ? '#FFE066' : '#FF9EB5',
        transparent: true,
        opacity: 0.55,
      })
    );
    innerGlowRing.rotation.x = Math.PI / 2;
    ceilingGroup.add(innerGlowRing);

    this.staticDecorGroup.add(ceilingGroup);
    this.dangerRing = ceilingGroup;
    this.crownNode = null;

    // 3. 清爽奶油浅枫木圆角转盘底座（干净无杂色，奶白包边 + 浅枫木主体 + 香槟金细刻度环）
    const baseGroup = new THREE.Group();
    const baseR = outerR + 0.24;

    // 底层温润浅枫木主体圆盘（顶面 y = 0.48）
    const woodDisc = new THREE.Mesh(
      new THREE.CylinderGeometry(baseR, baseR + 0.08, 0.40, 64),
      new THREE.MeshStandardMaterial({
        color: '#EBC89E',
        roughness: 0.42,
        metalness: 0.04,
      })
    );
    woodDisc.position.y = 0.28;
    woodDisc.castShadow = true;
    woodDisc.receiveShadow = true;
    baseGroup.add(woodDisc);

    // 顶部干净奶油白光滑台面：中心 0.55 + 半高 0.07 === BASE_Y_OFFSET (0.62)，与第 0 层积木底面严丝合缝零遮挡！
    const creamTop = new THREE.Mesh(
      new THREE.CylinderGeometry(baseR - 0.03, baseR, 0.14, 64),
      new THREE.MeshStandardMaterial({
        color: '#FFF9F0',
        roughness: 0.28,
        metalness: 0.02,
      })
    );
    creamTop.position.y = BASE_Y_OFFSET - 0.07;
    creamTop.receiveShadow = true;
    baseGroup.add(creamTop);

    // 外沿细腻香槟金圆环嵌条
    const goldTrim = new THREE.Mesh(
      new THREE.TorusGeometry(baseR + 0.015, 0.03, 12, 64),
      new THREE.MeshStandardMaterial({
        color: '#F3C969',
        roughness: 0.26,
        metalness: 0.45,
      })
    );
    goldTrim.rotation.x = Math.PI / 2;
    goldTrim.position.y = BASE_Y_OFFSET - 0.13;
    baseGroup.add(goldTrim);

    // 柔和白色小圆垫脚（清爽收底）
    const footMat = new THREE.MeshStandardMaterial({ color: '#F5DFC4', roughness: 0.45 });
    const footGeo = new THREE.CylinderGeometry(0.16, 0.14, 0.08, 18);
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2;
      const foot = new THREE.Mesh(footGeo, footMat);
      foot.position.set(Math.sin(a) * (baseR - 0.26), 0.04, Math.cos(a) * (baseR - 0.26));
      baseGroup.add(foot);
    }

    this.staticDecorGroup.add(baseGroup);

    // 精确包围盒自适应定焦：无顶部封盖后垂直视野更通透，完整呈现底座到开放虚拟上限面！
    this._updateCameraFraming();
  }

  _updateCameraFraming() {
    if (!this.camera) return;
    const aspect = Math.max(0.45, this.camera.aspect || 0.85);
    const outerR = getTowerRadius(this.cols) + BLOCK_DEPTH;
    // 紧凑总高度（原木底座 -> 10 层开放虚拟上限面）：让圆柱自然撑满约 76%~86% 视窗宽度，告别两侧大留白！
    const topY = BASE_Y_OFFSET + (this.dangerRow + 1.15) * CELL_HEIGHT;
    const totalH = topY + 0.3;
    const midY = topY * 0.5;

    const vFovRad = THREE.MathUtils.degToRad(this.camera.fov);
    const tanHalfV = Math.tan(vFovRad * 0.5);
    const tanHalfH = tanHalfV * aspect;

    // 垂直完整露出底座与虚拟上限面（上下仅留紧凑 3% 呼吸边距）
    const distV = (totalH * 0.515) / tanHalfV + outerR * 0.85;
    // 水平饱满占屏（底座两侧仅留舒适 8% 边距）
    const needHalfW = outerR * 1.24;
    const distH = needHalfW / tanHalfH + outerR * 0.45;

    const camZ = Math.max(distV, distH);
    this.baseCamPos.set(0, midY + 0.95, camZ);
    this.camLookY = midY - 0.1;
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
    // 悬停积木舒适悬浮在 12 层虚拟上限虚线环下方清晰视野内，不与顶部虚线环重叠
    const maxDr = piece.cells.reduce((m, [, dr]) => Math.max(m, dr), 0);
    const hoverBaseRow = Math.min(this.dangerRow - 1.35 - maxDr, Math.max((dropRow >= 0 ? dropRow : 0) + 3.0, 7.6));
    this._lastHoverBaseRow = hoverBaseRow;

    const guideOuterR = getTowerRadius(this.cols) + BLOCK_DEPTH * 0.55;
    const guideBeamMat = new THREE.MeshBasicMaterial({
      color: new THREE.Color(isClearHighlight ? '#FFB703' : '#FF7F9E'),
      transparent: true,
      opacity: isClearHighlight ? 0.44 : 0.32,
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
    const w = Math.max(200, parent.clientWidth);
    const h = Math.max(200, parent.clientHeight);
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

      // 2. 虚拟上限警戒环慢速旋转呼应开放柱顶
      if (this.dangerRing) {
        this.dangerRing.rotation.y += 0.18 * dt;
      }

      // 3. 顶部悬停积木轻微悬浮呼吸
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
