#!/bin/sh
# Name: What fills the drive
cd "${INKTOP_US:-/mnt/us}" || exit 1
echo "MB, folder or file"
du -ks -- * | sort -rn | head -n 20 | awk '{ size = $1; $1 = ""; printf "%7.1f %s\n", size / 1024, $0 }'
