# Launcher providers

Launcher providers add searchable actions to the Yedotfileos command palette.
They live in `~/.config/yedotfileos/providers/` and can be static JSON files or
executable scripts. JSON providers are the safest choice for bookmarks and
simple commands.

## JSON provider

Create `~/.config/yedotfileos/providers/bookmarks.json`:

```json
{
  "name": "Bookmarks",
  "icon": "󰃀",
  "items": [
    {
      "name": "Project site",
      "subtitle": "Open the project website",
      "keywords": ["project", "web"],
      "url": "https://example.org"
    },
    {
      "name": "Open notes folder",
      "exec": "nautilus ~/Documents/Notes"
    },
    {
      "name": "Copy support address",
      "copy": "support@example.org"
    }
  ]
}
```

Each item needs a `name` and one action: `exec`, `url`, or `copy`. `subtitle`,
`icon`, and `keywords` are optional. `keywords` can be a list or a string.
Invalid files and items without an action are skipped. Provider ids come from
the filename without `.json`.

## Script provider

An executable `.py` or `.sh` file is run as `provider --list`. It must print a
JSON object with `name`, optional `icon`, and an `items` array in the same
format as above. A bare JSON array of items is also accepted. The command has a
1.5 second timeout; nonzero exits, invalid JSON, and timeouts make that
provider unavailable for the current scan.

Example `~/.config/yedotfileos/providers/today.py`:

```python
#!/usr/bin/env python3
import json

print(json.dumps({
    "name": "Today",
    "items": [
        {"name": "Open daily note", "exec": "nvim ~/Documents/today.md"}
    ],
}))
```

Make it executable with `chmod +x ~/.config/yedotfileos/providers/today.py`.
The script runs as your user with your normal permissions and environment.
Only install or enable scripts you trust. The timeout limits how long the
provider listing command can block; it does not sandbox the script or limit
what an action does when selected.

## Compatibility

The provider JSON shape is currently versionless. Keep provider files local
and simple; there is no guarantee that future releases will preserve
undocumented fields. Yedotfileos ignores unknown fields and skips malformed
providers instead of failing the whole launcher scan.

The bundled example can be created from the shell with:

```bash
python3 ~/.config/quickshell/scripts/launcher_providers.py init-example
```
