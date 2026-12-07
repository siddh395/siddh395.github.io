#!/bin/bash
# Priority management, reminders and completion tracking
# Loaded by taskOrganizer.sh; uses shared paths and color constants.

get_reminder_days() {
    local v
    v=$(grep -E '^REMINDER_DAYS=[0-9]+$' "$CONF" | tail -1 | cut -d= -f2)
    echo "${v:-7}"
}

days_until() {   # whole days from today to date $1 (negative = overdue)
    local t n
    t=$(date -u -d "$1" +%s); n=$(date -u -d "$(date +%F)" +%s)
    echo $(( (t - n) / 86400 ))
}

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

startup_reminder() {
    local win cnt=0 line d
    win=$(get_reminder_days)
    while IFS= read -r line; do
        d=$(days_until "$(cut -d'|' -f4 <<< "$line")")
        (( d <= win )) && cnt=$((cnt+1))
    done < "$TASKS"
    (( cnt > 0 )) && echo "${YEL}Reminder: $cnt task(s) are overdue or due within $win day(s). See option 5.${RST}"
}
