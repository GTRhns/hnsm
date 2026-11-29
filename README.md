# HNSM

自研的 CS 1.6 躲猫猫比赛插件，当前是 **Beta**。

仓库主人：Linna。这一套是自己写的，玩法照着击剑的躲猫猫比赛复刻。击剑的更新日志、公告和站外规则没有搬进这个仓库。源码里原来写着的作者名保持原样，没有改掉，也没有再挂上别人的名字。

这不是华雪正式版 `GTR-Huaxue-HNS` 的 1.0。华雪那套是现在主服在用的 OpenHNS 比赛包。HNSM 是另一套，给自研比赛服用，两边不要同时加载。

## 现在是什么版本

| 部分 | 版本 | 说明 |
| --- | --- | --- |
| 整套 HNSM | 1.0.0 Beta | `scripting/include/hnsm.inc` 里的 `HNSM_VERSION` |
| 比赛核心 `hnsm_match` | 2.0 | 插件名 HNS Match，作者 Linna |
| 预加速显示 `hnsm_prefog` | 1.0 | 可以单独开 |
| 统计、聊天、地图、观察者 | 跟随 1.0.0 | 必须先加载核心 |

Beta 的意思是：开赛、暂停、训练、换边、统计、观察者投票这些能用，但没有当成正式发行版。没有赞助局、娱乐局、个人局、战队赛。那些在华雪主服那套里，不在这里。

源码日期：

- `hnsm_match.sma`：2026-11-20
- `hnsm_stats.sma`：2026-11-16
- 其余四个：2026-11-12

## 这套是怎样做的

1. 先看击剑那种躲猫猫比赛怎么打：匪徒躲，警察找，回合制，刀局选边，暂停，换边，训练热身。
2. 不直接改华雪的 `HnsMatchSystem`。自己做了一个库，名字叫 `hnsm`。核心插件注册这个库，另外五个插件依赖它。
3. 比赛状态写在 `hnsm.inc` 里：空闲、组队、刀局、选边、选图、等人、正式、暂停、结束。
4. 计分是回合制。警察抓光匪徒，警察赢，下一回合换边。匪徒撑到时间，匪徒赢，边不变。
5. 后来从核心里拆出统计、聊天、地图、观察者、预加速。拆开是为了能单独关某一块。`hns-study/HNS_Match_System` 那套更碎的拆分不是这个仓库，不要和这里的六个文件混用。
6. 编译用 AMX Mod X 1.9 或 1.10，服务器要 ReHLDS、ReGameDLL、ReAPI。统计如果开 `hnsm_sql 1`，还要 sqlx 和 MySQL。

## 六个插件

按这个顺序写进 `plugins.ini`。核心必须第一个。

```
hnsm_match.amxx
hnsm_stats.amxx
hnsm_social.amxx
hnsm_tools.amxx
hnsm_staff.amxx
hnsm_prefog.amxx
```

不要和旧的 `hns.sma`、华雪的 `HnsMatchSystem.amxx` 一起开。

### hnsm_match.sma

比赛本体。管理员菜单 `/ad`。训练 `/training`。暂停 `/pause`。换边、重开 `/rr`。训练里有存点 `/cp`、回点 `/gc`、钩子、`/nc`。玩家用 `/ct` `/tt` `/spec` 换队。

它负责回合、比分、热身、刀局、正式开打。停止比赛应回到训练，不拿停止去判胜负。地图上的门和可破坏物不要删。曾经为了躲猫猫删过 `func_door`，后来改掉了；那个删门前的备份没有放进这个仓库。

### hnsm_stats.sma

每场统计：击杀、死亡、刀伤、当匪回合、存活时间。比赛结束在聊天和控制台出表，并写到 `addons/amxmodx/data/hnsm/`。

- `/stats` 本场
- `/rank` 累计
- `/top` 前十
- `/last` 最近三场
- `hnsm_sql 1` 时可以用 `/pts`、`/toppts`
- `hnsm_demo 1` 时比赛中录客户端 demo

### hnsm_social.sma

比赛进行时的聊天和语音。

- 观察者只跟观察者和裁判说话，避免泄点
- 死人在回合里只跟死人、观察者说话
- 队伍聊天只给本队
- `hnsm_voice_team 1` 时场上玩家只听到自己队
- `hnsm_chat_flood` 限制刷屏，默认 0.7 秒

### hnsm_tools.sma

地图列表和单图规则。

- `configs/hnsm/maps.ini` 一行一张图
- `configs/hnsm/maps/地图名.cfg` 在刀局、等待或正式阶段执行，用来写这一张图的回合时间、手雷数量
- `/maps` 所有人能看列表。没有比赛时，观察者可以从菜单换图

### hnsm_staff.sma

观察者和禁赛。

- `/watcher` 投票给某人临时观察者权限，人离开就没了。通过比例看 `hnsm_vote_ratio`，默认 0.6
- `/rmwatcher` 完整观察者收回临时权限
- `/mixban` 禁止参加比赛：30 分钟、2 小时、1 天或永久
- `/unmixban` 解开在线玩家的禁赛
- 完整观察者标志默认是 `d`，cvar 名 `hnsm_fullwatcher_flag`

### hnsm_prefog.sma

预加速和落地帧数。不依赖另外五个，别的服也能单独装。需要 ReHLDS、ReGameDLL、ReAPI、AMXX 1.9。

每次起跳显示评级：Perfect、Good、Bad、Very Bad，以及落地帧数、落地速度、起跳速度。超过 `hnsm_pf_over`（默认 300）会提示 OVER。观战看到的是被看的人。设置按 SteamID 存在 `data/hnsm/prefog.txt`。

命令：`/pf`、`/pre`、`/prefog`、`/showpre`、`/showspeed`。

## 编译

在 AMXX 的 `scripting` 目录：

```
amxxpc hnsm_match.sma -iinclude -ohnsm_match.amxx
amxxpc hnsm_stats.sma -iinclude -ohnsm_stats.amxx
amxxpc hnsm_social.sma -iinclude -ohnsm_social.amxx
amxxpc hnsm_tools.sma -iinclude -ohnsm_tools.amxx
amxxpc hnsm_staff.sma -iinclude -ohnsm_staff.amxx
amxxpc hnsm_prefog.sma -iinclude -ohnsm_prefog.amxx
```

`scripting/include/hnsm.inc` 要放在编译器的 include 目录里。核心要定义 `HNSM_CORE_PLUGIN`，源码里已经写了。

## 配置

- `configs/plugins-hnsm.ini` 加载顺序
- `configs/hns.cfg` 比赛参数
- `configs/hnsm/maps.ini` 地图列表
- `configs/hnsm/tweaks.cfg` 杂项
- `configs/hnsm/prefog.cfg` 预加速颜色和阈值
- `configs/hnsm/maps/_example.cfg` 单图规则例子

## 还没做完的

- 赞助局、娱乐局、个人局、战队赛不在这套里
- 统计的 MySQL 默认关闭
- 这是 Beta，没有打成和华雪 1.0 一样的正式包
- 不能拿这套去拦外挂。版本哈希和 10210 在华雪主服的 `HnsClientBuild` 里，不在 HNSM
