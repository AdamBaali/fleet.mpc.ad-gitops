---
name: fleet-gitops
description: Change or review a Fleet GitOps repo: default.yml, fleets/*.yml, and the policies, reports, labels, scripts, software, profiles (.mobileconfig, DDM .json, Windows CSP .xml, Android .json) and settings they reference. Use for any change to managed hosts through YAML, even if the user never says "GitOps". Validates against upstream schemas and runs fleetctl dry runs.
allowed-tools: Read, Grep, Glob, Edit, Write, WebFetch, WebSearch, Bash(python3:*), Bash(plutil:*), Bash(xmllint:*), Bash(jq:*), Bash(contour:*), Bash(git diff:*), Bash(git status:*), Bash(git log:*), Bash(ls:*), Bash(find:*)
effort: high
---

# Fleet GitOps

Task: $ARGUMENTS

This is the Claude Code entry point for the `fleet-gitops` skill. The skill itself lives at `.agents/skills/fleet-gitops/` in the root of this repository, the cross-agent location that Codex, Cursor, GitHub Copilot, Gemini CLI, and Kilo Code also read, with its `references/` files and the `scripts/validate.py` checker beside it. Keeping one copy there means every agent follows the same instructions.

Read `.agents/skills/fleet-gitops/SKILL.md` now and follow it exactly as if it were this file. Its relative references (`references/...`, `scripts/validate.py`) resolve from that folder.
