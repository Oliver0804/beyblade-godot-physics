# Beyblade Godot Physics Sim

Godot 4.6 中的真實陀螺物理模擬：兩顆陀螺在競技場內以 15000 RPM 高速旋轉、碰撞、慢慢減速。

不是球體簡化，而是用**手動 inertia tensor + 動態重心 + 多 collider** 讓 Bullet 物理引擎自己解陀螺 Euler 方程，產生真實的陀螺儀效應、歲差、章動與碰撞動量交換。

## 操作

| 按鍵 | 動作 |
|---|---|
| **R** | 重置：兩顆陀螺出現在競技場中（不旋轉，可檢查姿態） |
| **S** | 開戰：抬高 10cm 後賦予 1570 rad/s 自旋，重力負責落下 |
| **1 / 2 / 3** | 切換 performance tip 款式 |
| **V** | 顯示空氣牆（半透明） |
| **D** | 線框模式（看 trimesh 碰撞幾何） |
| **滑鼠拖曳** | 軌道相機旋轉 |
| **滾輪** | 縮放（0.3m – 2.0m） |
| **Esc** | 離開 |

HUD 即時顯示：rpm / tilt° / |L|（角動量大小）/ 動態世界座標重心 (CoM)。

## 物理模型

每顆陀螺 `RigidBody3D` 配置：

| 物理量 | 設定 |
|---|---|
| 質量 m | 0.05 kg |
| 慣量 I | `Vector3(Ixz, Iy, Ixz)`，`Iy = 0.5·m·r²`、`Ixz = 0.25·m·r² + m·h²/12` — **Iy > Ixz 是陀螺穩定的必要條件** |
| 重心 CoM | `center_of_mass_mode = CUSTOM`，偏軸 ~50μm（真實製造公差），偏上 12mm（disk 比 tip 重） |
| Tip collider | 矮圓柱 r=5mm h=2mm，**面接觸**讓摩擦力矩消耗自轉動能 |
| Disk collider | 圓柱 r=22mm h=12mm，兩顆陀螺互撞面 |
| 自旋 | 真實 1570 rad/s（15000 RPM），不用視覺替身 |
| 角阻尼 | 0（完全交給接觸面摩擦） |
| 物理步進 | 240 Hz + 32 solver iterations |

不平衡偏軸 `com_offset.x/z` 在高速旋轉下產生離心力 `F = m·ω²·r`，把 tip 接觸點推來推去 → 陀螺在碗中劃圈走動，跟真實陀螺一樣。

競技場 `StaticBody3D` 用 trimesh collision（碗形凹面），下方加一層 `SafetyFloor` BoxShape 兜底防 trimesh 縫隙穿透，碗外加八面 `AirWalls` 八角圍欄防陀螺彈飛。

## 安裝

需要 Godot 4.6+ 與 Blender 4.x（重新轉檔用）。

1. 從 Thingiverse 下載 STL 原檔：
   - [Beyblade Stadium](https://www.thingiverse.com/thing:4257097) by Caneruyank
   - [Beyblade Metal Fight Parts](https://www.thingiverse.com/thing:6518724) by ericgallant24
   - [Beyblade Performance Tip](https://www.thingiverse.com/thing:254631) by kseluga
2. （選用）用 `tools/convert_stl.py` 透過 Blender CLI 重新轉成 glb：
   ```bash
   blender --background --python tools/convert_stl.py -- input.stl output.glb 0.05
   ```
   倉庫中 `BeybladeSim/models/` 已附預轉好的 glb，可直接打開專案。
3. 用 Godot 打開 `BeybladeSim/project.godot`，按 F5 執行。

## 檔案結構

```
BeybladeSim/
├── project.godot
├── main.tscn               # 主場景 (相機/光/HUD/環境)
├── models/
│   ├── stadium.glb         # 競技場 (60×56×11.5 cm)
│   ├── beyblade.glb        # Boost_Disk_145 (舊版)
│   └── beyblade_tip_{1,2,3}.glb  # 三款 performance tip
└── scripts/
    ├── main.gd             # 場景控制 / 按鍵 / HUD
    ├── beyblade.gd         # 陀螺剛體物理
    └── orbit_camera.gd     # 軌道相機
tools/
└── convert_stl.py          # Blender 轉檔腳本
```

## 授權

- 程式碼：MIT
- 3D 模型：歸原 Thingiverse 作者，請依個別 LICENSE 使用
