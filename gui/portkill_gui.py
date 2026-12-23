#!/usr/bin/env python3
"""portkill GUI: a window that lists the ports in use and frees them.

Run it with:  make gui   (or: python3 gui/portkill_gui.py)

All the real work is done by the portkill script, through portkill_core.
"""

import os
import queue
import subprocess
import sys
import threading
import time
import webbrowser

import tkinter as tk
from tkinter import messagebox, ttk

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import portkill_core as core  # noqa: E402

REFRESH_MS = 5000  # update the list every 5 seconds

COLUMNS = [
    # key, heading, width
    ("port", "Port", 70),
    ("program", "Program", 160),
    ("folder", "Folder", 330),
    ("uptime", "Running", 90),
    ("pid", "PID", 80),
]


class App:
    def __init__(self, root, portkill):
        self.root = root
        self.portkill = portkill
        self.ports = []      # everything from the last refresh
        self.rows = {}       # table row id -> Port
        self.busy = False    # a kill is in progress
        self.sort_key, self.sort_reverse = "port", False

        # Slow work (lsof, kill) runs in a background thread so the window
        # never freezes. Tkinter isn't thread-safe, so the threads put their
        # results on this queue and the main thread picks them up.
        self.results = queue.Queue()

        root.title("portkill")
        root.geometry("820x460")
        root.minsize(640, 320)
        self._build()

        self.refresh()
        root.after(100, self._check_results)
        root.after(REFRESH_MS, self._auto_refresh)

    # ---------- layout ----------

    def _build(self):
        top = ttk.Frame(self.root, padding=(12, 12, 12, 6))
        top.pack(fill="x")

        ttk.Label(top, text="Port:").pack(side="left")
        self.port_var = tk.StringVar()
        entry = ttk.Entry(top, textvariable=self.port_var, width=8)
        entry.pack(side="left", padx=(4, 6))
        entry.bind("<Return>", lambda e: self.free_typed_port())
        ttk.Button(top, text="Free port", command=self.free_typed_port).pack(side="left")

        self.show_system = tk.BooleanVar(value=False)
        ttk.Checkbutton(top, text="Show system apps", variable=self.show_system,
                        command=self._redraw).pack(side="right")
        ttk.Button(top, text="Refresh", command=self.refresh).pack(side="right", padx=8)

        middle = ttk.Frame(self.root, padding=(12, 0))
        middle.pack(fill="both", expand=True)
        self.tree = ttk.Treeview(middle, columns=[c[0] for c in COLUMNS],
                                 show="headings", selectmode="browse")
        for key, heading, width in COLUMNS:
            self.tree.heading(key, text=heading, command=lambda k=key: self.sort_by(k))
            self.tree.column(key, width=width, anchor="w", stretch=(key == "folder"))
        scrollbar = ttk.Scrollbar(middle, orient="vertical", command=self.tree.yview)
        self.tree.configure(yscrollcommand=scrollbar.set)
        self.tree.pack(side="left", fill="both", expand=True)
        scrollbar.pack(side="right", fill="y")
        self.tree.bind("<<TreeviewSelect>>", lambda e: self._update_buttons())
        self.tree.bind("<Double-1>", lambda e: self.kill_selected())

        bottom = ttk.Frame(self.root, padding=12)
        bottom.pack(fill="x")
        self.kill_button = ttk.Button(bottom, text="Kill", command=self.kill_selected)
        self.force_button = ttk.Button(bottom, text="Force kill",
                                       command=lambda: self.kill_selected(force=True))
        self.browser_button = ttk.Button(bottom, text="Open in browser", command=self.open_browser)
        self.folder_button = ttk.Button(bottom, text="Show folder", command=self.open_folder)
        for button in (self.kill_button, self.force_button, self.browser_button, self.folder_button):
            button.pack(side="left", padx=(0, 6))

        self.status = tk.StringVar(value="Loading...")
        ttk.Label(bottom, textvariable=self.status, foreground="gray").pack(side="right")
        self._update_buttons()

    # ---------- background work ----------

    def _in_background(self, work, done):
        """Run work() in a thread, then done(result) on the main thread."""
        def run():
            try:
                result = work()
            except Exception as error:  # show it rather than crash the window
                result = error
            self.results.put((done, result))
        threading.Thread(target=run, daemon=True).start()

    def _check_results(self):
        while not self.results.empty():
            done, result = self.results.get()
            done(result)
        self.root.after(100, self._check_results)

    def _auto_refresh(self):
        if not self.busy:
            self.refresh()
        self.root.after(REFRESH_MS, self._auto_refresh)

    # ---------- the list ----------

    def refresh(self):
        self._in_background(lambda: core.list_ports(self.portkill), self._loaded)

    def _loaded(self, result):
        if isinstance(result, Exception):
            self.status.set("Couldn't list ports: {}".format(result))
            return
        self.ports = result
        self._redraw()

    def _redraw(self):
        selected = self._selected()
        keep = (selected.port, selected.pid) if selected else None

        shown = [p for p in self.ports if p.is_dev or self.show_system.get()]
        shown.sort(key=self._sort_value, reverse=self.sort_reverse)

        self.tree.delete(*self.tree.get_children())
        self.rows = {}
        for p in shown:
            row = self.tree.insert("", "end", values=(
                p.port, p.program or "?", self._short_folder(p.folder), p.uptime, p.pid))
            self.rows[row] = p
            if (p.port, p.pid) == keep:
                self.tree.selection_set(row)

        dev_count = len({p.port for p in self.ports if p.is_dev})
        if not self.busy:
            self.status.set("{} dev server(s) · updated {}".format(
                dev_count, time.strftime("%H:%M:%S")))
        self._update_buttons()

    def sort_by(self, key):
        if self.sort_key == key:
            self.sort_reverse = not self.sort_reverse
        else:
            self.sort_key, self.sort_reverse = key, False
        self._redraw()

    def _sort_value(self, p):
        value = getattr(p, self.sort_key)
        return value if isinstance(value, int) else value.lower()

    @staticmethod
    def _short_folder(folder):
        home = os.path.expanduser("~")
        if folder.startswith(home):
            return "~" + folder[len(home):]
        return folder

    def _selected(self):
        selection = self.tree.selection()
        return self.rows.get(selection[0]) if selection else None

    def _update_buttons(self):
        p = self._selected()
        can_kill = "!disabled" if p and not self.busy else "disabled"
        is_dev = "!disabled" if p and p.is_dev else "disabled"
        self.kill_button.state([can_kill])
        self.force_button.state([can_kill])
        self.browser_button.state([is_dev])
        self.folder_button.state([is_dev])

    # ---------- actions ----------

    def kill_selected(self, force=False):
        p = self._selected()
        if not p or self.busy:
            return
        what = "Force kill" if force else "Kill"
        details = "\n\nFolder: {}".format(self._short_folder(p.folder)) if p.is_dev else ""
        if messagebox.askyesno("portkill", "{} {} on port {}?{}".format(
                what, p.program or "this process", p.port, details)):
            self._free(p.port, force)

    def free_typed_port(self):
        text = self.port_var.get().strip()
        if not text.isdigit() or not 1 <= int(text) <= 65535:
            messagebox.showerror("portkill", "Enter a port number from 1 to 65535.")
            return
        port = int(text)
        users = [p for p in self.ports if p.port == port]
        if not users:
            self.status.set("Nothing running on port {}".format(port))
            return
        names = ", ".join(sorted({p.program or "?" for p in users}))
        if messagebox.askyesno("portkill", "Kill {} on port {}?".format(names, port)):
            self._free(port, force=False)

    def _free(self, port, force):
        self.busy = True
        self.status.set("Freeing port {}...".format(port))
        self._update_buttons()
        self._in_background(lambda: core.free_port(self.portkill, port, force),
                            self._freed)

    def _freed(self, result):
        self.busy = False
        if isinstance(result, Exception):
            ok, message = False, str(result)
        else:
            ok, message = result
        self.status.set(message)
        if not ok:
            messagebox.showwarning("portkill", message)
        self.refresh()

    def open_browser(self):
        p = self._selected()
        if p:
            webbrowser.open("http://localhost:{}".format(p.port))

    def open_folder(self):
        p = self._selected()
        if not p or not p.is_dev:
            return
        if sys.platform == "darwin":
            subprocess.Popen(["open", p.folder])
        elif sys.platform.startswith("win"):
            os.startfile(p.folder)  # type: ignore[attr-defined]
        else:
            subprocess.Popen(["xdg-open", p.folder])


def main():
    portkill = core.find_portkill()
    root = tk.Tk()
    if not portkill:
        root.withdraw()
        messagebox.showerror("portkill", "Couldn't find the portkill script.\n\n"
                             "Keep this GUI inside the portkill folder, "
                             "or install portkill with 'make install'.")
        return 1
    App(root, portkill)
    root.mainloop()
    return 0


if __name__ == "__main__":
    sys.exit(main())
