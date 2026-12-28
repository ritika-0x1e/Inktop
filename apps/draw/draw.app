# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=Draw
icon=draw-pen.svg
order=100
cell=4.4
needs=/mnt/us/inktop/draw/draw.lua
run=sh /mnt/us/inktop/app.sh draw
