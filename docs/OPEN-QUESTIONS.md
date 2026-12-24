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
| Range of gear scores on Forever | `WhisperParser` limits | a score is not recognised |
