class CoopEpilogue extends Object;

/*
 * CoopEpilogue
 * Purpose: the gunship briefing is authored for the host's first-person view, not for separate cameras of the other members.
 *   Every client starts at the host's eye position and can then look around independently. No Sev model is spawned and no camera
 *   is placed inside another member or an unused attachment point. The HUD stays hidden during the scene. CoopGame.WaitForClients pauses
 *   the level until all expected clients report ServerCoopReady; a short fade covers the first replicated frames.
 * Entry points: Setup (CoopGame.CheckLevel), Check (CoopGame.Timer), Tick (CoopGame.Tick).
 * Logging: "CoopGame: epilogue: host observer".
 * State: Game, bOnMap, bSceneOver, bHostHUDHidden, NextPositionSend. The native camera offset from cloneAttach1 and scripted rotation are sent
 *   unreliably 20 times a second; the last received values remain valid on packet loss. Rotation is independent after the first mouse input.
 * Known limitations: observation lasts through the credits because returning to the PlayerStart for the final seconds would show the
 *   wall again. The next level creates a new controller state. Original attachment actions are preserved by CoopActionForward so the
 *   client cannot turn/detach the ship. Manual two-PC verification is pending.
 */

var CoopGame Game;
var bool bOnMap, bSceneOver, bHostHUDHidden;
var float NextPositionSend;
var int LastSceneLogStep;
var name SceneAnimName;
var float SceneAnimFrame;

function Setup(CoopGame G)
{
	local Actor A;

	Game = G;
	bOnMap = Game.IsMap("EPILOGUE");

	if(bOnMap)
	{
		foreach Game.AllActors(class'Actor', A)
		{
			if(!A.IsA('Yoda') && !A.IsA('BriefingGunship') && !A.Base.IsA('BriefingGunship'))
				continue;
			A.bAlwaysRelevant = true;
			Game.SyncedMapActors[Game.SyncedMapActors.Length] = A;
			Log("CoopGame: epilogue: relevant scene actor " $ A $ " hidden=" $ A.bHidden $ " skins=" $ A.Skins.Length);
		}
		Game.ListenForEvent('GotoNextLevel');
		Log("CoopGame: epilogue: observer setup");
	}
}

function Check()
{
	local Controller C;
	local CoopPlayer CP;
	local PlayerController Host;
	local ACTION_AttachToGunship AttachmentAction;
	local ScriptedSequence Sequence;
	local int i;
	local color Black;

	if(!bOnMap || bSceneOver)
		return;

	if(Game.WasHeard('GotoNextLevel'))
	{
		bSceneOver = true;
		return;
	}

	Host = Game.GetHost();

	if(Host == None || Host.Pawn == None)
		return;

	if(!bHostHUDHidden)
	{
		if(Host.Pawn.Base == None || !Host.Pawn.Base.IsA('BriefingGunship'))
			return;

		bHostHUDHidden = true;
		Host.bBehindView = false;
		Host.ClientSetBehindView(false);
		CoopPlayer(Host).SetCoopHUDHidden(true);
		Log("CoopGame: epilogue: host first-person view, HUD hidden");
	}

	if(CoopPlayer(Host).EpilogueNativeLocation == vect(0,0,0))
		return;

	Black.A = 255;

	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);

		if(CP == None || Game.IsHost(CP) || (CP.IsInState('CoopWatching') && CP.WatchedMember == Host.Pawn) ||
		   (!CP.IsInState('PlayerWalking') && !CP.IsInState('CoopWatching')))
			continue;

		foreach Game.AllActors(class'ScriptedSequence', Sequence)
			for(i = 0; i < Sequence.Actions.Length; ++i)
			{
				AttachmentAction = ACTION_AttachToGunship(Sequence.Actions[i]);
				if(AttachmentAction != None)
					Game.ForwardScriptAction(AttachmentAction, CP);
			}
		Log("CoopGame: epilogue: host observer " $ CP.PlayerReplicationInfo.PlayerName $ ", independent free look");
		Game.StartWatching(CP, Host.Pawn, false);
		CP.ClientCoopEpilogueView(CoopPlayer(Host).EpilogueNativeLocation - Host.Pawn.Base.GetBoneLocation('cloneAttach1'), CoopPlayer(Host).EpilogueNativeRotation);
		CP.SetRotation(CoopPlayer(Host).EpilogueNativeRotation);
		CP.EpilogueFadeInTime = Game.Level.TimeSeconds + 2.0;
		CP.ClientCoopScreenFade(0.2, Black);
	}
}

function LogTestScene()
{
	local Controller C;
	local CoopPlayer CP;
	local PlayerController Host;
	local Actor A;
	local string BaseClassName;

	if(Game.TestAction != "scene" || Game.TestStep % 10 != 0 || LastSceneLogStep == Game.TestStep)
		return;
	LastSceneLogStep = Game.TestStep;
	Host = Game.GetHost();
	if(Host != None)
		Log("CoopTest: epilogue server camera=" $ CoopPlayer(Host).EpilogueNativeLocation $ " attach=" $ Host.Pawn.Base.GetBoneLocation('cloneAttach1') $ " attachRot=" $ Host.Pawn.Base.GetBoneRotation('cloneAttach1') $ " rotation=" $ CoopPlayer(Host).EpilogueNativeRotation
			$ " viewActor=" $ CoopPlayer(Host).EpilogueNativeViewActor $ " class=" $ CoopPlayer(Host).EpilogueNativeViewActor.Class.Name $ " fov=" $ CoopPlayer(Host).EpilogueNativeFOV
			$ " pawn=" $ Host.Pawn.Location $ " base=" $ Host.Pawn.Base $ " physics=" $ Host.Pawn.Physics
			$ " fixed=" $ Host.bFixedCamera $ " fixedLoc=" $ Host.FixedLocation $ " fixedRot=" $ Host.FixedRotation $ " oldLoc=" $ Host.OldCameraLoc $ " oldRot=" $ Host.OldCameraRot);
	foreach Game.DynamicActors(class'Actor', A)
	{
		if(A.IsA('CloneCommando') || A.IsA('BriefingGunship') || InStr(Caps(string(A.Class.Name)), "YODA") != -1 || InStr(Caps(string(A.Class.Name)), "HOLO") != -1 || (A.Mesh != None && VSize(A.Location - Host.Pawn.Location) < 1500))
			Log("CoopTest: epilogue server actor=" $ A $ " class=" $ A.Class.Name $ " loc=" $ A.Location $ " rot=" $ A.Rotation $ " base=" $ A.Base
				$ " physics=" $ A.Physics $ " mesh=" $ A.Mesh $ " hidden=" $ A.bHidden $ " drawType=" $ A.DrawType
				$ " drawScale=" $ A.DrawScale $ " prePivot=" $ A.PrePivot $ " style=" $ A.Style $ " skins=" $ A.Skins.Length);
			if(A.Skins.Length > 0)
				Log("CoopTest: epilogue server actor skin=" $ A.Skins[0]);
			if(A.IsA('Yoda') || A.IsA('BriefingGunship') || A.IsA('CloneCommando'))
			{
				A.GetAnimParams('', SceneAnimName, SceneAnimFrame);
				BaseClassName = "None";
				if(A.Base != None)
					BaseClassName = string(A.Base.Class.Name);
				Log("CoopTest: epilogue server scene anim=" $ SceneAnimName $ " frame=" $ SceneAnimFrame $ " baseClass=" $ BaseClassName $ " relative=" $ A.RelativeLocation);
			}
	}
	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);
		if(CP != None && !Game.IsHost(CP))
		{
			if(Game.ParseOption(Game.TestOptions, "CoopTestNoPresentation") != "")
				CP.ClientCoopTestCommand("CoopPresentation 0");
			CP.ClientCoopTestCommand("EpilogueLog");
		}
	}
}

function Tick(float DeltaTime)
{
	local Controller C;
	local CoopPlayer CP;
	local PlayerController Host;
	local color Black;

	LogTestScene();

	if(!bOnMap || bSceneOver || Game.Level.TimeSeconds < NextPositionSend)
		return;

	NextPositionSend = Game.Level.TimeSeconds + 0.05;
	Black.A = 255;
	Host = Game.GetHost();

	if(Host == None || Host.Pawn == None || CoopPlayer(Host).EpilogueNativeLocation == vect(0,0,0))
		return;

	for(C = Game.Level.ControllerList; C != None; C = C.nextController)
	{
		CP = CoopPlayer(C);

		if(CP != None && !Game.IsHost(CP) && CP.WatchedMember == Host.Pawn)
		{
			CP.ClientCoopEpiloguePosition(CoopPlayer(Host).EpilogueNativeLocation - Host.Pawn.Base.GetBoneLocation('cloneAttach1'), CoopPlayer(Host).EpilogueNativeRotation);

			if(CP.EpilogueFadeInTime > 0 && Game.Level.TimeSeconds >= CP.EpilogueFadeInTime)
			{
				CP.EpilogueFadeInTime = 0;
				CP.ClientCoopScreenFade(-1.5, Black);
			}
		}
	}
}
