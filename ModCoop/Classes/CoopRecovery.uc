class CoopRecovery extends Object;

/*
 * CoopRecovery
 * Purpose: one 30-second rescue rule for Delta, interruptible bleed-out, replaceable AI help orders and squad loss on death.
 * Entry points: CoopGame.Tick/Timer, PawnBleedOut, CoopGame.Killed and client help RPCs.
 * Logging: CoopRecovery for down time, orders, death and restart.
 * State: per-pawn remaining rescue time, latest requested target, pending corpses and one failure transition.
 * Known limitations: only active Delta members are managed; story removals and inactive captives retain their level-script rules.
 * Source: rescue-order and checkpoint ideas adapted from Draakoor's CoopRecovery in swrc-coop v0.8-sp2; policy redesigned for this project.
 */

const RESCUE_SECONDS = 30.0;
const ORDER_RETRY = 1.0;
const FAILURE_HOLD = 4.0;

var CoopGame Game;
struct DownInfo
{
	var Pawn P;
	var float Remaining;
};
var array<DownInfo> Downed;
var Pawn RequestedTarget;
var float NextOrderAttempt;
var Pawn ExpiringPawn;
var bool bFailure;
var bool bRestartRequested;
var float FailureAt;
var array<Pawn> Corpses;
var array<float> CorpseTimes;

function Setup(CoopGame G)
{
	Game = G;
	Log("CoopRecovery: ready rescue=" $ RESCUE_SECONDS $ " seconds");
}

function bool IsManaged(Pawn P)
{
	local PlayerController Host;

	if(P == None || P.bDeleteMe || Game == None || Game.Lobby != None)
		return false;
	if(CoopPlayer(P.Controller) != None)
		return true;
	Host = Game.GetHost();
	if(Host != None && P == Host.Pawn && PlayerCommando(P) != None && CoopCommando(P) == None)
		return true;
	if(!P.IsA('Commando07Delta') && !P.IsA('Commando40Delta') && !P.IsA('Commando62Delta'))
		return false;
	if(Game.IsSceneOnlyMember(P) || (Game.CaptiveTakeover != None && Game.CaptiveTakeover.IsCaptive(P)))
		return false;
	return AIController(P.Controller) != None;
}

function int FindDown(Pawn P)
{
	local int i;

	for(i = 0; i < Downed.Length; ++i)
		if(Downed[i].P == P)
			return i;
	return -1;
}

function int EnsureDown(Pawn P)
{
	local int i;

	i = FindDown(P);
	if(i >= 0)
		return i;
	i = Downed.Length;
	Downed.Length = i + 1;
	Downed[i].P = P;
	Downed[i].Remaining = RESCUE_SECONDS;
	Log("CoopRecovery: down pawn=" $ P $ " remaining=" $ RESCUE_SECONDS);
	return i;
}

function bool HasAIHeal(CTSquadNative S, optional Pawn Target)
{
	local int i;
	local GOAL_HealOther Heal;

	if(S == None)
		return false;
	for(i = 0; i < S.Assignments.Length; ++i)
	{
		Heal = GOAL_HealOther(S.Assignments[i].Goal);
		if(Heal != None && (Target == None || Heal.Other == Target))
			return true;
	}
	return false;
}

function bool IsAvailableAI(Pawn P, Squad S)
{
	return S != None && P != None && P.Squad == S && P.IsA('CloneCommando') && Game.IsUp(P) &&
		AIController(P.Controller) != None && !P.bHidden && !Game.IsScriptBusy(P) && !Game.IsSceneOnlyMember(P) &&
		(Game.CaptiveTakeover == None || !Game.CaptiveTakeover.IsCaptive(P));
}

function bool NoRescuePossible()
{
	local PlayerController Host;
	local CoopPlayer CP;
	local Pawn P;
	local bool bDown;

	Host = Game.GetHost();
	if(Host == None || Host.Pawn == None)
		return false;
	foreach Game.DynamicActors(class'Pawn', P)
	{
		if(!IsManaged(P))
			continue;
		if(P.bIncapacitated)
		{
			bDown = true;
			if(P.IsInState('Reviving') || Game.IsBeingRevived(P))
				return false;
			continue;
		}
		if(!Game.IsUp(P))
			continue;
		CP = CoopPlayer(P.Controller);
		if(CP != None)
		{
			if(Game.IsHost(CP))
			{
				if(!CP.bBriefing)
					return false;
			}
			else if(!CP.bInBreach && !CP.bIntroWatch && !CP.IsInState('CoopWatching'))
				return false;
		}
		else if(IsAvailableAI(P, Host.Pawn.Squad))
			return false;
	}
	return bDown;
}

function BeginFailure(string Title, string Detail)
{
	if(bFailure || Game.Level.NextURL != "")
		return;
	bFailure = true;
	FailureAt = Game.Level.TimeSeconds + FAILURE_HOLD;
	Game.ShowRecoveryFailure(Title, Detail);
	Log("CoopRecovery: failure title=" $ Title $ " detail=" $ Detail);
}

function RememberCorpse(Pawn P)
{
	local int i;

	for(i = 0; i < Corpses.Length; ++i)
		if(Corpses[i] == P)
			return;
	i = Corpses.Length;
	Corpses[i] = P;
	CorpseTimes[i] = Game.Level.TimeSeconds + 0.1;
	P.bSaveMyCorpse = true;
	P.LifeSpan = 0;
}

function PawnDied(Pawn P)
{
	if(!IsManaged(P) || Game.Level.NextURL != "" || Game.bWaitingForClients)
		return;
	RememberCorpse(P);
	BeginFailure("A SQUADMATE WAS LOST", P.GetHudDescription() $ " DIED - RESTORING THE SQUAD");
}

function Expire(Pawn P)
{
	if(ExpiringPawn != None || P == None || !P.bIncapacitated)
		return;
	Log("CoopRecovery: bleedout expired pawn=" $ P);
	ExpiringPawn = P;
	P.bCannotDie = false;
	P.BleedOut();
	ExpiringPawn = None;
	if(!P.bDeleteMe && P.bIncapacitated)
	{
		P.bIncapacitated = false;
		P.Died(None, class'DamageBleedOut', P.Location);
	}
}

function bool ShouldDelayBleedOut(Pawn P)
{
	local int i;

	if(ExpiringPawn == P || !IsManaged(P) || !P.bIncapacitated)
		return false;
	i = EnsureDown(P);
	if(P.IsInState('Reviving') || Game.IsBeingRevived(P) || Downed[i].Remaining > 0)
	{
		if(Game.GetHost() != None && P == Game.GetHost().Pawn)
			Game.CountHostBleedOutRequest(P);
		return true;
	}
	Expire(P);
	return true;
}

function bool RequestHelp(CoopPlayer Requester)
{
	local PlayerController Host;
	local CTSquadNative S;
	local Pawn Old;

	if(Requester == None || Requester.Pawn == None || !Requester.Pawn.bIncapacitated || !IsManaged(Requester.Pawn))
		return false;
	Host = Game.GetHost();
	if(Host == None || Host.Pawn == None || CTSquadNative(Host.Pawn.Squad) == None)
		return false;
	S = CTSquadNative(Host.Pawn.Squad);
	Old = RequestedTarget;
	class'CoopNative'.static.CancelReviveOrders(S);
	RequestedTarget = Requester.Pawn;
	NextOrderAttempt = 0;
	Log("CoopRecovery: help requester=" $ Requester $ " target=" $ RequestedTarget $ " replaced=" $ Old);
	IssueOrder(RequestedTarget, true);
	return true;
}

function IssueOrder(Pawn Target, bool bExplicit)
{
	local PlayerController Host;
	local CTSquadNative S;

	Host = Game.GetHost();
	if(Host == None || Host.Pawn == None || Target == None || !Target.bIncapacitated)
		return;
	S = CTSquadNative(Host.Pawn.Squad);
	if(S == None || HasAIHeal(S, Target))
		return;
	S.ReviveOrder(Target);
	Log("CoopRecovery: revive order target=" $ Target $ " explicit=" $ bExplicit $ " assigned=" $ HasAIHeal(S, Target));
}

function bool SquadFreeForAutomaticRescue(Squad S)
{
	local Pawn P;

	foreach Game.DynamicActors(class'Pawn', P)
	{
		if(P.Squad != S || AIController(P.Controller) == None || !Game.IsUp(P))
			continue;
		if(!IsAvailableAI(P, S) || P.SquadMarker != None)
			return false;
		return true;
	}
	return false;
}

function CheckOrders()
{
	local PlayerController Host;
	local Controller C;
	local CoopPlayer CP;
	local Pawn Target;
	local CTSquadNative S;
	local bool bExplicit;

	Host = Game.GetHost();
	if(Host == None || Host.Pawn == None)
		return;
	S = CTSquadNative(Host.Pawn.Squad);
	if(S == None)
		return;
	if(RequestedTarget != None && (!RequestedTarget.bIncapacitated || RequestedTarget.bDeleteMe))
		RequestedTarget = None;
	Target = RequestedTarget;
	bExplicit = Target != None;
	if(Target == None && Host.Pawn.bIncapacitated)
		Target = Host.Pawn;
	if(Target == None && !HasAIHeal(S) && SquadFreeForAutomaticRescue(S))
	{
		for(C = Game.Level.ControllerList; C != None; C = C.nextController)
		{
			CP = CoopPlayer(C);
			if(CP != None && !Game.IsHost(CP) && CP.Pawn != None && CP.Pawn.bIncapacitated && !CP.bInBreach && !CP.bIntroWatch && !CP.IsInState('CoopWatching'))
			{
				Target = CP.Pawn;
				break;
			}
		}
	}
	if(Target != None && !HasAIHeal(S))
		IssueOrder(Target, bExplicit);
}

function UpdateCorpses()
{
	local int i;
	local Pawn P;

	for(i = Corpses.Length - 1; i >= 0; --i)
	{
		P = Corpses[i];
		if(P == None || P.bDeleteMe)
		{
			Corpses.Remove(i, 1);
			CorpseTimes.Remove(i, 1);
			continue;
		}
		P.bSaveMyCorpse = true;
		P.LifeSpan = 0;
		if(Game.Level.TimeSeconds >= CorpseTimes[i] && P.Physics != PHYS_KarmaRagdoll)
		{
			P.GoRagDoll(class'DamageBleedOut', P.Location);
			P.LifeSpan = 0;
			Log("CoopRecovery: corpse pawn=" $ P $ " physics=" $ P.Physics);
			CorpseTimes[i] = Game.Level.TimeSeconds + 0.5;
		}
	}
}

function Tick(float DeltaTime)
{
	local int i;
	local Pawn P;
	local bool bPaused;

	if(Game == None || Game.Lobby != None || Game.Level.NextURL != "" || Game.bWaitingForClients)
		return;
	UpdateCorpses();
	if(bFailure)
	{
		if(Game.Level.TimeSeconds >= FailureAt)
		{
			FailureAt = Game.Level.TimeSeconds + 999999;
			bRestartRequested = true;
		}
		return;
	}
	for(i = Downed.Length - 1; i >= 0; --i)
	{
		P = Downed[i].P;
		if(P == None || P.bDeleteMe || !P.bIncapacitated)
		{
			Downed.Remove(i, 1);
			continue;
		}
		bPaused = P.IsInState('Reviving') || Game.IsBeingRevived(P);
		if(!bPaused)
			Downed[i].Remaining -= FMin(DeltaTime, 0.25);
		if(Downed[i].Remaining <= 0 && !bPaused)
		{
			Expire(P);
			return;
		}
	}
	foreach Game.DynamicActors(class'Pawn', P)
		if(IsManaged(P) && P.bIncapacitated)
			EnsureDown(P);
	if(NoRescuePossible())
	{
		BeginFailure("THE SQUAD IS DOWN", "NO RESCUE IS POSSIBLE - RESTORING THE SQUAD");
		return;
	}
	if(Game.Level.TimeSeconds >= NextOrderAttempt)
	{
		NextOrderAttempt = Game.Level.TimeSeconds + ORDER_RETRY;
		CheckOrders();
	}
}

function ResetAfterRestart()
{
	Downed.Length = 0;
	RequestedTarget = None;
	Corpses.Length = 0;
	CorpseTimes.Length = 0;
	bFailure = false;
	bRestartRequested = false;
	FailureAt = 0;
	class'CoopConfig'.default.RecoveryTestActive = "";
}

function bool HoldDeadClient(CoopPlayer CP)
{
	return CP != None && CP.bHadGameplayPawn;
}

function RestartCheckpointClients()
{
	local Controller C;
	local CoopPlayer CP;
	local bool bRestarted;

	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);
		if(CP == None || Game.IsHost(CP) || (CP.Pawn != None && !CP.Pawn.bDeleteMe && CP.Pawn.Health > 0))
			continue;
		CP.bHadGameplayPawn = false;
		Game.RestartPlayer(CP);
		bRestarted = true;
	}
	if(bRestarted)
		Game.CheckpointReturn.MoveClientsBack(Game.GetHost());
}
