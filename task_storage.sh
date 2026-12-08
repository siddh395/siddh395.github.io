#!/bin/bash
# Task storage, validation, listing and file import
# Loaded by taskOrganizer.sh; uses shared paths and color constants.

init_files() {
    touch "$TASKS" "$DONE"
    [[ -f "$CONF" ]] || echo "REMINDER_DAYS=7" > "$CONF"
}

clean() {
    local s=${1//|/\/}
    s=${s//\\/\/}
    printf '%s' "$s" | tr -d '\r\n'
}

valid_date() {
    [[ $1 =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] && date -d "$1" +%F >/dev/null 2>&1 \
        && [[ $(date -d "$1" +%F) == "$1" ]]
}

next_id() {
    local m
    m=$(cat "$TASKS" "$DONE" | cut -d'|' -f1 | sort -n | tail -1)
    echo $(( ${m:-0} + 1 ))
}

task_exists() { awk -F'|' -v id="$1" '$1==id{f=1} END{exit !f}' "$TASKS"; }

get_task()    { awk -F'|' -v id="$1" '$1==id' "$TASKS"; }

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

view_all() {
    echo -e "\n${BLD}=== Unfinished tasks (by due date) ===${RST}"
    list_sorted "$TASKS"
    echo -e "\n${BLD}=== Completed tasks ===${RST}"
    list_sorted "$DONE"
}

import_tasks() {
    echo -e "\n${BLD}--- Import tasks from a file ---${RST}"
    local path line due name prio added=0 skipped=0 id
    if (( $# )); then path=$1; else read -rp "Path to the file: " path; fi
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
