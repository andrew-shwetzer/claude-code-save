Save progress for the current session — like a video game checkpoint.

## Phases

### Phase 1: Detect Context

Identify the project from:
- File paths modified this session
- Topics discussed this session
- If ambiguous, use the most recently modified file's path to decide

You can customize a slug mapping for your own projects. Example:
| Project | Slug |
|---------|------|
| My App | `my-app` |
| Side Project | `side-project` |

**Trivial session = skip saving:** A session is trivial if it was only a question-answer exchange, a single config line changed, or under ~10 minutes with no file output. If trivial, confirm skip with: `Skipping save — session was trivial (no substantive work to checkpoint).`

If multiple projects were touched, run all steps for each project separately.

---

### Phase 2: Write Progress Entry

File: `~/Desktop/Claude Completed Tasks/YYYY-MM-DD/progress-summary.md`

- Create the directory if it does not exist: `mkdir -p "~/Desktop/Claude Completed Tasks/YYYY-MM-DD/"`
- If the file exists, **append** — never overwrite
- If the file does not exist, create it

**Template (append this block):**
```
## [HH:MM] [Project Name]

**Files created/modified:**
- ~/path/to/file.py — what changed
- ~/path/to/other.md — what changed

**Tasks completed:**
- Built X feature that does Y
- Fixed Z bug caused by W

**Key decisions:**
- Chose approach A over B because C

**Status:** [In Progress | Blocked | Complete]
**Blocker (if any):** [describe or "None"]
```

---

### Phase 3: Update Lessons File (if applicable)

Only if at least one of these is true:
- A technical pitfall was hit and solved
- A strategy/data insight was confirmed by evidence
- A strategic decision was made that changes direction

Write lessons to a per-project file (e.g., `~/.claude/memory/projects/<slug>.md`). Strategic decisions go at the top of the file.

**What to write:**
```
### [YYYY-MM-DD] Lesson title

**Context:** What situation produced this
**Finding:** The core insight
**Implication:** What this means going forward
```

**What NOT to write:** Current session status, running counts, anything that will be stale tomorrow.

---

### Phase 4: Update Session Summary

Write a concise summary of the current session to `~/.claude/session-summary.md`. This can be picked up by a SessionEnd hook for automatic logging.

---

### Phase 5: Confirm

Output exactly this format:
```
Progress saved — [Project Name]
[1-2 lines: what was checkpointed, e.g. "Built X, fixed Y, updated status to active"]
```

---

## Rules

- Never fabricate what was done — only checkpoint what actually happened
- A "lesson" is timeless; session status is not — don't mix them
- If you cannot detect the project from file paths or topics, ask before saving: "I can't identify the project context — which slug should I save under?"

## Not This

- Do not save trivial sessions (question-answer only, single config line, no file output)
- Do not write point-in-time numbers (positions, prices, counts) into lessons files

## Customization

This command is designed to be extended. Common additions:
- **SessionEnd hook:** Auto-run save on session exit (see `save-progress.sh` example)
- **Dashboard logging:** Pipe session entries to a JSON file for a local dashboard
- **Git auto-sync:** Commit and push progress files automatically
- **XP/streak tracking:** Gamify your sessions with an XP system
