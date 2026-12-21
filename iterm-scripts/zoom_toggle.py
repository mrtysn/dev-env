#!/usr/bin/env python3
"""Cmd+0 in iTerm2 toggles between the default font size and the last zoomed size.

Runs from iTerm2's Scripts/AutoLaunch folder, on the Python iTerm2 sets up for it.
At any other size than the default, the size is saved and the text goes back to
normal; at the default, the text grows to the saved size. It uses iTerm2's own
View menu items, so the window resizes as it does with Cmd+plus and Cmd+0.
"""
import json
from pathlib import Path

import iterm2

FIRST_ZOOM = 24.0
STATE = Path.home() / "Library/Application Support/iTerm2/zoom-toggle.json"
INVOCATION = "zoom_toggle(session_id: id)"


def font_size(font):
    """The point size in an iTerm2 font string such as "FiraCodeNFM-Reg 13"."""
    return float(font.split()[1])


def saved_size():
    try:
        return float(json.loads(STATE.read_text())["size"])
    except (OSError, ValueError, KeyError, TypeError):
        return FIRST_ZOOM


async def current_size(app, session_id):
    profile = await app.get_session_by_id(session_id).async_get_profile()
    return font_size(profile.normal_font)


async def toggle(connection, app, session_id):
    default = font_size((await iterm2.Profile.async_get_default(connection)).normal_font)
    size = await current_size(app, session_id)
    if size != default:
        STATE.write_text(json.dumps({"size": size}))
        await iterm2.MainMenu.async_select_menu_item(connection, "Make Text Normal Size")
        return
    target = saved_size()
    while size < target:
        await iterm2.MainMenu.async_select_menu_item(connection, "Make Text Bigger")
        grown = await current_size(app, session_id)
        if grown <= size:
            break
        size = grown


async def bind_key(connection):
    """Point Cmd+0 at zoom_toggle, keeping every other global key binding."""
    binding = iterm2.KeyBinding(
        ord("0"), [iterm2.Modifier.COMMAND], iterm2.Keycode.ANSI_0,
        iterm2.BindingAction.INVOKE_SCRIPT_FUNCTION, INVOCATION, None, None)
    bindings = await iterm2.async_get_global_key_bindings(connection)
    if binding in bindings:
        return
    others = [b for b in bindings
              if not (b.character == binding.character and b.modifiers == binding.modifiers)]
    await iterm2.async_set_global_key_bindings(connection, others + [binding])


async def main(connection):
    app = await iterm2.async_get_app(connection)

    @iterm2.RPC
    async def zoom_toggle(session_id=iterm2.Reference("id")):
        await toggle(connection, app, session_id)

    await zoom_toggle.async_register(connection)
    await bind_key(connection)


iterm2.run_forever(main)
