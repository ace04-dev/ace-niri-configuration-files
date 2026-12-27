#!/usr/bin/env python3

import json
import subprocess
import time


# ============================================================
# CONFIG
# ============================================================

WIDTH = 0.65
HEIGHT = 0.70

auto_floated = set()


# ============================================================
# NIRI
# ============================================================

def niri(*args):
    result = subprocess.run(
        ["niri", "msg", "--json", *args],
        capture_output=True,
        text=True,
    )

    if result.returncode != 0:
        return None

    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError:
        return None


def action(command):
    subprocess.run(
        ["niri", "msg", "action", *command],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


# ============================================================
# STATE
# ============================================================

def get_state():
    windows = niri("windows")
    workspaces = niri("workspaces")
    outputs = niri("outputs")

    if not isinstance(windows, list):
        return None, None, None

    if not isinstance(workspaces, list):
        return None, None, None

    if not isinstance(outputs, dict):
        return None, None, None

    return windows, workspaces, outputs


def get_focused_workspace(workspaces):
    for workspace in workspaces:
        if workspace.get("is_focused"):
            return workspace

    return None


# ============================================================
# MONITOR SIZE
# ============================================================

def get_monitor_size(workspace, outputs):

    output_name = workspace.get("output")

    if not output_name:
        return None

    output = outputs.get(output_name)

    if not output:
        return None

    logical = output.get("logical")

    if not logical:
        return None

    width = logical.get("width")
    height = logical.get("height")

    if not width or not height:
        return None

    return width, height


# ============================================================
# FLOAT FIRST WINDOW
# ============================================================

def float_window(window, workspace, outputs):

    window_id = window.get("id")

    if window_id is None:
        return

    size = get_monitor_size(workspace, outputs)

    if size is None:
        print(
            "niri-smart-float: could not determine monitor size",
            flush=True,
        )
        return

    monitor_width, monitor_height = size

    width = round(monitor_width * WIDTH)
    height = round(monitor_height * HEIGHT)

    # Move into floating layout.
    action([
        "move-window-to-floating",
        "--id",
        str(window_id),
    ])

    time.sleep(0.05)

    # Exact size.
    action([
        "set-window-width",
        "--id",
        str(window_id),
        str(width),
    ])

    action([
        "set-window-height",
        "--id",
        str(window_id),
        str(height),
    ])

    time.sleep(0.05)

    # Explicitly center AFTER resizing.
    action([
        "center-window",
        "--id",
        str(window_id),
    ])

    auto_floated.add(window_id)


# ============================================================
# RETURN HERO TO TILING
# ============================================================

def restore_to_two_window_layout(current):

    if len(current) != 2:
        return

    hero_id = None
    other_id = None

    for window in current:

        window_id = window.get("id")

        if window_id in auto_floated:
            hero_id = window_id
        else:
            other_id = window_id

    if hero_id is None or other_id is None:
        return

    # --------------------------------------------------------
    # Return the hero window to tiling.
    # --------------------------------------------------------

    action([
        "move-window-to-tiling",
        "--id",
        str(hero_id),
    ])

    auto_floated.discard(hero_id)

    time.sleep(0.10)

    # --------------------------------------------------------
    # Make BOTH windows 50%.
    # --------------------------------------------------------

    action([
        "focus-window",
        "--id",
        str(hero_id),
    ])

    time.sleep(0.03)

    action([
        "set-column-width",
        "50%",
    ])

    action([
        "focus-window",
        "--id",
        str(other_id),
    ])

    time.sleep(0.03)

    action([
        "set-column-width",
        "50%",
    ])

    # --------------------------------------------------------
    # We want:
    #
    # HERO  |  NEW WINDOW
    #
    # not:
    #
    # NEW   |  HERO
    #
    # We'll let Niri's normal insertion behavior determine
    # the layout first. If the hero ended up on the wrong
    # side, correct it below.
    # --------------------------------------------------------

    time.sleep(0.05)

    # Re-query windows so we know their current positions.
    windows = niri("windows")

    if not isinstance(windows, list):
        return

    hero = None
    other = None

    for window in windows:

        if window.get("id") == hero_id:
            hero = window

        elif window.get("id") == other_id:
            other = window

    if not hero or not other:
        return

    hero_x = hero.get("layout", {}).get("pos", [None, None])[0]
    other_x = other.get("layout", {}).get("pos", [None, None])[0]

    # If we can determine their positions and the hero is
    # currently to the right, move its column left.
    if (
        hero_x is not None
        and other_x is not None
        and hero_x > other_x
    ):

        action([
            "focus-window",
            "--id",
            str(hero_id),
        ])

        action([
            "move-column-left",
        ])


# ============================================================
# MAIN LOGIC
# ============================================================

def process():

    global auto_floated

    windows, workspaces, outputs = get_state()

    if windows is None:
        return

    if workspaces is None:
        return

    if outputs is None:
        return

    workspace = get_focused_workspace(workspaces)

    if workspace is None:
        return

    workspace_id = workspace.get("id")

    if workspace_id is None:
        return

    # Windows on currently focused workspace.
    current = [
        window
        for window in windows
        if window.get("workspace_id") == workspace_id
    ]

    # Forget windows that no longer exist.
    existing_ids = {
        window.get("id")
        for window in windows
    }

    auto_floated &= existing_ids


    # ========================================================
    # ONE WINDOW
    # ========================================================

    if len(current) == 1:

        window = current[0]
        window_id = window.get("id")

        if window_id is None:
            return

        # Already our floating window.
        if window_id in auto_floated:
            return

        # Don't touch dialogs/windows that Niri itself
        # already decided should float.
        if window.get("is_floating"):
            return

        float_window(
            window,
            workspace,
            outputs,
        )

        return


    # ========================================================
    # TWO WINDOWS
    # ========================================================

    if len(current) == 2:

        if auto_floated:
            restore_to_two_window_layout(current)

        return


    # ========================================================
    # THREE+ WINDOWS
    # ========================================================

    if len(current) >= 3:

        for window_id in list(auto_floated):

            for window in current:

                if window.get("id") == window_id:

                    if window.get("is_floating"):

                        action([
                            "move-window-to-tiling",
                            "--id",
                            str(window_id),
                        ])

                    auto_floated.discard(window_id)

                    break


# ============================================================
# EVENT STREAM
# ============================================================

def main():

    process()

    stream = subprocess.Popen(
        [
            "niri",
            "msg",
            "--json",
            "event-stream",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        bufsize=1,
    )

    while True:

        line = stream.stdout.readline()

        if not line:
            time.sleep(0.2)
            continue

        try:
            json.loads(line)
        except json.JSONDecodeError:
            continue

        process()


if __name__ == "__main__":
    main()
