// Actor references in plain UObjects are not cleared by this engine's
// CleanupDestroyed pass. Stateful world helpers use a hidden, local actor so
// their scalar, array and struct references are cleared before physical free.
class CoopActorCache extends Info abstract;

/*
 * CoopActorCache
 * Purpose: hidden actor storage lets the engine clear references to destroyed pawns in stateful world helpers.
 * Entry points: subclasses are owned and maintained by CoopPlayer or another world helper.
 * Logging: none yet.
 * State: no gameplay collision or replication; owners drive maintenance.
 * Known limitations: plain UObject references are not suitable for destroyed world actors in this engine.
 */

event PostBeginPlay()
{
    Super.PostBeginPlay();
    Disable('Tick'); // Owners drive maintenance; this is reference storage.
}

defaultproperties
{
    RemoteRole=ROLE_None
    bHidden=True
    bCollideActors=False
    bBlockActors=False
    bBlockPlayers=False
    bProjTarget=False
}
