# Smart Task Organizer and Calendar

A Bash script that helps students keep track of assignments, projects, exams and due dates.

**Team:** Siddh Shah (Team Lead), Nathaniel Peynado-Tremblett, Jayden Blackwood
**Repository:** https://github.com/siddh395/siddh395.github.io.git

## Requirements
Bash 4+ and GNU `date` (Linux, WSL, or Git Bash on Windows). On macOS install coreutils (`brew install coreutils`) and put its `date` first in `PATH`.

## Running

Run from the integrated branch after combining all three feature branches. The entry script loads `task_storage.sh` and `priority_reminders.sh`.
```bash
chmod +x taskOrganizer.sh
./taskOrganizer.sh
```

## Command-line arguments

The interactive menu is available without arguments. These options run directly:

```bash
bash taskOrganizer.sh --help
bash taskOrganizer.sh --list
bash taskOrganizer.sh --upcoming
bash taskOrganizer.sh --import sample_import.txt
bash taskOrganizer.sh --calendar
bash taskOrganizer.sh --calendar 2026-12
```

Invalid options or missing arguments return exit status 2.

## Automated testing

[GitHub Actions test results](https://github.com/siddh395/siddh395.github.io/actions)

Run the integration suite locally on Linux or WSL:

```bash
bash tests/integration.sh
```

Tests use temporary copies of the scripts and do not change your actual task data.

## Menu
| # | Option | Description |
|---|--------|-------------|
| 1 | Add a task | Name, description, due date (YYYY-MM-DD), priority |
| 2 | Edit a task | Press Enter to keep a current value |
| 3 | Delete a task | Asks for confirmation |
| 4 | View all tasks | Unfinished (sorted by due date) and completed |
| 5 | View upcoming deadlines | Overdue, due today, and due within the reminder window |
| 6 | Change priority | low / medium / high |
| 7 | Mark task as completed | Moves it to `completed.txt` with today's date |
| 8 | Import tasks from a file | Extracts a deadline from every line containing a `YYYY-MM-DD` date |
| 9 | Calendar view | Daily, weekly, or monthly (`*` marks days with tasks) |
| 10 | Set reminder window | Days ahead to warn about (default 7) |
| 11 | Exit | |

A reminder is also shown automatically when the program starts.

## Files
| File | Purpose |
|------|---------|
| `taskOrganizer.sh` | Entry point, manual task management and calendar views |
| `task_storage.sh` | Task storage, validation, listing and file import |
| `priority_reminders.sh` | Priority, deadline reminders and completion tracking |
| `tasks.txt` | Pending tasks: `id\|name\|description\|due\|priority` |
| `completed.txt` | Completed tasks (same fields + completion date) |
| `settings.conf` | Reminder window (`REMINDER_DAYS=7`) |
| `sample_import.txt` | Example file to try with menu option 8 |

## Import file format
Any line containing a date becomes a task. The remaining text is the task name, and the words `low`, `medium` or `high` set the priority (default medium). Blank lines, lines starting with `#`, and lines without a valid date are skipped.

```
Math Assignment 3 - 2026-12-12 high
Physics Lab Report, 2026-12-15
```

## Work distribution
| Member | Branch | Assigned modules and features |
|---|---|---|
| Siddh Shah | `siddh-branch` | `taskOrganizer.sh`, `README.md`: main menu, add/edit/delete tasks, calendar views, integration |
| Nathaniel Peynado-Tremblett | `North-Flames44-branch` | `task_storage.sh`, `tasks.txt`, `sample_import.txt`: storage, validation, listing, file import |
| Jayden Blackwood | `CapoAllen-branch` | `priority_reminders.sh`, `completed.txt`, `settings.conf`: priority, deadline reminders, completion tracking |

The branch split organizes assigned functionality; Git commit history records the actual changes. All modules are needed for the integrated application.
