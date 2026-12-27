# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=Browser
icon=browser.svg
order=20
cell=3.2
# Our own light browser. Where it is not installed, the tile opens Amazon's
run=if [ -f /mnt/us/inktop/browser/browser.lua ]; then exec sh /mnt/us/inktop/app.sh browser; else lipc-set-prop com.lab126.appmgrd start "app://com.lab126.browser?view=https://lite.duckduckgo.com/lite/"; fi
