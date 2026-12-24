# Pugsmith: what we want

What the addon is for, what belongs in it and why. How the code is built is in
[CLAUDE.md](../CLAUDE.md); what players read is in [README.md](../README.md).

Marks: **built** = written and tested outside the game only; **to decide** = nobody has chosen yet.

## Vision

One addon to create, organise and loot a PUG raid in WoW Forever, simple enough that anybody can lead.

Today a leader uses one addon to find people, another for loot, and answers every whisper by hand.
LFG Forever is good and is the reference for finding people, but it leaves too much manual work.
Pugsmith covers the same ground, automates what the game allows, and adds the loot.

**For:** whoever leads a pickup raid. Raiders need nothing installed.

## Principles

1. **One window for the whole night**, from the first whisper to the last item.
2. **Automatic where the game allows it.** Where it needs a click, one click and a reminder.
3. **The leader is in charge.** Autopilot is chosen, visible and easy to stop. Loot is always confirmed.
4. **Modern look**: raid artwork, dark glass, clear type. Never the classic gold and fantasy fonts.
5. **Never a nuisance**: no spam, no reply loops between addons.

## Features

| Area | Done when | State |
| --- | --- | --- |
| Raid plan | raid, size, roles, minimum gear score and loot rules are set in one tab, and what is missing is always visible | built |
| Groups | raiders can be swapped with two clicks or arranged automatically | built |
| Whispers | class, role and gear score are read in English and Spanish; missing data is asked for; usual questions are answered | built |
| Autopilot | "Replies" never invites; "Replies and invites" fills the raid, keeps a waiting list and stops when full | built |
| Group Finder | solo sign-ups are listed by the role that is missing; choosing one shows their note, the conversation and what to do | built, search seen working in the game |
| Melee and ranged | both are counted in the raid and told apart in the finder; the plan can ask for only one; an unknown reach is shown in grey and can be set by hand | built |
| Ad | written from the plan, always says what is missing now, one press to post | built |
| Soft reserves | a softres.it export (Gargul or CSV) is imported and names matched, typos included | built |
| Loot system | chosen with the raid: soft reserves, MS > OS, loot council or free roll; messages and the Loot tab follow it | built |
| Loot | only those who reserved an item can roll for it; otherwise main spec, then off spec, with optional +1; any drop can be given by hand | built |
| Reserve link | each raid keeps its own; it can repeat in raid chat until the loot session starts | built |
| Player memory | good players and no-shows are remembered between raids and seen when they whisper or sign up; the leader marks both, raids together are counted by themselves | built |
| Messages | every text sent to players can be rewritten, with a preview | built |
| Test mode | everything can be tried with a made-up raid, sending nothing | built |

## Decisions

| Decision | Why |
| --- | --- |
| Two autopilot modes | some leaders want to choose people themselves |
| Ads and searches need a press | the game requires a click or key for them |
| Items are traded by hand | the leader stays responsible for who gets what |
| softres.it by pasted export | addons cannot open web pages, and leaders already know this format from Gargul |
| Raids: Barrow Deeps 10, Hyjal 20, Onyxia 40 | the raids available in Forever |
| Only raids for now | dungeons do not need this much organising |
| English and Spanish for now | the languages of the first users; more can come, one file each in `Locales/` |
| CurseForge | where players look for addons |
| Free to use, all rights reserved | initial choice; can change |

## Next

1. Check in the game what is listed in [OPEN-QUESTIONS.md](OPEN-QUESTIONS.md). The window and test
   mode already open there; nothing that acts on the game has been verified.
2. Lead one real raid with it from start to finish.
3. First release on CurseForge.

## To decide

- GDKP, or never?
- With a loot council, should raiders say in chat which item they want?
