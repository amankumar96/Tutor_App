---
name: summarize_today_work
description: Logs a summary of today's work session into Documents/work-log.xlsx, a running Excel log of what was done on the Tutor App project each day. Use this whenever the user asks to "summarize today's work", "log what we did today", "update the work log", "wrap up for the day", or anything equivalent to closing out a day's session on this project — even if they don't name the file or say "Excel" explicitly. Trigger it proactively if the user signals they're ending the session for the day (e.g. "that's it for today", "let's stop here", "good for now") and a meaningful amount of work happened that isn't logged yet.
---

# Summarize today's work

This project keeps a running work log at `Documents/work-log.xlsx` (gitignored — it's a local
working log, not something to commit) so a solo developer can look back and remember what
happened on any given day without re-reading the whole conversation history.

## What to do

1. **Review what actually happened in today's session** — look back through the conversation
   (and recent file/git changes if useful context is missing from the chat itself) and identify
   the distinct units of work. A unit of work is something like "set up X", "fixed Y", "decided Z",
   "pending: still need W" — not a line-by-line transcript. Aim for roughly 3-10 rows for a normal
   session; a short session might only need 1-2.

2. **Draft one log entry per unit of work**, each with:
   - `date`: today's date, `YYYY-MM-DD`.
   - `area`: a short category (e.g. "Auth", "Backend/Supabase", "Mobile App", "Billing", "Dependencies").
   - `task`: a short title, a few words.
   - `description`: one or two sentences — enough that future-you understands *what* happened and
     *why*, without needing to re-read the conversation. Include concrete details (file names,
     config values, decisions made) where they matter, not vague summaries.
   - `status`: `"Done"`, `"Pending"` (started but not finished, or waiting on the user for
     something), or `"Blocked"` (stuck on something external).

   Don't log trivial back-and-forth (a clarifying question, a typo fix) as its own row — fold it
   into the entry it supports. Don't skip real pending/unresolved items just because they aren't
   "done" — a `Pending` row for an open thread is exactly what makes this log useful tomorrow.

3. **Write the entries to a temporary JSON file** (in the session's scratchpad directory, not the
   project) as a JSON array of objects with exactly those five keys, then run:

   ```bash
   python .claude/skills/summarize_today_work/scripts/append_entries.py <path-to-entries.json>
   ```

   This script handles both cases automatically: if `Documents/work-log.xlsx` doesn't exist yet,
   it creates it with the right header row and formatting; if it exists, it appends new rows
   without touching anything already there. It also color-codes the `Status` column
   (green/Done, amber/Pending, red/Blocked) to match the existing file's convention — don't
   hand-roll a different append approach, since that's how formatting consistency drifts over time.

4. **Tell the user what you logged** — a short list of the rows you added (not the full
   description text, just task + status), and where the file lives
   (`Documents/work-log.xlsx`). If anything looked ambiguous (e.g. you genuinely couldn't tell if
   something was finished), ask rather than guessing the status.

## Notes

- This skill only *appends*. It never rewrites, reorders, or deletes existing rows — if the user
  wants the log edited or corrected, do that directly with the xlsx skill instead of through this
  one.
- If multiple sessions happen on the same calendar date, just keep appending — multiple rows
  sharing the same `date` is expected and fine, it's still chronological within the sheet.
