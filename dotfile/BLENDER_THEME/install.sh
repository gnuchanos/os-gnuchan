#!/bin/sh
# Install the Purple Haze theme for Blender.
# Usage: ./install.sh   (blender must be on PATH)
set -e
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
blender --background --python-expr "
import bpy
bpy.ops.preferences.theme_install(filepath='$DIR/purple-haze.xml')
bpy.ops.wm.save_userpref()
print('Purple Haze theme installed.')
"
echo "Done - pick 'Purple Haze' under Preferences > Themes."
