Resume from a saved session checkpoint. Reads a structured save state and produces a "Previously on..." briefing so you can pick up exactly where you left off.

## Arguments

The user's message after `/load` determines what to load:
- **Nothing** (`/load`): Load the most recent save for the current CWD's project
- **Project slug** (`/load my-app`): Load the most recent save for that project
- **Save ID** (`/load save_1711152000000`): Load that specific save

## How to execute

### Step 0: Sync from remote (if enabled)

Check if `~/.claude/saves/config.json` has `sync.enabled: true` and `~/.claude/saves/` is a git repo. If so, pull latest saves before loading:

```bash
cd ~/.claude/saves && git pull --rebase --quiet 2>/dev/null; cd - >/dev/null
```

This ensures you get saves from other machines. If the pull fails (no network, etc.), continue silently with local saves.

### Step 1: Find the save file

**If no argument provided:**
1. Detect project slug from CWD using the same priority as `/save`:
   - `.claude-save-config.json` in CWD or parent
   - `~/.claude/saves/config.json` project mappings
   - Git repo name
   - Directory name
2. Find the most recent `.json` file in `~/.claude/saves/<project-slug>/`
3. If the directory doesn't exist or is empty:
   ```
   No saves found for this project. Use /save to create your first checkpoint.
   ```

**If project slug provided:**
1. Find the most recent `.json` file in `~/.claude/saves/<slug>/`
2. If not found:
   ```
   No saves found for project "<slug>". Run /saves to see all saved projects.
   ```

**If save ID provided (starts with `save_`):**
1. Search `~/.claude/saves/index.jsonl` for the ID to find the project
2. Then find the matching JSON file in that project's directory
3. If not found:
   ```
   Save "<id>" not found. Run /saves to browse available saves.
   ```

To find the most recent file, list JSON files in the project directory sorted by name descending (filenames are YYYYMMDD_HHMMSS.json, so alphabetical = chronological).

### Step 2: Read and parse the save state

Read the JSON file. Extract all fields. Note the `save_type` (manual vs auto).

### Step 3: Check current state vs saved state

Run these commands in the save's `cwd` (or current CWD if the saved directory doesn't exist):

```bash
git branch --show-current 2>/dev/null
git log --oneline -5 2>/dev/null
git status --porcelain 2>/dev/null
```

Determine:
- **Branch changed?** Compare save's `git.branch` to current branch
- **New commits?** Compare save's `git.last_commit` hash to current `git log`. Count commits added since.
- **Uncommitted state:** Compare save's `git.dirty_files` count to current dirty count. If save had dirty files but current has none, the work may have been committed or lost.
- **Files still present?** Check if the files from `files_modified` still exist on disk.

### Step 4: Calculate time ago

Convert the save's `timestamp` to a human-readable relative time:
- Under 60 minutes: "Xm ago"
- Under 24 hours: "Xh ago"
- Yesterday: "yesterday"
- Under 7 days: "X days ago"
- Under 30 days: "X weeks ago"
- Older: "on YYYY-MM-DD"

### Step 5: Output the "Previously on..." briefing

Use this exact format. Omit sections that are empty (e.g., skip DECISIONS if none, skip LESSONS if none).

```
=== Previously on: [Project Name] ===
Saved [time ago] ([save_type]) on [machine]
Branch: [git.branch] | Last commit: [git.last_commit]

INTENT
[The intent field]

PROGRESS
[For each file in files_modified:]
- [path] ([action]) -- [description]

DECISIONS
[For each decision:]
- [decision text]

NEXT STEPS
[For each next_step, numbered:]
1. [step]
2. [step]
3. [step]

[Only if git state has changed since the save:]
CHANGES SINCE SAVE
- Branch: [saved branch] -> [current branch]    (only if different)
- [N] new commits since save
  - [commit subject 1]
  - [commit subject 2]
- Uncommitted files: [saved count] -> [current count]
[If saved had dirty files but current has 0:]
  Note: Save had [N] uncommitted changes that are no longer present.
  They may have been committed, stashed, or discarded.

[Only if lessons.md exists for this project:]
RECENT LESSONS
[Show the 3 most recent lesson titles from ~/.claude/saves/<slug>/lessons.md]
(Full lessons: ~/.claude/saves/<slug>/lessons.md)

=== Ready to continue ===
```

### Step 6: Load lessons into context

If `~/.claude/saves/<project-slug>/lessons.md` exists, read it silently. Keep it in your context so you can reference relevant lessons during the session. Only show titles in the briefing (not full content) to keep it scannable.

### Step 7: Auto-save note

If the save has `save_type: "auto"`, add this line after the "Saved..." header:
```
Note: This is an auto-save from session exit. Context may be less detailed than a manual /save.
```

## Rules

- The briefing must be scannable. No walls of text. Follow the format exactly.
- Time ago must be human-readable, not raw timestamps.
- If the save is from a different machine, that's useful context. Display it.
- If files from `files_modified` no longer exist on disk, note "(file not found)" after the path.
- The NEXT STEPS section is the most important part. It tells the user (and you) exactly what to do. Read it carefully and be prepared to start on step 1.
- After outputting the briefing, you are ready to work. The user's next message will likely be "let's continue" or reference one of the next steps. Be ready.
- Do not ask "would you like to continue?" after the briefing. The user will tell you what to do.
