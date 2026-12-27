# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=Files
icon=files.svg
order=30
cell=3.3
needs=/mnt/us/inktop/files/files.lua
run=sh /mnt/us/inktop/app.sh files
