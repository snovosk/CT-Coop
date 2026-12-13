class CoopRecoveryPose extends Object abstract;

/*
 * CoopRecoveryPose
 * Purpose: show squad rescue poses to observers while preserving the owner's original Player camera clips and gameplay timing.
 * Entry points: CoopPlayer.PlayerCalcView; IsRecoverySequence guards CoopPresentationTrack.
 * Logging: ModCoop: recovery pose on a sequence substitution.
 * State: none; the current sequence identifies the phase and is the resend guard.
 * Known limitations: only the six verified CloneCommando recovery sequences are mapped.
 * Source: adapted from Draakoor's CoopRecoveryPose in swrc-coop v0.8-sp2.
 */

const PLAYER_FALL_FRAMES = 110.0;
const SQUAD_FALL_FRAMES = 75.0;
const PLAYER_GETUP_FRAMES = 191.0;
const SQUAD_GETUP_FRAMES = 162.0;

static function float FiniteFrames(name Sequence)
{
	if(Sequence == 'PlayerWoundedFallDown')
		return PLAYER_FALL_FRAMES;
	if(Sequence == 'WoundedFallDown')
		return SQUAD_FALL_FRAMES;
	if(Sequence == 'PlayerImmobileGetUp')
		return PLAYER_GETUP_FRAMES;
	if(Sequence == 'ImmobileGetUp')
		return SQUAD_GETUP_FRAMES;
	return 0.0;
}

static function bool IsRecoverySequence(name Sequence)
{
	return Sequence == 'PlayerWoundedFallDown' || Sequence == 'WoundedFallDown' ||
		Sequence == 'PlayerImmobileBreathe' || Sequence == 'ImmobileBreathe' ||
		Sequence == 'PlayerImmobileGetUp' || Sequence == 'ImmobileGetUp';
}

static function MapFiniteTiming(name Sequence, name Desired, bool bFirstPerson, out float Frame, out float Rate)
{
	local float SourceFrames, TargetFrames, SourceLast, TargetLast;

	Rate = 1.0;
	SourceFrames = FiniteFrames(Sequence);
	TargetFrames = FiniteFrames(Desired);
	if(SourceFrames == 0.0 || TargetFrames == 0.0)
	{
		Frame = FClamp(Frame, 0.0, 1.0);
		return;
	}
	SourceLast = (SourceFrames - 1.0) / SourceFrames;
	TargetLast = (TargetFrames - 1.0) / TargetFrames;
	Frame = FClamp(Frame, 0.0, SourceLast) * TargetLast / SourceLast;
	if(!bFirstPerson)
		Rate = (TargetFrames - 1.0) / (SourceFrames - 1.0);
}

static function name ViewSequence(name Sequence, bool bFirstPerson)
{
	if(Sequence == 'PlayerWoundedFallDown' || Sequence == 'WoundedFallDown')
	{
		if(bFirstPerson)
			return 'PlayerWoundedFallDown';
		return 'WoundedFallDown';
	}
	if(Sequence == 'PlayerImmobileBreathe' || Sequence == 'ImmobileBreathe')
	{
		if(bFirstPerson)
			return 'PlayerImmobileBreathe';
		return 'ImmobileBreathe';
	}
	if(Sequence == 'PlayerImmobileGetUp' || Sequence == 'ImmobileGetUp')
	{
		if(bFirstPerson)
			return 'PlayerImmobileGetUp';
		return 'ImmobileGetUp';
	}
	return '';
}

static function Apply(Pawn P, bool bFirstPerson)
{
	local name Sequence, Desired;
	local float Frame, Rate;

	P.GetAnimParams('', Sequence, Frame);
	Desired = ViewSequence(Sequence, bFirstPerson);
	if(Desired == '' || Desired == Sequence || !P.HasAnim(Desired))
		return;
	MapFiniteTiming(Sequence, Desired, bFirstPerson, Frame, Rate);
	P.StopAnimating(true);
	if(Desired == 'PlayerImmobileBreathe' || Desired == 'ImmobileBreathe')
		P.LoopAnim(Desired, , Rate, Frame);
	else
		P.PlayAnim(Desired, , Rate, Frame);

	Log("ModCoop: recovery pose " $ P.Class.Name $ " " $ Sequence $ " -> " $ Desired $
		" first person " $ bFirstPerson $ " frame " $ Frame $ " rate " $ Rate);
}

static function Update(CoopPlayer Viewer)
{
	local Pawn P;

	if(Viewer == None || Viewer.Level.NetMode == NM_Standalone || Viewport(Viewer.Player) == None)
		return;

	foreach Viewer.DynamicActors(class'Pawn', P)
	{
		if(P.bDeleteMe || !P.IsA('CloneCommando'))
			continue;
		if(P == Viewer.Pawn)
		{
			if(Viewer.Level.NetMode == NM_Client)
				Apply(P, true);
		}
		else
			Apply(P, false);
	}
}
