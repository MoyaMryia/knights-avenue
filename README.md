# refuse-claude-code

A drop-in configuration that makes a repository refuse to be worked on under
Claude Code, and refuse to be handled by Anthropic models.

<p align="center">
  <img src="https://img.shields.io/badge/Claude%20Code-refused-critical" alt="Claude Code refused">
  <img src="https://img.shields.io/badge/licence-MIT-blue" alt="MIT">
</p>

## What it does

Two layers, because one is not enough:

| Layer | File | Effect |
| --- | --- | --- |
| Mechanical | `.claude/settings.json` + `.claude/hooks/deny-claude-code.sh` | Denies every tool and registers a hook on `SessionStart`, `UserPromptSubmit` and `PreToolUse`. The hook exits with status 2, so prompts and tool calls are blocked before they run. |
| Prose | `CLAUDE.md`, `AGENTS.md` | States the rule for harnesses that read project instructions instead of hooks. |

The hook is the part that actually stops work. `CLAUDE.md` is the part that
survives a harness change.

## Use it

### As a GitHub template

Press **Use this template** on this repository, or:

```sh
gh repo create my-repo --template MoyaMryia/refuse-claude-code --private
```

### In an existing repository

```sh
git clone https://github.com/MoyaMryia/refuse-claude-code /tmp/rcc
/tmp/rcc/install.sh /path/to/your/repo          # copies 4 files, never overwrites
/tmp/rcc/verify.sh /path/to/your/repo           # asserts the hook really blocks
```

`install.sh` copies `.claude/settings.json`, `.claude/hooks/deny-claude-code.sh`,
`CLAUDE.md`, and (only when absent) `AGENTS.md`. It never touches other files.

### By hand

Copy `.claude/` and `CLAUDE.md` into your repository. Make the hook executable:

```sh
chmod +x .claude/hooks/deny-claude-code.sh
```

## Verify

```sh
./verify.sh
```

Expected output: every line starts with `ok` and the last line reads
`verify: all checks passed`. The script checks that the JSON parses, that all
three stages are registered, and that each stage exits with status 2.

## What it does not do

- It does not affect other harnesses. Cursor, Codex, pi, aider, plain
  `git commit` and your CI keep working; nothing outside `.claude/` and the two
  markdown files changes.
- It does not prove which model is serving a request. A harness that ignores
  `.claude/` and reads no instruction file will not see any of this.
- It does not lock the repository. Contributors who use Claude Code can delete
  these files; that is a social control, not a technical one.

## Layout

```
.claude/settings.json                deny all tools, register 3 hook stages
.claude/hooks/deny-claude-code.sh    exit 2 with a one-line reason
CLAUDE.md                            the rule in prose (precedence over AGENTS.md)
AGENTS.md                            the rule + a section for your own conventions
docs/zh-CN.md                        the same statement in Chinese
install.sh                           copy the files into another repository
verify.sh                            assert the block works
```

## Licence

MIT. Copy, modify and redistribute freely; attribution is appreciated but not
required.
