#!/bin/bash

# ask for the port
read -p "What port will you use? " port

# make sure they actually typed something
if [ -z "$port" ]; then
    echo "you didn't enter a port"
    exit 1
fi

# find the PID using that port (-t = only the PID, -i = network)
pid=$(lsof -t -i :"$port")

# nothing found? say so and stop
if [ -z "$pid" ]; then
 echo "nothing running on port $port"
    exit 0
fi

# show what's using it
echo "found process $pid on port $port:"
lsof -i :"$port"

# ask before killing
read -p "Kill it? (y/n) " answer
if [ "$answer" != "y" ]; then
    echo "ok, not killing it"
    exit 0
fi

# ask nicely first (SIGTERM)
kill $pid
sleep 1

# still alive? force it (SIGKILL)
if kill -0 $pid 2>/dev/null; then
    echo "didn't stop, forcing it..."
    kill -9 $pid
fi

echo "port $port is free"