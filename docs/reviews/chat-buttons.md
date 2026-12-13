# The chat's corner on Reborn's client

Repository: linicam/survivor-ui-reborn, pushed directly to `main` (no PR, by the maintainer's standing instruction). Base: `245f93b` ([rift steps report](rift-steps.md)).

| Round | Commit | CI |
| --- | --- | --- |
| 1: chat buttons, micro buttons and the typing box by Reborn's client's names | the commit carrying this revision | its own run |

## Report

The maintainer's shared document (2026-12-12) asked how to hide the icons in the lower left corner. Its screenshot from the Chinese client shows them around Survivor UI's chat panel:
- by the panel, a friends button ("0") and three gold scroll arrows;
- under it, a bar with metal ends;
- four square icons over that bar.

## Diagnosis

Survivor UI hides the chat's buttons and fades the micro buttons. It was written for the original game's 1.12 interface and names those frames as that client does. Reborn's client is a 3.3.5a port, and 3.3.5 renamed or added them:

| Seen | 3.3.5 name | Survivor UI before |
| --- | --- | --- |
| Friends button | `FriendsMicroButton` | Not handled |
| Scroll arrows | In `ChatFrame1ButtonFrame` | Hid `ChatFrame1UpButton` and so on, which do not exist |
| Bar under the panel | `ChatFrame1EditBox` (art `Left`, `Mid`, `Right`, `FocusLeft`, `FocusMid`, `FocusRight`) | Styled `ChatFrameEditBox`, which does not exist |
| Square icons | `AchievementMicroButton`, `PVPMicroButton`, `LFDMicroButton` | Faded a fixed list of the original game's eight |

**Supporting evidence.** The game's own interface (`AzerothSurvivorsUI` `Components/Misc/ChatFrames.lua`, 0.8.17) hides `FriendsMicroButton` and the `ButtonFrame` pieces, and knows the typing box as `<chat>EditBox` with these art names.

**Confirmed in game.** On 2026-12-12 the maintainer ran a `/run` that hid exactly `FriendsMicroButton`, `ChatFrame1ButtonFrame`, `AchievementMicroButton`, `PVPMicroButton` and `LFDMicroButton`. Every stray icon went.

## Change

`SurvivorUI.lua`:
- **Chat buttons.** `StyleChat` keeps away, for good, the original game's and Reborn's chat buttons:
  - `ChatFrameMenuButton` and `FriendsMicroButton`;
  - each window's `UpButton`, `DownButton`, `BottomButton` and `ButtonFrame`.

  "For good" means hidden with `Show` made a no-op, as before, since the stock code shows them again. The helper is local to `StyleChat`: the file is at Lua 5.1's limit of 200 main-chunk locals, and the whole-addon test caught a file-level one.
- **Micro buttons.** They are no longer a fixed list. They are found once, when hidden, as the children of `CharacterMicroButton`'s bar whose names end in `MicroButton`. The corner's fade moves those, so a client with more buttons is covered. With the micro menu module off, the list stays empty and the fade touches nothing. Before, it faded the stock buttons under the mouse even then.
- **Typing box.** `SurvivorUI_ChatEditBox()` returns `ChatFrameEditBox or ChatFrame1EditBox`.
  - `StyleChat` and `Chat.lua` take the box from it.
  - Its header is found by the box's own name.
  - Its art is cleared in `StyleChat` by file (`chatinputborder`) for both chat looks. That covers the original game's unnamed middle piece and 3.3.5's focus pieces.
  - `Chat.lua`'s copy of that loop, run only for the panel look, is removed.

## Code quality review

The diff was reviewed after the tests passed:
- **Merged.**
  - The typing box's art was cleared twice: by name in `StyleChat`, and by file in `Chat.lua` for the panel look only. One by-file pass in `StyleChat` now serves both looks and both clients.
  - The three hide-for-good spots share one helper.
- **Simpler.** The micro buttons' fixed name list and its per-name `getglobal` lookups each frame are replaced by the button frames themselves, found once.
- **Reused.** The existing corner fade, the chat panel's typing box placement and dressing, and the existing `Show` no-op pattern.
- **Risk found and fixed.** The 200-local limit (see Change).

## Host stand-in

`tests/support/client.lua` now models Reborn's client:
- `ChatFrame1ButtonFrame`, `FriendsMicroButton` and `ChatFrameMenuButton`, shown;
- `ChatFrame1EditBox` with its six art pieces and header;
- `MainMenuBarArtFrame` with 3.3.5's ten micro buttons;
- `ChatFrame1` shown at the client's stock place and size (430 × 120 at 32, 95). Before, it was a hidden frame of no size, so the renders drew the chat as a sliver.

## Renders

Production renderer on the host stand-in, the whole addon (Lua 5.1), synthetic state, "campaign" scene, the lower left corner. Noto substitute fonts; not client captures. The chat panel with its flat typing field under it, with no buttons beside it; the micro buttons are out of sight.

- enUS: [normal](assets/chat-buttons/chat-enUS-normal.png) · [+2 text](assets/chat-buttons/chat-enUS-large.png)
- zhCN: [normal](assets/chat-buttons/chat-zhCN-normal.png) · [+2 text](assets/chat-buttons/chat-zhCN-large.png)

![Chat corner, enUS, normal text](assets/chat-buttons/chat-enUS-normal.png)

## Automated results

- `tests/test_hud_layout.lua` (whole addon, Lua 5.1), in the panel and the text chat looks:
  - the three chat buttons stay hidden when shown again;
  - Character, Talent, Achievement, PVP, LFD and Help are at alpha 0;
  - the typing box's six art pieces are cleared;
  - the typing box gets the flat field.
  - Against the previous `SurvivorUI.lua` and `Chat.lua`, 20 of these fail.
- Lua 5.1.5 and Lua 5.4: every `tests/test_*.lua` passes. `test_hud_layout.lua` runs 208317 checks.
- Every replay fixture passes, as do the four PowerShell tests that run off Windows.
- `validate_addon.py` passes for the tree and for the zip built by `package.sh`.
- `render_visuals.py`: the full matrix renders, 80 images, with no scene errors.

## In-game checklist (pending)

1. **The chat's corner.** Expected:
   - no friends button or scroll arrows by the chat;
   - no square icons in the lower left until the mouse reaches the corner, then all the micro buttons fade in together;
   - the typing box a flat dark field under the chat panel, also while typing.

   Evidence: a screenshot of the corner, and one while typing.
2. **Mouse wheel scrolling** in the chat still works, since the arrows are gone. Evidence: none needed unless it does not.
