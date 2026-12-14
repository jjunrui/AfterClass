# 实验学校 · AfterClass

校园探索和本机多人游戏，使用 Godot 4.7.2 Forward+。

- 本机试玩请打开 `build/AfterClass.exe`，同目录的 `AfterClass.pck` 是游戏数据。
- 开发请打开 [project/project.godot](project/project.godot)，按 **F5** 运行。
- [游戏操作与联机说明](project/README.md)

## 工程结构

| 路径 | 用途 |
| --- | --- |
| `project/game/core` | 主场景和模块装配 |
| `project/game/world`、`campus`、`city` | 地形与区域、校内建筑、周边街区和海湾 |
| `project/game/player`、`interaction`、`bikes` | 玩家、门灯电梯、单车 |
| `project/game/weather` | 天空、天气、光照与表面着色 |
| `project/game/network`、`modes` | 本机房间、同步与对局规则 |
| `project/game/ui` | 地图、设置、菜单和 HUD |
| `project/assets`、`licenses` | 模型、材质、音频、地图数据和许可 |
| `project/tools`、`tests` | 离线生成器和自动化检查 |
| `build` | 最新 Windows 本地试玩包，Git 忽略此目录 |

## 开发与验证

在仓库根目录执行以下命令。普通运行无需重新生成场景。

```powershell
# 改动地图生成器后重建场景、材质和声音
python -B project/tools/build_campus.py

# 检查对局、NPC、飞椅运行范围、街区入口和九条步行路线
./project/tools/verify.ps1

# 在 Windows 本机启动一个房主和两个客户端，验证金身与解救同步
./project/tools/verify_room.ps1

# 用显卡渲染固定机位，截图写入 project/.godot/view_*.jpg
godot --path project --resolution 1280x720 --script res://tests/visual_check.gd

# 在有焦点的游戏窗口里模拟手柄按键，验证交互和菜单
godot --path project --script res://tests/visual_check.gd -- --pad

# 关闭帧率上限，分别采样五个机位的 90 帧耗时
godot --path project --resolution 1280x720 --script res://tests/visual_check.gd -- --benchmark
```

检查脚本优先使用本机 `.local/godot` 下的编辑器，也可用 `-Godot` 指定可执行文件。地图坐标由 `tools/site_layout.py` 管理。修改校内生成场景时请同步修改生成器，重建会覆盖生成的场景文件。街区在 `game/city/tidal_bay.gd` 中运行时生成。

安装匹配的导出模板后，使用 **Windows x64** 预设导出到 `build/AfterClass.exe`。将 `project/licenses/` 下的许可和 `project/README.md` 一并放入发行目录。
