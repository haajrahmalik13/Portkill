# portkill

A small bash script that frees up a port. It finds the processes listening on the port, shows you what they are, and kills them once you confirm.

Handy for the classic "port 3000 is already in use" error.

## Requirements

- macOS or Linux
- `bash`
- `lsof` (comes with macOS; on Linux install it with your package manager, e.g. `sudo apt install lsof`)

## Install

```bash
git clone <your-repo-url>
cd portkill
chmod +x portkill.sh
```

## Usage

```bash
./portkill.sh 3000      # free port 3000
./portkill.sh           # asks which port to free
./portkill.sh --list    # show every port in use
```

### Freeing a port

```
$ ./portkill.sh 3000
found 1 process(es) on port 3000:

  PID:     12345
  Program: node
  User:    you
  Command: node server.js

Kill them? (y/n) y
port 3000 is free
```

Answer anything other than `y` and nothing is killed.

### Listing ports in use

```
$ ./portkill.sh --list
ports in use:
COMMAND   PID  USER   FD   TYPE  DEVICE  SIZE/OFF  NODE  NAME
node    12345  you    23u  IPv6  0x...        0t0   TCP  *:3000 (LISTEN)
Python  23456  you     4u  IPv4  0x...        0t0   TCP  127.0.0.1:8000 (LISTEN)
```

## Features

- **Port as an argument or a prompt.** Pass the port on the command line, or run it with no arguments and it asks.
- **Input checking.** Anything that isn't a number is rejected.
- **Only kills the server.** It targets processes *listening* on the port, so a browser or other client that's just connected to it is left alone.
- **Handles several processes on one port.** Each is shown and killed separately.
- **Shows what you're killing.** The program name, owner, and full command, not just a PID.
- **Safety checks:**
  - refuses to kill PID 1 (the core system process)
  - refuses to kill itself
  - asks you to type `yes` before killing anything owned by `root`
- **Clean shutdown first.** It sends a normal `kill` (SIGTERM), waits a second, and only force-kills (`kill -9`, SIGKILL) whatever is still running.
- **Checks the result.** It looks at the port again before telling you it's free.

## How it works

1. Finds the PIDs listening on the port with `lsof -t -iTCP:<port> -sTCP:LISTEN`.
2. Looks up each one's details with `ps`.
3. Runs the safety checks and asks you to confirm.
4. Sends SIGTERM to each process, waits a second, and sends SIGKILL to any that didn't stop.
5. Checks the port again and reports whether it's free.

## Notes

- To kill processes owned by another user or the system, run it with `sudo`:
  ```bash
  sudo ./portkill.sh 3000
  ```
- Force-killing gives the program no chance to save its work, so the script only does it when a normal kill doesn't work.
- Only TCP ports are checked.
