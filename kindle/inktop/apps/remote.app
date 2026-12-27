# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=Remote
icon=remote.svg
order=60
cell=3.6
needs=/mnt/us/inktop/ui/remote.lua
run=sh /mnt/us/inktop/ui/open.sh remote
