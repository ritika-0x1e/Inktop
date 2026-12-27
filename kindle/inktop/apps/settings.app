# One tile on the home. needs: a file that must exist, or there is no tile. The command runs as root.
name=Settings
icon=settings.svg
order=80
cell=4.2
run=lipc-set-prop com.lab126.appmgrd start app://com.lab126.booklet.settings
