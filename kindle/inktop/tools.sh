# Inktop's own programs: luajit, and for Remote dropbear, dropbearkey and scp. Read with ". tools.sh"; not a program of its own.
# This is the only place that knows where they are. They come from laptop/build-tools.sh, see tools/list.txt on the Kindle.
TOOLS="${INKTOP_HOME:-/mnt/us/inktop}/tools"
copy_tool() {  # copy_tool <program> <to>: only when it changed, and in one step, because it may be running. Nobody else may change the copy
    cmp -s "$TOOLS/$1" "$2" || { cp "$TOOLS/$1" "$2.new" && chmod 700 "$2.new" && mv "$2.new" "$2"; }
}
