class CoopBalance extends Object abstract;

#exec OBJ LOAD FILE="CTInventory.u"

/*
 * CoopBalance
 * Purpose: named-squad role rules, initial role loadouts and authoritative damage bonuses.
 * Entry points: CoopGame.ReduceDamage, CoopGame.MemberCanUse, CoopExtension panel/ammo hooks, CoopGame equipment setup.
 * Logging: CoopBalance: loadout and CoopBalance: damage.
 * State: none; equipment is changed once after a pawn receives its player inventory.
 * Known limitations: an unmarked AIT_Demolition item is treated as a small charge; marked objectives belong to Scorch.
 */

const SEV_SNIPER_SCALE = 1.15;
const PRIORITY_TARGET_SCALE = 1.05;
const SEV_SNIPER_AMMO = 30;
const ROLE_EXTRA_AMMO = 2;
const BOSS_BLASTER_AMMO = 450;
const FIXER_SETUP_SCALE = 0.75;
const SCORCH_SETUP_SCALE = 0.65;
const FIXER_CHARGE_SCALE = 0.5;

static function bool IsSev(Pawn P)
{
	return P != None && P.IsA('Commando07Delta');
}

static function bool IsFixer(Pawn P)
{
	return P != None && P.IsA('Commando40Delta');
}

static function bool IsScorch(Pawn P)
{
	return P != None && P.IsA('Commando62Delta');
}

static function bool MemberCanUse(Pawn P, ActivateItem Item)
{
	if(P == None || Item == None || PlayerController(P.Controller) == None || !P.IsA('CloneCommando'))
		return true;

	if(!IsSev(P) && !IsFixer(P) && !IsScorch(P))
		return true;

	switch(Item.ActivateItemType)
	{
	case AIT_Demolition:
		return Item.SquadMarker == None || IsScorch(P);
	case AIT_BreachDoor:
		return true;
	case AIT_ProximityMine:
	case AIT_SetTrap:
		return IsScorch(P);
	case AIT_HackTerminal:
	case AIT_DisarmTrap:
		return IsFixer(P) || IsSev(P);
	case AIT_HackDoor:
		return IsFixer(P) || IsScorch(P);
	}

	return true;
}

static function float SetupDuration(Pawn User, ActivateItem Item, float Original)
{
	if(Item == None)
		return Original;

	switch(Item.ActivateItemType)
	{
	case AIT_HackTerminal:
	case AIT_HackDoor:
	case AIT_DisarmTrap:
		if(IsFixer(User))
			return Original * FIXER_SETUP_SCALE;
		break;
	case AIT_Demolition:
	case AIT_BreachDoor:
	case AIT_ProximityMine:
	case AIT_SetTrap:
		if(IsScorch(User))
			return Original * SCORCH_SETUP_SCALE;
		break;
	}

	return Original;
}

static function float ChargeUse(Pawn User, float Original)
{
	if(IsFixer(User))
		return Original * FIXER_CHARGE_SCALE;

	return Original;
}

static function AddAmmo(Pawn P, class<Ammunition> AmmoClass, int Extra, bool bGrant, optional int ExactMaximum)
{
	local Ammunition A;

	A = Ammunition(P.FindInventoryType(AmmoClass));
	if(A == None)
		return;

	if(ExactMaximum > 0)
		A.MaxAmmo = ExactMaximum;
	else
		A.MaxAmmo = Max(A.MaxAmmo, A.default.MaxAmmo + Extra);

	if(!bGrant)
		A.AmmoAmount = Min(A.AmmoAmount, A.MaxAmmo);
	else if(ExactMaximum > 0)
		A.AmmoAmount = ExactMaximum;
	else
		A.AmmoAmount = Min(A.MaxAmmo, A.AmmoAmount + Extra);

	Log("CoopBalance: loadout pawn=" $ P.Class.Name $ " ammo=" $ A.Class.Name $ " amount=" $ A.AmmoAmount $ " max=" $ A.MaxAmmo);
}

static function ApplyLoadout(Pawn P, bool bGrant)
{
	if(P == None)
		return;

	if(IsSev(P))
	{
		AddAmmo(P, class'DC17mSniperAmmo', 0, bGrant, SEV_SNIPER_AMMO);
		if(bGrant)
			AddAmmo(P, class'ThermalDetonatorAmmo', ROLE_EXTRA_AMMO, true);
	}
	else if(IsFixer(P) && bGrant)
		AddAmmo(P, class'EMPGrenadeAmmo', ROLE_EXTRA_AMMO, true);
	else if(IsScorch(P))
	{
		AddAmmo(P, class'DC17mAntiArmorAmmo', ROLE_EXTRA_AMMO, bGrant);
		if(bGrant)
			AddAmmo(P, class'ThermalDetonatorAmmo', ROLE_EXTRA_AMMO, true);
	}
}

static function ApplyBossLoadout(Pawn P, bool bGrant)
{
	local Ammunition A;

	if(P == None)
		return;

	A = Ammunition(P.FindInventoryType(class'DC17mBlasterAmmo'));
	if(A == None)
		return;

	A.MaxAmmo = BOSS_BLASTER_AMMO;
	if(bGrant)
		A.AmmoAmount = BOSS_BLASTER_AMMO;
	Log("CoopBalance: loadout pawn=" $ P.Class.Name $ " ammo=" $ A.Class.Name $ " amount=" $ A.AmmoAmount $ " max=" $ A.MaxAmmo);
}

static function float DamageScale(Pawn Injured, Pawn InstigatedBy, Pawn Host)
{
	local float Scale;
	local Squad Squad;

	Scale = 1.0;
	if(Injured == None || Injured.Health <= 0 || Injured.IsA('CloneCommando') || InstigatedBy == None || !InstigatedBy.IsA('CloneCommando'))
		return Scale;

	if(IsSev(InstigatedBy) && InstigatedBy.Weapon != None && InstigatedBy.Weapon.AmmoType != None && InstigatedBy.Weapon.AmmoType.IsA('DC17mSniperAmmo'))
		Scale *= SEV_SNIPER_SCALE;

	if(Host != None && Host.Squad != None)
	{
		Squad = Host.Squad;
		if(Squad.CommandedEnemy == Injured)
			Scale *= PRIORITY_TARGET_SCALE;
	}

	return Scale;
}
