# Co-op balance reference

Measured from live class defaults with `CoopTest=balancedata` on GEO_01A, host log `CoopTestLogs-20261212-201225`. These are the values in the installed game, not assumptions from exported source defaults.

Class defaults do not include per-map overrides, difficulty rules, damage variance, shield state, distance falloff, explosion falloff or final hit resolution. Body/head calculations below therefore describe a direct close-range hit with no shield and no additional damage-type modifier. Explosions normally have no hit bone, so the head column does not apply to splash damage.

## Player weapons

| Weapon / ammunition | Damage source | Direct damage | Radius | Default reserve / pickup | Notes |
|---|---|---:|---:|---:|---|
| DC-17m blaster | ammo + `DC17BlasterProj` | 20 | 0 | 300 | Range 5000 |
| DC-17m sniper | `DC17mSniperAmmo` | 175 | 0 | 20 | Range 10000; `DC17mSniperProj` itself carries 0 |
| DC-15 sidearm | ammo + `DC15Proj` | 55 | 0 | recharge cap 5 | Recharging weapon, not a conventional reserve |
| Slaver shotgun | `ShotgunAmmo` | 28 per pellet | 0 | 24 / 8 | 8 pellets: 224 if all connect |
| Mercenary SMG | `SMGAmmo` | 10 | 0 | 160 / 60 | `SMGProj` carries 0 |
| Concussion rifle | `ConcussionRifleAmmo` | 300 | 700 | 10 |  |
| Trandoshan heavy rifle | ammo / `TrandoshanRifleProj` | 20 / 40 | 0 | 400 / 200 | The two defaults differ; final live-hit verification is required |
| Bowcaster | ammo + `BowcasterProj` | 120 | 0 | 24 | Charged `BowcasterSkewerProj`: 800 |
| Elite beam | `EliteBeamAmmo` | 80 | 0 | 450 | Beam tick damage, not a whole burst |
| Scav beam | `ScavBeamAmmo` | 1 | 0 | 500 | Beam tick damage |
| Thermal detonator | `ThermalDetonatorProj` | 400 | 600 | 5 | Ammo class damage is 0; projectile carries the damage |
| Sonic detonator | `SonicDetonatorProj` | 400 | 800 | 5 |  |
| EMP grenade | `EMPGrenadeProj` | 0 | 1024 | 5 | Effect rather than direct health damage |
| Flashbang | `FlashBangProj` | 0 | 4096 | 5 | Effect rather than direct health damage |
| DC-17m anti-armor | ammo + `AntiArmorProj` | 400 | 800 | 4 |  |

## Turrets

| Turret | Ammo damage | Projectile damage | Radius |
|---|---:|---:|---:|
| Heavy | 100 | 1000 | 1024 |
| Wookiee | 10 | 75 | 0 |
| E-Web | 12 | 50 | 0 |
| Missile | 100 | 150 | 500 |
| Gunship | 50 | beam actor, not `Projectile` | 0 |

## Enemy defaults and weak spots

`Health` is the initial class-default health. `MaxHealth` is included verbatim because several installed defaults intentionally or historically differ from it. A spawn on a map can override both.

| Enemy | Health | MaxHealth | Shields / max | Weak-spot multiplier |
|---|---:|---:|---:|---:|
| Battle droid | 75 | 100 | 0 / 0 | Head ×1 |
| Super battle droid | 400 | 500 | 0 / 0 | Head ×2 |
| SBD half | 100 | 100 | 0 / 0 | Head ×2 |
| Droideka | 0 | 400 | 5 / 800 | Head ×2; concrete map spawn must be measured |
| Trandoshan slaver | 150 | 150 | 0 / 0 | Head ×2 |
| Trandoshan mercenary | 220 | 220 | 0 / 0 | Head ×2 |
| Trandoshan heavy | 1500 | 1500 | 0 / 0 | Head ×2 |
| Trandoshan scav | 75 | 50 | 0 / 0 | Head ×2 |
| Geonosian drone | 50 | 50 | 0 / 0 | Head ×2 |
| Geonosian warrior | 100 | 300 | 0 / 0 | Head ×2 |
| Geonosian elite | 1000 | 1000 | 0 / 0 | Head ×2 |
| Dwarf spider droid | 1500 | 5000 | 0 / 0 | Eye ×2 |
| Grievous guard | 2000 | 2000 | 250 / 250 | Head ×2 |

## Damage against targets

For ordinary organic/droid targets other than the basic battle droid, a weak-spot hit doubles the listed direct damage. The basic battle droid has no headshot bonus. The dwarf spider droid uses its eye rather than its head.

| Weapon | Body | Weak spot ×2 | F target body ×1.05 | F target weak spot |
|---|---:|---:|---:|---:|
| DC-17m blaster | 20 | 40 | 21 | 42 |
| DC-17m sniper | 175 | 350 | 183.75 | 367.50 |
| Sev sniper ×1.15 | 201.25 | 402.50 | 211.31 | 422.63 |
| DC-15 | 55 | 110 | 57.75 | 115.50 |
| Shotgun, one pellet | 28 | 56 | 29.40 | 58.80 |
| Shotgun, all 8 pellets | 224 | 448 | 235.20 | 470.40 |
| SMG | 10 | 20 | 10.50 | 21 |
| Concussion rifle, direct | 300 | 600 | 315 | 630 |
| Trandoshan rifle, projectile default | 40 | 80 | 42 | 84 |
| Bowcaster | 120 | 240 | 126 | 252 |
| Bowcaster charged | 800 | 1600 | 840 | 1680 |
| Elite beam tick | 80 | 160 | 84 | 168 |
| Anti-armor, direct | 400 | 800 | 420 | 840 |

F and Sev multiply, rather than add: `175 × 1.15 × 1.05 = 211.3125` before the weak-spot multiplier.

## Shots to kill: sniper comparison

Rounded up from initial default health, with no shields, map overrides or other modifiers.

| Enemy | Normal body / weak spot | Sev body / weak spot | Normal F body / weak spot | Sev + F body / weak spot |
|---|---:|---:|---:|---:|
| Battle droid, 75 HP | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Super battle droid, 400 HP | 3 / 2 | 2 / 1 | 3 / 2 | 2 / 1 |
| SBD half, 100 HP | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Trandoshan slaver, 150 HP | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Trandoshan mercenary, 220 HP | 2 / 1 | 2 / 1 | 2 / 1 | 2 / 1 |
| Trandoshan heavy, 1500 HP | 9 / 5 | 8 / 4 | 9 / 5 | 8 / 4 |
| Geonosian elite, 1000 HP | 6 / 3 | 5 / 3 | 6 / 3 | 5 / 3 |
| Dwarf spider droid, 1500 HP | 9 / 5 | 8 / 4 | 9 / 5 | 8 / 4 |
| Grievous guard, 2000 HP after shield | 12 / 6 | 10 / 5 | 11 / 6 | 10 / 5 |

## Chosen co-op modifiers

- Sev sniper damage: ×1.15.
- Host F priority target: all incoming squad damage ×1.05 while that living target remains commanded.
- Combined Sev + F sniper damage: ×1.2075.
- The multipliers must be applied on the server to actual enemy damage, not to friendly fire or cosmetic projectile values.

## Live-fire verification (2026-12-12)

The stock game applies its own difficulty/weapon modifiers before the co-op multipliers. Therefore live values below are not identical to the raw class defaults above, but their ratios prove the co-op changes.

| Real shot | Stock value entering co-op | Co-op result | Verification |
|---|---:|---:|---|
| Host blaster at F target | 20 | 21 | `balancedamage PASS` |
| Sev sniper from hip, with F | 70 | 84.525 | `70 × 1.15 × 1.05`; `balancedamage PASS` |
| Sev sniper with native scope, with F | 120.40 | 145.383 | `120.40 × 1.15 × 1.05`; client `bZoom=True`; `balancedamage PASS` |
| Same target after clearing F | 20 | 20 | Bonus removed |

Scope zoom changes damage through the stock weapon/game rules. Co-op does not add a separate zoom multiplier; it scales the result of those rules. Friendly commandos are excluded from both bonuses.
