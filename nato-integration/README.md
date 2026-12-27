# NATO / 加拿大 / 拉脱维亚战役整合扩展

**基于 Cpt-Ryo 的 `SteelWolverines-zh-CN` v1.0.5 的增量扩展**  
版本：`0.1.0` · 适用游戏：Steel Wolverines **0.8.6.2**  
作者：NATO 整合补丁（加拿大 2.0 / 拉脱维亚 2.0 汉化与战役修改）

> 这不是第二个完整汉化包，也不是 Cpt-Ryo v1.0.5 的替代品。它只包含我们新增的内容，**不替换他的 zh.po、字体和运行时本地化脚本**。  
> 必须**先安装 Cpt-Ryo v1.0.5**，再安装本扩展。两者叠加后是一个项目：他的译文是底稿，我们的内容是在其上的增量。

---

## 一、它加了什么

### 1. 官方战役的加拿大/拉脱维亚整合

- 44 个加拿大/拉脱维亚地面单位进入北约征用池和价格表。
- 新战役初始多带两个分队：
  - 加拿大 LAV 6 ICV + CAN Infantry Section
  - 拉脱维亚 ASCOD 2 Mednieks + LAT Mech Section
- 新增第四条换装线 **加拿大 Leopard 装甲连**（第二阶段选，PT-91 换 Leopard 2A8）。
- 44 条加拿大/拉脱维亚旗帜映射。
- 官方战役仍为 70% 中等难度（不包含 2 倍收入/声望等改动）。

### 2. “椴树线”三幕支线

新角色：埃莉斯·特伦布莱少校、亚尼斯·贝尔津什上尉、马克·勒费弗尔准尉、安东·韦特罗夫少校。  
三条可选行动改写为：

- **p1_raid**：枫叶提灯行动（Operation Maple Lantern）
- **p2_raid**：椴树火花行动（Operation Linden Spark）
- **p3_raid**：北门行动（Operation Northern Gate）

战役描述、三个阶段简报、`p1_start` 简报和三条可选行动的名称/代号/简报同步改写。  
**没有新增地图或战役节点**，只改写现有三条可选夜袭，保留原有任务机制和目标点。

### 3. 场外支援 15 项

- 加拿大 9 项：M142 HIMARS、LAV AMS 120mm、JLTV 81mm、JAS39 Gripen、IFPC Enduring Shield、Ookpik ISR、Stalker PBAS、Phoenix、Sabre。
- 拉脱维亚 6 项：M142 HIMARS、M109A5 155mm、M/41D 120mm、AH-64E、PBAS FPV、Warmate。

全部进入 `ARTILLERY_ORDER` + `BASE_SUPPORT`，并配置价格、维护费、最低阶段。120mm 迫击炮、ISR/FPV 从第一阶段；155mm/HIMARS/Gripen/IFPC/巡飞弹从第二阶段；AH-64E 从第三阶段。

### 4. 坦克/无人车分类修复

- `TANK_IDS` 加入 `leopard_2a6m_c2`、`leopard_2a8_can`。
- `UGV_IDS` 加入 Harrier 无人车。
- 旧存档里误进附加槽的加拿大 Leopard 会迁移到空坦克槽；15 项支援补进 `artillery_unlocked`。

### 5. 生成战役与模组汉化

- `generated_campaign.gdc`：此前验证过的动态难度压低版。
- 加拿大 2.0 完整 `locale\zh.po`（217 条）与中文标题。
- 拉脱维亚 2.0 完整 `locale\zh.po`（119 条）与中文标题。

### 6. 新增中文

- 只新增 **22 条**剧情/换装线中文（`payload/story_zh.po`），沿用 Cpt-Ryo v1.0.5 的术语和 U+200B 软换行习惯。
- 不改写他的 11,650 条既有词库；合并后的用户 `zh.po` 是 11,672 条 `msgid`。

---

## 二、安装

### 前提

1. 已安装正版 **Steel Wolverines 0.8.6.2**（PCK 原版 844,024,332 字节）。
2. 已安装 **Cpt-Ryo 汉化 v1.0.5**（安装后 PCK 845,944,988 字节，SHA-256 `98a15529891cec77afc73598ef14dc73cb2d797145857be44d9464f3c20e7056`；用户 `zh.po` 1,655,023 字节，SHA-256 `851455e9cdd077b897c620c3048711ce16a2756f4cdf788aadd591b6e918b61e`）。
3. 已安装 **Canada 2030+ v2.0**（工坊 `3864107161`）和 **Latvia 2030+ v2.0**（工坊 `3864130008`）。
4. 完全退出游戏。

> 如果你现在装的是我们之前的 `SteelWolverines_CN_Integration_Pack`（v1/v2），那不是 Cpt-Ryo v1.0.5 的基准状态；请先恢复到原版 PCK，安装 Cpt-Ryo v1.0.5，再装本扩展。不要直接叠在旧整合包上。

### 步骤

1. 先从群文件/Release 安装 Cpt-Ryo v1.0.5，并在游戏 `Options → Language` 确认简体中文可用。
2. 把本扩展压缩包完整解压到任意可写文件夹（保留目录结构）。
3. 双击 `install.cmd`。脚本默认自动寻找 Steam 游戏目录和模组目录；找不到时会提示。
4. 安装完成后启动游戏，继续当前存档或新开 MAIN。

安装器会：

- 校验当前 PCK 确实是 Cpt-Ryo v1.0.5、用户 `zh.po` 确实是 v1.0.5 的词库；
- 校验三个 PCK 原始条目、模组和负载哈希；
- 备份原条目、用户 `zh.po`、模组 `zh.po`/`mod.json`、当前存档到 `%APPDATA%\Godot\app_userdata\Steel Wolverines- Modern Armored Combat\locale\compat-backup\nato-integration\`；
- **原地替换** PCK 中的三个原条目（大小不变）：`campaign.json`、`campaign_manager.gdc`、`generated_campaign.gdc`；
- 追加 22 条中文到用户 `zh.po`；
- 写入加拿大/拉脱维亚模组汉化和中文标题；
- 自动迁移当前存档（Leopard 槽位、15 项支援解锁）。

如果路径不在默认 Steam 库，可手动运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -GameDir "游戏目录" -WorkshopDir "steamapps\workshop\content\5112150"
```

安装器**不修改** Cpt-Ryo v1.0.5 追加的 16 个运行时脚本，也不修改字体、EXE、设置。

---

## 三、卸载

先退出游戏，双击 `uninstall.cmd`。

- 恢复三个 PCK 条目到 Cpt-Ryo v1.0.5；
- 恢复用户 `zh.po` 到 v1.0.5 原词库；
- 恢复加拿大/拉脱维亚模组 `zh.po` 和 `mod.json` 标题；
- **不回滚存档进度**，也不撤销已发生的 Leopard/支援迁移（避免覆盖之后打的进度）。

卸载后 PCK 会恢复到 Cpt-Ryo v1.0.5 的 SHA-256，之后可以正常使用他的升级/卸载脚本。

> 安装本扩展后 PCK 哈希会变为 `31cc4bf469c3213266bd878b415c0e059ccab672a5d37f8e4049f2f8411e0f1a`，Cpt-Ryo 的 `patch_runtime.ps1` 不会识别这个状态。**升级或卸载他的基础包前，先用本扩展的 `uninstall.cmd` 回到 v1.0.5。**

---

## 四、验证记录

在独立测试目录中，以“原版 PCK + Cpt-Ryo v1.0.5 运行时补丁”重建了基准状态（PCK SHA-256 `98a155...`），然后运行本扩展安装器：

| 项目 | 结果 |
|---|---|
| 基准 PCK | 845,944,988 字节；`98a15529891cec77afc73598ef14dc73cb2d797145857be44d9464f3c20e7056` |
| 安装后 PCK | 845,944,988 字节（不增长）；`31cc4bf469c3213266bd878b415c0e059ccab672a5d37f8e4049f2f8411e0f1a` |
| 基准用户 `zh.po` | 1,655,023 字节；`851455...` |
| 安装后用户 `zh.po` | 1,668,600 字节；22 条新 key；总 `msgid` 11,672 |
| 剧情新增 | 22 条，全部可与 Cpt-Ryo 词库共存，无重复 key |
| 存档迁移测试 | 2 辆 Leopard 2A6M 从 `additional_slots` 移入 `platoon_tanks`；支援解锁从 4 项变为 19 项 |
| 卸载测试 | PCK 恢复 `98a155...`；`zh.po` 恢复 1,655,023 字节；模组标题/语言恢复 |
| 未覆盖 | 未逐条实机通读 22 条剧情；未完整推进战役；未测试所有存档分支 |

测试文件在 `verification/`。

---

## 五、文件

- `install.cmd` / `install.ps1`：安装当前扩展
- `uninstall.cmd` / `uninstall.ps1`：卸载并恢复 v1.0.5
- `migrate_save.ps1`：旧存档迁移
- `payload/campaign.json`：官方战役数据（58,911 字节）
- `payload/campaign_manager.gdc`：坦克/无人车分类 + 支援白名单（147,970 字节）
- `payload/generated_campaign.gdc`：生成战役动态难度（38,818 字节）
- `payload/story_zh.po`：22 条新增剧情中文（只有增量，不含基础 11,650 条）
- `payload/canada2_zh.po`、`payload/latvia_zh.po`：模组汉化
- `payload/manifest.json`：基准/补丁哈希、条目清单
- `MERGE_NOTES.md`：给 Cpt-Ryo/群主的合并说明
- `PR说明.md`：可直接作为 PR/合并申请文案
- `verification/`：哈希与测试记录

---

## 六、边界与许可

- 只包含补丁与汉化文本；**不包含**游戏本体、PCK、EXE、模组单位数据/贴图/音效、Cpt-Ryo 的完整 `zh.po` 或字体。
- 需要自备正版游戏和 Canada/Latvia 模组；模组作者为 `hub6actual`。模组目前可能已从 Steam 社区下架，能否订阅取决于作者/Steam。
- Cpt-Ryo 的译文、字体、运行时脚本版权归其原作者；本扩展不覆盖、不另行分发。
- 本扩展的剧情/翻译文本为非官方社区内容；新增角色与“椴树”电子战营为虚构，不对应现实人物或部队。
- 请勿商用；二次分发请保留本说明、Cpt-Ryo 项目出处和模组作者署名。
