#!/bin/bash

# ask for the port
read -p "What port will you use? " port

# make sure they actually typed something
if [ -z "$port" ]; then
    echo "you didn't enter a port"
    exit 1
fi

# find PIDs *listening* on the port (not things connected to it)
pids=$(lsof -t -iTCP:"$port" -sTCP:LISTEN)

# nothing found? say so and stop
if [ -z "$pids" ]; then
    echo "nothing running on port $port"
    exit 0
fi

# count them and show what's using it
count=$(echo "$pids" | wc -l | tr -d ' ')
echo "found $count process(es) on port $port:"
lsof -iTCP:"$port" -sTCP:LISTEN

# ask before killing
read -p "Kill them? (y/n) " answer
if [ "$answer" != "y" ]; then
    echo "ok, not killing anything"
    exit 0
fi

# ask each one nicely first (SIGTERM)
for pid in $pids; do
    kill "$pid"
done

sleep 1

# check each one; force-kill any that are still alive
for pid in $pids; do
    if kill -0 "$pid" 2>/dev/null; then
        echo "$pid didn't stop, forcing it..."
        kill -9 "$pid"
    fi
done

echo "port $port is free"