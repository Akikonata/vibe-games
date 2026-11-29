// games/cylinder-blocks/src/render/blockGeometry.js
// 为圆柱网格（10/12/14/16列）程序化生成严丝合缝的「弧形圆角乐高马卡龙积木」几何体与烤漆材质缓存

import * as THREE from 'three';
import { BLOCK_COLORS, CELL_TYPES, RAINBOW_COLOR } from '../core/constants.js';

export const CELL_HEIGHT = 0.52;
export const BLOCK_DEPTH = 0.45;

/**
 * 严格 1:1 正方形外弧面公式：
 * 外弧面单格宽度 = (2π * outerR) / cols === CELL_HEIGHT，确保每一颗积木都是方方正正 1:1 绝不拉伸！
 */
export function getOuterRadius(cols) {
  return (cols * CELL_HEIGHT) / (Math.PI * 2);
}

export function getTowerRadius(cols) {
  return Math.max(1.15, getOuterRadius(cols) - BLOCK_DEPTH);
}

const geoCache = new Map();
const studGeoCache = new Map();

/**
 * 构建贴合圆柱外侧的弧形扇面棱柱（横纵 100% 紧密贴合零缝隙，仅保留极细微倒角高光折线）
 * 局部坐标系：沿 +Z 朝向圆柱外侧，Y 轴垂直中心对齐 [-CELL_HEIGHT/2, +CELL_HEIGHT/2]
 */
export function getCurvedBlockGeometry(cols, inset = 0) {
  const key = `${cols}_${inset.toFixed(3)}`;
  if (geoCache.has(key)) return geoCache.get(key);

  const innerR = getTowerRadius(cols);
  const outerR = innerR + BLOCK_DEPTH;
  const fullAngle = (Math.PI * 2) / cols;
  const bevelSize = 0.014;
  const bevelThickness = 0.016;

  // 精确扣除左右 bevelSize 带来的微小外扩角，让相邻两颗积木边缘严丝合缝贴合、零缝隙且不穿插
  const bevelAngle = (bevelSize / outerR) * 1.6;
  const halfA = Math.max(0.01, (fullAngle - bevelAngle) * 0.5);
  const innerDepth = Math.max(0.1, CELL_HEIGHT - bevelThickness * 2);

  // 在 XZ 平面画一个以 (0,0) 为圆心、朝向 +Z（角度从 -halfA 到 +halfA）的圆环扇形 Shape，再沿 Y 拉伸 + 细腻微倒角
  const segs = 10;
  const shape = new THREE.Shape();

  for (let i = 0; i <= segs; i++) {
    const a = -halfA + (i / segs) * (halfA * 2);
    const x = Math.sin(a) * (outerR - bevelSize);
    const y = Math.cos(a) * (outerR - bevelSize);
    if (i === 0) shape.moveTo(x, y);
    else shape.lineTo(x, y);
  }
  for (let i = segs; i >= 0; i--) {
    const a = -halfA + (i / segs) * (halfA * 2);
    const x = Math.sin(a) * (innerR + bevelSize);
    const y = Math.cos(a) * (innerR + bevelSize);
    shape.lineTo(x, y);
  }
  shape.closePath();

  const extrudeSettings = {
    depth: innerDepth,
    bevelEnabled: true,
    bevelThickness,
    bevelSize,
    bevelSegments: 2,
    curveSegments: 8,
  };

  const geom = new THREE.ExtrudeGeometry(shape, extrudeSettings);
  // 将 Extrude 的 Z 高度旋转到 Y 轴，使扇形朝向 +Z 且总高度严格居中在 [-CELL_HEIGHT/2, +CELL_HEIGHT/2]
  geom.rotateX(-Math.PI / 2);
  geom.rotateY(Math.PI);
  geom.translate(0, -innerDepth * 0.5, 0);
  geom.computeVertexNormals();

  geoCache.set(key, geom);
  return geom;
}

/**
 * 乐高积木外侧圆润双凸点（贴附在积木外弧面上，强化玩具积木手感）
 */
export function getStudGeometry() {
  if (studGeoCache.has('stud')) return studGeoCache.get('stud');
  // 居中单颗圆润乐高 1×1 方块凸点（随 0.52 精致颗粒等比缩放）
  const g = new THREE.CylinderGeometry(0.13, 0.138, 0.072, 20);
  g.rotateX(Math.PI / 2); // 朝向 +Z
  studGeoCache.set('stud', g);
  return g;
}

const materialCache = new Map();

export function getBlockMaterial(colorId, { isGhost = false, isClearHighlight = false, isRainbow = false } = {}) {
  const key = `${colorId}_${isGhost ? 'g' : 's'}_${isClearHighlight ? 'h' : 'n'}_${isRainbow ? 'r' : 'c'}`;
  if (materialCache.has(key)) return materialCache.get(key);

  const colDef = isRainbow
    ? RAINBOW_COLOR
    : (BLOCK_COLORS[colorId % BLOCK_COLORS.length] || BLOCK_COLORS[0]);

  if (isGhost) {
    // 使用浓郁高饱和色 + 较高透明度，确保在浅米色原木柱芯上依然极度醒目
    const baseHex = isClearHighlight ? '#FFB703' : colDef.rimHex;
    const emissiveHex = isClearHighlight ? '#FF8800' : colDef.hex;
    const mat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(baseHex),
      emissive: new THREE.Color(emissiveHex),
      emissiveIntensity: isClearHighlight ? 0.72 : 0.42,
      transparent: true,
      opacity: isClearHighlight ? 0.82 : 0.64,
      roughness: 0.2,
      metalness: 0.08,
      depthWrite: false,
    });
    materialCache.set(key, mat);
    return mat;
  }

  const mat = new THREE.MeshStandardMaterial({
    color: new THREE.Color(colDef.hex),
    emissive: new THREE.Color(isRainbow ? '#FF9AD5' : colDef.rimHex),
    emissiveIntensity: isRainbow ? 0.38 : 0.06,
    roughness: 0.28,
    metalness: 0.04,
  });
  materialCache.set(key, mat);
  return mat;
}

export function getSpecialMaterial(type, hp = 1) {
  const key = `sp_${type}_${hp}`;
  if (materialCache.has(key)) return materialCache.get(key);

  let mat;
  if (type === CELL_TYPES.FROST) {
    mat = new THREE.MeshPhysicalMaterial({
      color: new THREE.Color(hp > 1 ? '#BCEFFF' : '#E2F8FF'),
      emissive: new THREE.Color('#6ED3F5'),
      emissiveIntensity: hp > 1 ? 0.16 : 0.08,
      roughness: hp > 1 ? 0.12 : 0.3,
      metalness: 0.02,
      transmission: 0.35,
      transparent: true,
      opacity: hp > 1 ? 0.92 : 0.78,
    });
  } else if (type === CELL_TYPES.GIFT) {
    mat = new THREE.MeshStandardMaterial({
      color: new THREE.Color('#FF6F91'),
      emissive: new THREE.Color('#FFC75F'),
      emissiveIntensity: 0.22,
      roughness: 0.24,
      metalness: 0.12,
    });
  } else if (type === CELL_TYPES.CRATE) {
    mat = new THREE.MeshStandardMaterial({
      color: new THREE.Color('#D69A64'),
      roughness: 0.62,
      metalness: 0.04,
    });
  } else if (type === CELL_TYPES.STONE) {
    mat = new THREE.MeshStandardMaterial({
      color: new THREE.Color(hp > 1 ? '#8E88A3' : '#A9A3BD'),
      roughness: 0.55,
      metalness: 0.2,
    });
  } else {
    mat = new THREE.MeshStandardMaterial({
      color: new THREE.Color('#FFE066'),
      emissive: new THREE.Color('#FFAE22'),
      emissiveIntensity: 0.45,
      roughness: 0.2,
      metalness: 0.15,
    });
  }
  materialCache.set(key, mat);
  return mat;
}

/**
 * 创建一个带外侧乐高双凸点的单格普通马卡龙积木 Mesh 组
 */
export function createNormalCellMesh(cols, colorId, options = {}) {
  const group = new THREE.Group();
  const baseGeom = getCurvedBlockGeometry(cols);
  const mat = getBlockMaterial(colorId, options);
  const brick = new THREE.Mesh(baseGeom, mat);
  brick.castShadow = !options.isGhost;
  brick.receiveShadow = !options.isGhost;
  group.add(brick);

  if (options.isGhost) {
    // 高对比度立体外框描边，彻底解决“在浅色圆柱上看不清落点”的问题
    const colDef = options.isRainbow
      ? RAINBOW_COLOR
      : (BLOCK_COLORS[colorId % BLOCK_COLORS.length] || BLOCK_COLORS[0]);
    const edgesGeo = new THREE.EdgesGeometry(baseGeom, 24);
    const edgeColor = options.isClearHighlight ? '#FFF3B0' : '#4A2411';
    const edgeMat = new THREE.LineBasicMaterial({
      color: new THREE.Color(edgeColor),
      transparent: true,
      opacity: options.isClearHighlight ? 0.98 : 0.85,
    });
    const wireframe = new THREE.LineSegments(edgesGeo, edgeMat);
    wireframe.scale.setScalar(1.008);
    group.add(wireframe);

    // 外弧面醒目标记亮框，让正前方落点形状一眼锁定
    const outerR = getTowerRadius(cols) + BLOCK_DEPTH + 0.045;
    const badgeMat = new THREE.MeshBasicMaterial({
      color: new THREE.Color(options.isClearHighlight ? '#FFE066' : colDef.rimHex),
      transparent: true,
      opacity: options.isClearHighlight ? 0.95 : 0.88,
    });
    const dot = new THREE.Mesh(new THREE.CircleGeometry(0.11, 16), badgeMat);
    dot.position.set(0, 0, outerR);
    group.add(dot);
  } else {
    const outerR = getTowerRadius(cols) + BLOCK_DEPTH + 0.028;
    const studGeom = getStudGeometry();
    const stud = new THREE.Mesh(studGeom, mat);
    stud.position.set(0, 0, outerR);
    stud.castShadow = true;
    group.add(stud);
  }
  return group;
}

/**
 * 统一 1:1 无缝弧形障碍/目标块（木箱 / 糖霜 / 星光胶囊 / 发条石 / 丝带礼盒）
 * 所有障碍均与普通积木采用完全一致的弧形外廓，保证堆叠 100% 严丝合缝、绝不穿模，并带有清晰辨识装饰与动态目标光效
 */
export function createUnifiedObstacleMesh(cols, type, hp = 1, glbAssets = null) {
  const group = new THREE.Group();
  const baseGeom = getCurvedBlockGeometry(cols);
  const outerR = getTowerRadius(cols) + BLOCK_DEPTH;

  if (type === CELL_TYPES.CRATE) {
    // 1. 严丝合缝的深焦糖原木方砖本体
    const woodMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color('#C88446'),
      emissive: new THREE.Color('#6E3A12'),
      emissiveIntensity: 0.14,
      roughness: 0.56,
      metalness: 0.05,
    });
    const brick = new THREE.Mesh(baseGeom, woodMat);
    brick.castShadow = true;
    brick.receiveShadow = true;
    group.add(brick);

    // 2. 外弧面立体加固木框 + X 形交叉木板条（按 0.52 颗粒等比精致缩放，严丝合缝不越界）
    const frameMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color('#8E5122'),
      roughness: 0.52,
      metalness: 0.08,
    });
    const faceZ = outerR + 0.012;
    const barT = 0.062;
    const span = 0.44;
    const topBar = new THREE.Mesh(new THREE.BoxGeometry(span, barT, 0.038), frameMat);
    topBar.position.set(0, 0.185, faceZ);
    const botBar = new THREE.Mesh(new THREE.BoxGeometry(span, barT, 0.038), frameMat);
    botBar.position.set(0, -0.185, faceZ);
    const leftBar = new THREE.Mesh(new THREE.BoxGeometry(barT, span, 0.038), frameMat);
    leftBar.position.set(-0.185, 0, faceZ);
    const rightBar = new THREE.Mesh(new THREE.BoxGeometry(barT, span, 0.038), frameMat);
    rightBar.position.set(0.185, 0, faceZ);

    const diag1 = new THREE.Mesh(new THREE.BoxGeometry(0.47, 0.056, 0.03), frameMat);
    diag1.position.set(0, 0, faceZ - 0.004);
    diag1.rotation.z = Math.PI / 4;
    const diag2 = new THREE.Mesh(new THREE.BoxGeometry(0.47, 0.056, 0.03), frameMat);
    diag2.position.set(0, 0, faceZ - 0.004);
    diag2.rotation.z = -Math.PI / 4;
    group.add(topBar, botBar, leftBar, rightBar, diag1, diag2);

    // 3. 四角亮金黄铜铆钉 + 居中蝴蝶结金扣徽章
    const brassMat = new THREE.MeshStandardMaterial({
      color: new THREE.Color('#FFD166'),
      emissive: new THREE.Color('#F4A226'),
      emissiveIntensity: 0.42,
      roughness: 0.22,
      metalness: 0.55,
    });
    const rivetGeo = new THREE.SphereGeometry(0.03, 10, 10);
    for (const [rx, ry] of [[-0.175, 0.175], [0.175, 0.175], [-0.175, -0.175], [0.175, -0.175]]) {
      const rv = new THREE.Mesh(rivetGeo, brassMat);
      rv.position.set(rx, ry, faceZ + 0.02);
      group.add(rv);
    }
    const lockPlate = new THREE.Mesh(new THREE.OctahedronGeometry(0.072, 0), brassMat);
    lockPlate.position.set(0, 0, faceZ + 0.028);
    lockPlate.scale.set(1, 1, 0.55);
    lockPlate.userData.cratePulse = true;
    group.add(lockPlate);

    // 4. 柔和闪烁的琥珀金目标外描边，让玩家一眼识别“木箱是通关目标”
    const edgesGeo = new THREE.EdgesGeometry(baseGeom, 25);
    const glowEdge = new THREE.LineSegments(
      edgesGeo,
      new THREE.LineBasicMaterial({
        color: new THREE.Color('#FFE066'),
        transparent: true,
        opacity: 0.82,
      })
    );
    glowEdge.scale.setScalar(1.012);
    glowEdge.userData.crateGlowEdge = true;
    group.add(glowEdge);
    return group;
  }

  if (type === CELL_TYPES.STONE) {
    // 严丝合缝的岩灰发条石块 + 外侧慢速旋转金色齿轮 + 耐久铆钉
    const mat = getSpecialMaterial(type, hp);
    const brick = new THREE.Mesh(baseGeom, mat);
    brick.castShadow = true;
    brick.receiveShadow = true;
    group.add(brick);

    const bandMat = new THREE.MeshStandardMaterial({ color: '#5A5370', roughness: 0.4, metalness: 0.5 });
    const faceZ = outerR + 0.015;
    const hBand = new THREE.Mesh(new THREE.BoxGeometry(0.56, 0.08, 0.04), bandMat);
    hBand.position.set(0, 0, faceZ);
    const vBand = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.56, 0.04), bandMat);
    vBand.position.set(0, 0, faceZ);
    group.add(hBand, vBand);

    // 旋转发条金齿轮
    const gearMat = new THREE.MeshStandardMaterial({
      color: '#FFD166',
      emissive: '#E09F1F',
      emissiveIntensity: hp > 1 ? 0.35 : 0.15,
      roughness: 0.25,
      metalness: 0.6,
    });
    const gear = new THREE.Mesh(new THREE.TorusGeometry(0.12, 0.036, 8, 12), gearMat);
    gear.position.set(0, 0, faceZ + 0.03);
    gear.userData.spinZ = true;
    group.add(gear);

    // 耐久小亮灯（hp=2 显示 2 颗红金珠，hp=1 剩 1 颗）
    for (let i = 0; i < hp; i++) {
      const pip = new THREE.Mesh(
        new THREE.SphereGeometry(0.04, 10, 10),
        new THREE.MeshBasicMaterial({ color: '#FF7F9E' })
      );
      pip.position.set(hp === 2 ? (i === 0 ? -0.14 : 0.14) : 0, 0.2, faceZ + 0.03);
      group.add(pip);
    }
    return group;
  }

  if (type === CELL_TYPES.STARPOD) {
    // 晶莹半透明天蓝弧形玻璃外盒 + 居中悬浮旋转的 Tripo 星光胶囊微缩件（绝不越界穿模！）
    const shellMat = new THREE.MeshPhysicalMaterial({
      color: new THREE.Color('#9FE4FF'),
      emissive: new THREE.Color('#4CC9F0'),
      emissiveIntensity: 0.25,
      roughness: 0.1,
      metalness: 0.05,
      transparent: true,
      opacity: 0.45,
      depthWrite: false,
    });
    const shell = new THREE.Mesh(baseGeom, shellMat);
    group.add(shell);

    const rimEdges = new THREE.LineSegments(
      new THREE.EdgesGeometry(baseGeom, 25),
      new THREE.LineBasicMaterial({ color: '#FFE680', transparent: true, opacity: 0.9 })
    );
    rimEdges.scale.setScalar(1.01);
    group.add(rimEdges);

    const midR = getTowerRadius(cols) + BLOCK_DEPTH * 0.52;
    const core = glbAssets
      ? glbAssets.instantiate('obstacle_starpod', 0.46, { centerY: true })
      : new THREE.Mesh(
          new THREE.OctahedronGeometry(0.2, 0),
          new THREE.MeshStandardMaterial({ color: '#FFE066', emissive: '#FFAA00', emissiveIntensity: 0.6 })
        );
    core.position.set(0, 0, midR);
    core.userData.spinY = true;
    group.add(core);
    return group;
  }

  // FROST / GIFT：严丝合缝定制光泽弧形块
  const mat = getSpecialMaterial(type, hp);
  const brick = new THREE.Mesh(baseGeom, mat);
  brick.castShadow = true;
  brick.receiveShadow = true;
  group.add(brick);

  const faceZ = outerR + 0.02;
  if (type === CELL_TYPES.FROST) {
    const frostCap = new THREE.Mesh(
      new THREE.BoxGeometry(0.48, hp > 1 ? 0.16 : 0.08, 0.05),
      new THREE.MeshStandardMaterial({ color: '#FFFFFF', emissive: '#D6F5FF', emissiveIntensity: 0.3, roughness: 0.2 })
    );
    frostCap.position.set(0, 0.16, faceZ);
    group.add(frostCap);
  } else if (type === CELL_TYPES.GIFT) {
    const ribbonMat = new THREE.MeshStandardMaterial({
      color: '#FFE066',
      emissive: '#FFB703',
      emissiveIntensity: 0.3,
      roughness: 0.22,
      metalness: 0.28,
    });
    const rV = new THREE.Mesh(new THREE.BoxGeometry(0.11, CELL_HEIGHT * 0.92, 0.05), ribbonMat);
    rV.position.set(0, 0, faceZ);
    const rH = new THREE.Mesh(new THREE.BoxGeometry(0.52, 0.11, 0.05), ribbonMat);
    rH.position.set(0, 0, faceZ);
    group.add(rV, rH);
  }
  return group;
}

// 兼容保留旧导出名
export const createProceduralSpecialMesh = createUnifiedObstacleMesh;
