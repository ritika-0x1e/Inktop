#!/bin/sh
# Name: Save from link
# For: folder
# Writes: inside
# Ask: The link to a picture
# Saves the picture in this folder. The link can also come from a text file sent to the Kindle: see "Save picture from this link".
exec "$INKTOP_RUN/luajit" "$INKTOP_RUN/save-link.lua" "$1" "$INKTOP_ANSWER"
