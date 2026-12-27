
#!/bin/sh

is_floating=$(niri msg --json windows |
    jq -r '.[] | select(.is_focused == true) | .is_floating')

if [ "$is_floating" = "true" ]; then
    # Floating → tiled at exactly 50% width
    niri msg action move-window-to-tiling
    niri msg action set-column-width "50%"

    # Re-center any remaining floating windows on this workspace
    sleep 0.05
    /home/ace-dev/.local/bin/niri-float-cascade
else
    # Tiled → floating
    niri msg action move-window-to-floating

    # Let Niri finish the layout transition
    sleep 0.08

    # Restore preferred floating geometry
    niri msg action set-window-width "65%"
    niri msg action set-window-height "70%"

    # Let the geometry settle, then center as anchor and cascade group
    sleep 0.08
    niri msg action center-window
    sleep 0.05
    /home/ace-dev/.local/bin/niri-float-cascade --anchor-focused
fi
