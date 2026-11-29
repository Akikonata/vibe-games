// games/cylinder-blocks/src/render/glbAssetManager.js
// 加载并归一化全部 9 个 Tripo3D 生成的 GLB 模型，支持缓存克隆与安全回退

import * as THREE from 'three';
import { GLTFLoader } from '../../vendor/three/GLTFLoader.js';

export const MODEL_KEYS = [
  'tower_base',
  'tower_crown',
  'mascot_bear',
  'obstacle_crate',
  'obstacle_starpod',
  'obstacle_stone',
  'prop_mallet',
  'prop_bomb',
  'treasure_chest',
];

export class GlbAssetManager {
  constructor(baseUrl = './assets/models') {
    this.baseUrl = baseUrl.replace(/\/+$/, '');
    this.loader = new GLTFLoader();
    this.templates = new Map();
    this.loadedCount = 0;
  }

  async preloadAll(onProgress = null) {
    const tasks = MODEL_KEYS.map(async (key) => {
      try {
        const gltf = await this._loadAsync(`${this.baseUrl}/${key}.glb`);
        const normalized = this._normalizeRoot(gltf.scene);
        this.templates.set(key, normalized);
      } catch (err) {
        console.warn(`[GlbAssetManager] Fallback for ${key}.glb:`, err?.message || err);
      } finally {
        this.loadedCount++;
        if (onProgress) onProgress(this.loadedCount, MODEL_KEYS.length, key);
      }
    });
    await Promise.all(tasks);
    return this.templates.size;
  }

  _loadAsync(url) {
    return new Promise((resolve, reject) => {
      this.loader.load(url, resolve, undefined, reject);
    });
  }

  /**
   * 归一化模型至单位立方体（最大边长 = 1.0），底部对齐 y = 0，水平居中在 x=0, z=0
   */
  _normalizeRoot(scene) {
    const wrapper = new THREE.Group();
    scene.updateMatrixWorld(true);
    const box = new THREE.Box3().setFromObject(scene);
    const size = new THREE.Vector3();
    const center = new THREE.Vector3();
    box.getSize(size);
    box.getCenter(center);

    const maxDim = Math.max(size.x, size.y, size.z, 0.001);
    const scale = 1.0 / maxDim;

    scene.position.set(
      -center.x * scale,
      -box.min.y * scale,
      -center.z * scale
    );
    scene.scale.setScalar(scale);

    scene.traverse((child) => {
      if (child.isMesh) {
        child.castShadow = true;
        child.receiveShadow = true;
        if (child.material) {
          // 柔和校准 Tripo PBR 材质以贴合马卡龙玩具柔光棚拍
          const mats = Array.isArray(child.material) ? child.material : [child.material];
          for (const m of mats) {
            if ('roughness' in m && m.roughness < 0.15) m.roughness = 0.28;
            if ('envMapIntensity' in m) m.envMapIntensity = 0.85;
          }
        }
      }
    });

    wrapper.add(scene);
    return wrapper;
  }

  has(key) {
    return this.templates.has(key);
  }

  /**
   * 克隆归一化后的模型并按目标尺寸缩放（若加载未就绪则提供优雅程序化兜底几何体）
   */
  instantiate(key, targetScale = 1.0, { centerY = false } = {}) {
    const tpl = this.templates.get(key);
    if (tpl) {
      const clone = tpl.clone(true);
      clone.scale.setScalar(targetScale);
      if (centerY) {
        const box = new THREE.Box3().setFromObject(clone);
        const h = box.max.y - box.min.y;
        clone.position.y -= h * 0.5;
      }
      return clone;
    }
    return this._createFallback(key, targetScale, centerY);
  }

  _createFallback(key, scale, centerY) {
    const g = new THREE.Group();
    const yOff = centerY ? 0 : scale * 0.5;
    if (key === 'tower_base') {
      const m = new THREE.Mesh(
        new THREE.CylinderGeometry(scale * 0.52, scale * 0.56, scale * 0.16, 40),
        new THREE.MeshStandardMaterial({ color: '#DFB07C', roughness: 0.45 })
      );
      m.position.y = scale * 0.08;
      m.receiveShadow = true;
      g.add(m);
    } else if (key === 'tower_crown') {
      const m = new THREE.Mesh(
        new THREE.OctahedronGeometry(scale * 0.35, 1),
        new THREE.MeshStandardMaterial({ color: '#FFD166', emissive: '#F4A261', emissiveIntensity: 0.25, roughness: 0.25 })
      );
      m.position.y = yOff;
      g.add(m);
    } else if (key === 'mascot_bear') {
      const body = new THREE.Mesh(
        new THREE.SphereGeometry(scale * 0.34, 18, 18),
        new THREE.MeshStandardMaterial({ color: '#E8B88A', roughness: 0.48 })
      );
      body.position.y = scale * 0.34;
      const head = new THREE.Mesh(
        new THREE.SphereGeometry(scale * 0.28, 18, 18),
        new THREE.MeshStandardMaterial({ color: '#F0C8A0', roughness: 0.45 })
      );
      head.position.y = scale * 0.78;
      g.add(body, head);
    } else {
      const colorMap = {
        obstacle_crate: '#D69A64',
        obstacle_starpod: '#7DD3FC',
        obstacle_stone: '#918AA6',
        prop_mallet: '#FF8FA3',
        prop_bomb: '#FF6B6B',
        treasure_chest: '#FFD166',
      };
      const mesh = new THREE.Mesh(
        new THREE.BoxGeometry(scale * 0.85, scale * 0.85, scale * 0.85),
        new THREE.MeshStandardMaterial({ color: colorMap[key] || '#FF9EBB', roughness: 0.35 })
      );
      mesh.position.y = yOff;
      mesh.castShadow = true;
      g.add(mesh);
    }
    return g;
  }
}
