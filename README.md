# DSH Pet

给 [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) 配一只悬浮在桌面上的像素宠物。它不画在 Harness 窗口里，而是一个独立的 macOS 置顶小窗口，能盖在其他应用之上，实时显示会话任务、完成状态以及磁盘、内存和 CPU 占用。

![DSH Pet icon](packages/dsh-pet/icon.svg)

## 功能

- **任务面板**：宠物头顶常驻任务列表，每行是「状态标记 + 会话标题 + 状态（运行中带计时）」。
  - `●` 运行中、`!` 等你回答/批准、`✓` 已完成、`·` 待机。
  - 已完成的会话会保留在列表里，点击该行（或菜单里的「清除已完成」）才算浏览过。
- **动画**：运行中换成每只宠物的第二帧；任务完成时宠物连续弹跳两次并冒星星；磁盘、内存或 CPU 变紧张时也会跳一下提醒。
- **系统监控**：任务面板底部三行，依次显示 CPU、内存和磁盘：
  - 磁盘：启动盘的「已用百分比 / 剩余 / 总量」，每 30 秒刷新；剩余低于 20 GiB 变橙色「空间不足」，低于 8 GiB 变红色「空间严重不足」。
  - 内存：物理内存的「已用百分比 / 已用 / 总量」，每 10 秒刷新；已用 ≥ 80% 变橙色「内存偏高」，≥ 90% 变红色「内存紧张」。已用量按活动监视器「已使用内存」口径统计（匿名 + 有线 + 压缩页，不含交换区）。
  - CPU：全核平均的「使用率 / 核数」，每 5 秒刷新；使用率 ≥ 80% 变橙色「CPU 偏高」，≥ 90% 变红色「CPU 紧张」。
- **形象**：皮卡丘、妙蛙种子、小火龙、杰尼龟、胖丁、卡比兽六款手绘 20×20 像素形象。
  点击宠物打开原生菜单，选「宠物形象」切换。
- **可拖动**：按住宠物拖到任意位置，跨显示器也能放，位置会记住。
- **随时找回**：全局快捷键 `⌥⌘P` 显示/隐藏；菜单栏爪印图标也有「显示宠物」。

## 架构

```
DeepSeek Harness Host                        macOS
┌──────────────────────────┐                ┌─────────────────────────┐
│ @local/dsh-pet           │  每 500ms 写    │ DSH Pet.app             │
│  sessions / sessionTitle │ ─────────────▶ │ ~/.dsh/pet/status.json  │
│  sessionController.state │                │ 每 500ms 读取并渲染      │
└──────────────────────────┘                │ 置顶透明宠物窗口 + 面板   │
                                            └─────────────────────────┘
```

两边只通过一个本地 JSON 文件通信：没有端口、没有 token、没有额外网络接口。
Harness 退出时桥接会写入 `offline`；文件超过 6 秒没更新，宠物显示「DSH 未运行」。

## 目录

```
packages/
  dsh-pet/                 Harness 侧桥接插件（Host）
    bridge.js              读取会话状态并写 status.json
    cordis.patch.yml       插入插件行的 bundle patch
    package.json           插件清单
    locale/                插件管理里的标题与描述
    icon.svg               插件图标
    legacy/client.js       早期窗口内版本的源码，同时是像素素材的唯一来源
  dsh-pet-desktop/         桌面宠物（Swift / AppKit）
    Sources/main.swift     窗口、渲染、轮询、菜单、快捷键
    tools/gen_sprites.py   从 legacy/client.js 抽取精灵图到 JSON
    build.sh               编译并打包成 .app
    Info.plist             LSUIElement（无 Dock 图标）、版本信息
```

## 安装

### 1. Harness 桥接插件

在 Harness 里用插件管理器安装本目录（路径换成你克隆后的实际位置）：

```
plugin_manager install_bundle target=/path/to/dsh_my_pet/packages/dsh-pet
```

安装后 Harness 会开始写 `~/.dsh/pet/status.json`。插件是纯 Host 侧，没有 Web UI 注入。

### 2. 桌面宠物

需要 macOS 13+ 和 Xcode Command Line Tools（`xcode-select --install`）：

```bash
cd packages/dsh-pet-desktop
./build.sh
open "dist/DSH Pet.app"
```

把 `DSH Pet.app` 拖到 `/Applications` 后，可以在「系统设置 → 通用 → 登录项」里加入开机自启。
应用没有 Dock 图标，常驻菜单栏（爪印图标）。

## 使用

| 操作 | 效果 |
| --- | --- |
| 拖动宠物 | 移动悬浮窗口，跨屏、跨 Space；位置持久化 |
| 点击 / 右键宠物 | 菜单：宠物形象、清除已完成、回到右下角、隐藏、退出 |
| 点击任务面板里的「已完成」行 | 确认并收起该完成项 |
| `⌥⌘P` | 全局显示/隐藏宠物（不依赖菜单栏图标） |
| 菜单栏爪印 | 显示宠物、隐藏、清除已完成、回到右下角、退出 |

小提示：菜单栏图标很多时，爪印可能被刘海挤到看不见；`⌥⌘P` 是更可靠的入口。
宠物被隐藏后，退出并重新打开 App 也会恢复显示（隐藏状态不持久化）。

## 状态文件

`~/.dsh/pet/status.json`，每 500ms 更新一次：

```json
{
  "version": 1,
  "updatedAt": 1794215773767,
  "tasks": [
    {
      "id": "session-…",
      "title": "宝可梦宠物插件开发",
      "state": "running",
      "waiting": null,
      "since": 1794215765757,
      "finishedAt": null,
      "updatedAt": 1794212838818
    }
  ]
}
```

- `state`：`waiting` > `running` > `done` > `idle`。
- `waiting`：`question`、`approval`、`other` 或 `null`，来自 `sessionController.state().pendingInput`。
- `done` 在桥接侧保留 60 秒；桌面端会把完成项继续留在面板里，直到你点击确认。
- 子会话（subagent）不上报；没有活跃会话时保留一条 idle 任务，方便宠物显示「最近任务」。

## 自定义

- **形象与配色**：`packages/dsh-pet/legacy/client.js` 里的 `SPRITES` / `SPRITES_WORKING` / `PALETTES`，
  改完重新跑 `./build.sh`（`tools/gen_sprites.py` 会把素材抽成 `sprites.json`）。
- **磁盘阈值**：`packages/dsh-pet-desktop/Sources/main.swift` 的 `refreshDisk()` 里
  `freeGB < 8` / `freeGB < 20`。
- **内存阈值**：同文件的 `refreshMemory()` 里 `usedPercent >= 80` / `>= 90`。
- **CPU 阈值**：同文件的 `refreshCPU()` 里 `usagePercent >= 80` / `>= 90`。
- **刷新频率**：桥接的 `POLL_MS`（500ms）、桌面端的轮询间隔，以及磁盘 30s、内存 10s、CPU 5s 定时器。
- **素材自检**：`DSH Pet.app/Contents/MacOS/Pet --render /tmp/pet.png` 可离屏渲染一张宠物图；
  `--render-list /tmp/list.png` 渲染含三行系统监控的任务面板（`DSH_PET_RENDER_TONE=1` 或 `2` 可预览警告配色）。
  `--disk-probe`、`--memory-probe`、`--cpu-probe` 分别打印磁盘、内存、CPU 的原始采样值。

## 已知限制

- 仅支持 macOS（AppKit 原生窗口）；Linux/Windows 需要另写宿主。
- 应用使用 ad-hoc 签名，方便本地构建；没有公证，跨机器分发时可能需要在「隐私与安全性」里允许打开。
- 磁盘监控只覆盖启动盘，不扫描目录、不统计各目录占用；磁盘、内存和 CPU 都只显示当前实时值，不保存历史趋势。
- 桥接只上报当前进程里活跃的会话；Harness 重启后，已归档/未打开的会话不会出现在面板里。
- 窗口内的旧版 Web 宠物已下线，`legacy/client.js` 仅作为素材来源保留。

## 免责声明

像素形象为手工绘制的同人风格原创像素图，仅用于个人桌宠；与 Nintendo、Game Freak、
The Pokémon Company 无关，也未使用任何官方素材。

## License

MIT，见 [LICENSE](LICENSE)。
