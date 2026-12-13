class CoopTargetSquad extends CTSquadNative;

/*
 * CoopTargetSquad
 * Purpose: presentation-only squad data required by the native engaged-target health bar on a client without squad leadership.
 * Entry points: CoopPlayer.BeginPriorityTargetHUD/EndPriorityTargetHUD inside the scoped viewport draw.
 * Logging: none; CoopPlayer logs the replicated target changes.
 * State: one empty member slot, StanceEngageTarget and the host's CommandedEnemy. No server actor or AI controller is involved.
 * Known limitations: Pawn.Squad is borrowed only for drawing and restored before gameplay resumes; never call AI squad methods on it.
 *   The slot deliberately has no living pawn: native DrawMarkerText then stays empty while DrawStanceText keeps the target HP.
 */

event PostBeginPlay()
{
	Super.PostBeginPlay();
	Disable('Tick');
}

defaultproperties
{
	RemoteRole=ROLE_None
	bHidden=True
	bCollideActors=False
	bBlockActors=False
	bBlockPlayers=False
	bProjTarget=False
	PlayerSquad=False
	bUsePlayerPosForObjectives=False
	EngageEffectClass=Class'CTEffects.HoloHUD_EngageEnemy'
}
