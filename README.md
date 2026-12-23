# portkill

A small bash script that frees up a port. It finds the process using the port, shows it to you, and kills it once you confirm.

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
./portkill.sh
```

The script asks which port to free:

```
What port will you use? 3000
found process 12345 on port 3000:
COMMAND   PID   USER   FD   TYPE  ...  NAME
node    12345  you     23u  IPv6  ...  *:3000 (LISTEN)
Kill it? (y/n) y
port 3000 is free
```

Answer anything other than `y` and nothing is killed.

## How it works

1. Finds the process ID (PID) using the port with `lsof -t -i :<port>`.
2. Shows you what it found and asks before doing anything.
3. Sends a normal `kill` (SIGTERM) so the program can shut down cleanly.
4. Waits a second. If the process is still running, it force-kills it with `kill -9` (SIGKILL).

## Notes

- You may need `sudo` to kill processes owned by another user or the system.
- Force-killing (`kill -9`) gives the program no chance to save its work, so the script only does it when a normal kill doesn't work.
