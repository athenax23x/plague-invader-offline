# PI-04C diagnostic triage

[Register](CHECKPOINTS.md) · [QA](QA.md)

The Build 7 suite reported 94 windows opened, 18 distinct crawler diagnostics and 13 unsupported request names. The detailed controls were run at local `7e78d01`. The same counts appeared on the release. No new player-facing defect was proven by these traces. Repeat on a real device if the owner reports a symptom.

| # | Area | Evidence |
| --- | --- | --- |
| 1 | Camp Tower | Shortcut omitted the camp argument. With camp 3 the view received both data objects. |
| 2 | Main city | Mock missed the model-ready callback. Supplying the callback removed the error. |
| 3 | Red packet | The clicked control had visible=false. |
| 4 | Bag toy | The list contained zero items. A synthetic click had no toy ID. |
| 5 | Carrier skin | The sender had no bound skin data. All seven configured costs parsed. Bound buttons were hidden in the tested state, so a real activation still needs coverage. |
| 6 | March | The crawler constructed an extension without OnShown. With that lifecycle the node was 0 and refresh worked. |
| 7–10 | Hero star-up | Missing camp and selection left mock list indices. Real camp initialization and selection exercised the controls without these errors. |
| 11 | Ranking | Invalid direct opening lacked rankType. A valid HeroHot toggle passed with an empty map. Failed or lost replies remain a distinct edge case. |
| 12 | VIP ad | The crawler bypassed the offline redirect to VIP privileges. |
| 13–14 | VIP navigation | Clicking the hidden left arrow at level 1 moved the index to 0 and also broke the next click. Valid levels passed. |
| 15–17 | Hero detail | A mock entry from an empty hero list triggered the open, swipe and lock errors. The valid hero control opened and processed lock. |
| 18 | Resonance | Popup data was read from the wrong parameter. The correct fourth argument supplied 400 entries. |

## Unsupported requests

The offline fallback returned 17 failure packets for 13 names, each with code 0. The request cache was empty after 180 frames. The crawler labels missing handlers as unanswered even when an error reply arrives. Empty cache proves completion of requests, not feature availability.

| Group | Names with ProtoID_ omitted |
| --- | --- |
| Purchases and privileges | GetOrderId, DrechargePackage, RepeatPackageList, ActivityPrivilegeList |
| Competitive and guild | CrossArenaInfo, CrossArenaOpenDay, newGetCrossArenaOpenDay, SkyArenaInfo, GetChampionBattleData, PGGuildWarInfo, GetGuildInspireInfo |
| Activity data | GetActivityNews, ActivityExcelInfo |

The VIP redirect control removed GetOrderId. Shop opening requested both CrossArenaInfo and SkyArenaInfo. ActivityExcelInfo relates to event data, while the main Hero Memory story uses RoleHeroMemory. Retest a missing handler if it becomes a prerequisite for a supported quest. Do not suppress crawler output globally.
