# portkill

[![CI](https://github.com/haajrahmalik13/portkill/actions/workflows/ci.yml/badge.svg)](https://github.com/haajrahmalik13/portkill/actions/workflows/ci.yml)

Find out what's using a port, and free it.

"Port 3000 is already in use", but *which* of your five node apps is it? `portkill` shows you the program, **the project folder it's running from**, and how long it's been up. It shuts it down cleanly once you say yes.

![portkill freeing port 3000](demo.gif)

```
$ portkill 3000
port 3000: 1 process(es) listening

  node (PID 48213)
    folder:   ~/projects/my-shop
    running:  2h 14m
    command:  node server.js

Kill 1 process(es) on port 3000? [y/N] y
port 3000 is free
```

## Features

- **Tells you which app it is.** It shows the project folder and uptime, not just a PID, so you don't kill the wrong `node`. If the process belongs to another user (like `root`), it says so.
- **Docker-aware.** If a container holds the port, it offers to `docker stop` that container instead of killing Docker (which would stop every container).
- **Shuts down cleanly.** It sends SIGTERM first and only uses SIGKILL if the process won't stop. `--force` skips straight to SIGKILL.
- **Only kills the server.** It targets processes *listening* on the port, so your browser tab connected to it survives.
- **Several ports at once:** `portkill 3000 5173 8080`
- **Interactive picker.** Run `portkill` with no port to pick from a numbered list.
- **Script-friendly.** `--yes` skips prompts, and exit codes tell you whether the port ended up free.
- **Safe.** It refuses to kill PID 1 or itself, and asks you to type `yes` before killing a root-owned process.
- **macOS and Linux.** It uses `lsof`, and falls back to `ss` on Linux systems without it.

## Install

```bash
git clone https://github.com/haajrahmalik13/portkill.git
cd portkill
sudo make install          # installs portkill and portkill-gui to /usr/local/bin
```

To install somewhere else, set `PREFIX`, for example `make install PREFIX=~/.local` (make sure `~/.local/bin` is on your PATH).

To remove it: `sudo make uninstall`

**Requirements:** bash, plus `lsof` (built into macOS; `sudo apt install lsof` on Debian/Ubuntu) or `ss`.

## Usage

```bash
portkill 3000              # free port 3000
portkill 3000 5173 8080    # free several ports
portkill                   # pick from a list of ports in use
portkill --list            # show every port in use
portkill -y 3000           # don't ask for confirmation
portkill -f 3000           # kill right away with SIGKILL
```

### Options

| Option | What it does |
|--------|--------------|
| `-l`, `--list` | list every listening port, with program, uptime, and folder |
| `--plain` | with `--list`: tab-separated output for scripts (port, pid, program, uptime, folder) |
| `-y`, `--yes` | don't ask for confirmation |
| `-f`, `--force` | skip the clean shutdown and kill with SIGKILL |
| `-h`, `--help` | show help |
| `-V`, `--version` | show the version |

### Listing ports

```
$ portkill --list
PORT    PID     PROGRAM              UPTIME    FOLDER
3000    48213   node                 2h 14m    ~/projects/my-shop
5173    48990   node                 35m 2s    ~/projects/dashboard
8000    51022   Python               4m 10s    ~/code/api
```

### Exit codes

| Code | Meaning |
|------|---------|
| `0` | every port asked for is free |
| `1` | a port is still in use (you said no, or the kill failed) |
| `2` | bad usage (unknown option or invalid port) |

So you can use it in scripts, for example to clear a port before starting a dev server:

```bash
portkill -y 3000 && npm run dev
```

### Root-owned processes

To kill processes owned by another user or the system, run it with `sudo`:

```bash
sudo portkill 80
```

## Menu bar app (macOS)

See your ports without opening a terminal. The menu bar shows how many dev servers are running. Click it to see each one, and kill it in one click.

```
⚡ 2
───────────────────────────────
Dev servers
:3000  node — my-shop        ▸  Kill
:8000  Python — api          ▸  Open in browser
───────────────────────────────    Show folder in Finder
Other apps & services (3)    ▸     PID 48213 · running 2h 14m
───────────────────────────────
Refresh
```

- **Dev servers** (anything started from a project folder) are listed first. System services and apps are tucked into their own submenu.
- **Kill** frees the port and shows a notification with the result. Hold **⌥ Option** to turn it into **Force kill**.
- **Open in browser** opens `http://localhost:<port>`, and **Show folder in Finder** opens the project folder.
- It refreshes every 10 seconds.

### Setup

1. Install [SwiftBar](https://swiftbar.app) (free): `brew install --cask swiftbar`
2. Open SwiftBar and choose a plugin folder when it asks, for example `~/SwiftBar`.
3. Link the plugin into that folder:
   ```bash
   ln -s "$(pwd)/menubar/portkill.10s.sh" ~/SwiftBar/
   ```

It also works with [xbar](https://xbarapp.com). Link it into xbar's plugin folder instead.

The plugin is a thin layer over the CLI: it builds the menu from `portkill --list --plain` and kills with `portkill --yes <port>`. It finds `portkill` next to itself in this repo, or on your PATH if you ran `make install`.

## Desktop app (Tkinter)

A window for people who'd rather click than type. It works on macOS, Linux and Windows (with WSL or Git Bash).

```bash
portkill-gui               # after make install (or ./portkill-gui from the repo)
```

It opens in the background, so your terminal stays free. It picks a Python with a good Tkinter by itself. To choose one, set `PORTKILL_PYTHON=/path/to/python3`. `portkill-gui --check` shows which Python and files it will use.

- A table of your dev servers with port, program, project folder, uptime and PID. Click a column heading to sort by it.
- **Kill** or **Force kill** the selected row (or double-click it). It always asks first.
- Type a port into the box and press **Free port**.
- **Open in browser** and **Show folder** for the selected server.
- Tick **Show system apps** to include system services and apps.
- It refreshes every 5 seconds, and never freezes while it works.

It needs Python 3.8+ with Tkinter (Tk 8.6). The python.org installer and `brew install python-tk` both include it. Apple's built-in `/usr/bin/python3` ships Tk 8.5, which misbehaves on recent macOS.

Like the menu bar app, it's a thin layer over the CLI: `gui/portkill_core.py` runs `portkill --list --plain` and `portkill --yes <port>`, `gui/portkill_gui.py` is the window, and `portkill-gui` is the launcher.

## How it works

1. Lists listening TCP sockets with `lsof -nP -iTCP -sTCP:LISTEN` (or `ss -tlnp`) and finds the PIDs on your port.
2. Looks up each process's name, owner, command, and uptime with `ps`, and its working folder with `lsof -d cwd` (or `/proc/<pid>/cwd` on Linux).
3. Runs the safety checks, handles Docker separately, and asks you to confirm.
4. Sends SIGTERM, waits up to 3 seconds, then sends SIGKILL to anything still running.
5. Checks the port again and reports whether it's free.

## Development

```bash
brew install bats-core shellcheck    # or: sudo apt install bats shellcheck
make check                           # lint + tests
```

- `make lint` runs [ShellCheck](https://www.shellcheck.net/) on the script.
- `make test` runs the [bats](https://github.com/bats-core/bats-core) test suite in `test/`, then the Python tests for the GUI's core. The tests start small listeners (`test/listen.py`) on random ports and kill them.
- CI runs both on macOS and Ubuntu on every push.
- The demo GIF is recorded with [vhs](https://github.com/charmbracelet/vhs): `vhs demo.tape`

## License

[MIT](LICENSE)
