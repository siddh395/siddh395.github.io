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

# ----------------------------- Setup / helpers ----------------------------
init_files() {
    touch "$TASKS" "$DONE"
    [[ -f "$CONF" ]] || echo "REMINDER_DAYS=7" > "$CONF"
}

get_reminder_days() {
    local v
    v=$(grep -E '^REMINDER_DAYS=[0-9]+$' "$CONF" | tail -1 | cut -d= -f2)
    echo "${v:-7}"
}

# Remove characters that would break the pipe-delimited storage format.
clean() {
    local s=${1//|/\/}
    s=${s//\\/\/}
    printf '%s' "$s" | tr -d '\r\n'
}

valid_date() {
    [[ $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && date -d "$1" +%F >/dev/null 2>&1 \
        && [[ $(date -d "$1" +%F) == "$1" ]]
}

days_until() {   # whole days from today to date $1 (negative = overdue)
    local t n
    t=$(date -u -d "$1" +%s); n=$(date -u -d "$(date +%F)" +%s)
    echo $(( (t - n) / 86400 ))
}

next_id() {
    local m
    m=$(cat "$TASKS" "$DONE" | cut -d'|' -f1 | sort -n | tail -1)
    echo $(( ${m:-0} + 1 ))
}

task_exists() { awk -F'|' -v id="$1" '$1==id{f=1} END{exit !f}' "$TASKS"; }
get_task()    { awk -F'|' -v id="$1" '$1==id' "$TASKS"; }

# Sets global DATE_IN (re-prompts until valid). $2 = "keep" allows blank.
ask_date() {
    local in
    while true; do
        read -rp "$1" in
        if [[ -z $in && $2 == keep ]]; then DATE_IN=""; return; fi
        if valid_date "$in"; then DATE_IN="$in"; return; fi
        echo "  Invalid date. Use YYYY-MM-DD (e.g. 2026-12-15)."
    done
}

# Sets global PRIO_IN to low/medium/high. $2 = "keep" allows blank.
ask_priority() {
    local in
    while true; do
        read -rp "$1" in
        in=${in,,}
        if [[ -z $in && $2 == keep ]]; then PRIO_IN=""; return; fi
        case $in in
            l|low)    PRIO_IN=low;    return ;;
            m|medium) PRIO_IN=medium; return ;;
            h|high)   PRIO_IN=high;   return ;;
        esac
        echo "  Enter low, medium or high (l/m/h)."
    done
}

prio_color() {
    case $1 in high) printf '%s' "$RED";; medium) printf '%s' "$YEL";; *) printf '%s' "$GRN";; esac
}

print_task() {   # arg: a raw task line
    local id name desc due prio extra
    IFS='|' read -r id name desc due prio extra <<< "$1"
    printf "  [%s] %-28s due %s  %s%s%s" "$id" "$name" "$due" "$(prio_color "$prio")" "$prio" "$RST"
    [[ -n $extra ]] && printf "  (completed %s)" "$extra"
    printf "\n"
    [[ -n $desc ]] && printf "        %s\n" "$desc"
}

list_sorted() {  # arg: file; sorted by due date
    if [[ ! -s $1 ]]; then echo "  (none)"; return; fi
    sort -t'|' -k4,4 -k1,1n "$1" | while IFS= read -r line; do print_task "$line"; done
}

pause() { read -rp $'\nPress Enter to continue...' _; }

# ------------------------------ 1. Add a task -----------------------------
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

# ------------------------------ 2. Edit a task ----------------------------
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

# ----------------------------- 3. Delete a task ---------------------------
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

# --------------------------- 4. View all tasks ----------------------------
view_all() {
    echo -e "\n${BLD}=== Unfinished tasks (by due date) ===${RST}"
    list_sorted "$TASKS"
    echo -e "\n${BLD}=== Completed tasks ===${RST}"
    list_sorted "$DONE"
}

# ----------------------- 5. View upcoming deadlines -----------------------
view_upcoming() {
    local win d line due found=0
    win=$(get_reminder_days)
    echo -e "\n${BLD}=== Upcoming deadlines (next $win days) ===${RST}"
    while IFS= read -r line; do
        due=$(cut -d'|' -f4 <<< "$line"); d=$(days_until "$due")
        if (( d < 0 )); then
            found=1; echo "${RED}  OVERDUE by $(( -d )) day(s):${RST}"; print_task "$line"
        elif (( d <= win )); then
            found=1
            if (( d == 0 )); then echo "${YEL}  DUE TODAY:${RST}"
            else echo "${YEL}  Due in $d day(s):${RST}"; fi
            print_task "$line"
        fi
    done < <(sort -t'|' -k4,4 "$TASKS")
    (( found )) || echo "  No upcoming or overdue deadlines. Nice work!"
}

# --------------------------- 6. Change priority ---------------------------
change_priority() {
    echo -e "\n${BLD}--- Change priority ---${RST}"
    list_sorted "$TASKS"
    [[ -s $TASKS ]] || return
    local id line oid name desc due prio
    read -rp "Enter the ID of the task: " id
    if ! task_exists "$id"; then echo "No pending task with ID '$id'."; return; fi
    IFS='|' read -r oid name desc due prio <<< "$(get_task "$id")"
    echo "Current priority: $prio"
    ask_priority "New priority (low/medium/high): "
    NEWLINE="$id|$name|$desc|$due|$PRIO_IN" awk -F'|' -v id="$id" \
        '$1==id{print ENVIRON["NEWLINE"]; next} {print}' "$TASKS" > "$TASKS.tmp" && mv "$TASKS.tmp" "$TASKS"
    echo "${GRN}Task #$id priority changed to $PRIO_IN.${RST}"
}

# ------------------------ 7. Mark task as completed -----------------------
complete_task() {
    echo -e "\n${BLD}--- Mark task as completed ---${RST}"
    list_sorted "$TASKS"
    [[ -s $TASKS ]] || return
    local id line
    read -rp "Enter the ID of the completed task: " id
    if ! task_exists "$id"; then echo "No pending task with ID '$id'."; return; fi
    line=$(get_task "$id")
    echo "$line|$(date +%F)" >> "$DONE"
    awk -F'|' -v id="$id" '$1!=id' "$TASKS" > "$TASKS.tmp" && mv "$TASKS.tmp" "$TASKS"
    echo "${GRN}Task #$id marked as completed. Great job!${RST}"
}

# ------------------------- 8. Import tasks from file ----------------------
# Any line containing a YYYY-MM-DD date becomes a task. The rest of the line
# is the name. The words low/medium/high set the priority (default: medium).
# Lines that are blank or start with # are skipped.
import_tasks() {
    echo -e "\n${BLD}--- Import tasks from a file ---${RST}"
    local path line due name prio added=0 skipped=0 id
    read -rp "Path to the file: " path
    path=${path/#\~/$HOME}
    if [[ ! -f $path ]]; then echo "File not found: $path"; return; fi
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ -z ${line//[[:space:]]/} || $line == \#* ]] && continue
        due=""
        if [[ $line =~ ([0-9]{4}-[0-9]{2}-[0-9]{2}) ]]; then due=${BASH_REMATCH[1]}; fi
        if [[ -n $due ]] && valid_date "$due"; then
            prio=medium
            shopt -s nocasematch
            if   [[ $line =~ high ]]; then prio=high
            elif [[ $line =~ low  ]]; then prio=low; fi
            shopt -u nocasematch
            name=${line/$due/}
            name=$(sed -E 's/\(?\b(high|medium|low)\b( priority)?\)?//Ig; s/[,;|]+/ /g; s/\(\)//g; s/^[[:space:]:-]+//; s/[[:space:]:-]+$//; s/[[:space:]]+/ /g' <<< "$name")
            name=$(clean "$name")
            [[ -z $name ]] && name="Untitled task"
            id=$(next_id)
            echo "$id|$name|Imported from $(basename "$path")|$due|$prio" >> "$TASKS"
            echo "  + #$id $name ($due, $prio)"
            added=$((added+1))
        else
            echo "  ! Skipped (no valid date): $line"
            skipped=$((skipped+1))
        fi
    done < "$path"
    echo "${GRN}Import finished: $added task(s) added, $skipped skipped.${RST}"
}

# ------------------------------ 9. Calendar view --------------------------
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
    read -rp "Month (YYYY-MM) [current]: " in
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

# ------------------------- 10. Set reminder window ------------------------
set_reminder() {
    local n
    echo -e "\nCurrent reminder window: $(get_reminder_days) day(s)."
    read -rp "Remind me about deadlines within how many days? " n
    if [[ $n =~ ^[0-9]+$ ]]; then
        echo "REMINDER_DAYS=$n" > "$CONF"
        echo "${GRN}Reminder window set to $n day(s).${RST}"
    else
        echo "Please enter a whole number."
    fi
}

# Startup banner: remind the user right away.
startup_reminder() {
    local win cnt=0 line d
    win=$(get_reminder_days)
    while IFS= read -r line; do
        d=$(days_until "$(cut -d'|' -f4 <<< "$line")")
        (( d <= win )) && cnt=$((cnt+1))
    done < "$TASKS"
    (( cnt > 0 )) && echo "${YEL}Reminder: $cnt task(s) are overdue or due within $win day(s). See option 5.${RST}"
}

# ---------------------------------- Menu ----------------------------------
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

main
