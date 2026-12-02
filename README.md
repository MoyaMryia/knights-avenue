# Knights Avenue

一台动态可重构加速器（CGRA）的设计与实现，面向输入依赖执行的负载，目标器件 AMD XC7Z020（Zynq-7020）。

本仓不与**伏羲**（`../Fuxi`）共享周期数字。伏羲在一块 ANLOGIC EG4S20 上实现的是波前代价模型：
路由零个配置位，PE 没有寄存器堆，综合后 `pe_array` 只剩 1409 个时序元件。那不是可重构阵列。
本仓重做，不从伏羲迁移阵列。

**Knights Avenue** designs a dynamically reconfigurable accelerator (CGRA) for input-dependent
workloads on an AMD XC7Z020 (Zynq-7020). It does not share cycle counts with Fuxi.

## 目标

设计一台动态可重构加速器。物理阵列固定，数据流由配置字在运行时决定；输入变了就换配置，不重新综合。

三条硬要求，缺一条就不算动态可重构：

1. 换映射只换配置字。同一比特流上，两份配置发出两种数据流，结果都正确。
2. 换配置比一层波前便宜。上下文乒乓装载，装载拍数与一次波前同量级。
3. 切换由输入触发。退出深度、稀疏分布或到达顺序变化时换上下文，不是编译期定死。

四条可检验判据：

| 编号 | 判据 | 量法 |
| --- | --- | --- |
| G1 | 阵列真的可重构 | 两份配置产出两种数据流，且都能装载到板上算对 |
| G2 | 输入结构进入周期 | 同一映射、同一总工作量，只改非零分布或退出深度，周期出现可复现差异 |
| G3 | 排序反转 | 至少一对候选映射在若干输入结构上排序翻转，且“解析模型加冲突项”仍选错 |
| G4 | 尾部可测 | 片上到达发生器不经过 CPU 用户态调度，给出排队延迟 p50 与 p99 |

G2 是分水岭。伏羲做不到这一条：它的周期只由 `(n, k)` 两个标量与形状参数决定。

## 机器形态（设计规格）

| 部件 | 目标 | 理由 |
| --- | --- | --- |
| PE | 8 bit A/B，32 bit 累加，算子 {MAC, ADD, SUB, XOR, SEL, BYPASS} | 沿用伏羲已验证的无符号 +128 偏移，交叉项在主机精确扣除 |
| 路由 | 每 PE 两个操作数口，各从 {N, S, E, W, RF, const} 选择 | 没有路由表就没有映射 |
| RF | 每 PE 8 × 8 bit | 没有本地寄存器堆就装不下数据流图，启动间隔也压不下去 |
| 配置 | 4 上下文，乒乓装载 | 换映射的代价必须小于一层波前 |
| 存储 | 银行化操作数存储，独立地址口 | 没有并行地址口就没有冲突，没有冲突 G2 不成立 |
| 记账 | 每 PE 四个计数器：busy、rf_conflict、route_stall、idle | G3 的瓶颈归因靠它 |
| 规模 | 8 × 8 起步 | XC7Z020 有 220 个 DSP48，一个 8 × 8 乘占一格 |
| 主频 | 100 MHz 起 | 实际收敛点由 M1 确定 |

## 不做的事

- 不做多核、NoC、多层驻留。第一阶段只有一个阵列。
- 不追求大模型端到端推理。负载是小型稀疏 kernel 与真实退出轨迹。
- 不把“用 ML 预测”本身当贡献。解析模型、查表、采样是并列基线。
- 不为“看起来像 CGRA”扩规模。规模由映射成功率与启动间隔决定。

## 里程碑

| 步 | 内容 | 通过条件 |
| --- | --- | --- |
| M0 | 一个真实 kernel（SpMV，固定 nnz）映射成功，功能比对通过 | 得到至少 4 个合法映射 |
| M1 | fabric 上板：路由表、算子表、4 上下文、每 PE 寄存器堆 | 同一映射下板上周期与仿真周期的差异逐项归因，不写“接近” |
| M2 | 加入 bank 冲突与路由背压 | 同一映射、只换输入结构，周期差达到预设阈值 |
| M3 | 候选映射 × 输入结构的周期矩阵，跑解析基线 | 给出反转相图与 Regret |

## 目录

| 目录 | 内容 |
| --- | --- |
| `src/` | RTL 源码 |
| `tb/` | testbench |
| `constraints/` | 引脚与时序约束（`.xdc`） |
| `flow/` | 综合与下载脚本；`part.txt` 存器件型号 |
| `host/` | 主机侧脚本与实验入口 |
| `docs/` | 长期维护的说明 |
| `reports/` | 带日期的实测记录 |
| `tools/` | 检查脚本：`ci-local.sh`、`lint_docs.py`、`install-hooks.sh` |
| `.githooks/` | `pre-commit` 调用 `tools/ci-local.sh --staged` |

## 检查

命令只定义在 `tools/ci-local.sh`，本地与云端调用同一份。

```sh
./tools/install-hooks.sh          # 首次使用，设置 core.hooksPath
./tools/ci-local.sh repo          # 仓库卫生：体积上限、索引与忽略规则一致
tools/ci-local.sh docs            # Markdown 结构与链接
tools/ci-local.sh hdl             # Verilator lint，src/ 为空时跳过
tools/ci-local.sh vivado          # 综合与实现，本机跑，云端跳过
tools/ci-local.sh all             # 依次运行全部阶段
tools/ci-local.sh --staged        # 提交前检查，pre-commit hook 调用
```

云端 CI 只跑 `verify.sh`、`repo`、`docs`、`hdl` 四项。综合与时序收敛只在本机跑，
因此云端不提供比特流产物。

## 文档

| 文档 | 内容 |
| --- | --- |
| [AGENTS.md](AGENTS.md) | 仓库约定：语言、检查命令、报告口径 |
| [docs/plan.md](docs/plan.md) | 阶段、通过条件与切换条件 |
| [docs/engineering.md](docs/engineering.md) | 复用、确定性、证据与可复现规则 |
| [docs/zh-CN.md](docs/zh-CN.md) | Harness 限制的中文声明 |

## 待定

以下由人确定后写入本节或对应文档：

- 板卡型号写入 `flow/part.txt`；同时确定 DDR 容量与位宽、千兆网口与 JTAG 的可用性。
- Vivado 版本与 license。
- 映射器：吃 Morpher 的 arch json，还是自写。
- 阵列规模与主频的实际收敛点，M1 后回填。
- 从伏羲搬哪些件：`uart_*`、`slip_rx`、`launch_pump`、`gemm_eng` 可移植，阵列不搬。

## Harness 限制

本仓拒绝在 Claude Code 下工作，也拒绝使用 Anthropic 开发的模型。
声明见 `docs/zh-CN.md` 与 `CLAUDE.md`。阻断由 `.claude/hooks/deny-claude-code.sh` 执行。

## 许可

MIT，见 `LICENSE`。
