#!/bin/bash
# ==========================================================================
# Smart Task Organizer and Calendar
# Team: Siddh Shah (Lead), Nathaniel Peynado-Tremblett, Jayden Blackwood
#
# Helps students track assignments, projects, exams and due dates.
# Data files (created automatically next to this script):
#   tasks.txt      - pending tasks   (id|name|description|due|priority)
#   completed.txt  - finished tasks  (id|name|description|due|priority|completed_on)
#   settings.conf  - reminder window (REMINDER_DAYS=N)
# Requires bash and GNU date (Linux / WSL / Git Bash).
# ==========================================================================

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TASKS="$DIR/tasks.txt"
DONE="$DIR/completed.txt"
CONF="$DIR/settings.conf"

RED=$'\e[31m'; YEL=$'\e[33m'; GRN=$'\e[32m'; BLD=$'\e[1m'; RST=$'\e[0m'

# Load feature modules from the integrated repository.
for module in task_storage.sh priority_reminders.sh; do
    if [[ ! -f "$DIR/$module" ]]; then
        printf 'Missing module: %s. Integrate all three team branches first.\n' "$module" >&2
        exit 1
    fi
    source "$DIR/$module" || exit 1
done

ask_date() {
    local in
    while true; do
        read -rp "$1" in
        if [[ -z $in && $2 == keep ]]; then DATE_IN=""; return; fi
        if valid_date "$in"; then DATE_IN="$in"; return; fi
        echo "  Invalid date. Use YYYY-MM-DD (e.g. 2026-12-15)."
    done
}

add_task() {
    echo -e "\n${BLD}--- Add a task ---${RST}"
    local name desc id
    read -rp "Task name: " name; name=$(clean "$name")
    if [[ -z $name ]]; then echo "Task name cannot be empty."; return; fi
    read -rp "Description: " desc; desc=$(clean "$desc")
    ask_date "Due date (YYYY-MM-DD): "
    ask_priority "Priority (low/medium/high): "
    id=$(next_id)
    echo "$id|$name|$desc|$DATE_IN|$PRIO_IN" >> "$TASKS"
    echo "${GRN}Task #$id \"$name\" was added.${RST}"
}

edit_task() {
    echo -e "\n${BLD}--- Edit a task ---${RST}"
    list_sorted "$TASKS"
    [[ -s $TASKS ]] || return
    local id line oid oname odesc odue oprio name desc new
    read -rp "Enter the ID of the task to edit: " id
    if ! task_exists "$id"; then echo "No pending task with ID '$id'."; return; fi
    line=$(get_task "$id")
    IFS='|' read -r oid oname odesc odue oprio <<< "$line"
    echo "(Press Enter to keep the current value.)"
    read -rp "Name [$oname]: " name;        name=$(clean "$name");  name=${name:-$oname}
    read -rp "Description [$odesc]: " desc; desc=$(clean "$desc");  desc=${desc:-$odesc}
    ask_date "Due date [$odue]: " keep;      [[ -n $DATE_IN ]] || DATE_IN=$odue
    ask_priority "Priority [$oprio]: " keep; [[ -n $PRIO_IN ]] || PRIO_IN=$oprio
    new="$id|$name|$desc|$DATE_IN|$PRIO_IN"
    NEWLINE="$new" awk -F'|' -v id="$id" '$1==id{print ENVIRON["NEWLINE"]; next} {print}' \
        "$TASKS" > "$TASKS.tmp" && mv "$TASKS.tmp" "$TASKS"
    echo "${GRN}Task #$id was edited.${RST}"
}

delete_task() {
    echo -e "\n${BLD}--- Delete a task ---${RST}"
    list_sorted "$TASKS"
    [[ -s $TASKS ]] || return
    local id ans
    read -rp "Enter the ID of the task to delete: " id
    if ! task_exists "$id"; then echo "No pending task with ID '$id'."; return; fi
    read -rp "Delete task #$id? (y/n): " ans
    if [[ ${ans,,} == y* ]]; then
        awk -F'|' -v id="$id" '$1!=id' "$TASKS" > "$TASKS.tmp" && mv "$TASKS.tmp" "$TASKS"
        echo "${GRN}Task #$id was deleted.${RST}"
    else
        echo "Cancelled."
    fi
}

tasks_on() {  # print pending tasks due on date $1
    local hit=0 line
    while IFS= read -r line; do print_task "$line"; hit=1; done \
        < <(awk -F'|' -v d="$1" '$4==d' "$TASKS")
    return $(( !hit ))
}

cal_day() {
    local d
    ask_date "Date (YYYY-MM-DD) [today]: " keep
    d=${DATE_IN:-$(date +%F)}
    echo -e "\n${BLD}=== $(date -d "$d" '+%A, %B %d, %Y') ===${RST}"
    tasks_on "$d" || echo "  No tasks due."
}

cal_week() {
    local dow start i d
    dow=$(date +%u)
    start=$(date -d "today - $((dow-1)) days" +%F)
    echo -e "\n${BLD}=== Week of $start ===${RST}"
    for i in 0 1 2 3 4 5 6; do
        d=$(date -d "$start + $i days" +%F)
        printf "%s%s%s\n" "$BLD" "$(date -d "$d" '+%a %b %d')" "$RST"
        tasks_on "$d" || echo "  -"
    done
}

cal_month() {
    local in ym first ndays offset day mark ds line
    if (( $# )); then in=$1; else read -rp "Month (YYYY-MM) [current]: " in; fi
    ym=${in:-$(date +%Y-%m)}
    if ! date -d "$ym-01" >/dev/null 2>&1 || [[ ! $ym =~ ^[0-9]{4}-[0-9]{2}$ ]]; then
        echo "Invalid month."; return
    fi
    first=$(date -d "$ym-01" +%u)
    ndays=$(date -d "$ym-01 + 1 month - 1 day" +%d); ndays=$((10#$ndays))
    echo -e "\n${BLD}      $(date -d "$ym-01" '+%B %Y')${RST}"
    echo "Mo  Tu  We  Th  Fr  Sa  Su"
    for ((offset=1; offset<first; offset++)); do printf "    "; done
    for ((day=1; day<=ndays; day++)); do
        ds=$(printf "%s-%02d" "$ym" "$day")
        mark=" "; awk -F'|' -v d="$ds" '$4==d{f=1} END{exit !f}' "$TASKS" && mark="*"
        printf "%2d%s " "$day" "$mark"
        (( (day + first - 1) % 7 == 0 )) && printf "\n"
    done
    echo -e "\n(* = task due)\n"
    echo "${BLD}Tasks this month:${RST}"
    if grep -q "|$ym-[0-9][0-9]|" "$TASKS"; then
        sort -t'|' -k4,4 "$TASKS" | while IFS= read -r line; do
            [[ $(cut -d'|' -f4 <<< "$line") == $ym-* ]] && print_task "$line"
        done
    else
        echo "  None."
    fi
}

calendar_menu() {
    echo -e "\n${BLD}--- Calendar view ---${RST}"
    echo "1) Daily   2) Weekly   3) Monthly"
    read -rp "Choose: " c
    case $c in 1) cal_day;; 2) cal_week;; 3) cal_month;; *) echo "Invalid choice.";; esac
}

show_menu() {
    cat << MENU

${BLD}========================================
   Smart Task Organizer and Calendar
========================================${RST}
 1. Add a task
 2. Edit a task
 3. Delete a task
 4. View all tasks
 5. View upcoming deadlines
 6. Change priority
 7. Mark task as completed
 8. Import tasks from a file
 9. Calendar view (day/week/month)
10. Set reminder window
11. Exit
MENU
}

main() {
    init_files
    startup_reminder
    while true; do
        show_menu
        read -rp "Choose an option (1-11): " choice || { echo; break; }
        case $choice in
            1) add_task ;;
            2) edit_task ;;
            3) delete_task ;;
            4) view_all ;;
            5) view_upcoming ;;
            6) change_priority ;;
            7) complete_task ;;
            8) import_tasks ;;
            9) calendar_menu ;;
            10) set_reminder ;;
            11) echo "Goodbye! Good luck with your deadlines."; exit 0 ;;
            *) echo "Invalid option. Please enter a number from 1 to 11." ;;
        esac
    done
}

usage() {
    cat <<'HELP'
Usage: bash taskOrganizer.sh [OPTION]
  (no arguments)              Open interactive menu
  --help                      Show this help
  --list                      List pending and completed tasks
  --upcoming                  Show upcoming deadlines
  --import FILE               Import tasks from a text file
  --calendar [YYYY-MM]        Show monthly calendar (default: current month)
HELP
}

cli_error() {
    printf 'Error: %s\n' "$1" >&2
    usage >&2
    return 2
}

dispatch() {
    if (( $# == 0 )); then main; return; fi
    case "$1" in
        --help|-h)
            [[ $# == 1 ]] || { cli_error "Unexpected arguments"; return 2; }
            usage ;;
        --list|--upcoming)
            [[ $# == 1 ]] || { cli_error "Unexpected arguments"; return 2; }
            init_files || return 1
            if [[ $1 == --list ]]; then view_all; else view_upcoming; fi
            return 0 ;;
        --import)
            [[ $# == 2 ]] || { cli_error "Provide an import file"; return 2; }
            [[ -f $2 && -r $2 ]] || { cli_error "Cannot read import file: $2"; return 2; }
            init_files || return 1
            import_tasks "$2" ;;
        --calendar)
            [[ $# -le 2 ]] || { cli_error "Provide at most one month"; return 2; }
            local month_arg="${2:-$(date +%Y-%m)}"
            [[ $month_arg =~ ^[0-9]{4}-[0-9]{2}$ ]] && valid_date "$month_arg-01" || {
                cli_error "Month must be YYYY-MM"; return 2;
            }
            init_files || return 1
            cal_month "$month_arg" ;;
        *) cli_error "Unknown option: $1"; return 2 ;;
    esac
}

dispatch "$@"
