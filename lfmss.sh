#!/usr/bin/env bash
# ============================================================
#  Linux File Management and Security System
#  Arid University - Students: Hiba, Zunera
#  Tested on: Ubuntu 24.04 LTS (bash 5.2)
#
#  Usage:
#     ./lfmss.sh            -> interactive menu
#     ./lfmss.sh <command>  -> run a single command (see help)
# ============================================================

BASE_DIR="${LFMSS_HOME:-$HOME/lfmss_workspace}"
BACKUP_DIR="$BASE_DIR/backups"
LOG_FILE="$BASE_DIR/lfmss.log"
HASH_DB="$BASE_DIR/hashes.sha256"

GREEN=$'\e[32m'; RED=$'\e[31m'; YELLOW=$'\e[33m'; CYAN=$'\e[36m'; BOLD=$'\e[1m'; RESET=$'\e[0m'

init() {
    mkdir -p "$BASE_DIR" "$BACKUP_DIR"
    touch "$LOG_FILE"
}

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') | $*" >> "$LOG_FILE"; }
ok()   { echo "${GREEN}[OK]${RESET} $*"; }
warn() { echo "${YELLOW}[WARN]${RESET} $*"; }
err()  { echo "${RED}[ERROR]${RESET} $*"; }
title(){ echo; echo "${BOLD}${CYAN}=== $* ===${RESET}"; }

# ---------------- FILE MANAGEMENT ----------------

create_file() {
    local f="$BASE_DIR/$1"
    [[ -z "$1" ]] && { err "File name required"; return 1; }
    if [[ -e "$f" ]]; then warn "File already exists: $f"; return 1; fi
    echo "${2:-Created by LFMSS on $(date)}" > "$f" && ok "File created: $f" && log "CREATE $f"
}

list_files() {
    title "Files in $BASE_DIR"
    ls -lh --time-style=long-iso "$BASE_DIR" | grep -v '^total'
    log "LIST $BASE_DIR"
}

copy_file() {
    [[ -f "$BASE_DIR/$1" ]] || { err "Source not found: $1"; return 1; }
    cp -v "$BASE_DIR/$1" "$BASE_DIR/$2" && ok "Copied $1 -> $2" && log "COPY $1 $2"
}

move_file() {
    [[ -f "$BASE_DIR/$1" ]] || { err "Source not found: $1"; return 1; }
    mv -v "$BASE_DIR/$1" "$BASE_DIR/$2" && ok "Moved $1 -> $2" && log "MOVE $1 $2"
}

delete_file() {
    [[ -f "$BASE_DIR/$1" ]] || { err "File not found: $1"; return 1; }
    rm -v "$BASE_DIR/$1" && ok "Deleted $1" && log "DELETE $1"
}

search_file() {
    title "Search results for '$1'"
    find "$BASE_DIR" -iname "*$1*" -not -path "$BACKUP_DIR/*" 2>/dev/null
    log "SEARCH $1"
}

disk_usage() {
    title "Disk usage"
    du -sh "$BASE_DIR"
    df -h / | awk 'NR==1 || NR==2'
    log "DISK_USAGE"
}

# ---------------- PERMISSIONS ----------------

show_permissions() {
    [[ -e "$BASE_DIR/$1" ]] || { err "Not found: $1"; return 1; }
    title "Permissions of $1"
    stat -c $'Name: %n\nOctal: %a\nSymbolic: %A\nOwner: %U\nGroup: %G\nSize: %s bytes' "$BASE_DIR/$1"
    log "SHOW_PERM $1"
}

change_permissions() {
    [[ -e "$BASE_DIR/$1" ]] || { err "Not found: $1"; return 1; }
    [[ "$2" =~ ^[0-7]{3,4}$ ]] || { err "Mode must be octal like 644 or 755"; return 1; }
    chmod "$2" "$BASE_DIR/$1" && ok "Permissions of $1 set to $2" && log "CHMOD $1 $2"
}

# ---------------- SECURITY ----------------

secure_file() {   # owner-only access (600)
    [[ -f "$BASE_DIR/$1" ]] || { err "Not found: $1"; return 1; }
    chmod 600 "$BASE_DIR/$1" && ok "$1 is now private (rw-------)" && log "SECURE $1"
}

scan_world_writable() {
    title "World-writable files (security risk)"
    local r
    r=$(find "$BASE_DIR" -type f -perm -o+w 2>/dev/null)
    if [[ -z "$r" ]]; then ok "No world-writable files found"
    else warn "Risky files found:"; echo "$r"; fi
    log "SCAN_WORLD_WRITABLE"
}

fix_world_writable() {
    title "Fixing world-writable files"
    local n=0
    while IFS= read -r f; do
        chmod o-w "$f" && echo "fixed: $f" && n=$((n+1))
    done < <(find "$BASE_DIR" -type f -perm -o+w 2>/dev/null)
    ok "$n file(s) fixed"
    log "FIX_WORLD_WRITABLE $n"
}

scan_suid() {
    title "SUID files on system (first 10)"
    find /usr/bin /usr/sbin -perm -4000 -type f 2>/dev/null | head -10
    log "SCAN_SUID"
}

# ---------------- INTEGRITY ----------------

make_baseline() {
    title "Creating integrity baseline (SHA-256)"
    ( cd "$BASE_DIR" && find . -maxdepth 1 -type f ! -name 'hashes.sha256' ! -name 'lfmss.log' -exec sha256sum {} + > "$HASH_DB" )
    cat "$HASH_DB"
    ok "Baseline saved: $HASH_DB"
    log "BASELINE"
}

check_integrity() {
    title "Checking file integrity"
    [[ -f "$HASH_DB" ]] || { err "No baseline. Run: $0 baseline"; return 1; }
    if ( cd "$BASE_DIR" && sha256sum -c "$HASH_DB" 2>&1 ); then
        ok "All files are unchanged"
    else
        warn "Some files were modified or missing!"
    fi
    log "INTEGRITY_CHECK"
}

# ---------------- BACKUP ----------------

backup() {
    local name="backup_$(date +%Y%m%d_%H%M%S).tar.gz"
    title "Creating backup"
    tar --exclude='backups' -czf "$BACKUP_DIR/$name" -C "$BASE_DIR" . && ok "Backup created: $BACKUP_DIR/$name"
    ls -lh "$BACKUP_DIR/$name"
    log "BACKUP $name"
}

list_backups() {
    title "Available backups"
    ls -1 "$BACKUP_DIR" 2>/dev/null || echo "(none)"
}

restore_latest() {
    local latest
    latest=$(ls -1t "$BACKUP_DIR"/*.tar.gz 2>/dev/null | head -1)
    [[ -z "$latest" ]] && { err "No backup found"; return 1; }
    title "Restoring $latest"
    tar -xzf "$latest" -C "$BASE_DIR" && ok "Restore complete" && log "RESTORE $latest"
}

# ---------------- SYSTEM SECURITY INFO ----------------

user_info() {
    title "Current user information"
    echo "User   : $(whoami)"
    echo "UID    : $(id -u)"
    echo "Groups : $(id -Gn)"
    echo "Home   : $HOME"
    echo "Shell  : $SHELL"
    log "USER_INFO"
}

login_history() {
    title "Recent logins"
    last -n 5 2>/dev/null | head -6 || echo "(not available)"
    log "LOGIN_HISTORY"
}

show_log() {
    title "Activity log (last 15 entries)"
    tail -n 15 "$LOG_FILE"
}

# ---------------- HELP / MENU ----------------

usage() {
cat <<EOF
${BOLD}Linux File Management and Security System${RESET}
Usage: $0 <command> [args]

File management:
  create <name> [text]     list     copy <src> <dst>     move <src> <dst>
  delete <name>            search <word>                 disk
Permissions:
  perm <name>              chmod <name> <octal>          secure <name>
Security:
  scan                     fix                           suid
  baseline                 verify
Backup:
  backup                   backups                       restore
System:
  user    logins    log    menu    help
EOF
}

menu() {
    while true; do
        echo
        echo "${BOLD}${CYAN}===== LINUX FILE MANAGEMENT & SECURITY SYSTEM =====${RESET}"
        echo " 1) Create file          8) Scan world-writable"
        echo " 2) List files           9) Fix world-writable"
        echo " 3) Copy file           10) Create integrity baseline"
        echo " 4) Move file           11) Check integrity"
        echo " 5) Delete file         12) Backup"
        echo " 6) Search file         13) Restore latest backup"
        echo " 7) Change permission   14) View log"
        echo " 0) Exit"
        read -rp "Choose option: " c
        case $c in
            1) read -rp "File name: " a; create_file "$a" ;;
            2) list_files ;;
            3) read -rp "Source: " a; read -rp "Destination: " b; copy_file "$a" "$b" ;;
            4) read -rp "Source: " a; read -rp "Destination: " b; move_file "$a" "$b" ;;
            5) read -rp "File name: " a; delete_file "$a" ;;
            6) read -rp "Keyword: " a; search_file "$a" ;;
            7) read -rp "File name: " a; read -rp "Mode (e.g. 644): " b; change_permissions "$a" "$b" ;;
            8) scan_world_writable ;;
            9) fix_world_writable ;;
            10) make_baseline ;;
            11) check_integrity ;;
            12) backup ;;
            13) restore_latest ;;
            14) show_log ;;
            0) echo "Goodbye!"; break ;;
            *) err "Invalid option" ;;
        esac
    done
}

# ---------------- MAIN ----------------
init
cmd="${1:-menu}"; shift || true
case "$cmd" in
    create)  create_file "$@" ;;
    list)    list_files ;;
    copy)    copy_file "$@" ;;
    move)    move_file "$@" ;;
    delete)  delete_file "$@" ;;
    search)  search_file "$@" ;;
    disk)    disk_usage ;;
    perm)    show_permissions "$@" ;;
    chmod)   change_permissions "$@" ;;
    secure)  secure_file "$@" ;;
    scan)    scan_world_writable ;;
    fix)     fix_world_writable ;;
    suid)    scan_suid ;;
    baseline) make_baseline ;;
    verify)  check_integrity ;;
    backup)  backup ;;
    backups) list_backups ;;
    restore) restore_latest ;;
    user)    user_info ;;
    logins)  login_history ;;
    log)     show_log ;;
    menu)    menu ;;
    help|-h|--help) usage ;;
    *) err "Unknown command: $cmd"; usage; exit 1 ;;
esac
