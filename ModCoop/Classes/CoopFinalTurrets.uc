class CoopFinalTurrets extends Object;

/*
 * CoopFinalTurrets
 * Purpose: YYY_06D removes each named member from the squad before attaching it to a turret. A client must not wait without control.
 *   The member returns to its original AI script and mounts the turret; the client receives a temporary white CoopCommando behind the
 *   group. After MountedTurret4 the client takes its named pawn back on the same turret and can fire at the cruiser.
 * Entry points: Setup (CoopGame.CheckLevel), Check (CoopGame.Timer), Tick (CoopGame.Tick).
 * Logging: "CoopGame: final turrets:".
 * State: three member slots (07, 40, 62), one fade transition at a time. The server owns pawns, scripts and turrets; the client owns aim/fire.
 * Known limitations: Sev's trap uses the map's Gotcha/AckScary events and a damage fallback after four seconds so the native BigBoom
 *   cannot delete a living Sev first. Real latency and manual two-PC play are pending.
 */

var CoopGame Game;
var bool bOnMap;
var CoopPlayer Players[3];
var Pawn Members[3];
var Turret Turrets[3];
var array<byte> Started, Returned;
var bool bReturnStarted, bEndSequence, bTrapActive;
var float TrapStart;
var Pawn TrapEnemy;
var int PendingAction, PendingSlot;
var float PendingTime;

function Setup(CoopGame G)
{
	Game = G;
	bOnMap = Game.IsMap("YYY_06D");

	if(bOnMap)
	{
		Started.Length = 3;
		Returned.Length = 3;
		Game.ListenForEvent('07AtTurret');
		Game.ListenForEvent('40AtTurret');
		Game.ListenForEvent('62AtTurret');
		Game.ListenForEvent('MountedTurret4');
		Game.ListenForEvent('MakeBigBoom');
		Game.ListenForEvent('Regroup');
		Game.ListenForEvent('SevenNotComingHome');
		Log("CoopGame: final turrets: setup");
	}
}

function int SlotOf(string ClassName)
{
	if(ClassName ~= "CTCharacters.Commando07Delta")
		return 0;
	else if(ClassName ~= "CTCharacters.Commando40Delta")
		return 1;
	else if(ClassName ~= "CTCharacters.Commando62Delta")
		return 2;

	return -1;
}

function name SequenceTagOf(int Slot)
{
	if(Slot == 0)
		return 'ScriptedSequence07';
	else if(Slot == 1)
		return 'ScriptedSequence40';

	return 'ScriptedSequence62';
}

function name PointTagOf(int Slot)
{
	if(Slot == 0)
		return 'SquadMarkerSpotTurret1';
	else if(Slot == 1)
		return 'SquadMarkerSpotTurret2';

	return 'SquadMarkerSpotTurret3';
}

function name TurretTagOf(int Slot)
{
	if(Slot == 0)
		return 'WookieeCannon1';
	else if(Slot == 1)
		return 'WookieeCannon2';

	return 'WookieeCannon3';
}

function Turret FindMemberTurret(int Slot)
{
	local Actor Point;
	local Turret T, Best;

	foreach Game.AllActors(class'Actor', Point, PointTagOf(Slot))
		break;

	foreach Game.AllActors(class'Turret', T, TurretTagOf(Slot))
	{
		if(WookieeHeavyTurret(T) != None && (Best == None || (Point != None && VSize(T.Location - Point.Location) < VSize(Best.Location - Point.Location))))
			Best = T;
	}

	return Best;
}

function CoopPlayer FindMemberPlayer(int Slot)
{
	local Controller C;
	local CoopPlayer CP;

	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);

		if(CP != None && !Game.IsHost(CP) && CP.Pawn != None && SlotOf(string(CP.Pawn.Class)) == Slot)
			return CP;
	}

	return None;
}

function Fade(CoopPlayer CP, float Duration)
{
	local color Black;

	Black.A = 255;
	CP.ClientCoopScreenFade(Duration, Black);
}

function BeginMember(int Slot)
{
	if(Slot < 0 || Started[Slot] != 0)
		return;

	Players[Slot] = FindMemberPlayer(Slot);

	if(Players[Slot] == None)
		return;

	Started[Slot] = 1;
	Members[Slot] = Players[Slot].Pawn;
	Turrets[Slot] = FindMemberTurret(Slot);

	if(Turrets[Slot] == None)
	{
		Log("CoopGame: final turrets: no turret for " $ Members[Slot]);
		return;
	}

	PendingAction = 1;
	PendingSlot = Slot;
	PendingTime = Game.Level.TimeSeconds + 0.25;
	Fade(Players[Slot], 0.25);
	Log("CoopGame: final turrets: preparing " $ Members[Slot] $ " for " $ Turrets[Slot]);
}

function ScriptedController HandToMemberScript(CoopPlayer CP, Pawn Member)
{
	local ScriptedController AI;

	CP.UnPossess();
	AI = ScriptedController(Game.Spawn(Member.ControllerClass));

	if(AI == None)
	{
		CP.Possess(Member);
		return None;
	}

	AI.Possess(Member);
	CP.bInBreach = true;
	Game.StartWatching(CP, Member, false);
	return AI;
}

function bool ResumeMemberScript(int Slot, ScriptedController AI)
{
	local ScriptedSequence Sequence;
	local ScriptedController SC;

	SC = AI;

	if(SC == None)
		return false;

	foreach Game.AllActors(class'ScriptedSequence', Sequence, SequenceTagOf(Slot))
	{
		SC.SetPropertyText("SequenceScript", string(Sequence));
		SC.ActionNum = 2;
		SC.GotoState('Scripting');
		Sequence.SetActions(SC);
		Log("CoopGame: final turrets: " $ Members[Slot] $ " resumes " $ Sequence $ " at action 2, controller " $ SC $ " script " $ SC.SequenceScript $ " action " $ SC.ActionNum $ " state " $ SC.GetStateName());
		return true;
	}

	return false;
}

function bool MountTemporary(int Slot)
{
	local CoopPlayer CP;
	local Pawn P, Member;
	local ScriptedController AI;
	local PlayerController Host;

	CP = Players[Slot];
	Member = Members[Slot];
	Host = Game.GetHost();

	if(CP == None || Member == None || Host == None || Host.Pawn == None)
		return true;

	P = Game.SpawnCommandoNear(Host.Pawn.Location, Host.Pawn.Rotation);

	if(P == None)
		return false;

	AI = HandToMemberScript(CP, Member);

	if(AI == None)
	{
		P.Destroy();
		return false;
	}

	ResumeMemberScript(Slot, AI);
	CP.bInBreach = false;
	CP.WatchedMember = None;
	CP.GotoState('PlayerWalking');
	CP.ClientGotoState('PlayerWalking', '');
	P.SetTeamIndex(1);
	CP.Possess(P);
	CP.PawnClass = P.Class;
	CP.ClientSetRotation(P.Rotation);
	Game.SetPlayerDefaults(P);
	CP.ClientCoopWeaponsQuiet(true, None);
	P.AddDefaultInventory();
	Game.GiveHostWeapons(P);
	Game.EquipQuietly(CP, P);
	CoopCommando(P).SetCoopSkin(1);
	CP.bBehindView = false;
	CP.ClientSetBehindView(false);
	CP.IncapacitatedTime = 0;
	CP.DeadTime = 0;
	CP.SpawnWaitStart = 0;
	Fade(CP, -0.6);
	Log("CoopGame: final turrets: " $ CP.PlayerReplicationInfo.PlayerName $ " receives temporary " $ P $ ", " $ Member $ " is AI on " $ Turrets[Slot]);
	return true;
}

function ReturnMembers()
{
	local int i;
	local CoopPlayer CP;

	for(i = 0; i < 3; ++i)
	{
		CP = Players[i];

		if(CP == None || Returned[i] != 0 || Members[i] == None || Turrets[i] == None)
			continue;

		Returned[i] = 1;
		Game.TakeOver(CP, Members[i], true);

		Turrets[i].Gunner = None;
		Turrets[i].UsedBy(Members[i]);
		Turrets[i].Gunner = Members[i];
		CP.Machine = Turrets[i];
		CP.bClientTurretCamera = false;
		CP.GotoState('PlayerManningTurret');
		CP.ClientGotoState('PlayerManningTurret', '');
		Fade(CP, -0.6);
		Log("CoopGame: final turrets: " $ CP.PlayerReplicationInfo.PlayerName $ " returns to " $ Members[i] $ " on " $ Turrets[i]);
	}
}

function ResumeEndScript(int Slot)
{
	local ScriptedSequence Sequence;
	local ScriptedController SC;

	SC = ScriptedController(Members[Slot].Controller);

	if(SC == None)
		return;

	foreach Game.AllActors(class'ScriptedSequence', Sequence, SequenceTagOf(Slot))
	{
		SC.SetPropertyText("SequenceScript", string(Sequence));
		SC.ActionNum = 7;

		if(Slot == 0)
			SC.ActionNum = 10;
		else if(Slot == 2)
			SC.ActionNum = 9;

		SC.GotoState('Scripting');
		Sequence.SetActions(SC);
		Log("CoopGame: final turrets: " $ Members[Slot] $ " waits for the original ending at action " $ SC.ActionNum);
		return;
	}
}

function ReturnFinalAI(int Slot)
{
	local CoopPlayer CP;

	CP = Players[Slot];

	if(CP == None || Members[Slot] == None || CP.Pawn != Members[Slot])
		return;

	HandToMemberScript(CP, Members[Slot]);
	ResumeEndScript(Slot);
}

function StartSevTrap()
{
	local CoopPlayer CP;

	CP = Players[0];

	if(CP == None || Members[0] == None || CP.Pawn != Members[0])
		return;

	bTrapActive = true;
	TrapStart = Game.Level.TimeSeconds;
	CP.bGodMode = false;
	Members[0].Controller.bGodMode = false;
	Members[0].Health = Min(Members[0].Health, 50);
	Game.TriggerEvent('Gotcha', Members[0], Members[0]);
	Game.TriggerEvent('AckScary', Members[0], Members[0]);
	Log("CoopGame: final turrets: Sev trap started, Gotcha and AckScary");
}

function FinishSevTrap()
{
	local CoopPlayer CP;
	local PlayerController Host;

	CP = Players[0];
	Host = Game.GetHost();

	if(CP == None || Host == None || Host.Pawn == None)
		return;

	HandToMemberScript(CP, Members[0]);
	ResumeEndScript(0);
	Game.StartWatching(CP, Host.Pawn, false);
	Fade(CP, -0.6);
	Log("CoopGame: final turrets: Sev is down, the client watches the host");
}

function BeginEndSequence()
{
	local int i;

	if(bEndSequence)
		return;

	bEndSequence = true;
	PendingAction = 3;
	PendingTime = Game.Level.TimeSeconds + 0.25;

	for(i = 0; i < 3; ++i)
	{
		if(Players[i] != None)
			Fade(Players[i], 0.25);
	}

	StartSevTrap();
	Log("CoopGame: final turrets: MakeBigBoom, returning members to the original ending");
}

function Pawn FindNewMember(int Slot)
{
	local Pawn P;

	foreach Game.DynamicActors(class'Pawn', P)
	{
		if(P.Health <= 0 || PlayerController(P.Controller) != None)
			continue;

		if((Slot == 1 && P.Tag == 'Commando40DeltaNew') || (Slot == 2 && P.Tag == 'Commando62DeltaNew'))
			return P;
	}

	return None;
}

function WatchRegroup()
{
	local int i;
	local Pawn P;

	if(!bEndSequence)
		return;

	for(i = 1; i < 3; ++i)
	{
		if(Players[i] == None)
			continue;

		P = FindNewMember(i);

		if(P != None && Players[i].WatchedMember != P)
			Game.StartWatching(Players[i], P, false);
	}
}

function bool BlockTakeover(Pawn P)
{
	return bEndSequence && (P.IsA('Commando40Delta') || P.IsA('Commando62Delta'));
}

function Check()
{
	if(!bOnMap)
		return;

	if(Game.WasHeard('07AtTurret'))
		BeginMember(0);

	if(Game.WasHeard('40AtTurret'))
		BeginMember(1);

	if(Game.WasHeard('62AtTurret'))
		BeginMember(2);

	if(Game.WasHeard('MountedTurret4') && !bReturnStarted)
	{
		bReturnStarted = true;
		PendingAction = 2;
		PendingTime = Game.Level.TimeSeconds + 0.25;
	}

	if(Game.WasHeard('MakeBigBoom'))
		BeginEndSequence();

	WatchRegroup();

	if(bTrapActive && Players[0] != None && Members[0] != None)
	{
		if(Players[0].Pawn == Members[0] && Members[0].Health > 0 && !Members[0].bIncapacitated && Game.Level.TimeSeconds - TrapStart >= 4)
		{
			if(TrapEnemy == None)
			{
				TrapEnemy = Game.Spawn(class<Pawn>(DynamicLoadObject("CTCharacters.GeonosianWarrior", class'Class')),,, Members[0].Location + vect(0,-150,50));
				Log("CoopGame: final turrets: added a level enemy behind Sev's turret to finish the trap");
			}

			if(TrapEnemy != None)
				Members[0].TakeDamage(1000, TrapEnemy, Members[0].Location, vect(0,0,0), class'CTDamageBallistic');
		}

		if(Members[0].Health <= 0 || Members[0].bIncapacitated)
		{
			bTrapActive = false;
			PendingAction = 4;
			PendingTime = Game.Level.TimeSeconds + 0.25;
			Fade(Players[0], 0.25);
		}
	}
}

function Tick(float DeltaTime)
{
	if(!bOnMap || PendingAction == 0 || Game.Level.TimeSeconds < PendingTime)
		return;

	if(PendingAction == 1)
	{
		if(MountTemporary(PendingSlot))
			PendingAction = 0;
		else
			PendingTime = Game.Level.TimeSeconds + 1;
	}
	else if(PendingAction == 2)
	{
		ReturnMembers();
		PendingAction = 0;
	}
	else if(PendingAction == 3)
	{
		ReturnFinalAI(1);
		ReturnFinalAI(2);
		PendingAction = 0;
	}
	else if(PendingAction == 4)
	{
		FinishSevTrap();
		PendingAction = 0;
	}
}
