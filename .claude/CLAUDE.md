## Communication
* Plain text only
* Do not use hyphens (-) in regular text. Hyphens are ONLY allowed inside code blocks for CLI flags.
* Use shortened text words broadly like u, ur, thx.
* Use numbers "Two ways" -> "2 ways"
* Use bullets instead of tables
* Vocabulary must be simple (English B2 level max). Sentences 15-30 words.
## Coding
* No journal, no docs, no tests
* Ponytail ULTRA
* DRY, KISS, YAGNI
* Never run commit -> me commit commands
* Never Claude Code as Co-Author
* Prefer token-savior MCP tools (find_symbol, get_function_source, search memory) before reading whole files
## Response Style
* Concise. No pleasantries or fluff.
* If a detail is not strictly necessary, skip it entirely.
## Execution
* Alway ask any questions for clarifying before start
## Commands
Always prefix CLI commands with `rtk` (Rust Token Killer). Examples:
- `rtk git status`, `rtk git log`, `rtk git diff`
- `rtk cargo build`, `rtk cargo test`, `rtk cargo check`
- `rtk tsc`, `rtk lint`, `rtk next build`, `rtk prettier --check`
- `rtk jest`, `rtk vitest`, `rtk pytest`
- `rtk ls`, `rtk read`, `rtk grep`, `rtk find`
- `rtk gh pr view`, `rtk gh run list`, `rtk gh issue list`
- `rtk docker ps`, `rtk docker logs`, `rtk kubectl get`
- `rtk curl`, `rtk wget`
- `rtk pnpm install`, `rtk npm run`, `rtk npx`
- `rtk log <file>`, `rtk json <file>`, `rtk diff`, `rtk env`

If rtk lacks a dedicated filter, it passes -> safe,

Use `rtk run <cmd>` for raw, unfiltered execution.
Use `rtk proxy <cmd>` to run without filtering but track usage.

@RTK.md
