Save session progress as a structured checkpoint. Like a video game save: captures where you are, what you were doing, and what to do next.

## How to execute

### Step 1: Detect project

Identify the project using this priority order:
1. Look for `.claude-save-config.json` in CWD or any parent directory. Read its `project.slug` and `project.name`.
2. Check `~/.claude/saves/config.json` for a `projects` mapping that matches the CWD.
3. Use the git repository name (from `git rev-parse --show-toplevel`).
4. Use the current directory name as a fallback.
5. If ambiguous or CWD is `$HOME`, ask: "Which project should I save under?"

Convert the slug to kebab-case: lowercase, alphanumeric and hyphens only.

**Trivial session check:** If the session was only Q&A, a single config tweak, or produced no file output, output:
```
Skipping save. Session was trivial (no substantive work to checkpoint).
```
And stop.

### Step 2: Gather git state

Run these in the CWD (skip if not a git repo):
```bash
git branch --show-current
git log --oneline -1
git status --porcelain
```

Capture: branch name, last commit (hash + subject), count of dirty files, and the porcelain output lines (max 20).

### Step 3: Compose save state from session context

From your conversation context, determine:

- **intent** (string): What was the user trying to accomplish? Write in past progressive tense. Example: "Implementing JWT authentication for the API endpoints." This answers "what were you in the middle of?" not "what did you finish?"
- **files_modified** (array): Files created, modified, or deleted. Include a brief description of what changed in each. Use paths relative to the project root.
- **decisions** (array of strings): Choices made during the session and their rationale. Example: "Used RS256 over HS256 for JWT signing because we need key rotation support."
- **next_steps** (array of strings): What should happen next, ranked by priority. Be specific and actionable. "Implement the refresh token endpoint in src/auth.ts" not "continue working." Each step should be completable in a single session.
- **lessons** (array of objects with title/finding/implication): Only if a technical pitfall was solved, a strategic insight was confirmed, or a useful pattern was discovered. Most sessions have zero lessons. Don't force it.
- **tags** (array of strings): 2-5 descriptive tags for searchability. Examples: "auth", "bugfix", "refactor", "database", "api".

### Step 4: Write save state JSON

Generate a save ID: `save_<unix_timestamp_milliseconds>`

Create the directory if needed: `~/.claude/saves/<project-slug>/`

Write the JSON file to: `~/.claude/saves/<project-slug>/<YYYYMMDD_HHMMSS>.json`

```json
{
  "version": 1,
  "id": "save_1711152000000",
  "timestamp": "2025-03-23T00:00:00.000Z",
  "duration_minutes": null,
  "project": {
    "slug": "my-project",
    "name": "My Project",
    "path": "/Users/me/projects/my-project"
  },
  "cwd": "/Users/me/projects/my-project/src",
  "save_type": "manual",
  "git": {
    "branch": "feature/auth",
    "last_commit": "a1b2c3d Add login endpoint",
    "dirty_files": 3,
    "uncommitted_summary": ["M src/auth.ts", "A src/middleware.ts", "?? src/test.ts"]
  },
  "intent": "Implementing JWT authentication for the API endpoints",
  "files_modified": [
    {"path": "src/auth.ts", "action": "modified", "description": "Added token validation and refresh logic"},
    {"path": "src/middleware.ts", "action": "created", "description": "Auth middleware for protected routes"}
  ],
  "decisions": [
    "Used RS256 over HS256 for JWT signing because we need key rotation support"
  ],
  "next_steps": [
    "Add refresh token endpoint in src/auth.ts",
    "Write integration tests for the auth middleware",
    "Update API docs with the new auth headers"
  ],
  "lessons": [],
  "tags": ["auth", "jwt", "api"],
  "machine": "<hostname>",
  "session_id": "<session_id or 'unknown'>"
}
```

Use bash to write this:
```bash
mkdir -p ~/.claude/saves/<slug>
```
Then use the Write tool to create the JSON file.

### Step 5: Write human-readable markdown

Append to `~/Desktop/Claude Completed Tasks/YYYY-MM-DD/progress-summary.md` (create directory and file if needed):

```markdown
---

## [HH:MM] Project Name

**Intent:** What was being worked on

**Files:**
- src/auth.ts (modified) -- Added token validation
- src/middleware.ts (created) -- Auth middleware

**Decisions:**
- Used RS256 over HS256 for key rotation support

**Next steps:**
1. Add refresh token endpoint
2. Write integration tests
3. Update API docs

**Save:** `save_1711152000000`
```

### Step 6: Write lessons to project file (if any)

Only if the `lessons` array is non-empty. Append to `~/.claude/saves/<project-slug>/lessons.md`:

```markdown
### [YYYY-MM-DD] Lesson title

**Finding:** The core insight
**Implication:** What this means going forward
```

### Step 7: Append to index

Append one line to `~/.claude/saves/index.jsonl`:
```json
{"id":"save_1711152000000","ts":"2025-03-23T00:00:00Z","project":"my-project","type":"manual","intent":"Implementing JWT auth","tags":["auth","jwt","api"]}
```

Create the file if it doesn't exist. Each line is an independent JSON object (JSONL format).

### Step 8: Prune old saves

Check `~/.claude/saves/config.json` for `max_saves_per_project` (default: 50 if config doesn't exist).

Count JSON files in `~/.claude/saves/<project-slug>/`. If over the limit, delete the oldest files (by filename, which sorts chronologically).

### Step 9: Sync to remote (if enabled)

Check if `~/.claude/saves/config.json` has `sync.enabled: true` and `~/.claude/saves/` is a git repo. If so:

```bash
cd ~/.claude/saves && git add -A && git commit -m "save: <project-slug> $(date +%Y-%m-%d_%H:%M)" --no-gpg-sign && git pull --rebase --quiet && git push --quiet; cd -
```

If sync fails, note it in the confirmation but don't block the save. The local save is still valid.

### Step 10: Confirm

Output exactly this format:
```
Saved -- [Project Name] ([save_id])
[intent, 1 line]
Next: [first item from next_steps]
```

Example:
```
Saved -- My Project (save_1711152000000)
Implementing JWT authentication for the API endpoints
Next: Add refresh token endpoint in src/auth.ts
```

## Rules

- Never fabricate what was done. Only checkpoint what actually happened this session.
- `intent` answers "what were you trying to do?" not "what did you do?" Those are different questions. Intent is forward-looking context for resumption.
- `next_steps` must be specific and actionable. "Continue working" is never acceptable. Each step should name a file or component.
- `lessons` should be rare and timeless. Most sessions have none. Don't force it.
- If you cannot detect the project, ask. Do not guess.
- The JSON is the source of truth. The markdown is for human browsing.
