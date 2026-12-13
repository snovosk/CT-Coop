class CoopRecoveryTest extends Object;

/*
 * CoopRecoveryTest
 * Purpose: strict behavioral checks for the 30-second coop recovery policy.
 * Entry points: CoopGame.TickTest dispatches rwait, rpause, rorder, rbot, rwipe and rdead.
 * Logging: CoopTest: <scenario> PASS/FAIL with the measured state.
 * State: server-only fixture references and scenario timing.
 * Known limitations: rwait/rpause/rwipe need a map without an available AI rescuer; rorder/rbot need an active AI Delta.
 */

var CoopGame Game;
var string Scenario;
var int Step;
var float Due, Started, PausedRemaining;
var CoopPlayer Clients[2];
var int ClientCount;
var Pawn Target, SecondTarget, Bot;
var bool bReloaded;

static function bool IsScenario(string Name)
{
	return Name ~= "rwait" || Name ~= "rpause" || Name ~= "rorder" || Name ~= "rbot" || Name ~= "rwipe" || Name ~= "rdead" || Name ~= "rboss";
}

function Setup(CoopGame G, string Name)
{
	Game = G;
	Scenario = Name;
	bReloaded = class'CoopConfig'.default.RecoveryTestActive ~= Name;
	class'CoopConfig'.default.RecoveryTestActive = Name;
}

function Finish(bool bPass, string Detail)
{
	local string Result;

	Result = "FAIL";
	if(bPass)
		Result = "PASS";
	Log("CoopTest: " $ Scenario $ " " $ Result $ ": " $ Detail);
	if(bReloaded || !Game.Recovery.bFailure)
		class'CoopConfig'.default.RecoveryTestActive = "";
	Game.TestAction = "";
}

function bool Ready()
{
	local Controller C;
	local CoopPlayer CP;
	local PlayerController Host;

	Host = Game.GetHost();
	if(Host == None || Host.Pawn == None || Game.bWaitingForClients)
		return false;
	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);
		if(CP == None || Game.IsHost(CP) || CP.Pawn == None || CP.bIntroWatch || CP.bInBreach)
			continue;
		if(CP == Clients[0] || CP == Clients[1])
			continue;
		if(ClientCount < 2 && Clients[ClientCount] == None)
		{
			Clients[ClientCount] = CP;
			++ClientCount;
		}
	}
	return ClientCount > 0 || Scenario ~= "rbot";
}

function Down(Pawn P)
{
	if(P.Controller != None)
		P.Controller.bGodMode = false;
	P.TakeDamage(1000, None, P.Location, vect(0,0,0), class'CTDamageBallistic');
}

function float Remaining(Pawn P)
{
	local int i;

	i = Game.Recovery.FindDown(P);
	if(i < 0)
		return -1;
	return Game.Recovery.Downed[i].Remaining;
}

function SetRemaining(Pawn P, float Value)
{
	local int i;

	i = Game.Recovery.EnsureDown(P);
	Game.Recovery.Downed[i].Remaining = Value;
}

function bool FindBot()
{
	local PlayerController Host;
	local Pawn P;

	Host = Game.GetHost();
	foreach Game.DynamicActors(class'Pawn', P)
		if(Game.Recovery.IsAvailableAI(P, Host.Pawn.Squad) && P.Physics == PHYS_Walking)
		{
			Bot = P;
			return true;
		}
	return false;
}

function Check()
{
	if(!Ready())
		return;
	if(bReloaded)
	{
		Finish(Game.IsUp(Game.GetHost().Pawn) && (ClientCount == 0 || Game.IsUp(Clients[0].Pawn)),
			"restart returned with the host and client up");
		return;
	}
	if(Game.Level.TimeSeconds < Due)
		return;
	if(Step == 0)
	{
		if(Scenario ~= "rboss")
			StartBoss();
		else if(Scenario ~= "rorder")
			StartOrder();
		else if(Scenario ~= "rbot")
			StartBot();
		else
			StartBasic();
		return;
	}
	if(Scenario ~= "rboss")
		Finish(Target.Skins.Length > 0 && Target.Skins[0] == CoopPlayer(Game.GetHost()).HostSkin,
			"server Boss material=" $ Target.Skins[0]);
	else if(Scenario ~= "rwait")
		CheckWait();
	else if(Scenario ~= "rpause")
		CheckPause();
	else if(Scenario ~= "rorder")
		CheckOrder();
	else if(Scenario ~= "rbot")
		CheckBot();
	else if(Scenario ~= "rwipe")
	{
		if(Step == 10)
		{
			if(!Game.CheckpointReturn.HasPoint())
			{
				Finish(false, "checkpoint autosave did not complete");
				return;
			}
			DownAll();
			Step = 1;
			Due = Game.Level.TimeSeconds + 0.5;
		}
		else
			Finish(Game.Recovery.bFailure, "full wipe bypassed the 30-second wait and scheduled recovery");
	}
	else if(Scenario ~= "rdead")
		Finish(Game.Recovery.bFailure && Target.bSaveMyCorpse && Target.Health <= 0,
			"genuine death corpse=" $ Target.bSaveMyCorpse $ " physics=" $ Target.Physics $ " failure=" $ Game.Recovery.bFailure);
}

function bool SavePoint()
{
	local Checkpoint Point;

	foreach Game.AllActors(class'Checkpoint', Point)
		if(Point.Tag != 'CheckpointStart')
			break;
	if(Point == None)
		return false;
	Point.Trigger(Game.GetHost(), Game.GetHost().Pawn);
	Log("CoopTest: rwipe checkpoint " $ Point);
	return true;
}

function DownAll()
{
	local Controller C;

	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
		if(CoopPlayer(C) != None && C.Pawn != None)
			Down(C.Pawn);
}

function StartBoss()
{
	local int i;

	Target = Game.GetHost().Pawn;
	CoopPlayer(Game.GetHost()).ApplyHostSkin();
	Log("CoopTest: Boss material server pawn=" $ Target $ " skin=" $ Target.Skins[0]);
	for(i = 0; i < ClientCount; ++i)
		Clients[i].ClientCoopTestCommand("BossSkinLog");
	Step = 1;
	Due = Game.Level.TimeSeconds + 1;
}

function StartBasic()
{
	Target = Clients[0].Pawn;
	Started = Game.Level.TimeSeconds;
	if(Scenario ~= "rwipe")
	{
		if(!SavePoint())
		{
			Finish(false, "no checkpoint available");
			return;
		}
		Step = 10;
		Due = Game.Level.TimeSeconds + 3;
		return;
	}
	if(Scenario ~= "rdead")
	{
		Target.Died(None, class'DamageBleedOut', Target.Location);
		Step = 1;
		Due = Game.Level.TimeSeconds + 0.7;
		return;
	}
	Down(Target);
	if(!Target.bIncapacitated)
	{
		Finish(false, "target did not become incapacitated");
		return;
	}
	Step = 1;
	if(Scenario ~= "rwait")
		Due = Started + 28;
	else
		Due = Started + 2;
}

function CheckWait()
{
	if(Step == 1)
	{
		if(!Target.bIncapacitated || Game.Recovery.bFailure)
		{
			Finish(false, "target did not stay down for 28 seconds");
			return;
		}
		Target.BleedOut();
		Step = 2;
		Due = Started + 31.5;
		return;
	}
	Finish(Game.Recovery.bFailure && Target.Health <= 0 && !Target.bIncapacitated && Target.bSaveMyCorpse,
		"after 30 seconds corpse=" $ Target.bSaveMyCorpse $ " physics=" $ Target.Physics $ " failure=" $ Game.Recovery.bFailure);
}

function CheckPause()
{
	if(Step == 1)
	{
		PausedRemaining = Remaining(Target);
		Target.bBeingRevivedByPlayer = true;
		Step = 2;
		Due = Game.Level.TimeSeconds + 3;
	}
	else if(Step == 2)
	{
		if(Abs(Remaining(Target) - PausedRemaining) > 0.15)
		{
			Finish(false, "bleed-out advanced during revive: before=" $ PausedRemaining $ " after=" $ Remaining(Target));
			return;
		}
		Target.bBeingRevivedByPlayer = false;
		PausedRemaining = Remaining(Target);
		Step = 3;
		Due = Game.Level.TimeSeconds + 1.2;
	}
	else if(Step == 3)
	{
		if(Remaining(Target) >= PausedRemaining || Remaining(Target) <= 0)
		{
			Finish(false, "bleed-out did not resume with the same remaining time");
			return;
		}
		Target.Revive();
		Step = 4;
		Due = Game.Level.TimeSeconds + 7;
	}
	else
		Finish(!Game.Recovery.bFailure && Game.IsUp(Target), "paused without bonus, resumed and completed get-up");
}

function StartOrder()
{
	local vector Spot;

	if(ClientCount < 2 || !FindBot())
	{
		Finish(false, "need two clients and one active AI rescuer");
		return;
	}
	Target = Clients[0].Pawn;
	SecondTarget = Clients[1].Pawn;
	if(!Game.FindSpawnLocation(Bot.Location, Bot.Rotation, Spot) || !Target.SetLocation(Spot))
	{
		Finish(false, "cannot place first target near AI");
		return;
	}
	Clients[0].ClientSetLocation(Target.Location, Target.Rotation);
	if(!Game.FindSpawnLocation(Bot.Location, Bot.Rotation, Spot) || !SecondTarget.SetLocation(Spot))
	{
		Finish(false, "cannot place second target near AI");
		return;
	}
	Clients[1].ClientSetLocation(SecondTarget.Location, SecondTarget.Rotation);
	Down(Target);
	Down(SecondTarget);
	if(!Game.Recovery.RequestHelp(Clients[0]))
	{
		Finish(false, "first help request rejected");
		return;
	}
	Step = 1;
	Due = Game.Level.TimeSeconds + 0.3;
}

function CheckOrder()
{
	local CTSquadNative S;

	S = CTSquadNative(Game.GetHost().Pawn.Squad);
	if(Step == 1)
	{
		Clients[1].ClientCoopTestCommand("CallHelpKey");
		Step = 2;
		Due = Game.Level.TimeSeconds + 1.0;
		return;
	}
	Finish(Game.Recovery.RequestedTarget == SecondTarget && !Game.Recovery.HasAIHeal(S, Target) && Game.Recovery.HasAIHeal(S, SecondTarget),
		"latest=" $ Game.Recovery.RequestedTarget $ " expected=" $ SecondTarget $ " firstHeal=" $ Game.Recovery.HasAIHeal(S, Target) $
		" secondHeal=" $ Game.Recovery.HasAIHeal(S, SecondTarget));
}

function StartBot()
{
	if(!FindBot())
	{
		Finish(false, "no active AI Delta");
		return;
	}
	Target = Bot;
	Down(Target);
	SetRemaining(Target, 0.5);
	Step = 1;
	Due = Game.Level.TimeSeconds + 1.2;
}

function CheckBot()
{
	Finish(Game.Recovery.bFailure && Target.Health <= 0 && Target.bSaveMyCorpse,
		"AI expired corpse=" $ Target.bSaveMyCorpse $ " physics=" $ Target.Physics $ " failure=" $ Game.Recovery.bFailure);
}
