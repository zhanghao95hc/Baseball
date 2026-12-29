# 青汐高中 · P2 独立裁判与判例复核

2026-12-29 · [GDD C1 至 C6](../../GDD.md#c1) · [H3 规则用例](../../GDD.md#h3) · [开发对齐记录](../../gdd_alignment.md)

双击 [查看判例.cmd](../../查看判例.cmd)，或在训练准备和结果页按 **F2**。界面默认打开 R06。点击左侧判例、右侧事件或下方播放按钮。键盘上下选判例，左右逐步，空格播放或暂停，Tab 切换分支，Esc 关闭。手柄用十字键、A、X 和 B。复核只读已生成的逐步判定，关闭后保留原训练状态。

![R06 双杀后撤销本球待计分](double_play.jpg)

## 建议先看这三球

1. **R06 双杀与得分**　点击 3.40 秒的[待计分](pending.jpg)。速水已经踩到本垒。守方随后在一垒使击跑员出局，第三出局取消本球全部待计分。总分始终没有先加再减。
2. **R07 本垒竞速**　对比先到家、先触杀、同刻三种顺序。这次击跑员已上垒，第三出局为普通触杀。只保留严格早于触杀的合法得分。
3. **R12 再见分数**　两出局满垒，2 比 2。四坏保送后主队以 3 比 2 获胜。[再见满贯](R12-1.jpg)则四人依次得分，终场客队 2 比主队 6。

## 实测

Godot 4.7.1 stable a13da4feb，Windows，RTX 4070 SUPER，Vulkan Forward+，图形窗口 1920 × 1080。

| 范围 | 结果 |
| --- | --- |
| [R01 至 R15 和扩展用例](verification.json) | 22 个场景，461 项检查，零失败。每例检查投球次数、唯一占垒、出局数、打序、打席和逐局得分。另测同一模拟步内相差 1 微秒、合法接杀、首次触球回垒、守备选择、两类牺牲、跨局、重复提交、停滞和重试 |
| [三局连续模拟](series.json) | 固定种子 621000 至 621999。1,000 场、72,511 次出手和 26,701 个完成打席，全部合法终场。另注入 6,139 次重复提交。318 场省略下半局、95 场再见、180 场平局。每场原始行依次为种子、客分、主分、用球、客队 PA、主队 PA |
| [图形与操作](viewer.json) | 71 项检查通过，含 22 个分支和截图写入。视口注入键鼠操作，抽查了接杀、满贯、平分与[延长局二垒跑者](R13-1.jpg)，并从训练进入后返回继续投球 |
| [T01 训练与比赛联测](pitch-integration.json) | 实机分别限制在 30、60、120 FPS，同一时刻出棒，三次落点、训练命中、比赛安打和得分一致。每次记 1 支安打，客队得 1 分。来球、击球和首次落地来自 P1，收球及触垒事件由脚本提供 |

三局模拟使用可复现的事件组合，只验证规则推进与记账。它不测 AI 胜率、真实跑垒用时、实体手柄手感或十分钟图形性能。P3 接入真实跑垒和守备，P4 再交付完整三局对战。训练保留独立统计，界内落地不会直接获赠安打。

## 给裁判输入一球

[比赛状态](../../rules/match_state.gd)、[裁判](../../rules/umpire.gd)、[逐球判定](../../rules/play.gd)、[记分簿](../../rules/scorebook.gd)均可无界面运行。默认先攻白岬工业、后攻青汐高中，使用 E2 的姓名、棒序和守位作为规则样本。球员编号按两队分为 1 至 9 和 11 至 19，0 表示空垒。比赛调用方可在开始前替换名单。输入使用米与秒。

~~~gdscript
const MatchState = preload("res://rules/match_state.gd")
const Umpire = preload("res://rules/umpire.gd")
const Event = preload("res://rules/events.gd")

func example() -> Dictionary:
    var state := MatchState.new("demo-01", 3, false)
    var ump := Umpire.new(state)
    var ticket := ump.ticket("take", {"kind": 0, "speed": 140.0 / 3.6, "cost": 2.0})
    ump.submit(ticket, [])  # 出手，只扣一次投球资源
    var crossing := Event.at(.44, "plate", 0, 0, Vector3(.2525, .8, -.4318))
    return ump.submit(ticket, [crossing])  # 擦边好球
~~~

- 每球发一张 ticket，可一次提交或分批追加观察。时间从离手开始，按 120 Hz 拆为步号和步内时刻。同刻的触垒排在封杀、触杀前。只在完成这一时刻的物理观察后发送检查事件。
- 返回 `live` 时可查看待计分、出局、垒况与原因，继续提交同一球。返回 `committed` 时已有投前与投后快照，下一球使用新 ticket。重复提交返回原回执，`invalid` 不修改状态。
- 失去进展 5 秒时返回 `retry`，回滚投球资源，保留诊断快照与随机流。调用方使用返回的同一张 ticket 恢复输入和随机序列。当前诊断保存在本场内存。暂停期间不推进模拟时间。
- `ump.record(id)` 用于调试，保留命令、种子、排序事件和结果。玩家查阅 `ump.book.history()` 只读已提交的投球，不含计划点与随机流。可按打席和投手筛选，`turning_point()` 提供转折球及练习方向。

### P3 接口

[投打事件适配](../../simulation/pitch_events.gd)负责从实际轨迹生成事件。[输入示例](../../rules/examples.gd)和[排序器](../../rules/events.gd)可直接复用。每条事件由 `at(秒, 类型, 主体编号, 对象编号, 坐标, 附加数据)` 产生。

| 事件 | 生产方应提供的信息 |
| --- | --- |
| swing、focus | 离手后才知道操作时，主体为当前打者。挥棒数据 action 为 normal、power 或 bunt。已知操作也能直接放入 ticket |
| plate、contact | 未触球使用前沿球心及 bounced。触球使用击球位置、仰角 angle、平飞标识 line_drive 和内野手提前量 infielder_margin |
| ground、pass、bag、stop、wall、pole | 落地、滚过垒线、碰垒包、停止、撞墙或越墙、碰标杆时的真实球心。垒前落地只记录事实 |
| deflect、control、throw | 主体为守方球员。分开记录第一次碰球和接牢。传球对象为目标垒，若改抓前位跑者，传入从离手计时的假设一垒完成时刻 first_eta 以判守备选择 |
| leave、arrive、step、tag | 离垒和到垒主体为跑者，踩垒和触杀主体为持球人。到垒或踩垒对象为 1 至 4，4 为本垒。触杀对象为跑者编号 |
| motion、check | 持续位移或合法动作通知，定时检查是否收球。存在待执行动作时带 pending。持球且无人有争议并稳定 0.6 秒才收球 |

## 复测

工程根目录运行 `.\tests\run_p2.ps1`。脚本依次检查引擎导入、规则、连续模拟、P0 几何、P1 投打和判例界面。窗口测试时请避免额外输入。原始日志和本地截图在 `.p2-captures` 与 `.p1-captures`。单跑规则可用以下命令。

~~~powershell
$engine = 'E:\Godot_v471\Godot_v4.7.1-stable_win64_console.exe'
& $engine --headless --path . --script res://tests/p2_rules.gd -- --record
& $engine --headless --path . --script res://tests/p2_series.gd -- --record
~~~
