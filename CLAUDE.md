# Pugsmith

World of Warcraft: Forever addon (client 1.60.1, Interface 16001) for leading PUG raids: whispers,
Group Finder, groups, soft reserves and loot. Lua 5.1, no libraries.

## Commands

```bash
npm test [-- part-of-path]        # specs in tests/, on Lua 5.1 in WebAssembly (CI runs real busted)
npm run preview [-- raid --es]    # draws the windows to preview/*.png; look at them after UI changes
                                  # --hover: all under the mouse; --audit: contrast and overlaps
luacheck Pugsmith tests           # CI
stylua --check Pugsmith tests     # CI
scripts/package.sh                # release zip
```

## Layers

| Folder | May use | Holds |
| --- | --- | --- |
| `Domain/` | nothing from WoW | pure rules, each with a spec |
| `Data/` | nothing from WoW | raids, saved variable defaults and cleaning |
| `Adapters/` | the WoW API | reading the game and acting on it; `Simulator` is test mode |
| `Core/` | Domain, Adapters | `Recruiter`, `LootMaster` and `Players` keep the state; events, commands, start |
| `UI/` | Core, `Widgets`, `Theme` | windows; they draw state and call Core, and decide nothing |

Files share `ns`; load order is `Pugsmith.toc`. Modules talk through `ns.Events.send/subscribe`:
ROSTER, RECRUIT, READY, FINDER, PLAN, AD, LOOT, ROUND, ITEM_INFO, START.

## Rules

- Every text a player sees in a window is `ns.L["English"]`, in both `Locales/` files. Texts sent to
  other players live in `Domain/Templates.lua`, in the language chosen for messages.
- Channel messages, finder searches and listings only work from a click or key press. Never call
  `Chat.post`, `Finder.search` or `Finder.toggleListing` from an event or a timer.
- Values can be secret in instances: `Group.readable(value)` before comparing or storing.
- Automatic whispers go through `Applicants.mayReply/mayAnswer`, which stop loops between addons.
- Text written by others is shown with `|` doubled and never inserted in an outgoing message.
- Everything that acts on the game checks `ns.Simulator.active` first: test mode sends nothing.
- Do not open Blizzard menus or chat boxes from code (taint).

## Look

Raid artwork under dark glass, Bricolage Grotesque titles, Geist text, one white primary button per
area, one accent colour per raid. No gold frames, no fantasy fonts. Build from `UI/Widgets.lua`.

## Not verified in the game yet

See [docs/OPEN-QUESTIONS.md](docs/OPEN-QUESTIONS.md).
