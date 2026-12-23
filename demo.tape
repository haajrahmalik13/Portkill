# Records demo.gif for the README.  Run with:  vhs demo.tape
# Check the GIF before publishing: it shows real process details.

Output demo.gif
Set Shell "bash"
Set FontSize 18
Set Width 1100
Set Height 420
Set Padding 24
Set TypingSpeed 55ms

# off camera: a simple prompt, no job messages from bash, and a small web
# server for an app called "my-shop" on port 3000 (Ruby's one-liner server,
# since its command line is short and readable)
Hide
Type `set +m; export PS1='$ ' PATH="$HOME/.local/bin:$PATH"; mkdir -p /tmp/my-shop; (cd /tmp/my-shop && ruby -run -e httpd . -p 3000 -b 127.0.0.1 >/dev/null 2>&1 &); sleep 2; clear`
Enter
Sleep 3s
Show

# what's on port 3000? kill it
Type "portkill 3000"
Sleep 600ms
Enter
Sleep 2.5s
Type "y"
Sleep 500ms
Enter
Sleep 2.5s

# run it again: the port is free
Type "portkill 3000"
Sleep 500ms
Enter
Sleep 3s
