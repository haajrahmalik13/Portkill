#!/usr/bin/env bash
#
# portkill menu bar plugin for SwiftBar (https://swiftbar.app) or xbar.
# Shows the ports in use in your menu bar, with one-click Kill.
# The "10s" in the file name tells the menu bar app to refresh every 10 seconds.
#
# All the real work is done by the portkill script; this only builds the menu.
#
# <xbar.title>portkill</xbar.title>
# <xbar.desc>See what's using your ports and kill it from the menu bar.</xbar.desc>
# <xbar.dependencies>bash,lsof,portkill</xbar.dependencies>
# <swiftbar.hideRunInTerminal>true</swiftbar.hideRunInTerminal>
# <swiftbar.hideDisablePlugin>true</swiftbar.hideDisablePlugin>

# Menu bar apps start plugins with a bare PATH, and lsof lives in /usr/sbin.
export PATH="/usr/local/bin:/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

# ---------- find this file's real location (it's usually a symlink) ----------
src="${BASH_SOURCE[0]}"
while [ -L "$src" ]; do
    target=$(readlink "$src")
    case "$target" in
        /*) src="$target" ;;
        *)  src="$(dirname "$src")/$target" ;;
    esac
done
here=$(cd "$(dirname "$src")" && pwd)
self="$here/$(basename "$src")"

# ---------- find portkill: $PORTKILL, this repo, or installed ----------
portkill=""
for candidate in "${PORTKILL:-}" "$here/../portkill" "$(command -v portkill 2>/dev/null)"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
        portkill="$(cd "$(dirname "$candidate")" && pwd)/$(basename "$candidate")"
        break
    fi
done

if [ -z "$portkill" ]; then
    echo "portkill ⚠︎"
    echo "---"
    echo "Couldn't find the portkill script."
    echo "Install it with 'sudo make install', or keep this plugin inside the portkill folder."
    exit 0
fi

notify() {
    osascript -e 'on run argv' \
              -e 'display notification (item 1 of argv) with title "portkill"' \
              -e 'end run' "$1" >/dev/null 2>&1
}

# ---------- action mode: the menu calls this script back to kill a port ----------
# e.g. portkill.10s.sh kill 3000   or   portkill.10s.sh force 3000
if [ "${1:-}" = "kill" ] || [ "${1:-}" = "force" ]; then
    if [ "$1" = "force" ]; then
        result=$(NO_COLOR=1 "$portkill" --yes --force "$2" 2>&1)
    else
        result=$(NO_COLOR=1 "$portkill" --yes "$2" 2>&1)
    fi
    case "$result" in
        *"couldn't kill"*)
            # the process belongs to another user or the system
            notify "Port $2 needs admin rights. In a terminal, run: sudo portkill $2"
            ;;
        *)
            # the last line is the verdict: "port 3000 is free" / "... still in use"
            notify "$(printf '%s\n' "$result" | tail -n 1 | sed 's/^portkill: //')"
            ;;
    esac
    exit 0
fi

# ---------- menu mode: build the menu ----------

lines=$("$portkill" --list --plain 2>/dev/null)

# Split rows into dev servers (started from a real folder) and everything
# else (system services and apps, whose folder is just "/").
dev=""
other=""
while IFS=$'\t' read -r port pid name uptime folder; do
    [ -z "$port" ] && continue
    row="$port"$'\t'"$pid"$'\t'"$name"$'\t'"$uptime"$'\t'"$folder"
    case "$folder" in
        -|/) other="$other$row"$'\n' ;;
        *)   dev="$dev$row"$'\n' ;;
    esac
done <<EOF
$lines
EOF

count_ports() {
    printf '%s' "$1" | cut -f1 | sort -u | grep -c .
}

# Print one menu entry with its submenu. $1 = row, $2 = depth prefix ("" or "--")
menu_entry() {
    local port pid name uptime folder label p="$2"
    IFS=$'\t' read -r port pid name uptime folder <<EOF
$1
EOF
    label="$name"
    case "$folder" in
        -|/) ;;
        *) label="$name — $(basename "$folder")" ;;
    esac

    echo "$p:$port  $label | font=Menlo size=13"
    echo "$p--Kill | shell=\"$self\" param1=kill param2=$port terminal=false refresh=true"
    echo "$p--Force kill | shell=\"$self\" param1=force param2=$port terminal=false refresh=true alternate=true"
    case "$folder" in
        -|/) ;;
        *)
            echo "$p--Open in browser | href=http://localhost:$port"
            echo "$p--Show folder in Finder | shell=/usr/bin/open param1=\"$folder\" terminal=false"
            ;;
    esac
    echo "$p-----"
    echo "$p--PID $pid · running $uptime | disabled=true"
    case "$folder" in -|/) ;; *) echo "$p--$folder | disabled=true" ;; esac
}

# --- the menu bar title: how many dev servers are running ---
echo "$(count_ports "$dev") | sfimage=bolt.horizontal.circle"
echo "---"

if [ -n "$dev" ]; then
    echo "Dev servers | disabled=true size=11"
    printf '%s' "$dev" | while IFS= read -r row; do menu_entry "$row" ""; done
else
    echo "No dev servers running | disabled=true"
fi

if [ -n "$other" ]; then
    echo "---"
    echo "Other apps & services ($(count_ports "$other"))"
    printf '%s' "$other" | while IFS= read -r row; do menu_entry "$row" "--"; done
fi

echo "---"
echo "Hold ⌥ Option to force kill | disabled=true size=11"
echo "Refresh | refresh=true"
