#!/usr/bin/env bats
#
# Tests for portkill. Run with: make test   (or: bats test)
# Each test that needs something listening starts test/listen.py on a random port.

PORTKILL="$BATS_TEST_DIRNAME/../portkill"

setup() {
    SERVER_PIDS=""
}

teardown() {
    for pid in $SERVER_PIDS; do
        kill "$pid" 2>/dev/null || true
    done
}

listening_on() {
    lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1
}

# Pick a random port that nothing is using.
free_port() {
    local p
    while :; do
        p=$((20000 + RANDOM % 20000))
        listening_on "$p" || { echo "$p"; return; }
    done
}

# Start a test server on port $1 (from folder $2, if given) and wait until it listens.
start_server() {
    local log="$BATS_TEST_TMPDIR/server-$1.log" pid
    (cd "${2:-$BATS_TEST_TMPDIR}" && exec python3 "$BATS_TEST_DIRNAME/listen.py" "$1") \
        >"$log" 2>&1 3>&- &
    pid=$!
    SERVER_PIDS="$SERVER_PIDS $pid"
    disown "$pid" 2>/dev/null || true
    for _ in $(seq 100); do  # up to 10s: a cold Python start can be slow
        listening_on "$1" && return 0
        sleep 0.1
    done
    {
        echo "server on port $1 never started"
        echo "--- server output:"; cat "$log"
        echo "--- server process:"; ps -p "$pid" -o pid=,stat=,command= || echo "(not running)"
        echo "--- lsof on port $1:"; lsof -nP -iTCP:"$1" || echo "(nothing)"
    } >&2
    return 1
}

# ---------- usage and input checking ----------

@test "--help prints usage" {
    run "$PORTKILL" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "--version prints the version" {
    run "$PORTKILL" --version
    [ "$status" -eq 0 ]
    [[ "$output" == "portkill "* ]]
}

@test "rejects a port that isn't a number" {
    run "$PORTKILL" abc
    [ "$status" -eq 2 ]
    [[ "$output" == *"isn't a valid port"* ]]
}

@test "rejects ports out of range" {
    run "$PORTKILL" 0
    [ "$status" -eq 2 ]
    run "$PORTKILL" 70000
    [ "$status" -eq 2 ]
}

@test "rejects unknown options" {
    run "$PORTKILL" --bogus
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown option"* ]]
}

@test "no port and no terminal prints usage instead of prompting" {
    run "$PORTKILL" </dev/null
    [ "$status" -eq 2 ]
    [[ "$output" == *"Usage:"* ]]
}

# ---------- freeing ports ----------

@test "reports a free port and exits 0" {
    port=$(free_port)
    run "$PORTKILL" "$port"
    [ "$status" -eq 0 ]
    [[ "$output" == *"nothing running on port $port"* ]]
}

@test "--yes kills the process on a port" {
    port=$(free_port)
    start_server "$port"
    run "$PORTKILL" --yes "$port"
    [ "$status" -eq 0 ]
    [[ "$output" == *"port $port is free"* ]]
    ! listening_on "$port"
}

@test "answering no leaves the process running" {
    port=$(free_port)
    start_server "$port"
    run bash -c "echo n | '$PORTKILL' $port"
    [ "$status" -eq 1 ]
    [[ "$output" == *"left port $port alone"* ]]
    listening_on "$port"
}

@test "--force kills the process on a port" {
    port=$(free_port)
    start_server "$port"
    run "$PORTKILL" --force --yes "$port"
    [ "$status" -eq 0 ]
    ! listening_on "$port"
}

@test "frees several ports in one go" {
    port1=$(free_port)
    start_server "$port1"
    port2=$(free_port)
    start_server "$port2"
    run "$PORTKILL" -y "$port1" "$port2"
    [ "$status" -eq 0 ]
    ! listening_on "$port1"
    ! listening_on "$port2"
}

@test "shows the folder the process was started from" {
    port=$(free_port)
    mkdir -p "$BATS_TEST_TMPDIR/my-test-app"
    start_server "$port" "$BATS_TEST_TMPDIR/my-test-app"
    run bash -c "echo n | '$PORTKILL' $port"
    [[ "$output" == *"my-test-app"* ]]
}

# ---------- listing ----------

@test "--list shows a listening port" {
    port=$(free_port)
    start_server "$port"
    run "$PORTKILL" --list
    [ "$status" -eq 0 ]
    [[ "$output" == *"PORT"* ]]
    [[ "$output" == *"$port"* ]]
}

@test "--list --plain prints tab-separated rows with the full folder" {
    port=$(free_port)
    mkdir -p "$BATS_TEST_TMPDIR/plain-app"
    start_server "$port" "$BATS_TEST_TMPDIR/plain-app"
    run "$PORTKILL" --list --plain
    [ "$status" -eq 0 ]
    row=$(printf '%s\n' "$output" | awk -F'\t' -v p="$port" '$1 == p')
    [ -n "$row" ]
    [ "$(printf '%s' "$row" | awk -F'\t' '{ print NF }')" -eq 5 ]
    [[ "$row" == *"/plain-app" ]]
}

# ---------- menu bar plugin ----------

@test "menu bar plugin lists a dev server with a Kill action" {
    port=$(free_port)
    mkdir -p "$BATS_TEST_TMPDIR/menu-app"
    start_server "$port" "$BATS_TEST_TMPDIR/menu-app"
    run "$BATS_TEST_DIRNAME/../menubar/portkill.10s.sh"
    [ "$status" -eq 0 ]
    [[ "$output" == *":$port  "*"menu-app"* ]]
    [[ "$output" == *"param1=kill param2=$port "* ]]
}

@test "combined short flags work (-yf)" {
    port=$(free_port)
    start_server "$port"
    run "$PORTKILL" -yf "$port"
    [ "$status" -eq 0 ]
    ! listening_on "$port"
}

# ---------- desktop app launcher ----------

@test "portkill-gui --check finds the window code and a Python" {
    run "$BATS_TEST_DIRNAME/../portkill-gui" --check
    if [ "$status" -ne 0 ] && [[ "$output" == *"Tkinter"* ]]; then
        skip "no Python with Tkinter on this machine"
    fi
    [ "$status" -eq 0 ]
    [[ "$output" == *"gui/portkill_gui.py"* ]]
}

@test "doesn't show the owner of your own processes" {
    port=$(free_port)
    start_server "$port"
    run bash -c "echo n | '$PORTKILL' $port"
    [[ "$output" != *"user:"* ]]
}
