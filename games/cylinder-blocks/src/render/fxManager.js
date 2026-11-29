// games/cylinder-blocks/src/render/fxManager.js
// 360° 消层虹光波、马卡龙糖粒木屑粒子爆散、激光环切割波、3D 重锤/炸弹道具演出动画

import * as THREE from 'three';
import { BLOCK_COLORS } from '../core/constants.js';
import { BLOCK_DEPTH, CELL_HEIGHT, getTowerRadius } from './blockGeometry.js';

export class FxManager {
  constructor(parentGroup, glbAssets) {
    this.root = new THREE.Group();
    parentGroup.add(this.root);
    this.glbAssets = glbAssets;
    this.particles = [];
    this.rings = [];
    this.propAnims = [];

    this._particleGeo = new THREE.BoxGeometry(0.14, 0.14, 0.14);
    this._sparkGeo = new THREE.OctahedronGeometry(0.11, 0);
  }

  /**
   * 360° 环形爆裂消层特效
   */
  spawnRingClearFx(row, cols, yOffset = 0) {
    const r = getTowerRadius(cols) + BLOCK_DEPTH * 0.65;
    const y = yOffset + (row + 0.5) * CELL_HEIGHT;

    // 膨胀光环
    const ringGeo = new THREE.TorusGeometry(r, 0.09, 12, 48);
    ringGeo.rotateX(Math.PI / 2);
    const ringMat = new THREE.MeshBasicMaterial({
      color: '#FFF4B8',
      transparent: true,
      opacity: 0.95,
    });
    const ring = new THREE.Mesh(ringGeo, ringMat);
    ring.position.y = y;
    this.root.add(ring);
    this.rings.push({ mesh: ring, life: 0, maxLife: 0.46, startScale: 0.98, endScale: 1.55 });

    // 沿整圈爆出马卡龙彩色糖粒碎片
    const count = Math.min(32, cols * 2 + 6);
    for (let i = 0; i < count; i++) {
      const angle = (i / count) * Math.PI * 2 + Math.random() * 0.2;
      const colHex = BLOCK_COLORS[i % BLOCK_COLORS.length].hex;
      const mat = new THREE.MeshStandardMaterial({
        color: colHex,
        emissive: colHex,
        emissiveIntensity: 0.35,
        roughness: 0.25,
      });
      const mesh = new THREE.Mesh(i % 3 === 0 ? this._sparkGeo : this._particleGeo, mat);
      mesh.position.set(Math.sin(angle) * r, y + (Math.random() - 0.5) * 0.25, Math.cos(angle) * r);
      const speed = 2.6 + Math.random() * 2.8;
      this.root.add(mesh);
      this.particles.push({
        mesh,
        vx: Math.sin(angle) * speed,
        vy: 1.8 + Math.random() * 2.8,
        vz: Math.cos(angle) * speed,
        rx: (Math.random() - 0.5) * 12,
        ry: (Math.random() - 0.5) * 12,
        life: 0,
        maxLife: 0.55 + Math.random() * 0.3,
      });
    }
  }

  /**
   * 单格/障碍爆裂粒子
   */
  spawnCellBurst(row, col, cols, colorHex = '#FFD166', count = 12, yOffset = 0) {
    const r = getTowerRadius(cols) + BLOCK_DEPTH * 0.8;
    const angle = (col / cols) * Math.PI * 2;
    const y = yOffset + (row + 0.5) * CELL_HEIGHT;
    const ox = Math.sin(angle) * r;
    const oz = Math.cos(angle) * r;

    for (let i = 0; i < count; i++) {
      const mat = new THREE.MeshStandardMaterial({
        color: colorHex,
        emissive: colorHex,
        emissiveIntensity: 0.3,
        roughness: 0.3,
      });
      const mesh = new THREE.Mesh(i % 2 === 0 ? this._sparkGeo : this._particleGeo, mat);
      mesh.position.set(ox, y, oz);
      const spreadA = angle + (Math.random() - 0.5) * 1.4;
      const sp = 2.0 + Math.random() * 3.0;
      this.root.add(mesh);
      this.particles.push({
        mesh,
        vx: Math.sin(spreadA) * sp,
        vy: 1.5 + Math.random() * 3.2,
        vz: Math.cos(spreadA) * sp,
        rx: (Math.random() - 0.5) * 14,
        ry: (Math.random() - 0.5) * 14,
        life: 0,
        maxLife: 0.48 + Math.random() * 0.25,
      });
    }
  }

  /**
   * Tripo 3D 木匠重锤挥击演出动画
   */
  playMalletStrike(row, col, cols, yOffset = 0) {
    const r = getTowerRadius(cols) + BLOCK_DEPTH + 0.72;
    const angle = (col / cols) * Math.PI * 2;
    const y = yOffset + (row + 0.5) * CELL_HEIGHT;

    const pivot = new THREE.Group();
    pivot.position.set(Math.sin(angle) * r, y, Math.cos(angle) * r);
    pivot.rotation.y = angle;

    const mallet = this.glbAssets.instantiate('prop_mallet', 1.15, { centerY: true });
    mallet.position.set(0, 0.35, 0.25);
    pivot.add(mallet);
    this.root.add(pivot);

    this.propAnims.push({
      type: 'mallet',
      node: pivot,
      mallet,
      life: 0,
      maxLife: 0.52,
      onImpact: () => this.spawnCellBurst(row, col, cols, '#FF8FA3', 18, yOffset),
      impacted: false,
    });
  }

  /**
   * Tripo 3D 糖果炸弹空降引爆演出动画
   */
  playBombBlast(row, col, cols, yOffset = 0) {
    const r = getTowerRadius(cols) + BLOCK_DEPTH + 0.45;
    const angle = (col / cols) * Math.PI * 2;
    const y = yOffset + (row + 0.5) * CELL_HEIGHT;

    const bomb = this.glbAssets.instantiate('prop_bomb', 0.95, { centerY: true });
    bomb.position.set(Math.sin(angle) * r, y + 1.8, Math.cos(angle) * r);
    this.root.add(bomb);

    this.propAnims.push({
      type: 'bomb',
      node: bomb,
      targetY: y,
      life: 0,
      maxLife: 0.46,
      onImpact: () => {
        this.spawnCellBurst(row, col, cols, '#FF6B6B', 28, yOffset);
        this.spawnCellBurst(row, col, cols, '#FFD166', 16, yOffset);
      },
      impacted: false,
    });
  }

  /**
   * 极光激光环 360° 切割动画
   */
  playLaserSweep(row, cols, yOffset = 0) {
    this.spawnRingClearFx(row, cols, yOffset);
    const r = getTowerRadius(cols) + BLOCK_DEPTH + 0.25;
    const y = yOffset + (row + 0.5) * CELL_HEIGHT;
    const ringGeo = new THREE.TorusGeometry(r, 0.14, 14, 56);
    ringGeo.rotateX(Math.PI / 2);
    const ringMat = new THREE.MeshBasicMaterial({
      color: '#6CE5FF',
      transparent: true,
      opacity: 1,
    });
    const ring = new THREE.Mesh(ringGeo, ringMat);
    ring.position.y = y;
    this.root.add(ring);
    this.rings.push({ mesh: ring, life: 0, maxLife: 0.56, startScale: 1.25, endScale: 0.72 });
  }

  update(dt) {
    // 粒子更新
    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.life += dt;
      if (p.life >= p.maxLife) {
        this.root.remove(p.mesh);
        p.mesh.material.dispose();
        this.particles.splice(i, 1);
        continue;
      }
      p.vy -= 9.8 * dt;
      p.mesh.position.x += p.vx * dt;
      p.mesh.position.y += p.vy * dt;
      p.mesh.position.z += p.vz * dt;
      p.mesh.rotation.x += p.rx * dt;
      p.mesh.rotation.y += p.ry * dt;
      const t = 1 - p.life / p.maxLife;
      p.mesh.scale.setScalar(Math.max(0.01, t));
    }

    // 光环更新
    for (let i = this.rings.length - 1; i >= 0; i--) {
      const r = this.rings[i];
      r.life += dt;
      if (r.life >= r.maxLife) {
        this.root.remove(r.mesh);
        r.mesh.geometry.dispose();
        r.mesh.material.dispose();
        this.rings.splice(i, 1);
        continue;
      }
      const p = r.life / r.maxLife;
      const s = r.startScale + (r.endScale - r.startScale) * (1 - Math.pow(1 - p, 2));
      r.mesh.scale.set(s, 1, s);
      r.mesh.material.opacity = Math.max(0, 1 - p);
    }

    // 3D 道具演出更新
    for (let i = this.propAnims.length - 1; i >= 0; i--) {
      const a = this.propAnims[i];
      a.life += dt;
      const p = Math.min(1, a.life / a.maxLife);
      if (a.type === 'mallet') {
        if (p < 0.45) {
          // 蓄力后仰 -> 猛砸向圆柱
          const k = p / 0.45;
          a.mallet.rotation.x = 0.7 - k * 1.9;
        } else {
          if (!a.impacted) {
            a.impacted = true;
            a.onImpact?.();
          }
          const k = (p - 0.45) / 0.55;
          a.mallet.rotation.x = -1.2 + k * 0.6;
          a.node.scale.setScalar(Math.max(0.01, 1 - k));
        }
      } else if (a.type === 'bomb') {
        if (p < 0.5) {
          const k = p / 0.5;
          a.node.position.y = a.targetY + 1.8 * (1 - k * k);
          a.node.scale.setScalar(1 + k * 0.35);
        } else {
          if (!a.impacted) {
            a.impacted = true;
            a.onImpact?.();
          }
          const k = (p - 0.5) / 0.5;
          a.node.scale.setScalar(Math.max(0.01, 1.35 * (1 - k)));
        }
      }

      if (a.life >= a.maxLife) {
        this.root.remove(a.node);
        this.propAnims.splice(i, 1);
      }
    }
  }
}
