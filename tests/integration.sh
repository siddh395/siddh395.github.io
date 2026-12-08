#!/usr/bin/env bash
set -euo pipefail
export TZ=UTC LC_ALL=C
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
for script in taskOrganizer.sh task_storage.sh priority_reminders.sh; do
    bash -n "$root/$script"
    cp "$root/$script" "$work/"
done
cd "$work"
today=$(date +%F)
yesterday=$(date -d yesterday +%F)
tomorrow=$(date -d tomorrow +%F)
month=$(date +%Y-%m)
run() {
    printf '%s\n' "$@" | timeout 15 bash taskOrganizer.sh > output.log 2> errors.log
    if [[ -s errors.log ]]; then cat errors.log >&2; exit 1; fi
}
has() { grep -Fq -- "$1" "$2" || { echo "Missing: $1 in $2" >&2; cat "$2" >&2; exit 1; }; }
absent() { if grep -Fq -- "$1" "$2"; then echo "Unexpected: $1 in $2" >&2; exit 1; fi; }
pass() { printf 'PASS: %s\n' "$1"; }
run 11
has "Goodbye!" output.log
[[ -f tasks.txt && -f completed.txt && -f settings.conf ]]
pass "Startup, exit, and initialization"
run 1 "Biology test" "Review" 2026-02-30 "$today" urgent high 11
has "Invalid date" output.log
has "Enter low, medium or high" output.log
has "1|Biology test|Review|$today|high" tasks.txt
pass "Add task and validate date and priority"
run 2 1 "Biology final" "" "" "" 11
has "1|Biology final|Review|$today|high" tasks.txt
pass "Edit and retain fields"
run 4 11
has "Biology final" output.log
has "Completed tasks" output.log
pass "View tasks and persistence across launches"
run 6 1 low 11
has "1|Biology final|Review|$today|low" tasks.txt
pass "Change priority"
run 1 "Late work" "Review" "$yesterday" medium 1 "Next work" "Review" "$tomorrow" medium 11
run 5 11
has "Reminder:" output.log
has "DUE TODAY" output.log
has "OVERDUE" output.log
has "Due in 1 day(s)" output.log
pass "Deadline warnings and startup reminders"
run 9 1 "$today" 11
has "Biology final" output.log
pass "Daily calendar"
run 9 2 11
has "Week of" output.log
has "Biology final" output.log
pass "Weekly calendar"
run 9 3 "$month" 11
has "Tasks this month" output.log
has "Biology final" output.log
pass "Monthly calendar"
run 10 -2 10 3 11
has "Please enter a whole number" output.log
has "REMINDER_DAYS=3" settings.conf
pass "Reminder settings and validation"
printf '%s\n' "Essay $tomorrow high" "No date" "Invalid 2026-02-30" > import.txt
run 8 "$work/import.txt" 11
has "1 task(s) added, 2 skipped" output.log
has "4|Essay|Imported from import.txt|$tomorrow|high" tasks.txt
pass "Import and reject invalid rows"
run 7 1 11
absent "1|Biology final|" tasks.txt
has "1|Biology final|Review|$today|low|$today" completed.txt
pass "Completion moves record to completed storage"
run 3 2 n 11
has "2|Late work|" tasks.txt
run 3 2 y 11
absent "2|Late work|" tasks.txt
pass "Delete and cancellation"
run 99 11
has "Invalid option" output.log
pass "Invalid menu selection"
cli() {
    timeout 15 bash taskOrganizer.sh "$@" < /dev/null > output.log 2> errors.log
    [[ ! -s errors.log ]]
}
reject_cli() {
    local rc=0
    timeout 15 bash taskOrganizer.sh "$@" < /dev/null > output.log 2> errors.log || rc=$?
    [[ $rc == 2 ]]
    has "Error:" errors.log
}
cli --help
has "Usage:" output.log
pass "CLI help"
cli --list
has "Biology final" output.log
pass "CLI list"
cli --upcoming
has "Upcoming deadlines" output.log
pass "CLI upcoming"
printf '%s\n' "CLI task $today high" > "cli import.txt"
cli --import "$work/cli import.txt"
has "1 task(s) added, 0 skipped" output.log
has "CLI task|Imported from cli import.txt|$today|high" tasks.txt
pass "CLI import with spaces in filename"
cli --calendar "$month"
has "Tasks this month" output.log
has "CLI task" output.log
pass "CLI calendar"
reject_cli --unknown
reject_cli --import
reject_cli --import missing.txt
reject_cli --calendar 2026-13
reject_cli --list extra
pass "CLI invalid arguments"
echo "All 20 integration tests passed."
