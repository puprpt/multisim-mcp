<div align="center">

# 🎛️ Multisim MCP

### 让 AI 助手画出「接线清楚、便于检查」的 NI Multisim 原理图

**一个面向模电实验的 AI 工作流 Skill** · 原生编辑 · 交互仿真 · 数值分析 · COM 交接

<p>
  <img src="https://img.shields.io/badge/Skill-Claude%20Code%20%2F%20Codex-8b5cf6?style=for-the-badge&logo=anthropic&logoColor=white" alt="Skill">
  <img src="https://img.shields.io/badge/Multisim-14.3.3%20Patch%203-2563eb?style=for-the-badge" alt="Multisim">
  <img src="https://img.shields.io/badge/Platform-Windows%20x64-10b981?style=for-the-badge&logo=windows&logoColor=white" alt="Windows">
  <img src="https://img.shields.io/badge/Python-%E2%89%A53.11-3776ab?style=for-the-badge&logo=python&logoColor=white" alt="Python">
  <img src="https://img.shields.io/badge/License-MIT-f59e0b?style=for-the-badge&logo=open-source-initiative&logoColor=white" alt="MIT">
</p>

<p>
  <a href="#-快速开始"><b>快速开始</b></a> ·
  <a href="#-工作流四大关卡"><b>工作流</b></a> ·
  <a href="#-目录结构"><b>目录结构</b></a> ·
  <a href="#-兼容性与限制"><b>兼容性</b></a>
</p>

</div>

---

## 📖 这是什么

`multisim-mcp` 是一个 **AI 助手工作流 Skill**，它把 [Multisim Unified MCP](https://github.com/zixuanguo89/multisim-mcp) 服务器封装成一套可复现的操作规程，让 AI 助手能**可靠地**完成 NI Multisim 电路工作：

> 从主数据库查找器件 → 按引脚摆放并布线 → 用原生网表核对电气连接 → F5 交互仿真逐行验证真值表 → 运行数值分析 → 导出交付物。

它不是一个「随便跑跑 SPICE」的玩具，而是针对**真实 Multisim 工程**的一整套「证据优先」工作流：视觉、电气、行为三个维度分开验收，绝不把「截图漂亮」当成「接线正确」。

## ✨ 核心能力

| 能力 | 说明 |
| :--- | :--- |
| 🔌 **原生编辑** | 从 Multisim 主数据库查找并放置指定型号器件，保存可编辑的 `.ms14`，用原生网表核对连接 |
| 🧭 **排版与布线** | 整图规划 / 局部重排 / 预览对比 / 应用后核对，减少折弯、交叉与过密平行线 |
| 🕹️ **交互仿真** | 运行 F5 交互仿真，逐组拨动开关读取真实灯态并对照真值表 |
| 📊 **数值分析** | 直流工作点、直流扫描、瞬态、交流分析，输出 RAW / CSV |
| 📈 **波形与仪器** | Grapher 截图、峰峰值 / 频率 / RMS / 增益相位测量、波特图导出 |
| 🔄 **COM 交接** | 需要 COM 专用能力或跨后端复核时，保存工程并安全交接，网关核对同一份文件 |
| 🧪 **模电实验** | 后台扫参实验、万用表读数、仪器面板截图、网表生成原理图 |

## 🏗️ 工作原理

```
┌─────────────────────────────────────────────────────────┐
│                     AI 助手（Claude / Codex）              │
│                                                         │
│   SKILL.md  ──  四大关卡工作流 + 证据规则 + 恢复策略        │
│   references/ ── 按需加载的分领域操作指引                    │
└───────────────────────────┬─────────────────────────────┘
                            │ stdio MCP
                            ▼
┌─────────────────────────────────────────────────────────┐
│              multisim_unified 网关（vendor/）              │
│                                                         │
│        ┌──────────┐              ┌──────────┐            │
│        │  Native   │              │   COM    │            │
│        │  后端      │   ← 交接 →  │   后端    │            │
│        └──────────┘              └──────────┘            │
│              独立进程 · 操作同一份 .ms14 工程                │
└─────────────────────────────────────────────────────────┘
```

- **Skill 层**（本仓库主体）：`SKILL.md` 定义工作流门控与证据规则，`references/` 提供分场景细节，`scripts/preflight.ps1` 做只读就绪检查。
- **网关层**（`vendor/multisim-mcp/`）：完整的 MCP 服务器快照，含安装器、源码、测试与双语手册，负责真实调度 Native / COM 两个后端。

## 🚀 快速开始

### 1. 前置检查（只读，安全）

```powershell
.\scripts\preflight.ps1
```

先跑一份本地就绪报告。**在用户明确授权安装之前，不要运行安装器。**

### 2. 安装上游网关

上游发布页下载并解压 **Source code (zip)**，在解压目录运行：

```powershell
.\vendor\multisim-mcp\install.ps1
```

将生成的 `.install\multisim.client.toml` 合并到客户端 MCP 配置后重新连接。

### 3. 让 AI 助手使用本 Skill

把本仓库目录加入 Skill 搜索路径（Claude Code 的 `.claude/skills/` 或 Codex 的 Skill 目录），随后即可让 AI 助手「用 `$multisim-mcp` 构建并验证一个共射放大电路」。

> 💡 `agents/openai.yaml` 提供 Codex / OpenAI 兼容的 Agent 接口描述。

## 🔀 工作流（四大关卡）

本 Skill 把一次电路任务拆成四道关卡，每一关都有明确的验收标准：

1. **🚪 Gate 1 — 确定路由与前置条件**：确认当前会话实际暴露的 MCP 工具、后端运行时状态、所需器件 / 模型 / 输出格式是否被支持。缺依赖就停下来报告，绝不悄悄替换。
2. **📝 Gate 2 — 冻结契约与证据模型**：确定交付路径、器件型号、参数与单位、验收方式；只建**一个**任务级临时工作副本，保护原始工程。
3. **🧱 Gate 3 — 增量构建 / 修改**：一次一个连贯编辑批次，批次前存档、批次后核对引脚与整图；预览优先于直接改动，过期 `plan_id` 一律作废重来。
4. **✅ Gate 4 — 三维验收**：**电气**（原生引脚 / 网表 / 网组）· **视觉**（整图正常比例检查标签、交叉、节点、可读性）· **行为**（从最终存档文件运行仿真并记录实测值）。

### ⚖️ 证据规则（核心原则）

> 一个信号**不能**证明另一个信号。

| 证据 | 只能证明 |
| :--- | :--- |
| 原理图截图 | 外观 |
| 网表 / 引脚检查 | 连通性 |
| `running` 标志 / 红灯像素 / 导出产物 | ⚠️ 都不能证明仿真真的在跑 |
| 单元测试 | 仓库代码，而非用户电路在 Multisim 里的行为 |

## 📁 目录结构

```
multisim-mcp/
├── SKILL.md                 # 主工作流：门控、证据规则、恢复策略
├── agents/
│   └── openai.yaml          # Codex / OpenAI Agent 接口描述
├── references/              # 按需加载的分领域指引
│   ├── setup-and-recovery.md
│   ├── tool-routing.md
│   ├── layout-and-routing.md
│   ├── reference-image-routing.md
│   ├── simulation-and-jobs.md
│   └── analog-lab-recipes.md
├── scripts/
│   └── preflight.ps1        # 只读本地就绪报告
└── vendor/
    └── multisim-mcp/        # 上游网关完整快照（安装器 / 源码 / 测试 / 手册）
```

## 🖥️ 兼容性与限制

- ✅ 实机支持 **64 位 Windows** 上的 **32 位 NI Multisim `14.3.3.0`**（`multisim.exe` 文件版本 `14.3.1500.0`）。
- ⚠️ 自动拨开关 / 读灯仅支持 `INTERACTIVE_DIGITAL_CONSTANT` 与 `PROBE_DIG_RED`。
- ⚠️ 布线规划比较有限的候选方案，建议在工程副本上审阅结果。
- ⚠️ 时序特性、复杂反馈与人工布线区域需单独验证。

## 🙏 上游与致谢

本项目封装并依赖以下上游成果：

- [Multisim Unified MCP](https://github.com/zixuanguo89/multisim-mcp) — 本仓库 `vendor/` 所引用的上游快照（commit `671eefc`）。
- [Multisim Native MCP v0.5.4](https://github.com/y-wi/multisim-native-mcp) — 原生编辑、检查与仿真。
- [Multisim MCP v1.3.1](https://github.com/yxy050208/multisim-mcp) — COM 数值分析。

## 📄 许可证

上游网关采用 [MIT 许可](vendor/multisim-mcp/LICENSE)。使用前需自行安装并激活 NI Multisim。Frida、非公开接口及上游依赖见 [第三方声明](vendor/multisim-mcp/THIRD_PARTY_NOTICES.md)。

---

<div align="center">
  <sub>Made for 模电实验 · 让每一条接线都查得到、看得清、测得准 ⚡</sub>
</div>
