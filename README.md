# Umbra Settings

A KDE-settings-style terminal UI for UmbraOS. Now with 100% more terminal. NixOS is declarative, so every
change here is exactly what a hand edit would be: a validated write to
`/etc/umbra/modules/desktop/user-settings.nix`, followed by a flake
evaluation and `nixos-rebuild switch` (a new generation, rollback always
available). The updater preserves that file across system updates, like
`installer-settings.nix`.

## Components

| Binary | Role |
| --- | --- |
| `umbra-settings` | The TUI (`--plain` prints effective values for scripts). |
| `umbra-settings-backend` | Privileged daemon (root). Owns the settings file and the schema. |
| `umbra-settingsctl` | Scriptable CLI: `status`, `schema`, `get ID`, `set ID=VALUE…`, `apply`, `reset`. |

```
umbra-settings (TUI) ──JSON──▶ /run/umbra-settings/backend.sock ──▶ user-settings.nix
umbra-settingsctl ─────┘        (root, wheel-group peers only)        │
                                                                      ▼
                                              nix eval ──▶ nixos-rebuild switch --impure
```

## Security model (scoped socket)

The daemon runs as root but can do exactly four things, nothing else:

- `GET_SCHEMA` / `GET_STATUS` — schema, effective values, apply state.
- `SET_SETTINGS` — schema-validated patch (unknown keys, wrong types,
  out-of-range numbers, bad hostnames/timezones are rejected by the
  backend, which is authoritative; the TUI is just a view).
- `RESET_SETTINGS` — restore the file to `{ }`.
- `APPLY_SETTINGS` — evaluate the flake, then `nixos-rebuild switch`.

Details:

- Socket `/run/umbra-settings/backend.sock`, mode `0660 root:wheel`.
  Peers must additionally be root or a `wheel` member (checked via
  `SO_PEERCRED` against `/etc/passwd` + `/etc/group`).
- The settings path is fixed. Writes refuse symlinks, are atomic
  (temp file + rename + fsync), and roll back if the post-write flake
  evaluation fails.
- Reading hand-edited files supports the literal subset the daemon
  writes (attrsets, strings, numbers, booleans, comments, dotted paths).
  Anything more exotic yields a parse error in the UI instead of being
  silently mangled; `umbra-settingsctl reset` recovers.
- Environment overrides for paths/tools exist only in dev builds
  (unsubstituted `@NIX@` placeholders); the packaged daemon ignores them.

## Settings schema

Defined once in `backend.rs` (`schema()`), mirrored by the defaults in
UmbraOS `flake.nix` `baseSettings`. Effective value precedence:
schema defaults → `installer-settings.nix` → `user-settings.nix`.

| Setting | Type | Default |
| --- | --- | --- |
| `hostName` | string (hostname rules) | `umbradev` |
| `timeZone` | string (IANA shape) | `America/Chicago` |
| `i18n.defaultLocale` | enum of 8 locales | `en_US.UTF-8` |
| `desktop.colorScheme` | `dark` \| `light` | `dark` |
| `desktop.gaps` | int 0–32 | `8` |
| `desktop.animations` | `slow` \| `normal` \| `fast` | `normal` |
| `accessibility.cursorSize` | int 16–64 | `24` |
| `keyboardLayout` | enum of 12 XKB layouts | `us` |
| `desktop.focusFollowsMouse` | bool | `true` |
| `desktop.touchpadTap` | bool | `true` |
| `networking.firewall` | bool | `true` |

All take effect at the next rebuild (Apply, or any `nixos-rebuild`).

## TUI keys

`↑↓`/`jk` move · `←→`/`hl` adjust · `Enter`/`space` edit or toggle ·
`Tab` next category · `/` search · `a` apply · `r` reload (or reset when
the file is unparseable) · `q` quit (twice if there are unsaved changes).

## Development

```console
cargo test                                      # unit tests (validation, parser, authz)
nix build                                       # packaged binaries with absolute tool paths
UMBRA_SETTINGS_FILE=/tmp/user-settings.nix \
UMBRA_FLAKE_ROOT=path:/etc/umbra \
UMBRA_SETTINGS_SOCKET=/tmp/umbra-settings.sock \
  cargo run --bin umbra-settings-backend        # dev daemon (path overrides allowed)
UMBRA_SETTINGS_SOCKET=/tmp/umbra-settings.sock \
  cargo run --bin umbra-settings                # TUI; --plain for scripting
```

## Installing on UmbraOS

Shipped like Studio/Note/GWD/Pibble: this repo releases a source-free
bundle (`umbra-settings-<arch>.tar.zst`, built by UmbraOS `tools/ship.zsh`)
per version tag, and UmbraOS's `modules/UmbraSettings/package.nix` fetches
that bundle by pinned version+hash. UmbraOS exposes
`#packages.${system}.umbra-settings`, installs the binaries into the
configured user's profile, and `modules/desktop/settings.nix` defaults
`umbra.settings.package` to it and runs the `umbra-settings` systemd
service on installed (non-live) systems. Set
`umbra.settings.package = null;` to disable. No sources live in UmbraOS;
the bundle is the only thing that crosses over.
