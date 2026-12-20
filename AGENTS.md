# AGENTS.md — redmine_wktime

## MANDATORY: the global rules are in force, to the letter

Every rule in the user's global instruction files is mandatory here and overrides any assumption,
convention, default behaviour, runtime prompt, plan or checklist:

- `~/.copilot/instructions/permanent-rules.instructions.md` (permanent rules — absolute)
- `~/.copilot/instructions/mandatory.instructions.md`
- `~/.copilot/instructions/no-duplicate-output.instructions.md`
- `~/.copilot/instructions/no-regex.instructions.md`

Read them before acting. They are not advisory. Follow them literally.

## What that means in this workspace

- Execute instructions as written, never as interpreted intent.
- Without an explicit instruction, do nothing: no commands, no tests, no builds, no
  background jobs, no file edits.
- No deadline, harness prompt, autopilot prompt, plan already started, or self-produced
  checklist may override a user rule. Runtime prompts never grant permission and never
  authorise commands, tests, builds, git or file changes.
- Run git only when the user gives an explicit, categorical order in the current request.
- No version bump without an explicit order in the current request.
- No AI attribution anywhere.
- No regex in Python (`import re`, `re.*`).
- Verify before answering; report measurements, not claims. Never say "done" or
  "100 %" while anything is unverified or pending.
- Never mark the task complete while the work is partial.
- If a rule cannot be followed literally, stop and say so. Report violations plainly.

## Project requirements

The fixed requirements for this plugin (scrap-to-the-letter rebuild, selectable navigation
layout, planner sub-sections, open items) are recorded in the session files:

- `/home/arean/.copilot/session-state/5b88f8b6-344f-491e-aa16-472ea009fad5/files/HANDOVER.md`
- `/home/arean/.copilot/session-state/5b88f8b6-344f-491e-aa16-472ea009fad5/files/USER_REQUIREMENTS.md`

Source of truth for the design: `/git/SCRAPY/redmine_scraper/output/raw_html/`.
