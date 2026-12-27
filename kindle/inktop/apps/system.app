# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=System
icon=system.svg
order=70
cell=4.1
needs=/mnt/us/inktop/system/system.lua
run=sh /mnt/us/inktop/app.sh system
