<p align="center">
  <h1 align="center">Fork My Stack</h1>
  <p align="center"><strong>My entire AI assistant setup. Yours in an afternoon.</strong></p>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green.svg" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/runtime-OpenClaw-6f42c1.svg" alt="OpenClaw">
  <img src="https://img.shields.io/badge/local_model-Ollama-111827.svg" alt="Ollama">
  <img src="https://img.shields.io/badge/MCP%20Tools-100%2B-0ea5e9.svg" alt="MCP Tools 100+">
</p>

<p align="center">
  <a href="#-quick-start">Quick Start</a> •
  <a href="#-architecture">Architecture</a> •
  <a href="#-guides">Guides</a> •
  <a href="#-cost-breakdown">Cost</a> •
  <a href="#-blog-posts">Blog</a>
</p>

![Fork My Stack](assets/banner.png)

---

## 🚀 What This Is

`fork-my-stack` is my production-style starter stack for running a personal AI assistant with real workflows, real memory, and real automation.

### You get:
- **Channel-ready assistant patterns** (WhatsApp, Telegram, Slack, Discord)
- **Multi-model routing** (frontier + coding + local Ollama)
- **Cron automations** for recurring tasks
- **MCP integrations** for external systems/tools
- **Structured memory system** (daily + long-term)
- **Sub-agent execution model** for isolated project work

---

## ⚡ Quick Start

```bash
# 1) Clone
cd ~/Development
git clone https://github.com/YOUR_USERNAME/fork-my-stack.git
cd fork-my-stack
git checkout v0.1.0

# 2) Create the workspace and a schema-valid starter config
chmod +x setup.sh
./setup.sh

# 3) Configure models, channels, and gateway auth
# See guides/secrets.md before adding credentials.
openclaw onboard

# 4) Start the gateway in the foreground
openclaw gateway run

# 5) In another terminal, validate config and gateway health
openclaw config validate
openclaw doctor
openclaw gateway status --require-rpc
openclaw health
```

Setup requires Git and OpenClaw and exits before writing files if a prerequisite is missing. Existing user files are preserved by default.

- `./setup.sh --yes` runs without prompts for CI and other unattended installs.
- `./setup.sh --dry-run` prints the plan without creating staging, destination, or backup files.
- `./setup.sh --force` asks in a terminal before replacing differing files.
- `./setup.sh --yes --force` replaces differing files noninteractively and stores their originals under `~/.openclaw/backups/` by default.

The setup script copies the repository's `config/openclaw.json` to the active path reported by `openclaw config file`, defaulting to `~/.openclaw/openclaw.json`. It keeps an existing config unchanged unless replacement is explicitly forced. Set `OPENCLAW_STATE_DIR` to use a different workspace, cron, and backup root. Onboarding generates gateway authentication and can also configure an installed service.

Run the isolated installer regression tests with `tests/setup_test.sh`.

To use an OS-managed service instead of a foreground process, use `openclaw gateway install`, `openclaw gateway restart`, `openclaw gateway status --require-rpc`, and `openclaw gateway stop`.

Compatibility: the quick start and `config/openclaw.json` are validated with OpenClaw 2026.11.11 on the CI operating systems listed in the [compatibility matrix](guides/compatibility.md). Other versions, Ollama releases, and model tags are not compatibility claims. Run `openclaw config schema` to inspect the schema for your installed version.

See [Upgrade, rollback, backup, restore, and uninstall](guides/upgrade-and-recovery.md) before changing an existing installation. The [changelog](CHANGELOG.md) records validated repository changes, and the [release maintenance process](guides/release-maintenance.md) schedules quarterly compatibility reviews.

### CI and local validation

Pull requests and pushes to `main` run shell syntax and ShellCheck validation, parse every cron JSON file, validate the JSON5 configuration and documentation examples with OpenClaw 2026.11.11, and check internal Markdown links and retired setup references. Fresh-install and repeat-install smoke tests run on Ubuntu 24.04 and macOS 15 with isolated temporary state.

For branch protection, require these checks:

- `Validate`
- `Smoke test (ubuntu-24.04)`
- `Smoke test (macos-15)`

Install Python 3, ShellCheck, Node 24.22.1, and the pinned OpenClaw CLI before running the complete local suite:

```bash
npm install --global openclaw@2026.11.11 --allow-scripts=openclaw
./scripts/validate.sh
./tests/setup_test.sh
./tests/install_smoke_test.sh
```

The validation and smoke scripts do not start a gateway, contact messaging channels, use credentials, or make model calls.

If using local inference, set up Ollama via [`guides/ollama-setup.md`](guides/ollama-setup.md).

---

## 🧠 Architecture

![Architecture](assets/architecture.png)

```text
You (any device) → Channels (WhatsApp/Telegram/Slack/Discord) → OpenClaw Gateway → Agent Loop
                                                                        ↓
                                                    ┌─────────────────────────────────┐
                                                    │  Frontier Model (Opus/GPT-4)    │
                                                    │  Coding Model (Codex)           │
                                                    │  Local Model (Ollama, $0)       │
                                                    └─────────────────────────────────┘
                                                                        ↓
                                                    MCP Tools │ Cron Jobs │ Memory │ Sub-agents
```

The shared configuration examples use `anthropic/claude-opus-4-6` for the primary model, `openai/gpt-4.1` for a frontier fallback, `openai-codex/gpt-5.3-codex` for coding policy examples, and `ollama/phi4:14b`, `ollama/gemma3:27b`, and `ollama/qwen3:30b` for local policy examples. These IDs are not maintainer-validated model recommendations. See [Substitute a model safely](guides/compatibility.md#substitute-a-model-safely).

---

## 📦 What's Inside

| Path | Type | Purpose |
|---|---|---|
| `README.md` | File | Main setup + architecture + docs index |
| `CHANGELOG.md` | File | Validated changes by tagged release |
| `LICENSE` | File | MIT license |
| `.gitignore` | File | Git ignore rules |
| `.env.example` | File | Supported gateway variables for a trusted global dotenv file |
| `assets/` | Directory | README images (banner + architecture) |
| `config/` | Directory | OpenClaw config examples |
| `config/openclaw.json` | File | Minimal JSON5 starter config |
| `workspace/` | Directory | Assistant identity, memory, and operating docs |
| `workspace/AGENTS.md` | File | Global operating rules and routing policy |
| `workspace/SOUL.md` | File | Assistant personality and behavior profile |
| `workspace/USER.md` | File | User-specific preferences/context |
| `workspace/TOOLS.md` | File | Environment/tool notes |
| `workspace/MEMORY.md` | File | Long-term curated memory |
| `workspace/HEARTBEAT.md` | File | Periodic check instructions |
| `workspace/memory/` | Directory | Daily memory/log files |
| `guides/` | Directory | Practical setup and strategy docs |
| `guides/compatibility.md` | File | Tested versions and model validation status |
| `guides/upgrade-and-recovery.md` | File | Upgrade, rollback, restore, and uninstall procedures |
| `guides/release-maintenance.md` | File | Quarterly review and release process |
| `guides/ollama-setup.md` | File | Local model setup |
| `guides/multi-model-routing.md` | File | Model routing strategy |
| `guides/mcp-servers.md` | File | MCP server catalog |
| `guides/blog-automation.md` | File | Content automation workflows |
| `crons/` | Directory | Scheduled automation job examples |
| `crons/channel-monitor.json` | File | Channel monitoring automation |
| `crons/weekly-build-log.json` | File | Weekly build-log automation |
| `crons/daily-content-pitches.json` | File | Daily idea/content automation |
| `crons/memory-maintenance.json` | File | Memory upkeep automation |

---

## 💸 Cost Breakdown

| Component | Free Tier / Self-Hosted | Paid Option |
|---|---|---|
| OpenClaw runtime | ✅ Run locally | Optional hosted infra |
| Ollama local model | ✅ $0/token on your hardware | GPU cloud if you outsource |
| Frontier model (`claude-opus-4-6` / `gpt-4.1` examples) | ❌ | API usage based |
| Coding model (`gpt-5.3-codex` example) | ❌ | API usage based |
| Messaging channels | ⚠️ Some free/dev tiers | Provider/API pricing |
| MCP servers | ✅ Self-host OSS servers | Managed services / external APIs |

**Rule of thumb:** use frontier models for quality-critical work, coding models for implementation, and Ollama for low-cost recurring jobs.

---

## 🔌 MCP Servers (11)

| Server | Repo |
|---|---|
| `mcp-proxmox-admin` | <https://github.com/EricGrill/mcp-proxmox-admin> |
| `mcp-kali-orchestration` | <https://github.com/EricGrill/mcp-kali-orchestration> |
| `mcp-bitcoin-cli` | <https://github.com/EricGrill/mcp-bitcoin-cli> |
| `mcp-multi-agent-ssh` | <https://github.com/EricGrill/mcp-multi-agent-ssh> |
| `mcp-multi-agent-server-delegation` | <https://github.com/EricGrill/mcp-multi-agent-server-delegation> |
| `mcp-predictive-market` | <https://github.com/EricGrill/mcp-predictive-market> |
| `mcp-civic-data` | <https://github.com/EricGrill/mcp-civic-data> |
| `mcp-memvid-state-service` | <https://github.com/EricGrill/mcp-memvid-state-service> |
| `mcp-market-data` | <https://github.com/EricGrill/mcp-market-data> |
| `mcp-ipfs` | <https://github.com/EricGrill/mcp-ipfs> |
| `quickbooks-online-mcp-server` | <https://github.com/EricGrill/quickbooks-online-mcp-server> |

---

## 📚 Guides

- [Compatibility and Validated Releases](guides/compatibility.md)
- [Upgrade, Rollback, Backup, Restore, and Uninstall](guides/upgrade-and-recovery.md)
- [Release Maintenance](guides/release-maintenance.md)
- [Safe Environment Variables and Secrets](guides/secrets.md)
- [Ollama Setup](guides/ollama-setup.md)
- [Multi-Model Routing](guides/multi-model-routing.md)
- [MCP Servers](guides/mcp-servers.md)
- [Blog Automation](guides/blog-automation.md)

---

## ✍️ Blog Posts

Related reading from ericgrill.com:

- [PicoClaw vs OpenClaw: A Code-Level Deep Dive](https://ericgrill.com/blog/picoclaw-vs-openclaw-code-deep-dive)
- [What You Lose (and Gain) Running PicoClaw Instead of OpenClaw](https://ericgrill.com/blog/picoclaw-vs-openclaw-tradeoffs)
- [Running an AI Agent on a $10 Board vs a Mac Mini](https://ericgrill.com/blog/ai-agent-ten-dollar-board-vs-mac-mini)
- [Run Your AI Assistant on a Local GPU for (Basically) Free](https://ericgrill.com/blog/local-gpu-ai-assistant-free)
- [Claude Code Agents](https://ericgrill.com/blog/claude-code-agents)
- [Claude Code Hooks](https://ericgrill.com/blog/claude-code-hooks)
- [Claude Code Skills](https://ericgrill.com/blog/claude-code-skills)
- [Proxmox Cluster Rescue with Claude Code](https://ericgrill.com/blog/claude-code-proxmox-cluster-rescue)
- [QuickBooks MCP: AI Bookkeeper](https://ericgrill.com/blog/quickbooks-mcp-ai-bookkeeper)
- [Memvid: Portable AI Memory](https://ericgrill.com/blog/memvid-portable-ai-memory)

---

## 👋 About

Built by **Eric Grill** - **Builder | Breaker | Fixer**.

- Website: <https://ericgrill.com>
- GitHub: <https://github.com/EricGrill>
- X/Twitter: <https://x.com/EricGrill>

If this helped you, fork it, customize it, and ship your own assistant stack.
