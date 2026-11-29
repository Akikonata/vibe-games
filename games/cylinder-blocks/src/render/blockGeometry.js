// games/cylinder-blocks/src/render/blockGeometry.js
// 为圆柱网格（10/12/14/16列）程序化生成严丝合缝的「弧形圆角乐高马卡龙积木」几何体与烤漆材质缓存

import * as THREE from 'three';
import { BLOCK_COLORS, CELL_TYPES, RAINBOW_COLOR } from '../core/constants.js';

export const CELL_HEIGHT = 0.62;
export const BLOCK_DEPTH = 0.52;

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
  // 居中单颗圆润乐高 1×1 方块凸点，视觉强化 1:1 正方形单格感
  const g = new THREE.CylinderGeometry(0.155, 0.165, 0.085, 20);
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
 * 创建糖霜冰块（带雪花糖霜盖层）或丝带礼盒块（带金色十字丝带）
 */
export function createProceduralSpecialMesh(cols, type, hp = 1) {
  const group = new THREE.Group();
  const baseGeom = getCurvedBlockGeometry(cols);
  const mat = getSpecialMaterial(type, hp);
  const brick = new THREE.Mesh(baseGeom, mat);
  brick.castShadow = true;
  brick.receiveShadow = true;
  group.add(brick);

  const outerR = getTowerRadius(cols) + BLOCK_DEPTH + 0.03;
  if (type === CELL_TYPES.FROST) {
    // 顶部与外侧白色糖霜结晶装饰
    const frostCap = new THREE.Mesh(
      new THREE.BoxGeometry(0.46, hp > 1 ? 0.14 : 0.07, 0.06),
      new THREE.MeshStandardMaterial({ color: '#FFFFFF', roughness: 0.25 })
    );
    frostCap.position.set(0, 0.18, outerR);
    group.add(frostCap);
  } else if (type === CELL_TYPES.GIFT) {
    const ribbonMat = new THREE.MeshStandardMaterial({
      color: '#FFE066',
      emissive: '#FFB703',
      emissiveIntensity: 0.25,
      roughness: 0.22,
      metalness: 0.28,
    });
    const rV = new THREE.Mesh(new THREE.BoxGeometry(0.12, CELL_HEIGHT * 0.9, 0.07), ribbonMat);
    rV.position.set(0, 0, outerR);
    const rH = new THREE.Mesh(new THREE.BoxGeometry(0.54, 0.12, 0.07), ribbonMat);
    rH.position.set(0, 0, outerR);
    group.add(rV, rH);
  }
  return group;
}
