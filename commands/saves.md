Browse and search past session saves across all projects.

## Arguments

The user's message after `/saves` determines the view:
- **Nothing** (`/saves`): Show the 10 most recent saves across all projects
- **Project slug** (`/saves my-app`): Show recent saves for that project with summary
- **Search** (`/saves search "auth bug"`): Search saves by content

## How to execute

### Step 1: Read the index

Read `~/.claude/saves/index.jsonl`. Each line is a JSON object:
```json
{"id":"save_xxx","ts":"ISO-8601","project":"slug","type":"manual|auto","intent":"...","tags":["..."]}
```

If the file doesn't exist or is empty:
```
No saves found. Use /save to create your first checkpoint.
```

Parse all lines into an array. Skip any malformed lines silently.

### Step 2: Filter entries

**No argument:** Take all entries, sort by `ts` descending, take the first 10.

**Project slug:** Filter to entries where `project` matches the given slug (case-insensitive). Sort by `ts` descending, take the first 10.

**Search query (`search "..."`)**:
1. Extract the search query (strip quotes if present)
2. For each index entry, check if the query appears (case-insensitive) in:
   - `intent`
   - `tags` (joined with spaces)
3. If a match is found in the index, include it
4. If fewer than 3 matches from index alone, read the full JSON files for remaining entries and search `decisions` and `next_steps` arrays too
5. Sort matches by `ts` descending, take the first 10

### Step 3: Calculate relative times

For each entry, convert `ts` to human-readable:
- Under 60 minutes: "Xm ago"
- Under 24 hours: "Xh ago"
- Yesterday: "yesterday"
- Under 7 days: "X days ago"
- Under 30 days: "X weeks ago"
- Older: "YYYY-MM-DD"

### Step 4: Format output

**Default view (all projects):**
```
=== Session Saves ===

ID                     Project        When          Type    Intent
save_1711152000000     my-app         2h ago        manual  Implementing JWT auth
save_1711148400000     my-app         3h ago        auto    (session exit)
save_1711134000000     api-server     yesterday     manual  Fixing rate limiter bug
save_1711120000000     my-app         2 days ago    manual  Database migration setup
...

Showing [N] of [total] saves across [project count] projects.
/saves <project> -- filter by project | /saves search "query" -- search
```

**Project view (`/saves my-app`):**
```
=== my-app -- [total] saves ===
Last saved: [time ago] ([type])
Common tags: [top 3 most frequent tags across this project's saves]
Lessons: [count] recorded (see ~/.claude/saves/my-app/lessons.md)

ID                     When          Type    Intent
save_1711152000000     2h ago        manual  Implementing JWT auth
save_1711148400000     3h ago        auto    (session exit)
save_1711120000000     2 days ago    manual  Database migration setup
...

/load save_xxx -- resume from a specific save
```

**Search view (`/saves search "auth"`):**
```
=== Search: "auth" -- [match count] results ===

ID                     Project        When          Type    Intent
save_1711152000000     my-app         2h ago        manual  Implementing JWT auth
save_1711100000000     api-server     3 days ago    manual  Auth middleware refactor
...

/load save_xxx -- resume from a specific save
```

### Step 5: Handle edge cases

**No results for project:**
```
No saves found for project "<slug>".
Available projects: [list slugs from unique project values in index]
```

**No search results:**
```
No saves matching "<query>".
Try broader terms or run /saves to see all saves.
```

**Project summary stats (for project view):**
To get the tag frequency and lesson count:
- Read all index entries for the project, collect all tags, count frequency
- Check if `~/.claude/saves/<slug>/lessons.md` exists. If so, count lines starting with `### ` to get lesson count.

## Rules

- Truncate intent to ~60 characters in the table. Add "..." if truncated.
- For auto-saves with empty intent, show "(session exit)" in the Intent column.
- Keep columns aligned. Use fixed-width formatting.
- The table should be readable at a glance. Less is more.
- Always show the tip line at the bottom so users know how to drill deeper.
