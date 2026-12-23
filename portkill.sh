#!/bin/bash

# ---------- --list: show every port in use, then stop ----------
if [ "$1" = "--list" ]; then
    echo "ports in use:"
    lsof -iTCP -sTCP:LISTEN -P -n
    exit 0
fi

# ---------- get the port: argument first, otherwise ask ----------
port="$1"
if [ -z "$port" ]; then
    read -p "What port will you use? " port
fi

# must be a number
case "$port" in
    ''|*[!0-9]*)
        echo "'$port' isn't a valid port number"
        exit 1
        ;;
esac

# ---------- find PIDs listening on the port ----------
pids=$(lsof -t -iTCP:"$port" -sTCP:LISTEN)

if [ -z "$pids" ]; then
    echo "nothing running on port $port"
    exit 0
fi

# ---------- show details for each process ----------
count=$(echo "$pids" | wc -l | tr -d ' ')
echo "found $count process(es) on port $port:"
echo

for pid in $pids; do
    name=$(ps -p "$pid" -o comm=)
    owner=$(ps -p "$pid" -o user= | tr -d ' ')
    cmd=$(ps -p "$pid" -o command=)
    echo "  PID:     $pid"
    echo "  Program: $name"
    echo "  User:    $owner"
    echo "  Command: $cmd"
    echo
done

# ---------- safety checks ----------
for pid in $pids; do
    # never kill PID 1 (launchd on Mac, init/systemd on Linux)
    if [ "$pid" -le 1 ]; then
        echo "refusing to kill PID $pid: it's a core system process"
        exit 1
    fi

    # never kill this script itself
    if [ "$pid" -eq $$ ]; then
        echo "refusing to kill myself"
        exit 1
    fi

    # extra warning for processes owned by root (system)
    owner=$(ps -p "$pid" -o user= | tr -d ' ')
    if [ "$owner" = "root" ]; then
        echo "WARNING: PID $pid is owned by root (a system process)"
        read -p "Are you SURE? Type 'yes' to continue: " sure
        if [ "$sure" != "yes" ]; then
            echo "ok, not killing anything"
            exit 0
        fi
    fi
done

# ---------- confirm ----------
read -p "Kill them? (y/n) " answer
if [ "$answer" != "y" ]; then
    echo "ok, not killing anything"
    exit 0
fi

# ---------- kill: nicely first (SIGTERM) ----------
for pid in $pids; do
    if ! kill "$pid" 2>/dev/null; then
        echo "couldn't kill $pid (try: sudo ./portkill.sh $port)"
    fi
done

sleep 1

# ---------- force-kill any still alive (SIGKILL) ----------
for pid in $pids; do
    if kill -0 "$pid" 2>/dev/null; then
        echo "$pid didn't stop, forcing it..."
        kill -9 "$pid" 2>/dev/null
    fi
done

# ---------- check the port really is free ----------
if [ -z "$(lsof -t -iTCP:"$port" -sTCP:LISTEN)" ]; then
    echo "port $port is free"
else
    echo "port $port is still in use"
    exit 1
fis