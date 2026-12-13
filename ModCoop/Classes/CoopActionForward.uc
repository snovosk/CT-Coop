class CoopActionForward extends Object;

/*
 * CoopActionForward
 * Purpose: level script actions that only reach the local player of the server (music, visor effects, HUD text, tutorial prompts,
 *   zone audio, marker highlight, vision mode, title cards) are run on every client too. One instance per action class.
 *   Tutorial prompts only go to the player who triggered them, like the game does in network games.
 *   EPILOGUE's original gunship attachment actions also run locally and remain the source of passenger bones and offsets.
 * Entry points: Init (CoopExtension.Init, on the server and the clients), ForwardInitActionFor (replaces InitActionFor of the
 *   action class), RunOnClient (CoopPlayer.ClientCoopRunAction). RetryGunshipActions and KeepGunshipAttachments run in the client tick/draw scope.
 * Logging: server "CoopGame: forwarding script action", client "ModCoop: script action of the host", "ModCoop: script action not
 *   found", "CoopEpilogueAttach" for the resulting native attachment.
 * State: Override (the hook of this action class). Pending and accepted attachment paths live on their owning CoopPlayer.
 * Known limitations: the client looks the action up by its path in the map package, so it only works for actions placed in the map.
 *   Console commands are only forwarded for the vision mode (the other ones in the maps are debug cheats). Deferred attachment
 *   actions are specific to BriefingGunship; there is no general action queue.
 */

var FunctionOverride Override;

function Init(class<ScriptedAction> ActionClass)
{
	Override = new class'FunctionOverride';
	Override.Init(ActionClass, 'InitActionFor', self, 'ForwardInitActionFor');
}

// Server: the original runs, then the clients run the same action. On the clients CoopGame is None and only the original runs.
function bool ForwardInitActionFor(ScriptedController C)
{
	local ScriptedAction Action;
	local bool bResult;

	Action = ScriptedAction(Override.CurrentSelf);
	bResult = Action.InitActionFor(C);

	if(CoopGame(C.Level.Game) == None || !ShouldForward(Action))
		return bResult;

	// In network games the prompt is only for the player who triggered it (ACTION_ShowPrompt): "You have been incapacitated" of the
	// host must not reach the clients. The original already showed it if that was the host.
	if(ACTION_ShowPrompt(Action) != None)
	{
		if(C.Instigator != None && CoopPlayer(C.Instigator.Controller) != None && !CoopGame(C.Level.Game).IsHost(C.Instigator.Controller))
			CoopGame(C.Level.Game).ForwardScriptAction(Action, CoopPlayer(C.Instigator.Controller));

		return bResult;
	}

	CoopGame(C.Level.Game).ForwardScriptAction(Action);

	return bResult;
}

static function bool ShouldForward(ScriptedAction Action)
{
	if(ACTION_ConsoleCommand(Action) != None)
		return Left(Caps(ACTION_ConsoleCommand(Action).CommandStr), 14) == "GOTOVISIONMODE";

	return true;
}

/*
 * Client: the action is run with a local script controller, so its loops over the player controllers only find the local player
 * and ACTION_ShowPrompt (which in network games only shows the prompt to the instigator) finds it as the instigator's controller.
 */
static function RunOnClient(CoopPlayer PC, string ActionPath)
{
	local ScriptedAction Action;
	local BriefingGunship Gunship;
	local Actor Attached;
	local bool BoneAttached;
	local bool RelativeSet;
	local int i;

	Action = ScriptedAction(DynamicLoadObject(ActionPath, class'ScriptedAction', true));

	if(Action == None)
	{
		Log("ModCoop: script action not found: " $ ActionPath);
		return;
	}

	if(PC.LocalActionController == None)
		PC.LocalActionController = PC.Spawn(class'ScriptedController');

	if(PC.LocalActionController == None)
	{
		Log("ModCoop: no local script controller for " $ ActionPath);
		return;
	}

	PC.LocalActionController.Instigator = PC.Pawn;
	PC.LocalActionController.Pawn = PC.Pawn;
	if(ACTION_AttachToGunship(Action) != None)
	{
		foreach PC.AllActors(class'BriefingGunship', Gunship)
			break;
		if(Gunship == None)
		{
			for(i = 0; i < PC.PendingGunshipActions.Length; ++i)
				if(PC.PendingGunshipActions[i] == ActionPath)
					return;
			PC.PendingGunshipActions[PC.PendingGunshipActions.Length] = ActionPath;
			Log("ModCoop: gunship attachment waits for the replicated actor: " $ ActionPath);
			return;
		}
		PC.LocalActionController.Instigator = Gunship;
		PC.LocalActionController.Pawn = Gunship;
	}
	Log("ModCoop: script action of the host: " $ Action.GetActionString());
	if(ACTION_AttachToGunship(Action) != None)
	{
		foreach PC.AllActors(class'Actor', Attached, ACTION_AttachToGunship(Action).AttachActorTag)
			break;
		if(Attached != None)
			Attached.bMovable = true;
	}
	Action.InitActionFor(PC.LocalActionController);
	if(ACTION_AttachToGunship(Action) != None)
	{
		if(Attached != None)
		{
			// Simulated-proxy passengers need the native attachment repeated without
			// another collision transition before the result remains usable.
			Attached.SetPhysics(PHYS_None);
			BoneAttached = Gunship.AttachToBone(Attached, ACTION_AttachToGunship(Action).AttachBone);
			RelativeSet = Attached.SetRelativeLocation(ACTION_AttachToGunship(Action).LocationOffset);
			Attached.SetRelativeRotation(ACTION_AttachToGunship(Action).RotationOffset);
			if(BoneAttached && RelativeSet)
			{
				for(i = 0; i < PC.GunshipAttachments.Length; ++i)
					if(PC.GunshipAttachments[i] == Action)
						break;
				if(i == PC.GunshipAttachments.Length)
					PC.GunshipAttachments[PC.GunshipAttachments.Length] = Action;
			}
			Log("CoopEpilogueAttach: actor=" $ Attached $ " base=" $ Attached.Base $ " relative=" $ Attached.RelativeLocation
				$ " physics=" $ Attached.Physics $ " boneAttached=" $ BoneAttached $ " relativeSet=" $ RelativeSet
				$ " bone=" $ ACTION_AttachToGunship(Action).AttachBone
				$ " boneLoc=" $ Gunship.GetBoneLocation(ACTION_AttachToGunship(Action).AttachBone) $ " gunshipLoc=" $ Gunship.Location);
		}
	}

	// The credits end the campaign: when the host leaves afterwards this is no lost connection to come back to
	if(ACTION_ShowMenuScreen(Action) != None)
		class'CoopConfig'.static.EndSession();
}

static function RetryGunshipActions(CoopPlayer PC)
{
	local BriefingGunship Gunship;
	local int i;

	if(PC.PendingGunshipActions.Length == 0)
		return;
	foreach PC.AllActors(class'BriefingGunship', Gunship)
		break;
	if(Gunship == None)
		return;

	for(i = 0; i < PC.PendingGunshipActions.Length; ++i)
		RunOnClient(PC, PC.PendingGunshipActions[i]);
	PC.PendingGunshipActions.Length = 0;
}

static function KeepGunshipAttachments(CoopPlayer PC)
{
	local ACTION_AttachToGunship Action;
	local BriefingGunship Gunship;
	local Actor Attached;
	local int i;

	for(i = 0; i < PC.GunshipAttachments.Length; ++i)
	{
		Action = ACTION_AttachToGunship(PC.GunshipAttachments[i]);
		if(Action == None)
			continue;
		foreach PC.AllActors(class'BriefingGunship', Gunship)
			break;
		if(Gunship == None)
			continue;
		Gunship.bMovable = true;
		// Native client physics otherwise turns the ship and detaches its passengers.
		// The host keeps this exact rotation and PHYS_RootMotion throughout the briefing.
		if(Gunship.Physics != PHYS_RootMotion)
			Gunship.SetPhysics(PHYS_RootMotion);
		if(Gunship.Rotation != rot(0,0,0))
			Gunship.SetRotation(rot(0,0,0));
		foreach PC.AllActors(class'Actor', Attached, Action.AttachActorTag)
			break;
		if(Attached == None || (Attached.Base == Gunship && Attached.Physics == PHYS_None && Attached.RelativeLocation == Action.LocationOffset))
			continue;

		Attached.bMovable = true;
		Attached.bAlignBottom = false;
		Attached.SetPhysics(PHYS_None);
		Gunship.AttachToBone(Attached, Action.AttachBone);
		Attached.SetRelativeLocation(Action.LocationOffset);
		Attached.SetRelativeRotation(Action.RotationOffset);
	}
}
