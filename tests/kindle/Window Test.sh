#!/bin/sh
# Name: Window Test
# Author: inktop
# DontUseFBInk
# One window with a Close button, to measure it. Changes no settings. The numbers go to /tmp/inktop-window.log.
# Never installed. To use it: copy this to documents/ and window-test.lua to inktop/ui/ on the drive. Uninstalling removes both.
# Runs from a copy in /tmp: that leaves /mnt/us free for the laptop, and keeps KOReader's own libraries out of the window.
START="$(cut -d' ' -f1 /proc/uptime)"
T=/tmp/inktop-ui
mkdir -p "$T" && cp /mnt/us/koreader/luajit /mnt/us/inktop/ui/*.lua "$T/" || exit 1
chmod 700 "$T/luajit"
cd /
export DISPLAY=:0
rm -f "$T/dark-events"; touch "$T/open"
while [ -e "$T/open" ]; do              # note each switch of dark mode; ends within 5 seconds after the window
    lipc-wait-event -s 5 com.lab126.winmgr nightModeStateChanged >> "$T/dark-events" 2>/dev/null || sleep 1
done &
"$T/luajit" "$T/window-test.lua" page "$START" 2>> /tmp/inktop-window.log
RESULT=$?
rm -f "$T/open"
echo "$(cut -d' ' -f1 /proc/uptime) page ended with $RESULT" >> /tmp/inktop-window.log
