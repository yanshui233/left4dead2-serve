# left4dead2-serve

阿里云按量付费 ECS 上的 **Left 4 Dead 2 专用服务器**，一条命令装好，不玩就释放实例 —— 不运行时 0 元。

- 运行方式：**Docker** 容器（镜像 `left4devops/l4d2`，国内走华为云 SWR 镜像源，实测 25 MB/s）
- 已内置：**关闭队友伤害**（全难度，靠 SourceMod `sm_cvar` 实现，不依赖 `sv_cheats`）、**切图 / 切难度**（社区插件 l4d2_map_vote + l4d_votedifficulty + l4d2_z_difficulty）、血条/伤害显示 VPK 挂载、`l4d2ctl` 管理命令
- 幂等：`deploy.sh` 可以反复跑，第二次起是重建容器 / 保留 addons 与 cfg

> 为什么不用 SteamCMD 直装？内地 ECS 访问 Steam CDN 实测被限速到 ~30 KB/s，下 12 GB 要 6 小时以上；所以改成拉 Docker 镜像，再换华为云 SWR 源（同为 docker.io 的官方镜像，只是镜像站加速）。

---

## 1. 成本模型（先看这段，决定你怎么反复搭）

按量付费 ECS **关机不等于免费**：

| 项目 | 关机 / 节省停机模式下 |
|---|---|
| vCPU / 内存 | 不计费 |
| 系统盘（云盘） | **继续计费** |
| 弹性公网 IP（EIP） | **继续计费**（未绑定实例也会收） |
| 快照 / 自定义镜像 | **继续计费**（按 GB·月） |

**只有「释放实例」才把系统盘一起删掉、真正停表。** 所以本项目的止损动作是：

```
不玩了 → l4d2ctl stop → 控制台释放实例 → 有 EIP 就一起释放
```

---

## 2. 反复搭建的两种方式

### 方式 A：每次重装 —— 零残留费用（推荐）

1. 控制台创建按量付费实例（Ubuntu 22.04/24.04，安全组放行 27015 **TCP+UDP**）
2. 跑 `client\up.ps1`（约 5~10 分钟，主要耗在拉 5 GB 镜像）
3. 进游戏 `connect <公网IP>:27015`
4. 玩完 `client\down.ps1` → 释放实例

### 方式 B：自定义镜像 —— 1 分钟起服，但要交存储费

装好一次后创建自定义镜像，之后用镜像创建实例，开机即有服（不用再拉镜像）。
镜像按 GB·月 计费，属于"不用也在花钱"。

| 频率 | 选 |
|---|---|
| 一周一两次、每次几小时 | A |
| 天天开、开黑频繁 | B |

---

## 3. 首次使用

### 3.1 实例要点

| 项 | 建议 |
|---|---|
| 镜像 | Ubuntu 22.04 / 24.04 LTS |
| 规格 | 2 核 4 GB 起（服务端解压后约 20 GB） |
| 系统盘 | ESSD 40 GB |
| 公网 | 分配公网 IPv4，按使用流量计费 |
| 安全组 | 入方向放行 `27015` **TCP 和 UDP**；SSH `22` 只放行自己 IP |

### 3.2 本地跑起来

```powershell
git clone https://github.com/yanshui233/left4dead2-serve.git
cd left4dead2-serve\client

Copy-Item .\config.example.ps1 .\config.ps1
notepad .\config.ps1        # 填 ServerIP，以及 KeyPath 或 Password

powershell -ExecutionPolicy Bypass -File .\up.ps1
```

- 默认把本机 `server\deploy.sh` 上传到 ECS 执行：国内 ECS 访问 `raw.githubusercontent.com` 会直接被 reset，所以不依赖 GitHub；`-Remote` 才走 GitHub raw
- 密码方式需要 `plink.exe` / `pscp.exe`：`winget install PuTTY.PuTTY`
- 密钥方式：创建实例时选同一密钥对，把 `.pem` 路径填进 `KeyPath`

### 3.3 进服务器

游戏内按 `~`：

```
connect <公网IP>:27015
```

---

## 4. 关闭队友伤害（已默认开启）

**L4D2 没有 `mp_friendlyfire` 这个 cvar**（`status` 里能看到名字，但它从未被注册，写进 cfg 只会得到 `Unknown command`）。真正的开关是 4 个被标记为 cheat 的变量：

```
survivor_friendly_fire_factor_easy    (默认 0)
survivor_friendly_fire_factor_normal  (默认 0.1)
survivor_friendly_fire_factor_hard    (默认 0.3)
survivor_friendly_fire_factor_expert  (默认 0.5)
```

用控制台改必须 `sv_cheats 1`，而**一旦把 `sv_cheats` 关回 0，这四个值会立刻被重置回默认**（实测确认）。所以本方案装了 **Metamod:Source 1.12 + SourceMod 1.12**，用 `sm_cvar` 直接写 cvar，绕过 cheat 保护，`sv_cheats` 始终保持 0：

```cfg
// /opt/l4d2/cfg/sourcemod/sourcemod.cfg
sm_cvar survivor_friendly_fire_factor_easy 0
sm_cvar survivor_friendly_fire_factor_normal 0
sm_cvar survivor_friendly_fire_factor_hard 0
sm_cvar survivor_friendly_fire_factor_expert 0
```

验证：

```bash
docker exec l4d2 cat /cfg/server.cfg | grep sv_cheats      # 应为 0
# rcon 查值（用部署时打印的密码）
```

> 踩坑记录：Metamod/SourceMod **1.11** 在这版 L4D2（9309）上会 `free(): invalid pointer` 崩溃重启，必须用 **1.12**。

---

## 5. 插件 / 懒人包

> 常见“懒人包”VPK 里一般只有 **显血**（伤害数字）。**切图**、**切难度**、**关友伤** 都得走 SourceMod——本仓库已经选好社区现成插件并内置（`server/plugins/`，部署时自动安装），不用自己造轮子。

| 需求 | 实现 | 玩家/管理员指令 |
|---|---|---|
| 显血（伤害数字） | `blood.vpk`（VScript） | 无，自动显示 |
| 关友伤 | SourceMod `sm_cvar survivor_friendly_fire_factor_* 0` | 无，默认全难度生效（第 4 节） |
| 切图（投票） | `l4d2_map_vote` | `!maps` / `!chmap` / `!votemap` / `!mapnext` |
| 切图（管理员直切） | SourceMod basecommands | `!map c2m1_highway` |
| 切难度（投票） | `l4d_votedifficulty` | `!vd`（管理员 `!vetovd` / `!votepassvd`） |
| 切难度（管理员菜单） | `l4d2_z_difficulty` | `!admin` → 其它功能 → 选择难度 |

- **显血 / 伤害数字（`blood.vpk`）**：纯 VScript 插件，只显示伤害数字，不含任何地图或难度逻辑。放到 `/opt/l4d2/addons/` 重启容器即可
  ```bash
  scp .\blood.vpk root@<IP>:/opt/l4d2/addons/
  l4d2ctl restart
  ```
- **VPK**（枪械、模型、HUD 贴图替换）：同样直接放到 `/opt/l4d2/addons/`，重启容器生效
- **SourceMod 插件**：放在 `/opt/l4d2/addons/sourcemod/plugins/`，重启容器
- **创意工坊 Mod（如隐藏 HUD）**：填 `config.ps1` 的 `WorkshopCollection`，`deploy.sh` 会写 `host_workshop_collection`，玩家连服自动订阅，**重进一次**生效
- **8 人同局**：原版 coop 硬上限 4 人，需要额外插件（SourceMod 基础上装 `l4d2_maxplayers` 之类），默认没有装

### 5.1 切图

进服务器后按 `Y` 打开聊天框，所有人可用：

```
!maps                 # 打开地图菜单（投票）
!chmap                # 同上，弹地图列表
!votemap c3m1_plankcountry   # 直接对指定图发起投票
!mapnext              # 投票选下一张图
```

管理员（权限位 `changemap`）可以直接切，不用等投票：

```
!map c2m1_highway     # 切到“黑色狂欢节”第一关
!map min_m1           # 切到三方图“极简主义”第一关
```

`!map` 来自 SourceMod 自带 basecommands。服主默认有权限（`ADMIN_STEAMID`，默认 SteamID64 76561199020185807；`deploy.sh` 会把它换算成 `STEAM_1:x:y` 写进 `addons/sourcemod/configs/admins_simple.ini`）。要给朋友权限，在同一个 ini 里加一行即可（SteamID 必须是 `STEAM_x:y:z` 或 `[U:1:accountid]`，直接写 SteamID64 会被当成**玩家名**解析）：

```
"STEAM_1:1:529960039" "99:z"     // 服主，全部权限
```

官方战役起始图（`cXm1_*`）和该图后续关卡（`cXm2_*` …）都能直接 `!map`；`!map c1m4_atrium` 会从第四关开始。`!maps` 菜单里同时包含官方图和已安装的三方图。

### 5.2 切难度

- **投票**：`!vd` 打开难度菜单（简单/普通/高级/专家），通过投票后全服生效，无黑屏
- **管理员菜单**：`!admin` → 其它功能 → 选择难度，点一下立即切换
- **命令行 / RCON**：`sm_cvar z_difficulty Hard`（可选 `Easy` / `Normal` / `Hard` / `Impossible`）
- 难度写入 `z_difficulty`，**下一回合**生效；`deploy.sh` 里的 `DIFFICULTY` 只管起服默认值

### 5.3 内置插件清单（`server/plugins/`）

| 文件 | 作用 |
|---|---|
| `plugins/l4d2_map_vote.smx` | 地图投票（`!maps` `!chmap` `!votemap` `!mapnext`） |
| `plugins/l4d_votedifficulty.smx` | 难度投票（`!vd`，Dragokas，无黑屏） |
| `plugins/l4d2_z_difficulty.smx` | 管理员菜单切难度 |
| `plugins/left4dhooks.smx` + `extensions/dhooks.ext.so` | 上面两个插件的运行依赖 |
| `plugins/l4d2_nativevote.smx`、`plugins/l4d2_source_keyvalues.smx` | 地图投票的依赖 |
| `gamedata/`、`data/`、`translations/`、`cfg/sourcemod/` | 对应配置、gamedata、中文翻译 |

来源：`apples1949/MyL4D2CoopPluginBlundle`（国内 L4D2 合作服插件整合包，已编译好的 `.smx`），配合 SourceMod 1.12 实测可加载。**升级 SourceMod 大版本后要重新取同版本编译的 smx。**

自定义战役：把战役 `.vpk`（例如 `minimalism.vpk`）放到 `/opt/l4d2/addons/` 再 `l4d2ctl restart`。地图名看 vpk 里 `missions/<战役名>.txt` 的 `Map` 字段，通常就是 `min_m1`～`min_m4` 这种。也可以让 `deploy.sh` 自动下载：

```bash
ADDON_URLS="https://example.com/minimalism.vpk" bash deploy.sh
```

---

## 6. 日常管理

服务器上已经装好 `l4d2ctl`：

```bash
l4d2ctl status      # 容器状态 + 27015 是否在听
l4d2ctl start       # 起服
l4d2ctl stop        # 停服
l4d2ctl restart
l4d2ctl logs 100    # 看日志
```

RCON 密码：`cat /opt/l4d2/.rcon_password`（部署时也会打印一次）

---

## 7. 排障

| 现象 | 处理 |
|---|---|
| 容器反复重启 | `docker logs --tail 100 l4d2`；若是 `free(): invalid pointer`，检查 Metamod 是否为 1.12 |
| 拉镜像卡 0 KB/s | 换 `IMAGE=` 环境变量指向其他镜像源；华为 SWR 源实测最快 |
| 客户端连不上 | ①安全组放行 27015 **TCP+UDP** ②`l4d2ctl status` 看 UDP 是否在听 ③控制台 `connect ip:port` |
| 服务器列表搜不到 | 公网服本来就难搜；`sv_allow_lobby_connect_only 0` 已开，直接 connect 最稳 |
| 队友还能互相打 | `docker logs l4d2 \| grep "Changed cvar"` 应能看到 4 条 `survivor_friendly_fire_factor_*` |
| `!maps` 没反应 | 该菜单需要**真人客户端**：RCON 里敲 `sm_maps` 不会打印任何东西，正常现象。进游戏按 `Y` 发 `!maps` 才有菜单 |
| 地图列表里没有三方图 | 三方图 `.vpk` 必须在 `/opt/l4d2/addons/` 且重启过；`l4d2_map_vote` 通过引擎 `GetAllMissions` 取列表，vpk 里的 `missions/*.txt` 缺失就不会出现 |
| `sm_missions_export` 报 `Invalid parameter number: 3` | `l4d2_source_keyvalues.smx` 与 SM 1.12 的 native 签名不一致，只影响这个调试导出命令，切图投票不受影响 |
| 磁盘满 | 系统盘至少 40 GB；镜像 + 解压后约 20 GB |

---

## 8. 目录结构

```
left4dead2-serve/
├─ server/
│  ├─ deploy.sh      # ECS 上一键部署（幂等）
│  ├─ uninstall.sh   # 彻底卸载
│  └─ plugins/       # 切图/切难度插件（随 up.ps1 一起上传，离线可装）
│     ├─ plugins/  extensions/  gamedata/  data/  translations/
│     └─ cfg/sourcemod/
├─ client/
│  ├─ up.ps1             # 本地一键部署到 ECS
│  ├─ down.ps1           # 停服 / -Purge 彻底卸载
│  ├─ config.example.ps1 # 配置模板
│  └─ config.ps1         # 你的私有配置（gitignore）
├─ .gitignore
└─ README.md
```

部署参数（环境变量覆盖）：

| 变量 | 默认 | 说明 |
|---|---|---|
| `SERVER_NAME` | L4D2 Server | 服务器名 |
| `SRCDS_PORT` | 27015 | 端口 |
| `MAXPLAYERS` | 8 | 最大玩家数（coop 实际仍 4） |
| `START_MAP` | c2m1_highway | 启动地图（黑色狂欢节，官方图，谁都有，进得去） |
| `DIFFICULTY` | Normal | Easy/Normal/Hard/Impossible |
| `SV_PASSWORD` | 空 | 进服密码 |
| `RCON_PASSWORD` | 随机 12 位 | RCON 密码（会存到 `.rcon_password`） |
| `WORKSHOP_COLLECTION` | 空 | 创意工坊收藏夹 ID |
| `ADMIN_STEAMID` | 76561199020185807 | 拥有 `!map` 等管理员权限的 SteamID64 |
| `ADDON_URLS` | 空 | 空格分隔的 vpk 下载地址，自动放进 `addons/`（三方图） |
| `IMAGE` | 华为 SWR 源 | 镜像地址 |
| `MM_VERSION` / `SM_VERSION` | 1.12.0-git1231 / 1.12.0-git7264 | 插件版本 |

---

## 9. 安全

- 仓库里**不含任何密码**：密码只在你本地 `client/config.ps1`（已 gitignore）
- 建议实例绑定**密钥对**，SSH 密码可整个关掉
- 安全组 SSH `22` 只放行自己的 IP
- 用过的 GitHub PAT 用完记得撤销重建
