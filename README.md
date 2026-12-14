# 方寸造物（Fangcun Studio）

HarmonyOS（ArkTS + ArkUI）课程期末大作业，**主题二：空间造物局——交互式空间布置与方案编辑**。

- 作品名称：方寸造物
- 选题：主题二「空间造物局」
- 完成方式：独立完成
- 作者：袁兴（20230313225）
- GitHub 账号：`suweiaishayu`
- GitHub 仓库：<https://github.com/suweiaishayu/FangcunStudio>

## 一、作品简介

「方寸造物」是一款面向学生和社团负责人的二维空间布置工具。用户选择宿舍、展位或活动角的底图，在 Canvas 上添加家具和展陈物件，通过单指拖动、双指缩放和工具栏按钮调整布局；编辑器实时检查边界与明显重叠，并提供撤销、重做和删除操作。完成后的布局可以命名保存为方案，在方案库中查看缩略预览、重新打开并继续修改；未保存的编辑会自动写入草稿，强制结束进程后重新启动仍可恢复。

### 主要功能

- **3 种空间底图**：学生宿舍（4.2 × 5.4 m）、社团展位（5.0 × 4.0 m）、小型活动角（7.0 × 5.0 m），绘制墙体和入口。
- **8 类物件**：单人床、书桌、椅子、衣柜、书架、绿植、展架、沙发，各有真实尺寸和顶视图绘制方式。
- **Canvas 编辑**：点按选中、单指拖动、双指缩放；工具栏提供缩小、放大、删除操作。
- **边界约束**：物件中心和缩放上限受底图尺寸限制；拖到边界或缩放受限时墙线高亮并提示。
- **冲突检查**：检测轴对齐包围盒的明显重叠（两个方向重叠均大于 0.02 m）；重叠物件描红、叠加红色区域，点击“检查”列出物件对和重叠面积。
- **撤销/重做**：添加、删除、拖动、缩放均记录历史快照，最多 50 步；新编辑清空重做栈。
- **方案库**：RDB 保存命名方案，列表显示缩略预览、底图、物件数和最近修改时间；支持打开和删除。
- **草稿恢复**：Preferences 保存当前底图、名称、物件和未保存标记；强杀进程重启后可以从首页“继续编辑”。
- **预置数据**：首次启动写入 3 份命名方案，分别使用三张底图。

## 二、开发与运行环境

| 项目 | 版本 |
| --- | --- |
| DevEco Studio | 5.0.13.230 |
| HarmonyOS SDK | API 17（5.0.5.165） |
| 开发语言 | ArkTS / ArkUI（Stage 模型） |
| 测试框架 | @ohos/hypium 1.0.18 |
| 运行设备 | 本地 Phone 模拟器，HarmonyOS 5.0.5，1260 × 2720 |

## 三、项目结构

```text
FangcunStudio
├── AppScope
├── entry/src/main/ets
│   ├── common/Theme.ets               视觉规范
│   ├── model/DesignTypes.ets          底图、物件、方案、草稿、几何结果
│   ├── model/DesignData.ets           3 张底图、8 类物件、预置方案
│   ├── service/LayoutEngine.ets       包围盒、重叠、边界夹紧、缩放上限、命中、空闲位置
│   ├── service/ItemHistory.ets        撤销/重做快照栈
│   ├── service/DesignCodec.ets        草稿/物件 JSON 编解码与校验
│   ├── service/SchemeRepository.ets   RDB 方案库
│   ├── service/DesignPreferences.ets  Preferences 草稿与预置标记
│   ├── service/DesignStore.ets        编辑状态、历史、手势快照、保存编排
│   ├── components/SchemePreview.ets   方案缩略预览与底图缩略图
│   ├── components/UiKit.ets           标签与空状态
│   └── pages/                         Index / NewSchemePage / EditorPage
├── entry/src/ohosTest/ets/test        24 条 hypium 单元测试
├── docs/软件需求说明书.md
├── docs/软件需求说明书.docx
├── docs/测试运行记录.txt
├── docs/演示录屏.mp4
└── docs/screenshots/                  运行截图
```

## 四、运行方法

### 在 DevEco Studio 中运行

1. 用 DevEco Studio 打开仓库根目录，等待 Sync 和 `ohpm install` 完成。
2. 在 `File > Project Structure > Signing Configs` 中启用自动签名（或在本地模拟器上运行）。
3. 选择 Phone 模拟器或真机，运行 `entry` 模块。
4. 首次启动会看到 3 份预置方案；点击“新建方案”开始，或打开已有方案继续编辑。

### 命令行构建与安装（本次验证使用）

```powershell
# 在本仓库根目录，先确保 DevEco Studio 的 SDK/Node 环境变量已设置
ohpm install
hvigorw --mode module -p product=default -p module=entry@default assembleHap
hdc install entry/build/default/outputs/default/entry-default-unsigned.hap
hdc shell aa start -a EntryAbility -b com.example.fangcunstudio
```

### 自动化测试

```powershell
hvigorw --mode module -p product=default -p module=entry@ohosTest assembleHap
hdc install entry/build/default/outputs/default/entry-default-unsigned.hap
hdc install entry/build/default/outputs/ohosTest/entry-ohosTest-unsigned.hap
hdc shell aa test -b com.example.fangcunstudio -m entry_test -s unittest OpenHarmonyTestRunner -s timeout 20000
```

24 条用例全部通过，原始输出见 [docs/测试运行记录.txt](docs/测试运行记录.txt)。

## 五、操作说明

- **新建**：首页 → 新建方案 → 输入方案名、选择底图 → 开始布置。
- **添加**：在物件库点按物件，自动寻找一个不越界、不重叠的位置；无空闲位置时放在中央并提示检查。
- **选择/移动**：点按画布物件选中；按住物件单指拖动；点空白取消选择。
- **缩放**：选中物件后用双指缩放手势，或使用“缩小/放大”按钮；缩放受底图边界限制。
- **撤销/重做/删除**：底部工具栏；删除对象会被选中并在历史中可撤销。
- **冲突检查**：画布会实时描红重叠物件并叠加半透明重叠区域，顶部“重叠 N”标签和“检查”按钮提供详细列表。
- **保存**：右上角“保存”写入方案库并更新缩略预览；名称不能为空且不超过 20 个字符。
- **草稿恢复**：编辑时每次改动都会写入 Preferences；返回首页或强杀进程后，首页会出现“继续编辑”入口。保存后草稿清空。

## 六、运行截图

| 首页方案库 | 新建方案 |
| --- | --- |
| ![首页方案库](docs/screenshots/01-方案库-初始.jpeg) | ![新建方案](docs/screenshots/02-新建方案.jpeg) |

| Canvas 编辑与布局 | 冲突检查 |
| --- | --- |
| ![编辑布局](docs/screenshots/03-编辑器-布局.jpeg) | ![冲突检查](docs/screenshots/04-冲突检查.jpeg) |

| 边界反馈 | 保存后的方案库 |
| --- | --- |
| ![边界反馈](docs/screenshots/05-边界反馈.jpeg) | ![新增方案](docs/screenshots/06-方案库-新增方案.jpeg) |

| 强杀重启后恢复已保存方案 | 恢复未保存草稿 |
| --- | --- |
| ![重启恢复](docs/screenshots/07-重启后恢复方案.jpeg) | ![草稿恢复](docs/screenshots/08-重启恢复草稿.jpeg) |

继续编辑恢复后的草稿：

![恢复编辑](docs/screenshots/09-恢复编辑.jpeg)

## 七、运行录屏

完整操作录屏（约 50 秒）：新建社团展位方案 → 添加书桌、椅子、书架、展架 → 拖动与调整布局 → 制造重叠并打开“布局检查” → 撤销重叠 → 保存 → 返回方案库 → 打开方案添加衣柜但不保存 → 强杀进程重启 → 首页出现“继续编辑” → 恢复编辑器。

[下载/查看演示录屏](docs/演示录屏.mp4)

## 八、实现要点

### 1. 纯规则、可单测

`LayoutEngine` 不依赖 UI 或持久化；包围盒使用物件中心与 `width * scale`、`height * scale` 计算，重叠判定要求两个方向重叠都超过 0.02 m。拖动夹紧、缩放上限、命中测试和空闲位置搜索都用同一套几何坐标，因此单元测试可以直接构造底图和物件验证。

### 2. Canvas 与手势

编辑器使用 `Canvas` + `CanvasRenderingContext2D` 绘制底图、网格、尺寸标注、入口、物件、选中态、重叠高亮和边界高亮。单指拖动通过 `PanGesture` 获取累加偏移并换算成米；双指缩放通过 `PinchGesture` 的 `scale` 与手势开始时物件缩放相乘；工具栏同时提供稳定的缩小/放大按钮。选中物件时使用 Canvas 手柄的短脉动动画和“布局检查”弹层的淡入过渡作为交互反馈。

### 3. 状态与持久化

- `DesignStore` 保存当前草稿、选中状态、撤销栈、手势基准快照和临时反馈；
- 编辑器通过 `@State rev` + 辅助方法让工具栏、属性栏和冲突标签跟随操作刷新；
- 方案库使用 `relationalStore`（表 `schemes`），按 `updated_at` 倒序读取；
- 草稿使用 `Preferences` 的 `draft_v1` 键，最多 30 个物件；JSON 损坏、版本不符、底图不存在或物件越界时清理草稿；
- 首次启动用 `seeded_v1` 标记保证预置方案只写入一次。

### 4. 撤销/重做

`ItemHistory` 保存对象列表快照。按钮缩放、添加、删除会立即调用 `record`；拖动/双指缩放期间只在手势结束时提交一次快照，避免每个移动事件都污染历史。撤销/重做会刷新草稿并清空不存在的选中项。

## 九、已知限制

- 物件保持轴对齐，不提供旋转和 3D 视角。
- 双指手势依赖模拟器/真机的多指触控；如果设备不支持或单手操作，可使用“缩小/放大”按钮完成缩放。
- 方案库按更新时间最多读取 50 份；本次验收创建 4 份方案。
- 撤销历史是内存态，重启应用后不保留；草稿和已保存方案仍保留。
- 没有云同步、多人协作、图片导入、AI 生成布局或真实尺寸测量。

## 十、文档

- [软件需求说明书（Markdown）](docs/软件需求说明书.md)
- [软件需求说明书（Word 版）](docs/软件需求说明书.docx)
- [测试运行记录](docs/测试运行记录.txt)
- [运行录屏](docs/演示录屏.mp4)
