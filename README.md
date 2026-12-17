# 《战地 1》连发爆炸马提尼 Mod（25 发弹匣 · 1.85s 丝滑换弹）

**Battlefield 1 — Repeating Explosive Martini-Henry Mod (25-Round Magazine, 1.85s Smooth Reload, Low Spread & Recoil, 100-Damage Explosive Rounds)**

完全独立的 **马提尼-亨利（Martini-Henry）连发爆炸版** Frosty 模组（涵盖步兵版与狙击版 UI 同步，自带爆炸弹头无需额外前置包）：取消每枪强制拉杆退壳，升级为 **25 发半自动连发**、**1000 m/s 高初速**、**1.85s 单周期丝滑满弹换弹**、大幅收缩腰射与开镜散布、降低 45% 后坐力并附带 **100 伤害高爆破片爆炸效果**。

---

## 核心特性 / Features

| 项目 | 原版马提尼-亨利 | 连发爆炸马提尼 Mod |
| --- | --- | --- |
| 射击模式 (`FireLogicType`) | 单发拉杆 (`fltSingleFireWithBoltAction`) | **半自动连发 (`fltSingleFire`，900 RPM 扳机上限)** |
| 弹匣 / 备弹 (`Mag x Count`) | `1 × 30` | **`25 × 9`**（HUD 显示 `25 / 200`，共 `225` 发，步兵/狙击版同步） |
| 换弹机制 (`ReloadInfo`) | 单发 `2.3s` | **单周期 `rtMagazine` `1.85s` 一次填满 25 发**（对齐原版 1.9s 合杆动画，无二次换弹抽搐） |
| 弹头初速 (`InitialSpeed.z`) | `440 m/s` | **`1000 m/s`**（低弹道下坠，指哪打哪） |
| 散布 (`GunSway Dispersion`) | 原版全 24 项 | **腰射缩至 `0.15x` / 开镜缩至 `0.08x`**（站/蹲/趴 × 静止/移动/跳跃/冲刺全覆盖） |
| 后坐力 (`GunSway Recoil`) | 原版 `10 / ±1`，回正 `3.0` | **降至 `0.55x`（`5.5 / ±0.55`），回正加速至 `5.0`** |
| 爆炸弹头 (`martinihenry577_450`) | 无爆炸 | **内嵌破片榴弹爆炸**：爆炸伤害 **`100`**、内圈 **`3 m`** / 外圈 **`5 m`**、零引信延迟（`TimeToArmExplosion = 0`） |

### 独立性与兼容性 / Compatibility
- **单包即用**：已将 `martinihenry577_450` 爆炸弹头打包在内（共 5 个 EBX 资源），**无需任何额外前置 Mod**。
- **全地图安全**：爆炸特效 `fx_grenade_frag_01` 位于全局公共武器包 `weaponsbundlecommon`，全地图通用无崩溃风险，且不修改任何 AI、兵种表或地图层。
- **可叠加使用**：与 [真·手炮 Mod (`BF1-True-Hand-Cannon`)](https://github.com/balacccpbule-ux/BF1-True-Hand-Cannon) 零资产重叠，可直接在 Frosty Mod Manager 中同时启用。若你同时装有其他会修改 `martinihenry577_450` 的整合武器包，请将本 Mod 放在加载顺序下方或关闭重复的马提尼 Mod。

---

## 安装方法 / Installation

1. 前往 [Releases](https://github.com/balacccpbule-ux/BF1-Repeating-Martini/releases) 下载 `BF1-Repeating-Martini-v1.0.0.fbmod`（或下载 `.zip` 解压得到 `连发爆炸马提尼.fbmod`）。
2. 打开 **Frosty Mod Manager 1.0.6.3+**（支持原版离线环境或 BF1BOT 离线人机版）。
3. 点击 **Add Mod(s)** 导入 `.fbmod` 文件并勾选 **Apply Mod**。
4. 点击 **Launch** 启动游戏，侦察兵装备 **马提尼-亨利（步兵 / 狙击）** 即可体验。

> 也可直接使用本仓库 `release/连发爆炸马提尼.fbmod`，核对校验值见 [SHA256SUMS.txt](SHA256SUMS.txt)。

---

## 可复现构建与校验 / Reproducible Build & Verification

本 Mod **100% 从原版《战地 1》数据直接构建**（无需任何第三方基础包），可使用脚本重新生成并逐字段校验：

```powershell
# 1. 从原版游戏数据构建 release\连发爆炸马提尼.fbmod
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build-RepeatingMartini.ps1 `
  -GamePath "C:\Program Files (x86)\Steam\steamapps\common\Battlefield 1" `
  -FrostyDir "C:\Path\To\FrostyModManager"

# 2. 逐字段回读校验 5 个打包 EBX 资产（可选附带 -GamePath 校验 FileGuid）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Verify-RepeatingMartini.ps1 `
  -FrostyDir "C:\Path\To\FrostyModManager" `
  -GamePath "C:\Program Files (x86)\Steam\steamapps\common\Battlefield 1"
```

---

## 相关模组 / Related Mods
- [BF1-True-Hand-Cannon](https://github.com/balacccpbule-ux/BF1-True-Hand-Cannon) — 真·手炮（Obrez 圣沙蒙 75mm 主炮）
- [BF1-Emperor-AI](https://github.com/balacccpbule-ux/BF1-Emperor-AI) — 战地 1 离线人机 AI 增强

## 免责声明 / Disclaimer
本模组仅供 **离线单机 / 本地人机（BF1BOT） / 私人学习娱乐** 使用，**严禁在 EA 官方在线多人服务器中使用**。本仓库不包含任何游戏本体二进制文件或 Frosty 商业资源，仅包含开源构建脚本与马提尼-亨利武器参数补丁。
