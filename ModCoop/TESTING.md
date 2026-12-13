# ModCoop testing

## Build

`Code` has to sit next to `GameData`. Needs Visual Studio 2026 with the x86 toolset v145.

```
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\Build.ps1             # ModCoop.dll, then ModCoop.u
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\Build.ps1 -SkipDll    # scripts only
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\Build.ps1 -Tunnel     # also CoopTunnel
```

Order matters: DLL first, then `make`, otherwise UCC hangs on "failed to bind native function". UCC only builds packages without a `.u` file. It regenerates `Inc/ModCoopClasses.h`, so if native fields or functions changed, build the DLL again. UCC doesn't exit after a compile error: the script applies a timeout and reads `UCC.log`.

**Every compile gives `ModCoop.u` a new GUID.** After a build, a player with the released archive can't join. Back up `ModCoop.u` and `ModCoop.dll` first if the installed release has to keep working with others.

The whole solution: `build.bat release` from the x86 developer prompt.

Release archive: `powershell -ExecutionPolicy Bypass -File ModCoop\package.ps1`. See skill `release-pipeline`.

## Automated tests on one PC

```
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\RunTest.ps1 -Map GEO_01A -Clients 1 -Seconds 90
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\RunTest.ps1 -Map GEO_05A -Clients 2 -Test hostlift
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\RunTest.ps1 -Map GEO_01B -Clients 1 -Test door -Members Commando62Delta
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\RunTest.ps1 -Map YYY_04C -Clients 1 -Test turret -Grid # host and client in a 2x2 grid
```

`-Grid` uses the same non-overlapping 2x2 layout as `CoopTest.bat` and keeps the windows in place while the scenario runs. Use it for `Shot.ps1` without `-Front`: both screens stay visible and capture does not change the active window or interfere with animation notifies.

The script starts a host and clients, waits, stops only its own windows, prints a summary and always clears the test assignments. `GameData\System\CoopTest.bat` is the interactive version for playing by hand.

Scenarios are in `CoopGame.TickTest`, chosen with `?CoopTest=<name>`:

`aapickup accessory arrive assign blocked breach captive charge checkpoint checkpointreturn clientdeath clientdown clientincap clientrevive door doorhold elite endlift enginesave engineload facing factories finalturrets getupdown goto grenade bactaicon handsidle healweapon hostdown corpsesave hostjump hostlift hud lobbyslot jump levelinfo loadcheckpoint lobby markericon matinee memberinfo meshinfo movers namecolor npc npcdown panel pickup probe propinfo restart rboss rbot rdead revive rwait rpause rorder rwipe ride rope savemenu saveslot scene snipe snipeorder squadicons squadinfo squadwalk takeover travel turret turretnear visorfx walker wall weaponpickup`

Some take more options (`CoopTestCause`, `CoopTestDelay`, `CoopTestEvent`, `CoopTestHost`, `CoopTestPanel`): read the scenario first. A client's rotation can't be set from the server in a test, so check what a test can drive before writing it.

`CoopTestCause` doesn't fire on the first loaded map without `?CoopTestWait=1` (`LevelStartTime` stays 0). `?CoopTestNoCatchUp=1` keeps a client where `goto` put it: the catch-up moves it away after 15 s. `?CoopTestGotoLog=<part of a script tag>` makes `goto` log those scripts every 2 s.

EPILOGUE uses the existing `scene` scenario (`-Clients 3 -Members Commando62Delta,Commando40Delta,Commando07Delta -Test scene -Delay 15 -Options "?CoopTestMember=62?CoopTestWait=3?CoopTestFreeLook=1"`). `CoopTestWait=3` pauses the level until all three clients send `ServerCoopReady`; this marker must precede `StartBriefing`. Every client must enter `CoopWatching` on the host pawn with its HUD hidden. The host's native camera offset from `cloneAttach1` and scripted rotation arrive 20 times a second until the first mouse input; `CoopTestFreeLook=1` turns only Client1, so a later ceiling/outward view on that window is intentional. `CoopEpilogueAttach` must show `boneAttached=True` and `relativeSet=True` for every passenger. The client gunship must retain zero rotation and `PHYS_RootMotion`; passengers keep their authored offsets and `PHYS_None`. Capture after `Anim=EPISM62 0.27` and again after `0.65`: the host and unrotated clients must show the same cabin, clones and a complete Yoda hologram, without runaway `PrePivot` values. `030408` verifies the middle scene on all four windows; `031240` verifies the later scene and independent free look over a four-frame burst; final guarded-log run `031618` repeats the middle scene without attachment or dump warnings. The earlier 20-second Bloom interval can make views white and is not a camera failure. Manual two-PC smoothness verification remains pending.

`meshinfo` compares placed static meshes without needing a camera in the right room. `CoopTestTag` is a case-insensitive substring of the mesh path; host `meshinfo: server` and client `meshinfo: client` lines include name, location, pivot, both scales, rotation, physics, roles, static/no-delete/hidden flags, base and mesh instance. The YYY_04E lamp check uses `?CoopTestTag=BRDG_HNGHALLLIT`. Matching fields do not prove the original screenshot's camera setup; use a same-position capture as well.

`endlift` also supports `CoopTestClientFirst=1`: the first client stands on the end lift while the host stays away, so the gate is genuinely held. With three clients and `CoopTestLater=99?CoopTestCloseStart=1`, every window must show `SQUAD IS WAITING FOR PLAYERS (1/4)` and every `endlift` line must keep `started=False`. The normal host-first mode must not show a waiting message in the same tick that it starts the lift. `breach` uses the same critical HUD while `GatherMarker` waits; on GEO_01C `CoopTestClients=2` matches the two squad members available at 20 s and all four players still receive the message.

`checkpointreturn` (RAS_01B, `-Delay 32 -Options "?CoopTestWait=1"`): 150 health and 77 rounds before a real checkpoint, then every enemy killed, then the checkpoint loaded: by the button, or `CoopTestSquadDown=1` by the whole squad down. `CoopTestReload=1` loads it a second time. Check `back from the save` (enemies back), `after:` (health, ammunition, place of each player) and the clients' `client pawns`.

Save slots: `saveslot` on a level (`-Members Commando62Delta,Commando40Delta -Delay 40 -Options "?CoopTestWait=1"` on GEO_01B) writes slot `CoopTestSlot` (default 1) with 150 health and 77 rounds, then tries slot 2 with a client down (refused) and checks the joining rule. Then `lobbyslot` on `MPCustom` (`-Options "?CoopTestLobbyClients=2?CoopTestSlot=1"`) picks that slot in the lobby and starts it; the loaded level runs no test, read `save loaded`, `takes over`, `is back` and `Status`. Run both with the same build: a new build can't load the slot. `savemenu` opens the host's pause menu and then SAVE GAME for screenshots (`Shot.ps1 -Front`).

`CoopTestRes` and `CoopTestClientRes` take a size like `1280x720` (window) or `1920x1080f` (full screen; only without `-windowed`, so start such a client by hand). SETRES is saved by the game: put the player's sizes back in `Save\System.ini` after such tests.

`visorfx` hits every player every 6 s (ballistic, then melee) and gives the health back: screenshots with `Shot.ps1 -Front -WaitFor "visorfx: hit"`.

Legacy `clientdown` still contains the old timed full-heal/teleport assertions from before strict recovery and is not an acceptance test for current recovery. Its controlled observer placement and pose logging remain useful only as a fixture. Use the strict scenarios below instead.

### Strict recovery, physical death and Boss material

- `rwait` (GEO_01A, 1 client, Delay 10, 60 s): waits 28 s, confirms the same pawn is down, calls native BleedOut, then requires genuine death after the full 30 s, `bSaveMyCorpse=True`, `PHYS_KarmaRagdoll=14`, red failure and a restart with both players up. Final PASS includes the post-restart readback; capture `CoopShots-20261206-195636`.
- `rpause` (same map): pauses for 3 s through the real revive flag, requires no remaining-time change and no bonus, resumes the same remainder and completes get-up without failure.
- `rorder` (GEO_03C, 2 clients, Delay 20): two real pawns near an AI rescuer. The second client's actual `CancelAllMarkers` in `CtrlIncapacitated` must pass through `ServerCoopRequestHelp`, replace the first target and produce `firstHeal=False secondHeal=True`. No crashes in the final native cancellation path.
- `rbot` (GEO_03C, 1 client): accelerates only the fixture's remaining time, then proves that AI also genuinely dies, leaves a ragdoll and starts squad failure. Stock DamageBleedOut alone only forces lethal death for players; Recovery clears bCannotDie at expiry.
- `rdead` (GEO_01A): genuine death must not respawn after 5 s; it creates the same physical-corpse/failure path.
- `rwipe` (GEO_01A, Delay 25): activates a real Checkpoint after the level's 20-second start guard, waits for autosave, downs every human and requires immediate failure rather than a hopeless 30-second wait. The log must say `loading the checkpoint save`, restore saved positions/health and finish `restart returned with the host and client up`. Red OrbitBold24/18 is visible on host and owning client in `CoopShots-20261206-201845`.
- `rboss` (GEO_01B): server and client readback must both equal `CloneTextures.CloneTextures.CloneCommando38_Shader`; final PASS in `202646`.
- Regression `revive` must end `revive SUCCEEDED` through actual host Use. `getupdown` must keep a Reviving host counted as up while the client stays down, with no checkpoint load. Both passed after strict recovery.

Recovery restart requests are executed by CoopGame.Timer, not from inside the render/game Tick. A real load recreates helpers; fallback restart calls Recovery.ResetAfterRestart. Test fixtures use `RecoveryTestActive` only to prevent repeating themselves after the requested restart.

`handsidle` (GEO_01B, `-Delay 20`): the server's copy of a client's hands left in Idle with another weapon as the last one, the state after a panel. The client's `weapons:` lines must not change and the host logs `parking the hands`.

`doorhold` on RAS_01B with `-Options "?CoopTestAt=-3000,7300,-800?CoopTestKillTrap=1"`: the client on the near side, the door closes at once, `trap: N berserkers`, the test kills them, `trap release (no berserkers left, seen True)`. The host's move fails in this test (`host moved: False`), the hold starts anyway.

`healweapon` (RAS_01C, `-Delay 20`): the client gets the sniper rifle and brings it up (client command `HoldWeapon DC17mSniper`), the host goes down, the client revives him with the bacta healer (`ReviveHost`). Every `healweapon: step` must show the rifle; the client's `weapons:` lines show each change. After a checkpoint load the server's `Status` lines must show the move time (`MoveTime`) counting again.

`turret` with `CoopTestTurretTarget=1` puts a droid on the client camera's ray and checks that turret fire kills it. Use `-Grid` and `Shot.ps1` without `-Front` to compare what the host and the client see. `CoopTestTurret=<class>` selects a turret: WookieeCannon on YYY_04C (`-Delay 15`), TrandoshanMissileTurret on YYY_01B (`-Delay 15`), WookieeHeavyTurret on YYY_06D (`-Delay 45`, so the start catch-up doesn't move the client back). `CoopTestTurretHost=1` fires the host's original path on the same turret for a baseline. The host-observation camera is placed beside the shot, not in its trace. WookieeCannon's `turret target` lines must show the same camera/hit on both sides and new projectiles moved to that camera; later `projectile` lines show their flight after native initialization. The verified HeavyTurret run used `-Members Commando07Delta` and had `turret: target gone` on every step 10–20 (`230242`).

GEO_03C uses `SonicTurret`/`GeoTurret`; it is registered in `CoopTurretFire` too. The 2026-12-12 run `?CoopTestTurret=SonicTurret?CoopTestTurretTarget=1` produced muzzle-aligned `GeoTurretProj` and `target health=-100`. The full `finalturrets` run with three clients then confirmed every named pawn mounting and firing its own HeavyTurret: muzzle starts, actual `hit YYY_06Target4`, three named clients restored, and `NewSquad` white pawns without immediate takeover. `CoopShots-20261212-225333` and `225426` show the muzzle effect in the client and host views.

`finalturrets` on YYY_06D (`-Clients 3 -Members Commando62Delta,Commando40Delta,Commando07Delta -Delay 45 -Seconds 190 -Grid`) plays all three member assignments. Expect each named pawn to resume its `ScriptedSequence`, mount its own turret and produce three temporary white commandos. After `MountedTurret4`, each client must retake its named pawn with `Gunner` intact. The scenario aims at `target38` with `AimTurretAt` and logs the actual hit actor; `TargetMissiles` can intercept the shot, so unchanged weak-point health is not a shot-damage proof. Use the separate HeavyTurret `turret` scenario above for the damage check. After `MakeBigBoom`, Scorch and Fixer resume their ending scripts, Sev must go down before his client watches the host, and `NewSquad` must spawn `Commando40DeltaNew` and `Commando62DeltaNew` without immediate player takeover. `Shot.ps1` needs `-WaitSeconds 240` for the late `heard MakeBigBoom` marker.

`walker` on RAS_04C (`-Clients 1 -Seconds 180 -Options "?CoopTestNoCatchUp=1?CoopTestCloseStart=1" -Grid`) waits for BigLift keyframe 4 to stop, places host and client relative to the current cannon, and retries `MoveBigLift` if the intermediate script was not ready. Acceptance is the native `UsedBy`, `PlayerManningTurret`, an actual `ATTEWalkerTurret`, target health 100→-1150, then dismount and a shared `LowerLift` ride. The verified captures are `CoopShots-20261212-235039` (host keeps the walker visible, client has its cockpit), `235234` (fire/target) and `235242` (both outside after the ride).

`-Members` accepts either separate PowerShell array values or one comma-separated string; `RunTest.ps1` splits both forms, so Client1=62, Client2=40 and Client3=07 stay bound instead of falling back to a white commando.

`movers` on RAS_02A with `-Options "?CoopTestAt=-9087,-3050,-156?CoopTestLook=-9087,-2553,-156?CoopTestOpenDoors=1?CoopTestCloseStart=1"` puts host and client in front of ExitDoor, closes the chapter-start menu through `MenuTemplate.CloseMenu`, and opens the real anti-portal doors at step 2. `CoopTestCloseStart=1` is a test-only way to close the host's current start menu without mouse coordinates. Capture the `opening ... Tag=ExitDoor` marker in `-Grid`; both sides must show the same open passage. This controlled test does not prove the old intermittent invisible-wall report is fixed.

`snipeorder` works on any weapon position (`CoopTestTag`): GEO_04D anti-armor with `-Members Commando62Delta -Delay 15 -Options "?CoopTestTag=MarkerAntiArmor00?CoopTestTrigger=Spawn09,UpdateTrackerAA?CoopTestWatch=SpiderDroid?CoopTestBots=1?CoopTestSteps=110?CoopTestNoCatchUp=1"`: `CoopTestTrigger` fires the level's events at the start, `CoopTestBots=1` puts the AI members next to the host, `CoopTestWatch` logs those pawns' health. `elite` follows any pawn (`CoopTestTag`), `CoopTestMover=<tag>` logs that mover, the triggers that move it with the pawns in them and the client's copy (`MoverLog`).

`HudNames` (a client test command, also sent by `hud` at step 2): every commando's name over its head as host and client have them (`hud names:`).

`hud` checks the clients' HUD: the host's icon and the objective tracker taken from the host's helmet. `?CoopTestClientRes=1280x720` sets the clients' window size (steps 0 and 2). The test keeps its own target, reapplies it after the level's start scripts, and logs `tracker host show` / `tracker client show` with actor and world position before hiding it. On GEO_01A the level's own script also points at the bacta dispenser, so a valid run must show the same logged target on every side. The verified four-window target was `JumpDest5` at `2378.83,-173.71,-1682.49`.

`markericon` selects a `SquadMarker` by `CoopTestTag`, puts host and clients at separate positions in front of it, and attempts both `UseMarker` and `UsePanel` at step 2. The expected distant result is the interactive item's native icon, with no squad-order hologram and no order or panel activation: `active=False`, panel `Locked`, `activating=False`, `used=False`. Client logs also show `TargetMarker`, `TargetType`, native alpha and participant-icon visibility. `CoopTestNear=1` uses the item's own `NavPts[0]`; when present, far positions are also based on that native interaction point. `CoopTestFreeze=1` holds the visual fixture. Only `CoopTestIsolate=1` enables `IsolateTestItemIcons`/`IsolateLookedItem`, which suppress every other native icon and remove other pawns from the controlled trace; ordinary multi-object tests leave every available icon visible. Verified far/near pairs: hack door `CoopShots-20261214-003517`/`004420`, demolition `004718`/`004834`. Far clients have `TargetType=0`; near clients get `8` only when native use rules allow it. Host order targeting is unchanged. Ordinary non-isolated runs also verify every available icon: all three bactas on every client in `011350`, both door markers in `011525`, and the demolition marker in `011630`; test isolation now requires `CoopTestIsolate=1`.

```
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\RunTest.ps1 -Map YYY_01B -Clients 3 -Test markericon -Delay 20 -Options "?CoopTestTag=MarkerDoorBreach?CoopTestNoCatchUp=1?CoopTestCloseStart=1" -Seconds 50 -Grid
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\RunTest.ps1 -Map GEO_01C -Clients 3 -Members Commando62Delta,Commando40Delta,Commando07Delta -Test markericon -Delay 20 -Options "?CoopTestTag=MarkerDoorBreachHologuy?CoopTestNoCatchUp=1?CoopTestCloseStart=1" -Seconds 50 -Grid
```

`bactaicon` uses the nearest dispenser and separate near positions. `CoopTestUse=1` holds and releases the real Use path; read `UsingItem` and health, not only the prompt. `CoopTestAt` / `CoopTestLook` select a fixed distant viewpoint; in that mode positions and physics are frozen so the visual comparison does not turn into a movement test. The verified YYY_01B distant scene is `?CoopTestAt=-2500,900,-236?CoopTestLook=-3265,1614,-216`. Occluded dispensers stay occluded; no HUD or `AlwaysVisible` replacement is expected. The large targeted circle is accepted only from native `TGT_Panel` while the server shows its marker, so `PlayerRange` is the exact threshold. The original small world icon remains visible under the crosshair through two client-only native suppression patches, including alongside the large icon. `CoopShots-20261214-002845` shows only the small icon at distance; `005722` shows both at close range, and logs confirm `TargetType=8` for all three clients only inside the threshold. Without isolation, `CoopShots-20261214-011350` shows all three dispensers' small icons on every client, including the aimed one. The host is unchanged and no replacement icon is drawn. A distant `CoopTestUse=1` run kept health at 60 after the real Use attempt. Near YYY_04C Use restored the acting client's health 60→400 (`CoopShots-20261213-002246`); the final `TGT_Panel` selection build again logged 60→400. Adding `?CoopTestPriority=1` spawns a target and activates `StanceEngageTarget`, so the same view also checks the native F health bar and the distant order prompt. `CoopTestHideMarkers=1` is a diagnostic control that suppresses all squad markers, not the item icons.

The 2026-12-12 four-window run with `CoopTestPriority=1` (`CoopShots-20261212-214709`) shows `TARGET HEALTH` and the real world marker on every client, with the order prompt only on the host. `CoopTargetSquad` keeps one required but empty member slot: native `DrawMarkerText` sees no living member and produces no client order text. The subsequent `targetmark` run with three clients retained HP and cleared it after death, confirming that the empty slot did not remove the F presentation. The marker-change regression on 2026-12-13 (`CoopShots-20261213-002517`) again shows the original F frame/effect and HP on all four windows, with player names intact.

`charge` uses `CoopTestPanelTag=DemolitionCharge00` on GEO_04A or `DemolitionChargeBrokenDoor` on GEO_01B, with `CoopTestUse=1?CoopTestWatch=1`. A successful four-window run shows `UsingItem`, `Panel=Placed Activating=True`, then `Panel=Armed Activating=False`; capture on `CoopTest: charge:.*PC=UsingItem`. The verified run `CoopShots-20261213-001953` also has no squad-marker clone silhouettes. This verifies placement/arming, not a separate final detonation.

`CoopTest=ride` on GEO_05A uses `?CoopTestTag=Lift04?CoopTestWait=1?CoopTestCloseStart=1?CoopTestNoCatchUp=1` with two clients and `-Delay 5`. The test's later `no mover` lines belong to the automatic GEO_05B travel, not a failed ride. On 2026-12-12 `Lift04` started by standing, reached Z 18617 from 14862 and travelled to GEO_05B with both clients at `Dist=0`; `ME_IgnoreWhenEncroach` was set from registration, before a rider was detected. `Lift01` also completed its native open/close cycle. Shared lifts are marked done only at the final keyframe, so an intermediate stop can be triggered again.

A plain RAS_03B start with three clients checks the start gate, not `ride`: `CoopGame: start lift Elevator released after 11.35 s, clients ready True` follows all three fresh spawns and `CoopLiftRide`. `CoopShots-20261212-223226` shows every client inside the cabin with no host model. The earlier 3.10 s release was before the first spawn and is not a valid readiness result.

`matinee` on YYY_04A finds the `WookieeFlyBy` scene and its `WookieeDropship`, places the players at the trigger, and triggers the host scene. Host `matinee: step` and client `matinee client scene/ship` lines compare execution and positions. This scene has no client `SceneManager`: it is `AFFECT_Actor`, and the replicated ship is the expected client path. It does not verify camera-affecting matinees or joining in the middle of the flight.

`Tools/Shot.ps1` takes bursts of screenshots of every game window, optionally when a marker appears in a log:

```
powershell -ExecutionPolicy Bypass -File ModCoop\Tools\Shot.ps1 -Count 6 -Interval 0.5 -WaitLog CoopClient1.log -WaitFor "takes over"
```

The game windows have to be visible: a window covered by something else is skipped with a warning. `-DrawCovered` uses the existing `PrintWindow` path without activating the window or disturbing mouse input; use it for the isolated visual marker comparisons instead of `-Front`.

`bDebugLog=True` in `[ModCoop.CoopConfig]` of `Save\ModCoop.ini` logs positions and health every second.

### Host F priority target

`CoopTest=targetmark` on GEO_01A (`-Clients 3 -Delay 20 -Options "?CoopTestCloseStart=1" -Grid`) spawns one BattleDroid, waits for all clients to leave intro, places them and uses client-side `LookAt` (server ClientSetRotation is not a valid client input source). The host then calls the real `Use`: `TGT_Enemy` becomes host `TGT_EngagedEnemy`, `Squad.CommandedEnemy` and `StanceEngageTarget` are logged. Step 4 deliberately looks away while the target must remain; step 7 damages it, step 10 kills it.

`CoopTest=balancedata` dumps live weapon/projectile/enemy defaults; the resulting reference is `Notes/Balance.md`. `CoopTest=balanceroles` on YYY_04C with three clients checks role ammunition, DC-15 charge use, friendly-fire scale and every panel's permission/default duration. The 2026-12-12 run measured Boss 450/450, Sev 30 sniper + 7 thermal, Fixer 7 EMP and 0.5 charge per shot, Scorch 6 anti-armor + 7 thermal; Scorch plant 10→6.5 s, Fixer hack/disarm 10→7.5 and 5→3.75 s. Sev can disarm/use terminals but cannot place marked demolition; Scorch cannot use terminals.

`CoopTest=balancedamage` uses a stationary 400-HP BattleDroid and direct `StanceEngageTarget` so the test does not depend on enemy raycast selection. On GEO_03C with one Sev client, the ordinary run verifies direct F damage 20→21, real Sev sniper damage after stock game rules 70→84.525, then 20 without F and `balancedamage PASS`. A separate controlled host blaster hit also measured 20→21. Adding `?CoopTestZoom=1` uses the real `FOV(0)` scope path: the client logs `bZoom=True`, and the zoomed Sev shot is 120.40→145.383, followed by no-F damage and `balancedamage PASS`. The zoom value is a stock weapon/game-rule modifier, not an extra co-op multiplier.

`CoopTest=friendlyfire` on GEO_01A with one client places the players 300 units apart, disables other pawn controllers and fires the real DC-17 in both directions. It checks actual projectile damage, not a direct `TakeDamage` fixture. The verified run reduced client shields 100→80 from host fire and host shields 100→82 from client fire, ending in `friendlyfire PASS: real projectile damage in both directions`. Check shields as well as health: commandos absorb damage into shields first. F/Sev bonuses remain excluded from friendly targets.

Host baseline before replication: `CoopShots-20261205-195722` shows the native left `TARGET HEALTH` bar. The user clarified that the red ring is ordinary enemy-hover UI, not the priority marker, and that target health must persist after looking away. The user also observed the client bar live; `Shot.ps1` and KimiCU captures did not reliably include this working-target HUD element, so screenshots alone are not the acceptance check.

Final automated run with host + 3 clients: every client received the target, logged `commandedHealth=100.00` then `90.00`, retained `commanded` with `Target=None` while looking away, and received `None` after death. No crashes. Native values in the draw scope: nonempty `CoopTargetSquad`, `StanceEngageTarget`, `StanceType=4`, correct target. The host's AI order and stance are set by the original `Use`, not synthesized on clients. `CoopShots-20261206-103206` shows the original `HoloHUD_EngageEnemy` animation and native HP in every client window. `CoopNative.SpawnPriorityTargetEffect` uses the same `ULevel::SpawnActor` class/Owner/Template arguments as the native `SetStance` effect branch; no script Canvas frame or post-spawn `SetBase`/`Trigger` is used.

### Buffered proxy motion (PR #1)

The 0.92 integration replaces `SmoothedPawn` with timestamped movement/facing/animation tracks. Native DLL and UnrealScript must be rebuilt together with `Tools/Build.ps1`. The initial 0.91 merge was compiled on 2026-12-05 without game tests at the user's request. After the F-marker work, 0.92 passed `npc` and `squadwalk` with host + 3 clients and `turret` with host + 1 client: native receive/capture installed, `CoopSendTiming` active, no `CoopMotionEvent`, no crashes; the turret target was gone on steps 18–20. World captures are in `CoopShots-20261205-204419`; squadwalk was also inspected through KimiCU. One PC proves these paths only, not real-network smoothness. Do not attribute the PR author's controlled-test measurements to this merge.

Runtime diagnostics: `CoopSendTiming` reports sender cadence/deferrals and `CoopMotionEvent` reports stale/tear-off transitions. Console switches `CoopPrediction`, `CoopPresentation` and experimental `CoopMotionCurves` are intended for later controlled comparisons. Existing `CoopNet`/`CoopNetAnim` output remains active, but its name/class resolver does not reliably identify network-spawned NPCs and must not be used as proof of their visual error.

### Network and animation probe

The 0.92 diagnostic build always runs the probe on every host/client connection; there is no configuration or URL switch. It adds several log lines per second and a small amount of unreliable traffic. Play one short representative run, then collect the logs from every PC.

- `CoopNet: rtt` is written by the host once per client response. `rttMs` comes from the host's own `CoopNative.GetRealTime`, so the two PC clocks do not need to be synchronized. `pingMs` is the engine's `PlayerReplicationInfo.Ping` for comparison. `jitterMs` is the absolute difference from the smoothed RTT; avg/min/max and a 10-sample window are included. `upReceived/upLost/upLossPct` count client→host acknowledgements; `downReceived/downLost` count host→client probes reported by that client. Duplicate/old sequence numbers do not increase the received count. A final lost packet cannot be counted until a newer one arrives, so these counters are a lower bound.
- `CoopNet: probe side=client` is the matching client receive line, with both real-time clocks and both `Level.TimeSeconds` values. Level times have different origins while loading; their difference is not latency.
- `CoopNetAnim:` pairs a `side=server` line with each client's `side=client` line by player, `snapshot` and `slot`. Once a second the set contains the host pawn, that client's pawn and up to three nearest uncontrolled living NPCs. A queue sends one pawn RPC per connection every 0.05 s to avoid same-frame unreliable-RPC loss. Every set has one server timestamp.
- `posError` compares logical positions. `visualError` also includes `PrePivot`, so it distinguishes the displayed mesh offset used by `SmoothProxies`. Yaw is logged in Unreal units and degrees. Base, physics, velocity, animation name/frame and `CurrentIdleState` appear on both sides. `frameError` is meaningful only with `sameAnim=True`.
- `present=False` means the client has no matching local actor (searched by name, class and nearest server position); it is not by itself proof of packet loss. No actor is spawned and no movement, physics or animation is changed by this probe.

The probe was checked on GEO_01A with a host and three clients on one PC: 120 RTT lines, 612 server snapshots, 185/186/186 client snapshots (including explicit absent actors), all required fields present and no crashes. Before the always-on change, a separate run without the option had no `CoopNet`/`CoopNetAnim` lines. After the switch, an ordinary no-options GEO_01A run (host + 1 client, 25 s) automatically produced 23 RTT lines, 124 server and 108 client snapshots, with no crashes; sanitised logs are in `CoopLogs-20261125-194430.zip`. Loopback validates the instrumentation, not internet RTT, jitter, loss or perceived smoothness. For the real measurement, play the same combat, door breach, rope and lift scenes on two PCs, then send `Collect-Logs.bat` output from **each** PC.

## What tests can't cover

One PC has no real latency. Most levels were only checked for loading, joining and the level change. Scenes in the middle of levels and combat with the squad need people. Steam needs two PCs for a real result. Tests by IP on one PC all share `127.0.0.1`.

## Verification levels

Use these exact words in DEVLOG and release notes:

- **code review**: read and reasoned, not run
- **automated test**: a named scenario, its log line or screenshot checked
- **manual play**: a person played it, say how many PCs
- **pending**: nothing of the above yet

A fix without a reproduction is written as unverified. An automated test never counts as manual play.

## Reading logs

| Look for | Meaning |
|---|---|
| `ModCoop version` | Build of each side |
| `heard`, `counter`, `script state of`, `takes over`, `spawner`, `missed ... passing it on` | How far a level script got, which factories spawned |
| `General protection`, `Assertion failed`, `Caught a crash` | Crash, resolve the stack |
| `Status` | Periodic state of both sides, includes weapons |
| `use pressed`, `use done`, `use kept`, `squad command` | Use and orders |
| `timed out`, `Reconnect attempt` | Network path trouble |
| `camera off the eyes`, `duplicate weapon` | The two open bugs of 0.73 |

## Bug report

- level and place
- expected and what happened
- `CoopLogs-*.zip` from **each** PC (`Collect-Logs.bat` in `GameData`)
- screenshots from host and client at the same place for anything visual

## Map analysis

`Tools/MapScan` reads the game's `.ctm` packages. Run with `python -I`, the paths are found by themselves.

| Script | Use |
|---|---|
| `mapscan.py <map.ctm> [class ...] > dump.txt` | Text dump of a map |
| `seq.py <dump.txt> <tag regex>` | Scripts with their actions |
| `disp.py <map.ctm> <Event>` | Who references an event, also inside `Dispatcher` arrays that the dump prints as `arr(N)` |
| `squadscan.py [map ...]` | What counts squad members or players |
| `memberevents.py [map ...]` | Events only squad member scripts trigger: what breaks when a client takes the member |
| `clientmissing.py` | Placed actors that never exist on clients |

Scenario `levelinfo` also prints the scripts of a running level to `CoopHost.log`.

Old notes and skills name these under `scratchpad/`, which is gone. `holdkey.ps1`, `clickat.ps1` (fake input for tests) and the one-off scans `hostonly`, `serveronly`, `markers`, `lifts`, `anims`, `conditions`, `emitters`, `markerevents` weren't restored. `disasm_tool.py` for resolving crash stacks isn't restored either: use the exports of the DLLs with `pefile`.
