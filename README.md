<p align="center"><img src="docs/logo.png" width="96" alt=""></p>
<h1 align="center">Pugsmith</h1>
<p align="center">Fill, organise and loot PUG raids in <b>World of Warcraft: Forever</b>.</p>

![The Raid tab](docs/raid.png)

Leading a pickup raid means answering the same whispers for an hour. Pugsmith reads them, asks for
what is missing, answers the usual questions, invites whoever fits, and keeps the soft reserves and
the loot of the night in the same window.

## What it does

**Raid.** Choose Onyxia, Hyjal or Barrow Deeps, the size, tanks and healers, a minimum gear score
and the loot rules. The eight groups show who is there and which places are free. Click two raiders
to swap them, or let Pugsmith arrange everybody: a healer per group, tanks and melee first.

**Autopilot.** Reads "resto sham 812 gs inv" and knows class, role and gear score, in English and
Spanish.

- *Replies*: asks for whatever is missing and answers "sr?", "hr?", "need heals?". You press Invite.
- *Replies and invites*: also invites whoever fits and turns the party into a raid. When a role is
  full, people wait in a list and are taken in order as places open. It stops when the raid is full.

**Group Finder.** Everybody who signed up alone for your raid, by role, with Ask and Invite buttons.

![The Recruit tab](docs/recruit.png)

**Channel ad.** Written from the plan ("LFM Onyxia 40 (24/40) - need 1 tank, 3 healers…"), so it
always says what is missing now.

**Loot with softres.it.** Paste the Gargul or CSV export. Names are matched with the raid, typos
included. Each drop shows who reserved it, only they can roll, and the window ranks the rolls.
Without reserves it is `/roll` for main spec and `/roll 99` for off spec, with optional +1.

![The Loot tab](docs/loot.png)

**Messages.** Every text can be rewritten, with a preview.

## Install

1. Press **Code → Download ZIP** and unpack it.
2. Copy the `Pugsmith` folder (the one with `Pugsmith.toc` inside) to
   `World of Warcraft/_forever_/Interface/AddOns/`.
3. Restart the game and type `/pug`.

`/pug test` fills the window with a made-up raid to look around. Nothing is sent to anybody.

| Command | |
| --- | --- |
| `/pug` | open the window |
| `/pug ad` | post the ad |
| `/pug off`, `/pug replies`, `/pug auto` | autopilot |
| `/pug sr` | import the soft reserves |
| `/pug test` | test mode, on or off |
| `/pug minimap` | show or hide the minimap button |

## What the game does not allow

- **Channel ads need a click or a key press.** Pugsmith cannot post by itself; it counts down and
  tells you when to press again. There is a key binding for it.
- **Group Finder searches need a click** too, and addons cannot write a listing's note.
- **During boss fights** the game hides chat from addons: those whispers are not answered.
- **Items are traded by you.** Pugsmith decides and announces who gets them.

This is an early version. Report problems in [Issues](../../issues) with the output of `/pug debug`.

## Development

Plain Lua without libraries; [CLAUDE.md](CLAUDE.md) explains the structure. With Node installed:

```bash
npm install
npm test             # the specs, on Lua 5.1 in WebAssembly
npm run preview      # draws every window to preview/*.png without the game
```

## Licence

Free to download and use; see [LICENSE](LICENSE). Raid artwork © Blizzard Entertainment. Pugsmith is
not affiliated with Blizzard Entertainment, softres.it or Gargul.
