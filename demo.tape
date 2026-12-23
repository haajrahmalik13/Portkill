# Records demo.gif for the README.  Run with:  vhs demo.tape
# The GIF shows your username and process details, so check it before publishing.

Output demo.gif
Set FontSize 18
Set Width 1100
Set Height 600
Set Padding 24
Set TypingSpeed 60ms

# start a fake app on port 3000, off camera
Hide
Type "mkdir -p /tmp/my-shop && (cd /tmp/my-shop && python3 -m http.server 3000 --bind 127.0.0.1 >/dev/null 2>&1 &) && sleep 1 && clear"
Enter
Sleep 2s
Show

Type "./portkill 3000"
Sleep 500ms
Enter
Sleep 2s
Type "y"
Sleep 500ms
Enter
Sleep 3s
