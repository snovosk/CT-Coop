class CoopBalanceTest extends Object abstract;
#exec OBJ LOAD FILE="CTInventory.u"

/*
 * CoopBalanceTest
 * Purpose: dump actual class defaults used by the game before balance changes.
 * Entry points: CoopGame.TickTest with CoopTest=balancedata, balanceroles or balancedamage.
 * Logging: CoopTest: balance weapon/projectile/enemy/role/pistol/friendly/shot.
 * State: none.
 * Known limitations: values are class defaults, not map overrides or final damage after hit modifiers.
 */

static function DumpWeapon(class<Ammunition> A)
{
	Log("CoopTest: balance weapon class=" $ A.Name $ " damage=" $ A.default.Damage
		$ " damageRadius=" $ A.default.DamageRadius $ " dampening=" $ A.default.DamageDampening
		$ " range=" $ A.default.Range $ " maxAmmo=" $ A.default.MaxAmmo $ " ammoAmount=" $ A.default.AmmoAmount
		$ " damageType=" $ A.default.MyDamageType);
}

static function DumpProjectile(class<Projectile> P)
{
	Log("CoopTest: balance projectile class=" $ P.Name $ " damage=" $ P.default.Damage
		$ " damageRadius=" $ P.default.DamageRadius $ " speed=" $ P.default.Speed
		$ " maxSpeed=" $ P.default.MaxSpeed);
}

static function DumpEnemy(class<Pawn> P)
{
	Log("CoopTest: balance enemy class=" $ P.Name $ " health=" $ P.default.Health
		$ " maxHealth=" $ P.default.MaxHealth $ " shields=" $ P.default.Shields
		$ " maxShields=" $ P.default.MaxShields $ " healthLevel=" $ P.default.HealthLevel
		$ " cannotDie=" $ P.default.bCannotDie);
}

static function ForceRole(CoopGame Game, class<Pawn> MemberClass)
{
	local Controller C;
	local Pawn P;
	local CoopPlayer CP;

	foreach Game.DynamicActors(class'Pawn', P)
		if(P.Class == MemberClass)
			break;

	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);
		if(CP != None && CoopCommando(CP.Pawn) != None)
			break;
	}

	if(CP == None)
		return;
	if(P == None)
		P = Game.Spawn(MemberClass,,, CP.Pawn.Location + vect(0,0,120), CP.Pawn.Rotation);
	if(P == None)
	{
		Log("CoopTest: balance role could not spawn " $ MemberClass.Name);
		return;
	}

	Game.SetAssignment(CP, string(P.Class));
	Log("CoopTest: balance role forcing assigned takeover " $ CP.PlayerReplicationInfo.PlayerName $ " pawn=" $ P.Class.Name);
	Game.TakeOver(CP, P, true);
}

static function DumpRoles(CoopGame Game)
{
	local Controller C;
	local Inventory Inv;
	local Ammunition A;
	local DC15Ammo Pistol;
	local ActivateItem Item;
	local Controller OldUser;
	local float OldCharge;
	local PlayerController Host;
	local Weapon OldWeapon;

	Host = Game.GetHost();
	ForceRole(Game, class'Commando62Delta');
	ForceRole(Game, class'Commando40Delta');
	ForceRole(Game, class'Commando07Delta');

	Log("CoopTest: balance roles begin");
	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		if(PlayerController(C) == None || C.Pawn == None)
			continue;
		Log("CoopTest: balance role player=" $ PlayerController(C).PlayerReplicationInfo.PlayerName $ " pawn=" $ C.Pawn.Class.Name);
		for(Inv = C.Pawn.Inventory; Inv != None; Inv = Inv.Inventory)
		{
			A = Ammunition(Inv);
			if(A != None && (A.IsA('DC17mBlasterAmmo') || A.IsA('DC17mSniperAmmo') || A.IsA('DC17mAntiArmorAmmo') || A.IsA('ThermalDetonatorAmmo') || A.IsA('EMPGrenadeAmmo')))
				Log("CoopTest: balance role ammo=" $ A.Class.Name $ " amount=" $ A.AmmoAmount $ " max=" $ A.MaxAmmo);
		}
		Pistol = DC15Ammo(C.Pawn.FindInventoryType(class'DC15Ammo'));
		if(Pistol != None)
		{
			OldCharge = Pistol.Charge;
			Pistol.UseCharge(1);
			Log("CoopTest: balance pistol pawn=" $ C.Pawn.Class.Name $ " before=" $ OldCharge $ " after=" $ Pistol.Charge);
			Pistol.Charge = OldCharge;
		}
		if(Host != None && Host.Pawn != None && C.Pawn != Host.Pawn)
		{
			OldWeapon = C.Pawn.Weapon;
			C.Pawn.Weapon = Weapon(C.Pawn.FindInventoryType(class'DC17mSniper'));
			Log("CoopTest: balance friendly pawn=" $ C.Pawn.Class.Name $ " weapon=" $ C.Pawn.Weapon $ " scale=" $ class'CoopBalance'.static.DamageScale(Host.Pawn, C.Pawn, Host.Pawn));
			C.Pawn.Weapon = OldWeapon;
		}
		foreach Game.DynamicActors(class'ActivateItem', Item)
		{
			OldUser = Item.User;
			Item.User = C;
			Log("CoopTest: balance role panel=" $ Item.Class.Name $ " type=" $ Item.ActivateItemType $ " marker=" $ Item.SquadMarker $ " pawn=" $ C.Pawn.Class.Name
				$ " canUse=" $ class'CoopGame'.static.MemberCanUse(C.Pawn, Item) $ " duration=" $ Item.DefaultDuration());
			Item.User = OldUser;
		}
	}
	Log("CoopTest: balance roles end");
}

static function LogFriendlyShot(string Direction, PlayerController Host, CoopPlayer CP)
{
	local Projectile P;

	foreach Host.DynamicActors(class'Projectile', P)
		if(P.Instigator == Host.Pawn || P.Instigator == CP.Pawn)
			Log("CoopTest: friendlyfire projectile direction=" $ Direction $ " class=" $ P.Class.Name $ " instigator=" $ P.Instigator
				$ " loc=" $ P.Location $ " velocity=" $ P.Velocity $ " life=" $ P.LifeSpan);
	Log("CoopTest: friendlyfire state direction=" $ Direction $ " distance=" $ VSize(Host.Pawn.Location - CP.Pawn.Location)
		$ " hostState=" $ Host.GetStateName() $ " clientState=" $ CP.GetStateName()
		$ " hostWeapon=" $ Host.Pawn.Weapon $ " clientWeapon=" $ CP.Pawn.Weapon
		$ " hostGod=" $ Host.Pawn.InGodMode() $ " clientGod=" $ CP.Pawn.InGodMode()
		$ " hostIgnore=" $ Host.Pawn.bIgnoreFriendlyFire $ " clientIgnore=" $ CP.Pawn.bIgnoreFriendlyFire);
}

static function bool FriendlyFire(CoopGame Game)
{
	local PlayerController Host;
	local CoopPlayer CP;
	local Controller C;
	local vector Forward, V;
	local rotator Aim;
	local bool bHostHitClient, bClientHitHost;
	local Pawn OtherPawn;

	Host = Game.GetHost();
	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);
		if(CP != None && !Game.IsHost(CP) && CP.Pawn != None)
			break;
	}
	if(Host == None || Host.Pawn == None || CP == None)
	{
		Log("CoopTest: friendlyfire FAIL: missing players");
		return true;
	}
	Game.CloseTestStartMenu(Host);

	if(Game.TestStep == 0)
	{
		foreach Game.DynamicActors(class'Pawn', OtherPawn)
			if(PlayerController(OtherPawn.Controller) == None && OtherPawn.Controller != None)
			{
				OtherPawn.Controller.SetEnemy(None);
				OtherPawn.Controller.Disable('Tick');
			}
		Forward = vector(Host.Rotation);
		Forward.Z = 0;
		V = Host.Pawn.Location + Normal(Forward) * 300;
		CP.Pawn.SetLocation(V);
		CP.ClientSetLocation(V, rotator(Host.Pawn.Location - (V + CP.Pawn.EyePosition())));
		CP.Pawn.SetPhysics(PHYS_None);
		Host.Pawn.SetPhysics(PHYS_None);
		CP.bGodMode = false;
		Host.bGodMode = false;
		Game.TestFriendlyClientHealth = CP.Pawn.Health;
		Game.TestFriendlyHostHealth = Host.Pawn.Health;
		Game.TestFriendlyClientShields = CP.Pawn.Shields;
		Game.TestFriendlyHostShields = Host.Pawn.Shields;
		Host.ConsoleCommand("HoldWeapon DC17mBlaster");
		CP.ClientCoopTestCommand("HoldWeapon DC17mBlaster");
		CP.ClientCoopTestCommand("LookAt " $ (Host.Pawn.Location + vect(0,0,40)));
		Log("CoopTest: friendlyfire setup host=" $ Host.Pawn.Location $ " client=" $ CP.Pawn.Location
			$ " hostShields=" $ Host.Pawn.Shields $ " clientShields=" $ CP.Pawn.Shields $ " percent=" $ Game.GetFriendlyFirePercent());
		LogFriendlyShot("setup", Host, CP);
	}
	else if(Game.TestStep == 1)
	{
		Aim = rotator(CP.Pawn.Location + vect(0,0,40) - (Host.Pawn.Location + Host.Pawn.EyePosition()));
		Host.SetRotation(Aim);
		Host.bFire = 1;
		Host.Fire(0);
		Log("CoopTest: friendlyfire host firing weapon=" $ Host.Pawn.Weapon $ " rotation=" $ Host.Rotation);
	}
	else if(Game.TestStep == 2)
	{
		Host.bFire = 0;
		Host.StopFire(0);
		bHostHitClient = CP.Pawn.Shields < Game.TestFriendlyClientShields || CP.Pawn.Health < Game.TestFriendlyClientHealth;
		Log("CoopTest: friendlyfire host projectile result clientHealth=" $ CP.Pawn.Health $ " clientShields=" $ CP.Pawn.Shields $ " hit=" $ bHostHitClient);
		LogFriendlyShot("host to client", Host, CP);
		if(bHostHitClient)
			Game.TestSubStep = 1;
		CP.ClientCoopTestCommand("LookAt " $ (Host.Pawn.Location + vect(0,0,40)));
		CP.ClientCoopTestCommand("HoldFire");
	}
	else if(Game.TestStep == 3)
	{
		CP.ClientCoopTestCommand("ReleaseFire");
		bClientHitHost = Host.Pawn.Shields < Game.TestFriendlyHostShields || Host.Pawn.Health < Game.TestFriendlyHostHealth;
		bHostHitClient = Game.TestSubStep == 1;
		Log("CoopTest: friendlyfire client projectile result hostHealth=" $ Host.Pawn.Health $ " hostShields=" $ Host.Pawn.Shields $ " hit=" $ bClientHitHost);
		LogFriendlyShot("client to host", Host, CP);
		CP.Pawn.Health = Game.TestFriendlyClientHealth;
		Host.Pawn.Health = Game.TestFriendlyHostHealth;
		CP.Pawn.SetShields(Game.TestFriendlyClientShields);
		Host.Pawn.SetShields(Game.TestFriendlyHostShields);
		CP.bGodMode = true;
		Host.bGodMode = true;
		CP.ClientCoopTestCommand("PawnLog");
		if(bHostHitClient && bClientHitHost)
			Log("CoopTest: friendlyfire PASS: real projectile damage in both directions");
		else
			Log("CoopTest: friendlyfire FAIL: real projectile hostToClient=" $ bHostHitClient $ " clientToHost=" $ bClientHitHost);
		return true;
	}
	++Game.TestStep;
	Game.TestTime = Game.Level.TimeSeconds + 1.0;
	return false;
}

static function bool IsScenario(string Action)
{
	return Action ~= "balancedata" || Action ~= "balanceroles" || Action ~= "friendlyfire";
}

static function bool Run(CoopGame Game)
{
	if(Game.TestAction ~= "balancedata")
		Dump(Game);
	else if(Game.TestAction ~= "balanceroles")
		DumpRoles(Game);
	else
		return FriendlyFire(Game);
	return true;
}

static function Dump(CoopGame Game)
{
	local int FriendlyPercent;

	Log("CoopTest: balance defaults begin");

	FriendlyPercent = Game.GetFriendlyFirePercent();
	Log("CoopTest: balance friendlyFirePercent=" $ FriendlyPercent);
	DumpWeapon(class'DC17mBlasterAmmo');
	DumpWeapon(class'DC17mSniperAmmo');
	DumpWeapon(class'DC15Ammo');
	DumpWeapon(class'ShotgunAmmo');
	DumpWeapon(class'SMGAmmo');
	DumpWeapon(class'ConcussionRifleAmmo');
	DumpWeapon(class'TrandoshanRifleAmmo');
	DumpWeapon(class'BowcasterAmmo');
	DumpWeapon(class'EliteBeamAmmo');
	DumpWeapon(class'ScavBeamAmmo');
	DumpWeapon(class'ThermalDetonatorAmmo');
	DumpWeapon(class'SonicDetonatorAmmo');
	DumpWeapon(class'EMPGrenadeAmmo');
	DumpWeapon(class'FlashBangAmmo');
	DumpWeapon(class'DC17mAntiArmorAmmo');
	DumpWeapon(class'HeavyTurretAmmo');
	DumpWeapon(class'WookieeTurretAmmo');
	DumpWeapon(class'EWebTurretAmmo');
	DumpWeapon(class'MissileTurretAmmo');
	DumpWeapon(class'GunshipTurretAmmo');
	DumpProjectile(class'DC17BlasterProj');
	DumpProjectile(class'DC17mSniperProj');
	DumpProjectile(class'DC15Proj');
	DumpProjectile(class'SMGProj');
	DumpProjectile(class'TrandoshanRifleProj');
	DumpProjectile(class'BowcasterProj');
	DumpProjectile(class'BowcasterSkewerProj');
	DumpProjectile(class'ThermalDetonatorProj');
	DumpProjectile(class'SonicDetonatorProj');
	DumpProjectile(class'EMPGrenadeProj');
	DumpProjectile(class'FlashBangProj');
	DumpProjectile(class'AntiArmorProj');
	DumpProjectile(class'HeavyTurretProj');
	DumpProjectile(class'WookieeTurretProj');
	DumpProjectile(class'EWebTurretProj');
	DumpProjectile(class'MissileTurretProj');
	DumpEnemy(class'BattleDroid');
	DumpEnemy(class'SuperBattleDroid');
	DumpEnemy(class'SBDHalf');
	DumpEnemy(class'Droideka');
	DumpEnemy(class'TrandoshanSlaver');
	DumpEnemy(class'TrandoshanMercenary');
	DumpEnemy(class'TrandoshanHeavy');
	DumpEnemy(class'TrandoshanScav');
	DumpEnemy(class'GeonosianDrone');
	DumpEnemy(class'GeonosianElite');
	DumpEnemy(class'DwarfSpiderDroid');
	DumpEnemy(class'GeonosianWarrior');
	DumpEnemy(class'GrievousGuard');
	Log("CoopTest: balance defaults end");
}
