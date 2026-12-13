class CoopTurretTarget extends Object;

/*
 * CoopTurretTarget
 * Purpose: shots of a client on a WookieeCannon start at the player's camera and go to the crosshair like the host's shots.
 *   WookieeTurret fires from Weapon.TurretFire through an animation notify and aims at CTPlayer.HitLocation. On the server a
 *   client's HitLocation is stale or empty and native ticks leave the weapon at the pawn's feet. The server traces the client's
 *   view before the original shot, then moves only the new projectiles to the camera and preserves their original spread.
 *   Moving the weapon itself stops its repeating animation notify. HeavyTurret is covered separately by CoopTurretFire.
 * Entry points: Init (CoopExtension.Init), CoopTurretFireAtTarget (replaces Weapon.TurretFire, server).
 * Logging: CoopTest: turret target (only during the turret test).
 * State: Override. Camera and HitLocation are derived per shot; the client owns the aim, the server owns the trace and projectiles.
 * Known limitations: real latency and the visible shot need manual play on two PCs.
 */

var FunctionOverride Override;

function Init(class<Weapon> WeaponClass)
{
	Override = new class'FunctionOverride';
	Override.Init(WeaponClass, 'TurretFire', self, 'CoopTurretFireAtTarget');
}

// Server. AI and the host's own shots go on to the original unchanged
function CoopTurretFireAtTarget()
{
	local Weapon W;
	local Pawn P;
	local Turret T;
	local CoopPlayer CP;
	local Projectile Proj;
	local array<Projectile> PreviousProjectiles;
	local vector CameraLocation, End, HitLocation, HitNormal, OldWeaponLocation;
	local rotator OldAim, NewAim;
	local int i, Range;
	local bool bClientShot, bMoved;

	W = Weapon(Override.CurrentSelf);
	P = Pawn(W.Owner);

	if(P != None)
		CP = CoopPlayer(P.Controller);

	if(CP != None && Viewport(CP.Player) == None)
		T = Turret(CP.Machine);

	if(T != None && T.Gunner == P)
	{
		bClientShot = true;
		CameraLocation = CP.ServerTurretCamera(T, P);
		Range = 10000;

		if(W.AmmoType != None && W.AmmoType.Range > 0)
			Range = W.AmmoType.Range;

		End = CameraLocation + vector(class'CoopPlayer'.static.TurretView(T, T.Yaw, T.Pitch)) * Range;

		// The trace ignores the gunner, the turret of a player has no collision
		if(P.Trace(HitLocation, HitNormal, End, CameraLocation, true) != None)
			End = HitLocation;

		CP.HitLocation = End;
		T.TargetDirection = End - T.GetMuzzleLocation();
		OldWeaponLocation = W.Location;

		foreach T.DynamicActors(class'Projectile', Proj)
		{
			if(Proj.Instigator == P)
				PreviousProjectiles[PreviousProjectiles.Length] = Proj;
		}

		if(CoopGame(T.Level.Game) != None && CoopGame(T.Level.Game).TestAction ~= "turret" || CoopGame(T.Level.Game).TestAction ~= "finalturrets")
			Log("CoopTest: turret target: " $ W.Class.Name $ " server hit " $ CP.HitLocation $ " camera " $ CameraLocation $ " aim " $ class'CoopPlayer'.static.TurretView(T, T.Yaw, T.Pitch));
	}

	if(T == None && CP != None)
		T = Turret(CP.Machine);

	if(T != None && CoopGame(T.Level.Game) != None && CoopGame(T.Level.Game).TestAction ~= "turret" || CoopGame(T.Level.Game).TestAction ~= "finalturrets")
		Log("CoopTest: turret target: shot " $ W.Class.Name $ " controller " $ CP $ " weaponLoc " $ W.Location $ " muzzle " $ T.GetMuzzleLocation() $ " camera " $ T.GetCameraLocation() $ " gunner " $ P.Location);

	W.TurretFire();

	if(!bClientShot)
		return;

	OldAim = rotator(End - OldWeaponLocation);
	NewAim = rotator(End - CameraLocation);

	foreach T.DynamicActors(class'Projectile', Proj)
	{
		if(Proj.Instigator != P)
			continue;

		for(i = 0; i < PreviousProjectiles.Length; ++i)
		{
			if(PreviousProjectiles[i] == Proj)
				break;
		}

		if(i < PreviousProjectiles.Length)
			continue;

		NewAim = rotator(End - CameraLocation) + (Proj.Rotation - OldAim);
		bMoved = Proj.SetLocation(CameraLocation);
		Proj.SetRotation(NewAim);
		Proj.Velocity = vector(NewAim) * VSize(Proj.Velocity);

		if(CoopGame(T.Level.Game) != None && CoopGame(T.Level.Game).TestAction ~= "turret" || CoopGame(T.Level.Game).TestAction ~= "finalturrets")
			Log("CoopTest: turret target: projectile start " $ Proj.Location $ " moved " $ bMoved $ " direction " $ Normal(Proj.Velocity));
	}
}
