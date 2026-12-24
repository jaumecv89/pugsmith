# To verify in the game

Written from the API's documentation and tested against a stand-in client only.

| What | Where | If it fails |
| --- | --- | --- |
| `C_LFGList.CreateListing` from an addon's button | `Finder.toggleListing` | the window says to use the game's own |
| `C_PartyInfo.ConvertToRaid` on this client | `Inviter` | invitations wait until the player converts by hand |
| Several channels from one click | `Recruiter.post` | only the first would go out: rotate one per click |
| Raid names in the finder, in every client language | `Raids.LIST` `match` | the search says it failed |
| Trade time line in the bag tooltip | `LootWatch` | drops show no time left |
| `UnitIsUnit` and roster names inside a raid | `Group.members` | check `Group.readable` |
| The card beside the game's Group Finder, and whether a note typed there goes with a listing made by Pugsmith | `UI/FinderCard` | listed without the note: use the window's own List button |
| The tab on the game's Group Finder, and closing that window from it | `UI/FinderTab` | no tab, or a "blocked" message when it is clicked |
| `CHAT_MSG_WHISPER_INFORM` for whispers sent by the addon | `Whispers` | conversations only show the other side |
| A finder search from any key press, passed on to the game | `RecruitTab` `listen` | "blocked" message, or the list stays old: use Search |
| `LFG_LIST_SEARCH_RESULT_UPDATED` when somebody leaves the finder | `Finder` | they stay on the list until the next search |
| `generalPlaystyle` in a listing | `Finder.toggleListing` | the raid is not listed |
| Range of gear scores on Forever | `WhisperParser` limits | a score is not recognised |
