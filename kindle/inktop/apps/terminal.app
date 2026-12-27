# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=Terminal
icon=terminal.svg
order=50
cell=3.5
needs=/var/local/kmc/bin/kpm
run=/var/local/kmc/bin/kpm launch kterm
