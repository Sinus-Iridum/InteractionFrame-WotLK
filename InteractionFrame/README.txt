InteractionFrame v1.14.000
==========================
Target: World of Warcraft 3.3.5a (Interface 30300)
Author / Maintainer: Sinus_Iridum

PURPOSE
-------
InteractionFrame is an independent NPC interaction framework for the original Wrath 3.3.5a client.
It is not a quest database, quest tracker, map addon, route planner, or general-purpose UI replacement.

Reference addons are studied for behavior and API techniques only. InteractionFrame is independently written and does not require or bundle DialogKey, TurnIn, Leatrix Plus, Questie, QuestHelper, Blitz, VendorBait, ElvUI, kgPanels, or Skinner.



WHAT v1.14.000 CHANGES
----------------------
This is a performance/architecture release. InteractionFrame now stays almost dormant while /if is closed instead of treating the configuration UI as part of the gameplay hot path.

Startup and configuration:
- The options window is not created at login.
- Opening /if creates only the shell plus the requested page.
- The remaining pages are built lazily the first time you visit each one.
- Runtime RefreshOptions calls do nothing while /if is hidden and are rendered once when the window is shown again.

Interaction runtime:
- The old 0.12-second full scanner has been removed. Gossip/quest changes are event-driven with three short compatibility refresh pulses immediately after opening an interaction.
- Interaction target/scratch tables are reused instead of recreated during refreshes.
- Live gossip/quest option tables are pooled and reused, and automatic selection no longer creates a separate closure for every visible menu entry.
- Contextual binding buttons are created only when a relevant interaction actually needs them.
- The selection-feedback frame is also lazy.
- A tiny focus watcher exists only while an interaction is open so contextual bindings cannot interfere with typing; it detaches when the interaction closes.

Other runtime cleanup:
- Gossip theme/dock UI is lazy. Blizzard Native does not create the theme overlay at all.
- Vendor reward retries attach an OnUpdate only while item data is pending.
- NPC priority move flashes share one temporary animation driver instead of one OnUpdate per row.
- Recent NPC records reuse their existing tables when revisited.
- Learned quest requirements are capped at 120 records and old databases are pruned on migration.
- NPC Rules, Quest Rules, and Profiles do their expensive list/resolver refreshes only while their own page is active.

Performance diagnostics:
- /if perf prints current InteractionFrame memory (when the client exposes it), whether the options UI has been created, how many pages have been built, whether any temporary runtime watcher is active, and bounded runtime-facing data counts.

The saved-data format migrates to schema 14 without deleting or reordering existing NPC rules.

WHAT v1.13.000 CHANGES
----------------------
NPC Rules 3.0 is a behavior editor rather than a raw rule table. The top of the selected-NPC editor now shows the effective result of the saved settings, including whether the first priority interaction will automate or why it will stay manual.

NEW choices now default to Follow NPC for newly saved NPCs and new profiles. Upgrades migrate the old profile-level default from Manual to Follow NPC, but existing per-NPC saved NEW policies are never rewritten.

Each priority row shows both its saved choice and its resolved result (for example Follow NPC -> Auto or NEW -> Manual). Auto, Manual, Skip/blocked, and Follow-NPC states use different text colors for faster scanning.

Hover Why? in the Effective Behavior card for a step-by-step explanation of the selected NPC's current outcome. The explanation uses InteractionFrame's private tooltip and never Blizzard GameTooltip.

Review NEW now scrolls to the first NEW interaction so it can actually be inspected. Accept NEW clears the NEW markers after review while preserving the effective behavior; if the policy is Ignore, inherited NEW entries become explicit Skip so they remain ignored.

WHAT v1.12.001 FIXES
---------------------
- NPC Rules no longer stretches interactive rows across the full width of very large resized windows. The editor still grows for long text, then stops at a comfortable maximum width.
- The private NPC-entry tooltip stays visible during background refreshes while the hovered row remains valid. It still never uses Blizzard GameTooltip.
- Priority & Exceptions can use alternating dark row backgrounds (enabled by default) to make adjacent entries easier to follow.
- Moving an entry Up or Down can flash the moved row once (enabled by default).
- Both row visuals can be disabled from NPC Rules.

WHAT v1.12.000 CHANGES
----------------------
- The main configuration window is resizable from its bottom-right Blizzard-style grip and remembers its chosen size across reloads.
- Resizing wider gives NPC Rules more editor/priority-list space while keeping the left NPC browser compact.
- NPC priority entries no longer hard-truncate at 15 characters.
- Hover an NPC priority entry to open InteractionFrame's own private tooltip with the full interaction name, type, behavior, priority, and NEW status. This tooltip is not GameTooltip and does not modify global tooltip state.

WHAT v1.11.000 CHANGES
----------------------
This release closes the useful interaction gaps found in the supplied DialogKey, Blitz, TurnIn, Questie, VendorBait, and ElvUI references while keeping InteractionFrame independent and conservative.

Automation & safety:
- Automation Modifier now supports No Modifier, Hold to Suppress, and Hold to Activate.
- Modifier key can be Shift, Ctrl, or Alt.
- Existing v1.10 suppression choices migrate automatically, including Ctrl/Alt.
- Added a global ordered interaction priority. Per-NPC saved priority still wins first.
- Added user-managed Never Automate NPC exclusions. InteractionFrame does not copy another addon's blacklist IDs.
- Added a separate global option for trivial/low-level quest auto-accept.
- Ambiguous multi-option service categories remain manual.

Quest Rules:
- New Quest Rules page with Saved/Recent browser and search.
- Per-quest Accept behavior: Global / Auto / Manual.
- Per-quest Turn In behavior: Global / Auto / Manual.
- Per-quest Never Automate hard safety block.
- Learns required quest items and required money from quest progress screens and checks them before automating later progress.
- Quest Rules are profile-scoped and included in validated transfer.

Manual interaction:
- Every contextual action can now have a Primary and Secondary binding.
- Added configurable contextual-key debounce to prevent accidental rapid double actions.
- Added optional mouse-wheel scrolling for visible QuestFrame text.
- Added custom named interaction-button adapters for private-server/addon-specific UI. These are manual-only; automation never clicks them.

Profiles:
- Added selective profile-section copy so one section can be copied between named profiles without replacing the whole destination profile.
- Quest Rules are available as their own profile section.

Reward audit:
- Vendor-value recommendation already correctly uses vendor sell price x reward stack quantity; that behavior is retained.
- Multiple-choice rewards remain manual.

Intentionally not added:
- Generic StaticPopup confirmation automation/blacklisting. InteractionFrame does not own generic confirmation dialogs.
- Automatic dual-spec profile switching. This is not important enough to justify hidden profile changes at this stage.

WHAT v1.10.000 CHANGES
----------------------
- Rebuilt Overview into a live status dashboard for the active profile, contextual keys, automation/Dry Run/pause state, current interaction, current NPC, and current visual mode.
- Added Overview quick actions for Pause/Resume Automation, Dry Run, Current NPC Rules, and Profiles & Transfer.
- Added Visual compatibility mode under General. It hides InteractionFrame-owned key labels, selection flashes, reward sparkle/value labels, gossip theme overlays, and the utility dock while leaving manual contextual keys and automation active.
- Added scoped recovery resets for General, Keys & Labels, Automation & Safety, NPC Rules, Reward Assistance, Appearance & Gossip, and Diagnostics.
- Added /if general plus /if compat, /if compat on, and /if compat off.
- Kept the stable NPC Rules workspace and continuous priority list unchanged.

WHAT v1.09.001 FIXES
---------------------
- Fixes a WoW 3.3.5a UIPanelTemplates.lua error when opening Profiles & Transfer.
- The profile-list and transfer-text scroll frames now use explicit global names, as required by UIPanelScrollFrameTemplate on Wrath.
- No profile behavior, NPC Rules layout, automation logic, or transfer format changed.

WHAT v1.09.000 CHANGES
----------------------
This release keeps the working interaction, automation, NPC Rules, reward, and gossip systems intact and turns Profiles & Transfer into a real working feature.

- Added named profiles with one active profile at a time.
- Existing settings automatically become the initial Default profile on upgrade.
- Added New, Duplicate, Rename, Switch, Reset, and Delete profile actions.
- Profile switching includes contextual bindings, automation, NPC rules, reward assistance, appearance, gossip enhancements, safety, and diagnostics.
- The master InteractionFrame Enable/Disable switch remains global and is not changed by profile switching.
- Added validated plain-text profile export/import.
- Imported text is parsed as data only and is never executed as Lua.
- Imports are stored as new profiles and never auto-activate.
- Conflicting imported names receive a safe numbered suffix instead of overwriting an existing profile.
- Added /if profiles, /if profile, and /if transfer shortcuts to open the Profiles & Transfer page.

EXISTING INTERACTION FEATURES
-----------------------------
- Main standalone configuration GUI with ten sections.
- Configuration frame remains hidden on login and opens only when requested.
- Each options page is isolated during construction so one page error cannot blank the whole GUI.
- Internal master Enable/Disable switch; /if stays available while disabled.
- Twenty contextual interaction slots.
- Slots 1-9 default to keys 1-9; slots 10-20 are unbound by default.
- Primary and secondary contextual bindings, including Ctrl / Shift / Alt combinations.
- Contextual bindings are applied only while a supported interaction target actually exists.
- Key labels on recognized standard gossip, quest-list, and reward buttons.
- Explicit Advance binding for Accept / Complete / Complete Quest.
- Reward choices use the same contextual slots as gossip/quest entries.
- Choosing a reward and completing the quest remain separate actions.
- Configurable key-label color and selection/highlight color.
- Blizzard's native quest/gossip visuals remain the default.

AUTOMATION
----------
Open /if -> Automation.

The automation master switch is separate from InteractionFrame's main enabled state.
Manual contextual keybindings continue to work when automation is Off.

Global automation defaults:
- Automatically accept available quests.
- Optionally include trivial/low-level quests in global auto-accept.
- Automatically turn in completed quests.
- Automatically select safe gossip/service options.
- Ordered global interaction priority chooses which eligible interaction type wins when several are offered.

Without a saved NPC setup, gossip automation remains conservative: it only uses one recognized safe gossip/service option when no quest entries are present. Unknown service types, multiple options, and ambiguous menus stay manual.

A saved enabled NPC setup can deliberately automate a multi-option NPC according to its saved priority list. Specific Auto/Skip choices override that NPC's general behavior.

Testing & feedback:
- Dry run - decide, but do not click.
- Optional on-screen action feedback for successful automatic actions and Dry Run previews.
- /if why explains the latest decision and its source.
- /if history prints recent decisions.

PROFILES & TRANSFER
-------------------
Open /if -> Profiles & Transfer, or use /if profiles.

Profiles include:
- Contextual primary/secondary bindings, debounce, custom manual adapters, and interaction feedback settings.
- Automation, global priority, modifier, and safety settings.
- Saved NPC rules, priorities, and recent-NPC configuration.
- Quest Rules, recent quests, and learned item/money requirements.
- Reward Assistance settings.
- Appearance colors and gossip enhancement settings.
- Diagnostic preferences.

The internal master Enable/Disable state is global and is intentionally not profile-scoped.
Temporary runtime state such as current NPC, automation history, open windows, and Pause Auto is never stored in a profile.

Profile actions:
- New creates a new profile from the currently active setup.
- Duplicate copies the selected saved profile.
- Rename changes only the selected profile name.
- Switch saves the current active profile before loading the selected one.
- Reset Selected restores only that profile to InteractionFrame defaults.
- Delete is available only for inactive profiles.
- Copy one section transfers only the chosen settings area between Selected and Active while leaving all other destination sections untouched.

Transfer:
- Export Selected creates a plain-text InteractionFrame profile string and highlights it for Ctrl+C.
- Import as New validates the transfer header, data types, known profile sections, path depth, and size limits.
- Import never overwrites an existing profile; conflicting names receive a numbered suffix.
- Import never activates the new profile automatically.
- Import data is never passed to loadstring() and is never executed as Lua.

NPC RULES WORKSPACE
-------------------
Open /if -> NPC Rules.

Left browser:
- Current selects the NPC you are talking to right now.
- Saved shows NPCs with permanent custom rules.
- Recent shows NPCs you recently interacted with but may not have saved.
- Search filters the active Saved/Recent list.
- Auto-save NPCs remains optional and Off by default.

Selected NPC editor:
- Save NPC creates a persistent rule; Refresh choices updates remembered interactions later.
- Rule active pauses/resumes the selected NPC rule without deleting it.
- Forget removes only that NPC's saved rule.
- Global means follow the Automation page for that action.
- Auto means InteractionFrame may perform that action for this NPC when automation is enabled and safety permits it.
- Manual means InteractionFrame leaves that broad action to you for this NPC.
- Manual / Follow NPC / Ignore controls what happens when a new interaction appears for that NPC.

Priority & Exceptions:
- Saved NPCs remember supported quests, completed quests, and gossip/service choices they expose.
- Default follows that NPC's broad behavior.
- Auto explicitly allows that individual choice.
- Skip blocks that individual choice.
- Up / Dn changes which eligible choice is tried first.
- NEW marks newly discovered interactions until reviewed.


RULE PRECEDENCE
---------------
The automation resolver evaluates decisions in this order:
1. InteractionFrame master state, automation master switch, runtime Pause, and the Automation Modifier gate.
2. Hard Never Automate NPC / Never Automate Quest safety blocks and known quest requirement checks.
3. Explicit specific-interaction Auto / Skip for a saved NPC, including that NPC's NEW-interaction policy.
4. Per-quest Quest Rule: Global / Auto / Manual.
5. Trivial-quest global safety option when no explicit saved rule opted that quest in.
6. NPC-wide behavior for Accept quests / Turn in quests / Gossip & services.
7. Global Automation-page setting.
8. Saved NPC priority first, then the ordered Global Interaction Priority for the remaining eligible entries.

Hard safety rules still win:
- Incomplete active quests are never forced forward.
- Multiple selectable rewards are never auto-selected.
- Never Automate NPC / Quest entries cannot be bypassed by an Auto setting.
- Known item/money requirements must currently be satisfied.
- Unknown service types do not use unsaved/global fallback automation.
- Ambiguous multi-option service categories remain manual.
- Custom interaction adapters are manual-only and are never automation targets.

QUEST RULES
-----------
Open /if -> Quest Rules, or use /if quests.

Quest Rules follow a quest by its displayed title regardless of which NPC offers it. The workspace keeps separate Saved and Recent lists and supports search.

Per saved quest:
- Accept: Global / Auto / Manual
- Turn in: Global / Auto / Manual
- Never Automate: hard safety block

InteractionFrame also learns required item IDs/counts and required money when a quest reaches its progress screen. Once learned, those requirements are checked before automatic progress/turn-in is allowed.

Because original Wrath NPC APIs do not consistently expose a stable quest ID in every interaction list, Quest Rule identity uses the displayed quest title. A localized or changed title can therefore appear as a different quest rule.

REWARD ASSISTANCE
-----------------
Open /if -> Automation -> Reward assistance.

Settings:
- Highlight the highest vendor-value reward.
- Animate the best-reward highlight.
- Show vendor values on all reward choices.
- Reward animation speed.
- Reward animation intensity.

Vendor comparison uses:
  vendor sell price x stack quantity

The recommendation uses InteractionFrame-owned sparkle/glow effects and your configured highlight color. Blizzard's selected-reward border remains separate and untouched.
InteractionFrame never auto-selects one reward from multiple choices.

GOSSIP MENU & APPEARANCE
------------------------
Open /if -> Gossip Menu.

Default behavior:
- Blizzard Native theme.
- Utility dock enabled on recognized standard gossip menus.
- Utility dock lives outside Blizzard's gossip content area and can be placed left or right.
- Dock buttons: NPC Rules, Pause/Resume Auto, Options.

Optional overlay themes:
- Blizzard Native
- Accent Border
- Dark Accent
- High Contrast

Theme accent color is configurable. Themes are InteractionFrame-owned overlays only: they do not recolor or replace Blizzard quest-state colors, quest icons, selected reward borders, gossip/quest text, or button textures.

Interaction feedback colors:
- Key-label color
- Selection/highlight color

Special-menu protection:
InteractionFrame shows the utility dock/theme only when it recognizes the standard Wrath GossipFrame greeting panel with normal GossipTitleButton entries. Unknown or unusual layouts are left completely native.


OVERVIEW, COMPATIBILITY & RECOVERY
---------------------------------
Overview is now a live dashboard showing the active profile, contextual-key state, automation/Dry Run/pause state, detected interaction, current NPC, and current visual mode. Quick actions can pause/resume automation, toggle Dry Run, open the current NPC in NPC Rules, or jump to Profiles & Transfer.

Visual compatibility mode is available under General. It hides InteractionFrame-owned visual additions (key labels, selection flash, reward sparkle/value labels, gossip theme overlays, and utility dock) without disabling manual contextual keys or automation. This is intended for special frames or conflicts with UI skinning addons.

General also provides scoped recovery resets. You can reset General, Keys & Labels, Automation & Safety, NPC Rules, Quest Rules, Reward Assistance, Appearance & Gossip, or Diagnostics independently. Scoped resets affect only the selected area of the active profile; they do not delete named profiles.

Slash helpers:
- /if general opens General & recovery.
- /if compat prints compatibility-mode status.
- /if compat on enables visual compatibility mode.
- /if compat off disables visual compatibility mode.

SAFETY
------
Open /if -> Safety.

Automation Modifier modes:
- No Modifier: automation follows configured rules normally.
- Hold to Suppress: automation normally runs; holding Shift/Ctrl/Alt temporarily blocks automatic actions.
- Hold to Activate: automation remains manual until the configured Shift/Ctrl/Alt key is held.

The modifier gates automation only. Manual InteractionFrame contextual bindings remain available.

Never Automate NPCs are user-managed hard safety exclusions. Quest Rules provide a separate Never Automate switch per quest. InteractionFrame intentionally does not copy safety blacklist IDs from Questie or other addons.

Unknown service types, ambiguous service menus, incomplete quests, unsatisfied known quest requirements, and multiple selectable rewards remain protected.

SLASH COMMANDS
--------------
/if                     Open configuration
/if general             Open General & recovery
/if keys                Open Keybindings page
/if status              Print addon and automation-gate status
/if perf                Print memory/lazy-runtime performance status
/if automation          Print effective automation status
/if npc                 Print current NPC and saved behavior information
/if quests              Open Quest Rules
/if safety              Open Safety
/if profiles            Open Profiles & Transfer
/if why                 Explain the latest automation decision
/if history             Print recent automation decision history
/if modifier            Print Hold-to-Activate/Suppress status
/if adapter add         Register the currently hovered named clickable button
/if adapter remove      Remove the currently hovered registered button
/if adapter list        Print custom manual interaction buttons
/if compat              Print visual compatibility status
/if compat on|off       Toggle visual compatibility mode
/if context             Print detected interaction context
/if bindings            Print primary and secondary InteractionFrame bindings
/if enable              Enable InteractionFrame behavior
/if disable             Disable InteractionFrame behavior without disabling the addon
/if toggle              Toggle internal enabled state
/if debug on|off        Toggle diagnostic chat messages
/if reset               Reset all settings after confirmation
/if help                Print command list

INSTALLATION
------------
Place the InteractionFrame folder in:
World of Warcraft/Interface/AddOns/

Then enable InteractionFrame in the AddOns list and type /if in game.

UPGRADE NOTES
-------------
Existing v1.11.000 and earlier settings are preserved.
Legacy suppression settings migrate into Hold to Suppress, preserving Shift/Ctrl/Alt. A legacy None setting becomes No Modifier.
Existing named profiles are normalized when used; inactive profiles keep their old modifier choice during migration.
New Quest Rules, secondary bindings, custom adapters, key debounce, trivial-quest control, and global priority receive safe defaults when missing.
Profile switching still does not change the global master Enable/Disable state.
The NPC Rules workflow and continuous priority list are preserved; v1.12 only makes its editor/rows responsive and adds the private hover tooltip.

TEST CHECKLIST FOR v1.14.000
----------------------------
1. Fresh login/reload: do not open /if. Run /if perf; Options should report not created and built pages 0/10. Memory should remain stable while standing idle.
2. Leave the character idle for several minutes with no gossip/quest frame open. /if perf should show interaction pulse No, focus watch No, vendor retry No.
3. Open /if Overview. /if perf should report Options created and only 1/10 pages built. Visit NPC Rules, Quest Rules, and Profiles one at a time; the built-page count should increase only when each page is first visited.
4. Close /if, interact repeatedly with normal NPCs, vendors, trainers, flight masters, quest givers, and the custom Transporter. The config should stay hidden and memory should not climb rapidly from hidden GUI refreshes.
5. Contextual keys: open a gossip menu with several choices and verify the configured primary/secondary keys still select the correct visible entries. Open a chat/edit box while the interaction remains open and verify InteractionFrame bindings do not interfere with typing.
6. NPC automation: verify Transporter Follow NPC + Gossip/services Auto still chooses the top priority destination; NEW Manual still blocks as before.
7. NPC Rules: alternating rows, private tooltip, Up/Down ordering, one-shot move flash, resize behavior, Review NEW, Accept NEW, and Effective Behavior/Why? must still work. The move flash must not remain animated after it finishes.
8. Rewards: on a multiple-choice quest, confirm choices remain manual. If vendor-value highlighting is enabled, confirm the best-value hint appears once item data is available and disappears after closing the quest.
9. Profiles/Quest Rules: switch profiles, inspect Quest Rules, and verify saved rules survive reload. Learned requirement history should never exceed 120 records.
10. Long-session check: compare /if perf memory after login, after repeated NPC interactions, and after a forced /run collectgarbage("collect"); there should no longer be the runaway allocation behavior seen in v1.13.

KNOWN LIMITATIONS
-----------------
- Quest Rules use normalized displayed quest titles because original Wrath interaction lists do not consistently expose a stable quest ID in every context; localized/changed titles can appear as separate rules.
- Trivial-quest detection depends on the interaction metadata exposed by the client/server. Explicit Quest Rules remain available when a private-server UI omits the trivial flag.
- Custom interaction adapters require globally named clickable frames and are intentionally manual-only.
- Private-server clients can differ in GUID formatting or UI behavior; NPC identity falls back to normalized names when a stable ID cannot be extracted.
- NPC interaction entry identity is based on interaction type plus displayed text. Localized/changed NPC text can therefore appear as a newly discovered entry.
- Reward vendor values depend on GetItemInfo data being available in the client cache.
- Only the first 40 discovered entries are retained for one saved NPC as a defensive limit; the GUI exposes them in one continuous scrolling priority list.
- Gossip themes are intentionally overlay-only rather than full Blizzard-frame replacements; this is a safety choice for special/unknown menus.
