#!/bin/bash
# Quick Look: select files in Files and press Space for a quick preview
# (photos, videos, music, PDFs, text; anything else shows its icon and size).
# The viewer is our own small Qt program (build_files/quicklook), built in the
# plugin stage. Space is free in Files once its "Selection Mode" key is moved
# (that mode is still on the toolbar). Files reads its own keys from the
# user's file, so new accounts get these in /etc/skel; Files merges them with
# its built-in layout, whatever version that is.
set -euo pipefail

if [[ ! -x /usr/libexec/xora/xora-quicklook ]]; then
    echo "Quick Look viewer not built; leaving it out"
    rm -f /usr/share/kio/servicemenus/xora-quicklook.desktop
    exit 0
fi

install -d /etc/skel/.local/share/kxmlgui5/dolphin
cat > /etc/skel/.local/share/kxmlgui5/dolphin/dolphinui.rc <<'RC'
<?xml version="1.0"?>
<!DOCTYPE gui SYSTEM "kpartgui.dtd">
<gui name="dolphin" version="1">
 <ActionProperties scheme="Default">
  <Action name="toggle_selection_mode" shortcut=""/>
  <Action name="servicemenu_xora-quicklook.desktop::quicklook" shortcut="Space"/>
 </ActionProperties>
</gui>
RC
echo "Quick Look: Space in Files"
