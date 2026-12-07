#!/usr/bin/env pwsh

'Use ~/.codex/AGENTS.md in the OS user home (not the workspace or CODEX_HOME) for permissions and task-specific routes. Use WithMate Session/Subagent tools instead of provider-native subagents. Before editing, inspect shared mechanisms, sibling call sites, and the existing design baseline in code; align related places consistently without inventing ad-hoc patterns or silently substituting explicit user instructions; do not add unrequested guards, restrictions, repo doc prose, or extra UI copy, and trim them from git diff before committing.'
