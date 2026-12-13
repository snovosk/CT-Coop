# ModCoop architecture

Facts below come from the code, DEVLOG and test logs. Anything else is marked `assumption:`.
History of every change and its reason: `Dist/DEVLOG.md`. Rules for writing code: `CONVENTIONS.md`. Build and test: `TESTING.md`.

## Purpose

Co-op campaign for Star Wars: Republic Commando, 2 to 4 players, Unreal Engine 2 (the game's fork). A listen server on the host decides everything. The host plays 38 and commands the squad, clients take over 62, 40 and 07 as the story brings them in.

Design rule: UnrealScript and the engine's own replication first. C++ only where the engine crashes or blocks network play on single player maps.

## Components

| Component | Runs on | Built into | Responsibility |
|---|---|---|---|
| `Classes/CoopGame.uc` | server | `ModCoop.u` | Game type (`CTGameInfoSP`). Spawning, takeover of squad members, scenes, lifts, level changes, sync loops, automated tests (`TickTest`) |
| `Classes/CoopPlayer.uc` | both | `ModCoop.u` | `CTPlayer` for co-op. All `ClientCoop*`/`ServerCoop*` RPCs, camera, client weapon watchdogs, turrets, states `CoopWatching`, `CoopLiftRide` |
| `Classes/CoopCommando.uc` | both | `ModCoop.u` | A client's own pawn before it gets a squad member |
| `Classes/CoopExtension.uc` | both | `ModCoop.u` | Entry point of the mod, all `FunctionOverride` hooks, menu redirect, reconnect |
| `Classes/CoopFixes.uc` | host | `ModCoop.u` | Hooks of single player scripts (level change, debriefing, `TravelPostAccept`) |
| `Classes/CoopActionForward.uc` | both | `ModCoop.u` | Level script actions that only reach the server's player, run on clients too |
| `Classes/CoopTriggerForward.uc` | both | `ModCoop.u` | Map actors that only exist or change on the server (emitters, anti portals, materials, shakers) |
| `Classes/CoopTurretFire.uc` | server | `ModCoop.u` | A client's turret shots go to the client's crosshair; includes the GEO_03C `GeoTurret` |
| `Classes/CoopTurretTarget.uc` | server | `ModCoop.u` | A WookieeCannon client's original shot gets the server-traced crosshair hit; only its new projectiles are moved to the client camera, preserving the original animation notify and spread |
| `Classes/CoopEndLift.uc` | server | `ModCoop.u` | Lifts that end a level wait for everybody, table of shared lifts |
| `Classes/CoopSevIntro.uc` | server | `ModCoop.u` | Sev's fall on GEO_01C |
| `Classes/CoopEpilogue.uc` | server | `ModCoop.u` | Host-native EPILOGUE camera for every client, independent free look and ready gate, no Sev model |
| `Classes/CoopFinalTurrets.uc` | server | `ModCoop.u` | YYY_06D named-member AI/turret cycle, temporary white pawns, remounts, Sev trap and native regroup |
| `Classes/CoopSpaceWalk.uc` | server | `ModCoop.u` | RAS_01A: clients fly in next to the host. Client side is state `CoopSpaceWalk` of `CoopPlayer` |
| `Classes/CoopPauseMenu.uc` | host | `ModCoop.u` | Pause menu of the host with LOAD CHECKPOINT |
| `Classes/CoopCaptiveTakeover.uc` | server | `ModCoop.u` | A lying captive member goes to its client when a player comes near |
| `Classes/CoopCheckpointReturn.uc` | server | `ModCoop.u` | What every player had at a level's checkpoint; puts the clients back after the save is loaded, or everybody back without a reload as the fallback |
| `Classes/CoopRecovery.uc` | server | `ModCoop.u` | Shared 30-second rescue timer, pauses, replaceable AI help orders, physical corpses and squad-loss restart |
| `Classes/CoopBalance.uc` | server, shared panel rules | `ModCoop.u` | Named-member loadouts, panel permissions/speeds, DC-15 consumption, Sev and host-F damage multipliers |
| `Classes/CoopRecoveryPose.uc` | both | `ModCoop.u` | View-only squad fall/down/get-up poses; original owner camera clips and gameplay timing |
| `Classes/CoopRecoveryTest.uc` | server, developer | `ModCoop.u` | Strict recovery and Boss-material scenarios |
| `Classes/CoopDoorHold.uc` | server | `ModCoop.u` | A door that closes behind the first player stays open for a time, table by map |
| `Classes/CoopLobby.uc`, `CoopLobbyMenu.uc` | both | `ModCoop.u` | Lobby on the map `MPCustom`: members, the level or a save slot; who is there when it starts is the session, nobody else joins later (`CoopGame.PreLogin`) |
| `Classes/CoopSaveSlots.uc`, `CoopSaveMenu.uc` | host | `ModCoop.u` | 5 save slots: the level's save and the players by name (`Save\ModCoopSaves.ini`); SAVE GAME of the host's pause menu |
| `Classes/CoopHUD.uc` | both | `ModCoop.u` | Squad icons the helmet doesn't draw, host icon on clients, red squad-loss banner; layout in `Notes/HelmetHUD.md` |
| `Classes/CoopMultiplayerMenu.uc`, `CoopHostMenu.uc`, `CoopJoinMenu.uc`, `CoopSteamMenu.uc`, `CoopReconnectMenu.uc` | client | `ModCoop.u` | Menus |
| `Classes/CoopConfig.uc` | both | `ModCoop.u` | `MOD_VERSION`, saved settings, assignments |
| `Classes/CoopNetProbe.uc` | both | `ModCoop.u` | Always-on local RTT/jitter/packet-gap logs and paired host/client pawn transform and animation snapshots; observation only |
| `Classes/CoopTargetSquad.uc` | client | `ModCoop.u` | Presentation-only CTSquadNative for the host's F priority target; lends native DrawStanceText its target/stance/member data |
| `Classes/CoopMotion*.uc`, `Coop*Track.uc`, `CoopCombat*.uc` | both | `ModCoop.u` | Per-client timestamped movement/facing/animation snapshots, adaptive buffer, bounded prediction and render-only presentation; ported from PR #1 |
| `Src/Coop*Receive.inl`, `Coop*Presentation.inl`, `CoopCombatCodec.inl` | both | `ModCoop.dll` | Verified native receive, post-simulation capture, viewport draw scope, skeletal pose and compact wire codec |
| `Classes/CoopEventListener.uc`, `CoopAnimController.uc` | server, client | `ModCoop.u` | Small helpers: hears a level event, holds a forwarded script animation |
| `Classes/CoopNative.uc` + `Src/ModCoop.cpp` | both | `ModCoop.dll` | Vtable patches, crash log, guarded native calls, net settings in memory, first start setup, starting the relay, public address |
| `CoopTunnel/` | both | `CoopTunnel.exe` (x64) | Carries the game's UDP over Steam P2P. Knows nothing about the game's protocol |
| `Tools/` | developer | not shipped | Build, one-PC test run, screenshots |
| `Dist/` | players | archive | READMEs, DEVLOG, `Collect-Logs` |

Changes outside `ModCoop/`: `Mod` (`SWRCFixExtension`, `ExtensionClasses`, `RedirectMenuClass`, `FunctionOverride.Init` removes an older hook of the same function), `CT` (`-forcelogflush`), `/EHa` and `/MT` in all projects, `UCC/UCC.ini` (`EditPackages+=ModCoop`).

## Load chain

1. `CT.exe` loads `Mod.dll` and `Mod.SWRCFix`. Steam starts `SWRepublicCommando.exe` instead, and that case writes `SWRepublicCommando.log` (confirmed by logs). assumption: `Mod` gets loaded there through the render device or `System.ini`; not traced.
2. `SWRCFix` loads `ExtensionClasses(0)="ModCoop.CoopExtension"` from its defaults with `DynamicLoadObject`, optional, so `System.ini` isn't edited.
3. `CoopExtension.Init`: logs the version and the system, `CoopNative.InstallClientFixes`, loads saved settings, installs the hooks.
4. Menus: `RedirectMenuClass` replaces the multiplayer menu with `CoopMultiplayerMenu`.
5. Host: URL with `?game=ModCoop.CoopGame?listen`, `?CoopLobby` for the lobby. `ModCoop` is added to `ServerPackages` in memory only.
6. Client: connects with `?CoopVersion=`. `CoopGame` refuses another version with a readable reason. Package GUIDs change with every compile, so **every player needs the same build**, not only the same version number.
7. Steam path: `CoopNative.StartRelay` starts `CoopTunnel` (`watch`, `host`, `join <id>`), status goes through `%TEMP%\CoopTunnel-<parent>.status`.

## Server loops

`CoopGame.Timer` (once a second) is the dispatcher: `Check*` and `Sync*` calls, initial spawn retries, recovery restart requests and `TickTest` when `?CoopTest=` is set.
`CoopGame.Tick`: `TurnBotsToMove`, `CheckScriptAnims`, and every 0.2 s `SyncIdleStates`, `SyncPanelStates`, `SyncMarkerVisibility`, `SyncMapActorCollision`, `CheckDetonations`, `SyncPropEffects`, `CheckGather`, with a full resend every 3 s.
`CoopPlayer.PlayerTick` on the client runs the watchdogs and marks steps for the crash log (`SetDebugStep`).

In the 0.92 diagnostic build, each remote `CoopPlayer` always owns a `CoopNetProbe`; there is no configuration or URL switch. The once-a-second game timer sends an unreliable sequence probe and captures the host pawn, the client's pawn and up to three nearest uncontrolled living NPCs. `CoopGame.TickNetProbes` sends at most one queued pawn snapshot per connection every 0.05 s: a same-frame burst lost most unreliable RPCs in the one-PC test. Clients acknowledge probes and log local values beside the server's; they never spawn missing actors or alter movement/animation. Actor identity travels as strings because a dynamic `name` RPC parameter was decoded as an unrelated name on the client. Logs stay on the two machines and `Collect-Logs` includes them. Real two-PC measurements are still pending.

## Strict rescue and squad loss

`CoopRecovery` is authoritative on the host. Every active human-controlled or AI Delta receives 30 seconds of rescue time. The remaining time decreases only while nobody is reviving that pawn; manual/AI revival and Reviving pause it without adding time. F4/CancelAllMarkers (and SquadRecall) in `CtrlIncapacitated` requests native AI rescue for the requester's server pawn. The newest request cancels previous `GOAL_HealOther` assignments through a narrowly scoped native wrapper and wins immediately.

At expiry the pawn genuinely dies. AI needs `bCannotDie=False` because stock DamageBleedOut only forces lethal death for players. Corpses use `bSaveMyCorpse`, unlimited lifetime for the failure hold and the game's Karma ragdoll path. Any genuine active-Delta death starts one four-second red OrbitBold24/18 message on every player, including the dead owner, then loads the real last checkpoint, the in-memory fallback or the level start. Full incapacitation with no available rescuer or active revive skips the hopeless 30-second wait. There is no timed heal, teleport or genuine-death respawn; only initial spawn retries remain.

Named pawns return to AI when their client disconnects. Story-only removals, inactive captives, level travel and loading do not count as squad loss. A fallback restart resets Recovery's derived state; a real checkpoint load recreates it with the level.

## Squad roles and damage balance

`CoopBalance` owns the role rules. Player inventory is augmented once after spawn/takeover: Boss has 450 blaster rounds, Sev 30 sniper rounds and two extra thermal detonators, Fixer two extra EMP grenades, Scorch two extra anti-armor rounds and thermal detonators. Checkpoint restoration still writes the saved amounts after a load.

`CoopGame.MemberCanUse` and the client panel-target hook share the same permission function. Sev and Fixer may use terminals; Fixer and Scorch may use door panels; marked large demolition objectives belong to Scorch, while unmarked small charges and door breaches remain available. `ActivateItem.DefaultDuration` applies Fixer's 0.75 hacking time and Scorch's 0.65 planting time. Fixer's `DC15Ammo.UseCharge` consumes half the normal charge per shot, with no recharge-rate change.

`CoopGame.ReduceDamage` first calls the stock game rules, then applies role bonuses only when a commando damages a non-commando. Sev's current sniper ammunition gives ×1.15. A living `Host.Pawn.Squad.CommandedEnemy` gives the whole squad ×1.05; the two multiply to ×1.2075. Friendly fire and enemy damage from other enemies are not boosted. `CoopGame.GetFriendlyFirePercent` returns 100: real DC-17 projectile hits drain both a client's and the host's shields before health. The F visual replication and order ownership are unchanged. Measured defaults and live-fire values are in `Notes/Balance.md`.

## Buffered proxy movement and animation

Ported from [PR #1](https://github.com/snovosk/CT-Coop/pull/1), commit `06403771edad100bcf9a1e7a54f99acefab18edb`, with the author's permission. The server remains authoritative for position, physics, collision, damage and weapon events. Clients subscribe only to pawn actors they already know. `CoopGame.CaptureCompletedFrame` runs after simulation and before native replication; a guarded native `ULevel.TickNetServer` hook supplies that timing, with a game-tick fallback.

`CoopMotionSender` prioritizes nearby active pawns, reserves at least half the connection budget for native/reliable gameplay and sends compact timestamped position/facing/skeletal poses. `CoopMotionClock` and per-pawn tracks play them on a host timeline behind an adaptive 100–200 ms buffer. Prediction is capped at 100 ms and 80 units. Position curves are off unless enabled with `CoopMotionCurves`; `CoopPrediction` and `CoopPresentation` are diagnostic toggles.

Native receive hooks capture the incoming position before prediction correction. A scoped viewport draw applies facing, bottom alignment and either native locomotion or an isolated skeletal visual mesh, then restores gameplay state. Raw visual meshes do not tick or dispatch animation notifies. The default connection ceiling is 500000 bytes/s; `CoopConfig.ApplyMotionDefaults` migrates only the saved old default of 40000. New native functions and RPCs make this build incompatible with 0.9. The initial 0.91 merge was build-verified only; the subsequent 0.92 integration ran `npc`, `squadwalk`, `targetmark` and `turret` on one PC. The PR description contains the author's separate controlled-test results; they are not treated as measurements of this merge.

## Takeover of a squad member

`CheckSquadTakeover`, `CheckSceneWatch`, `StartIntroWatch`, `StartJoinWatch` pick who and when. `TakeOver` does it, `RetireAI` removes the AI. A member played by a client is taken out of the AI squad (`DetachClientMembers`, checked every second because scripts add them back) and rejoins before a level change. Assignments are `address/name=member class`.

The dropped AI script is the main source of level bugs. Compensations: `RunSkippedActions`, `DeferSkippedTriggers`, `ScanArrivals`/`CheckClientArrivals`, `CheckMissedEvents`, `CheckStalledScripts`. Triage: `TRIAGE.md`.

## Persistent data

| Data | Where | Written by | Notes |
|---|---|---|---|
| Settings, recent addresses, assignments | `GameData/Save/ModCoop.ini` | `CoopConfig`, `CoopNative` | Lists go to `[ModCoop.Lists]`, the engine's writer loses them otherwise. Clear `SquadAssignmentList` after tests |
| First start markers | `GameData/Save/ModCoop*.done` | `ModCoop.dll` | Shortcut and firewall asked once |
| Logs | `GameData/System/CT.log`, `SWRepublicCommando.log`, `Coop*.log`, `GameData/CoopTunnel/*.log` | engine, mod | Overwritten on the next start |
| Progress | host: `Save\CoopCheckpoint` | `CoopGame.SaveCheckpoint`, `LoadSavedCheckpoint`, `CoopNative.RemapSavedLevel`, `CoopCheckpointReturn` | Each checkpoint writes a real save. Loading it rewinds the world on the host; clients load the clean map and get the state by replication, the host numbers the save's objects like the map (see the fact below). Clients' place and equipment come back by name. Lost on level change |
| Objective tracker of clients | host's helmet | `CoopGame.SyncObjectiveTracker` | Read once a second, sent on change and every 5 s. Door hold and sniper pointers override it per client (`CoopPlayer.bTrackerOverride`) |

## Network traffic that leaves the machine

Game UDP to players, Steam P2P through `CoopTunnel`, and one HTTPS request to `api.ipify.org` when a host opens the lobby (it reveals the host's address to that service and shows it on the lobby screen). Nothing else: no telemetry upload, log upload or update check. The always-on 0.92 `CoopNetProbe` exchanges diagnostics only over the existing host/client game connection and writes them to the local logs.

## Engine facts that cost us time

- Clients delete every placed actor that is neither `bStatic` nor `bNoDelete`, and the server never sends `RemoteRole=None`. Check existence on the client before planning a sync.
- Controllers aren't replicated. `bIncapacitated`, stance, squad and AI data never reach clients.
- `TotalTimeToRevive` has no script writes, native code sets it. Before syncing a variable, grep its writes in all `.uc` files.
- Attachments use multiplayer animation names, co-op commandos use `CloneCommandoSPSet`. Standalone blanks those names, network games don't.
- A player's pawn animation is replicated from the server, so it has to be set and kept there. Script NPC animations aren't, which is why forwarding works for them.
- Karma is simulated locally on each machine.
- Squad markers: `GetMarkerUsability` returns MU_Invalid 0, Irrelevant 1, Incapacitated 2, Occupied 3, Usable 4. Only `MarkerDoorBreach` takes several members (`MaxMembers=3`). F1 is `SetStanceOffensive`, F2 `SetStanceDefensive`, F3 `SquadEngage`, F4 `CancelAllMarkers`.
- UnrealScript has no ternary operator and no string to name cast.
- The engine ignores more than 5 logins a minute from one address, hence `127.0.1.N` per friend in `CoopTunnel`.
- Some C++ headers don't match the real binaries (`UGameEngine`). Use reflection (`FindField`) and exports.
- UCC doesn't exit after a compile error. `TESTING.md` has the safe way.
- The helmet's single player HUD (visor) is off in network games by four reads of NetMode in Engine.dll; `CoopNative.SetVisorHUD` patches them while a CoopHUD draws and redirects the helmet's DrawHUD call so CoopHUD's icons are drawn into the visor. Details: `Notes/HelmetHUD.md`.
- Saving in network mode: only the console command `SAVEGAME` refuses. `UGameEngine::SaveGame` (vtable slot 0x104) writes a listen server's level, `?load=<name>` loads it and the host keeps listening. Objects made with `new` aren't saved. `LoadMap` renames the save's objects into the map's package, whose linker stays the `.ctm`; `UPackageMap::ObjectToIndex` numbers them by their index in the `.cts`, so clients took one object for another until `CoopNative.RemapSavedLevel` pairs them with the map's exports by name (read from both files: in game `GetFullName` gives `InGameTempName`). The save's client controllers are gone before the clients log in again (their names aren't taken). A client that played a squad member had it again right after logging in, without a takeover: how is not measured. `AfterSaveLoaded` gives the AI to a member left without a controller. Details: `Reports/2026-11-10-save/RESEARCH.md`

## Shared lifts

`CoopEndLift.AddSharedLift` sets `ME_IgnoreWhenEncroach` immediately, not after a rider is detected: a player entering the car must not make its native `ME_ReturnWhenEncroach` reverse before `CheckLiftRides` starts. `CheckSharedLifts` considers a car done only when it is stopped at the final keyframe; an intermediate stop may be triggered again. End-of-level lift gathering and the wait HUD are unchanged.

For RAS_03B, `StartLiftMover` is the actual idle mover named by `ACTION_MoverToKeyframe`; no `PlayerStart.Base=None` comparison is involved. `ShouldHoldStartLift` invokes `CheckLiftRides` even while the game timer is paused, so every client gets a fresh spawn, is moved onto the mover and enters `CoopLiftRide` before release. The gate requires the full expected party and rejects inherited ride state through the per-login reset of `TakeoverTime`. The release uses the saved mover, not the iterator variable, which is `None` after the `foreach` finishes. The 30-second maximum hold remains a fallback.

## Squad markers, manual Use and matinee

- **Item icons, not squad holograms.** `CoopGame.SyncMarkerVisibility` still owns marker availability and `Anchor`/`bValidSetup` for logic. On clients `KeepShownMarkers` hides every `MarkerIconActor`, including `SquadMarker` and its participant figures; `CoopExtension.SquadMarkerShowIcons` runs only on the host. The visible bacta/door/charge icons come from the interactive item's own native HUD path, independently of the human `SquadMarker` mesh. There are no duplicate world icons, HUD-projected replacements or `AlwaysVisible=True` assignments.
- **Small permanent icon plus range-limited targeted icon.** On clients `CoopPlayer.SelectTargetType` sets `TargetMarker=Target.SquadMarker` only when native selection is already `TGT_Panel` and the server reports the marker shown; otherwise it clears it for an `ActivateItem`. The stock `PlayerRange` therefore controls the large targeted icon without changing `Found` or granting squad leadership. `KeepWorldItemIcons` separately bypasses the native targeted-suppression branch and targeted-history write in the client process, so the small world icon remains visible even when the large one appears. Both are original engine render paths; no custom icon is drawn and the host is unchanged.
- **Native visibility inputs.** Engine's hologram pass uses `TargetMarker` with `TargetType=TGT_Marker/TGT_MarkerCancel`, setup phase, `AlwaysVisible`, or its distance/view-cone branch. `bValidSetup` is synchronized for native setup/UI logic, not as a visibility switch. `UHelmet::DrawHelmet` normally replaces a targeted world icon, while `GetTargetedIconActor` marks its cache entry targeted. Client-only byte patches at RVA `0x136BE7` and `0x12A8F4` disable those two suppression inputs, after verifying the original instructions. Native traces, occlusion, distance and target selection remain intact.
- **Visual targeting is not an order.** Client `Use` ignores `TGT_Marker/TGT_MarkerCancel`, so clients never become squad leaders. Actual panels remain manually usable near the item. Both client Use and `ServerCoopUsePanel` enforce the 500-uu panel limit; the client check happens before `Super.Use` to avoid a local-only `UsingItem` slide.
- **Map links can arrive before actors.** `ClientCoopSetMarkerLink` restores mover/item-to-marker links while preserving an existing marker anchor where needed. `bExpectMarker` plus `ServerCoopMapActorMissing` requests a resend rather than accepting a half-applied link. This is required for multi-client door targeting.
- **Host priority target (F/Use).** `CoopGame.SyncCommandedEnemy` reliably sends the host `Squad.CommandedEnemy`, on change and every two seconds. The client does not become a squad leader and gets no order path. Native `UHelmet.DrawStanceText` requires a nonempty squad, `HUDStance=StanceEngageTarget` and a living `CommandedEnemy`; `CoopTargetSquad` supplies these only for presentation. Its single member slot is deliberately empty: `CountAliveMembers=0` keeps native `DrawMarkerText` (the order prompt) empty on clients while the target HP remains. The native viewport draw scope calls `BeginPriorityTargetHUD`/`EndPriorityTargetHUD`, which temporarily lend and then restore `Pawn.Squad` around the world and helmet rendering. The bar follows the host target even when a client looks away and clears when the host clears it or the target dies. On target change, `CoopNative.SpawnPriorityTargetEffect` reproduces only the effect-spawn fragment of native `CTSquadNative.SetStance`: `ULevel::SpawnActor` gets `HoloHUD_EngageEnemy`, the target as Owner and a null Template. The original emitter plays its own animation and auto-destroys; the client never calls `SetStance` or `EngageTarget` on the presentation squad. The borrowed squad also lets native `UFrameFX.SetupActorShaderFX` apply its target shader during world rendering. There is no Canvas replacement frame, custom HP bar or client order path.
- **Compass.** `SyncObjectiveTracker` reads the host helmet and sends the actor/position to clients. The HUD test must account for level scripts replacing that target after the test starts; matching actor and coordinates on both sides is the check, not merely an arrow on screen.
- **Matinee has different modes.** YYY_04A `WookieeFlyBy` is `AFFECT_Actor` on `WookieeDropship0`. No client `SceneManager` exists, and none is needed: normal actor replication carries the ship along the host scene's trajectory. This does not establish a path for viewport/camera-affecting matinees or prove a mid-flight join.

- **Squad-wait HUD.** `CoopGame.BroadcastCritical` uses local `AddCriticalMessage` for the host and the existing reliable `ClientCoopCriticalMessage` for clients. `CoopEndLift` and `CheckGather` retain ownership of their wait decisions and only request the display; a message is sent only while the gate is actually held. No extra replicated UI state exists.

- **EPILOGUE host view and ready gate.** The map is a scripted gunship briefing, not a SceneManager matinee, and contains only host/40/62. `CoopEpilogue` assigns every client to the host pawn, never to another member or an unused attachment point. Host `PlayerCalcView` records the native camera position and scripted rotation; `CoopEpilogue.Tick` sends the camera offset from `cloneAttach1` and that rotation unreliably 20 times a second. Both continue until the first mouse input, then only position updates, giving each client independent free look. `CoopActionForward` runs the map's seven original `ACTION_AttachToGunship` actions after the replicated gunship arrives and preserves those native attachments in the viewport draw scope. The ship keeps the host's zero rotation and `PHYS_RootMotion`; passengers keep their authored bone offsets and `PHYS_None`. Generic pawn movement tracks are excluded from the ship and its attachments because an empty stream anchored them to stale world positions. No Sev model exists. HUD and the temporary pawn are hidden and initial replication is covered by a short fade. `WaitForClients` pauses the level until all expected clients send `ServerCoopReady`; a direct co-op launch with no previous party count expects three. Observation remains through the credits.
- **YYY_06D member/turret cycle.** `CoopFinalTurrets` listens for the map's own `07/40/62AtTurret`. Each client member is possessed by its original `CTBot` class, receives its `ScriptedSequence` at action 2 and enters `Scripting`; the client gets a temporary white `CoopCommando`. The original script performs the actual `ACTION_AttachToTurret`, so `MountedTurret1–3` is not faked by `DeferSkippedTriggers`. After `MountedTurret4`, temporary pawns are destroyed, clients retake their named pawns and each turret is remounted through `UsedBy` to restore the weapon and gunner state. `AimTurretAt` is test-only; production aim uses the client camera and angles. `HeavyTurret` is covered by both `CoopTurretFire` (`CalculateFire`) and `CoopTurretTarget` (`TurretFire` and `TargetDirection`).
- **YYY_06D ending and Sev trap.** `MakeBigBoom` starts the map's `Gotcha` and `AckScary` enemies. Scorch and Fixer return to their AI scripts for `BigBoom` and `Regroup`. Sev becomes vulnerable and has a four-second damage fallback so the native `DestroyPawn` cannot remove a living Sev first; only after he is down does his client fade into watching the host. The native `NewSquad` pawns remain under AI observation and are blocked from immediate client takeover. The original dispatcher timings and debriefing are preserved.

## Dangerous places

- **Player and AI incapacitation poses differ.** Original `Pawn.PlayFallDown` and state `Incapacitated` select `PlayerWoundedFallDown`/`PlayerImmobileBreathe` for human-controlled pawns, but `WoundedFallDown`/`ImmobileBreathe` for AI. `Reviving` has the same split. `CoopRecoveryPose` substitutes the squad clips only in each viewer's PlayerCalcView; the owning client keeps Player clips for DeathCamera. Finite clips are frame-mapped and rate-compensated, preserving native fall/get-up duration and avoiding server root motion entirely. Recovery sequences are excluded from the separate buffered visual mesh. Adapted from Draakoor's v0.8-sp2.
- **AI teardown:** always through `RetireAI`. Earlier paths crashed in `ReleaseNode` and hung in `RemoveAssignmentsByMember`.
- **Weapon watchdogs:** each one lists the legitimate states it leaves alone (`UsingItem`, `bUse`, turret, `CoopWatching`, incapacitated).
- **`CTPlayer.UsingItem` and position corrections:** `ClientAdjustPosition` sends the server's state and can throw the client out of an action.
- **Level start:** paused until clients arrive, timers are paused too. `CheckSlowStart` slows the first seconds.
- **`CheckStalledScripts`:** only pawns' scripts on a condition or a jump. A wider rule crashed the host.
- **`FunctionOverride`:** the hook has to be unique per function or it recurses after a level change.

## Known structural debt

`CoopGame.uc` (about 11300 lines) and `CoopPlayer.uc` (about 4700) are far over the size limit in `CONVENTIONS.md`. New mechanics go into their own class like `CoopEndLift`. Splitting the old code is a separate task, not part of a bug fix.
