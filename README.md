决策（2026-12-05）：先写编译器，再诊断今天芯片的瓶颈，最后才决定要不要造芯片。详见 [docs/decision-compiler-first.md](docs/decision-compiler-first.md)。

> 编译器实现指向 [`MoyaMryia/Jizhu`](https://github.com/MoyaMryia/Jizhu)，origin 为 `git@github.com:MoyaMryia/Jizhu.git`。本仓库中的编译器相关工作以该仓库为准。

# Nanloong

**Nanloong** builds a compiler first. The compiler maps a kernel onto a machine model and
schedules it exactly. We then use the compiler to find the bottleneck in today's chips.
A new chip is designed only if the measurements justify it.

## 阶段

本阶段在 `MochouLake` 分支上进行。第一阶段的内容是编译器与瓶颈诊断，不含新阵列的设计。
是否造芯片由决策门决定，结论要标日期。

## 目标

1. 写一个确定性编译器。输入是数据流图、机器模型与输入类别，输出是可直接执行的调度。
2. 用同一个模型诊断今天芯片的瓶颈，把周期拆成可调度与结构性两份。
3. 由决策门决定是否造芯片。预先登记“不造芯片”也是合法结论。

“动态”只保留弱形式：编译器为每个 kernel 产出一小组调度加选择规则，运行时只在预编译调度之间做选择。

五条可检验判据：

| 编号 | 判据 | 量法 |
| --- | --- | --- |
| G1 | 模型精确 | 模型周期与行为级仿真周期逐点相同，零例外 |
| G2 | 输入类别进入周期 | 同一调度下周期随输入类别可复现地变化，并给出上界 |
| G3 | 调度排序反转 | 至少一对调度在若干输入类别上排序翻转 |
| G4 | 尾部有界 | 在给定输入分布上给出 p99 与 p50 之比的上界 |
| G5 | 调度合法 | 独立检查器接受全部输出；同一输入两次产出字节相同 |

G1 是地基。反事实归因、决策门与全部结论都建立在模型精确之上。

## 机器模型（参数化）

机器模型是编译器的参数，不是固定的芯片。参数至少覆盖下面几项：

| 参数 | 含义 |
| --- | --- |
| 算子集合 | 每个 PE 支持哪些算子，各自的流水级数 |
| 端口与路由 | 每个 PE 的操作数口数，可选来源，邻接拓扑 |
| 本地存储 | 寄存器堆深度与位宽，能否当延迟单元用 |
| 操作数存储 | 银行数、每银行地址口数、访问延迟 |
| 配置方式 | 上下文数，装载拍数，是否允许背压 |

原第一代 8 × 8 阵列规格暂缓执行，只作为 M3 的候选参数之一，留在 `docs/plan.md` 与 git 历史里。

## 不做的事

- 不做通用 C 编译器。前端只接受受限子集，不合规的构造立即报错。
- 不做完整周期仿真器。周期由模型给出，真值来自 RTL 与板上实测。
- 不做多核与片上网络。
- 不在 M3 之前设计新阵列，不在决策门通过之前流片。
- 不追求大模型端到端推理。负载是小型稀疏 kernel 与少量 LLM 形状的 kernel。
- 不把“用 ML 预测”本身当贡献。解析模型、查表、采样是并列基线。

## 里程碑

| 步 | 内容 | 通过条件 |
| --- | --- | --- |
| M0 | 参数化机器模型、精确时序模型、独立检查器；对照 2 × 2 阵列的行为级仿真 | 模型周期与仿真周期逐点相同，零例外 |
| M1 | 编译器核心：受限 kernel 描述到数据流图，再映射、路由、排程 | 同一输入产出字节相同；检查器全部通过；一份手算调度逐位一致 |
| M2 | 目标 A，CPU：按调度生成 AVX2 与 AVX-VNNI 代码，用 perf 测量 | 与独立实现逐值相同；同核数下与手写基线、库基线比周期 |
| M3 | 目标 B，FPGA：在 XC7Z020 上例化最小脉动阵列，不加仲裁与缓存 | 仿真周期与模型逐点相同；有板时再对板上周期 |
| M4 | 输入类别研究：最优调度如何随非零分布与形状移动 | 给出反转相图，以及切换代价（重编译、重配置、重新生成代码） |

## 目录

| 目录 | 内容 |
| --- | --- |
| `compiler/` | 前端、IR、映射器、路由器、排程器、独立检查器 |
| `sim/` | 行为级模型与周期比对 |
| `src/` | RTL 源码，M3 起才有内容 |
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
| [docs/decision-compiler-first.md](docs/decision-compiler-first.md) | 路线决策：先编译器，后芯片；决策门与判据 |
| [docs/plan.md](docs/plan.md) | 原第一代阵列计划，M0 至 M4 顺序已被决策记录取代 |
| [docs/engineering.md](docs/engineering.md) | 复用、确定性、证据与可复现规则 |
| [docs/zh-CN.md](docs/zh-CN.md) | Harness 限制的中文声明 |

## 待定

以下由人确定后写入本节或对应文档：

- 决策记录里的三个待定问题：“自己的芯片”指软阵列还是 ASIC、是否接受决策门、kernel 集合。
- 板卡型号写入 `flow/part.txt`；同时确定 DDR 容量与位宽、千兆网口与 JTAG 的可用性。
- Vivado 版本与 license。
- 映射器：吃 Morpher 的 arch json，还是自写。

## Harness 限制

本仓拒绝在 Claude Code 下工作，也拒绝使用 Anthropic 开发的模型。
声明见 `docs/zh-CN.md` 与 `CLAUDE.md`。阻断由 `.claude/hooks/deny-claude-code.sh` 执行。

## 许可

MIT，见 `LICENSE`。
