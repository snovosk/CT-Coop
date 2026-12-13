class CoopNetProbe extends Object;

/*
 * CoopNetProbe
 * Purpose: always-on measurement of round trips, packet gaps, pawn transforms and animation state on both sides of a live connection.
 *   It observes only: no movement, physics, animation or replicated gameplay state is changed.
 * Entry points: Setup (CoopPlayer.PostNetBeginPlay), ServerTick (CoopGame.Timer once a second), ServerFrame (CoopGame.Tick,
 *   sends at most one queued pawn RPC every 0.05 s), ReceiveProbe/ReceiveAck and ReceivePawn (the matching CoopPlayer RPCs).
 * Logging: "CoopNet:" for probe transport and RTT, "CoopNetAnim:" for paired server/client pawn snapshots.
 * State: Player owns the connection. Sequence counters are monotonic; duplicate or old probes do not change loss counters.
 *   The server sends the host pawn, the observed client's pawn and up to three nearest uncontrolled living NPCs per snapshot.
 * Known limitations: a missing final packet cannot be counted until a newer packet arrives. An NPC without a local copy is logged as
 *   absent and is never spawned. One-PC loopback results do not measure internet latency, and animation sampling is once a second.
 */

const NPC_SNAPSHOTS = 3;
const SNAPSHOT_RPC_INTERVAL = 0.05;
const RTT_WINDOW = 10;
const RTT_SMOOTHING = 0.25;

struct PendingPawnSnapshot
{
	var int Sequence, Slot;
	var string ActorName, ActorClass, BaseName;
	var vector Location, PrePivot, Velocity;
	var rotator Rotation;
	var int Physics, IdleState;
	var name Anim;
	var float Frame, SampleTime;
};

var CoopPlayer Player;

var int NextProbeSequence;
var int NextSnapshotSequence;
var int LastClientProbeSequence;
var int LastServerAckSequence;
var int ProbeReceived, ProbeLost, ProbeDuplicates;
var int AckReceived, AckLost, AckDuplicates;
var float AverageRTT;
var float WindowMinRTT, WindowMaxRTT;
var int WindowSamples;
var array<PendingPawnSnapshot> PendingPawns;
var float NextPawnSend;

function Setup(CoopPlayer P)
{
	Player = P;
	WindowMinRTT = -1;
	Log("CoopNet: always on player=" $ PlayerName() $ " side=" $ SideName());
}

function string PlayerName()
{
	if(Player.PlayerReplicationInfo != None)
		return Player.PlayerReplicationInfo.PlayerName;

	return "unknown";
}

function string SideName()
{
	if(Player.Level.NetMode == NM_Client)
		return "client";

	return "server";
}

function ServerTick()
{
	if(Player.PlayerReplicationInfo == None || Player.Player == None)
		return;

	++NextProbeSequence;
	Player.ClientCoopNetProbe(NextProbeSequence, class'CoopNative'.static.GetRealTime(), Player.Level.TimeSeconds);
	SendPawnSnapshots();
}

function ServerFrame()
{
	local PendingPawnSnapshot Snapshot;

	if(PendingPawns.Length == 0 || Player.Level.TimeSeconds < NextPawnSend)
		return;

	Snapshot = PendingPawns[0];
	PendingPawns.Remove(0, 1);
	NextPawnSend = Player.Level.TimeSeconds + SNAPSHOT_RPC_INTERVAL;
	Player.ClientCoopNetPawn(Snapshot.Sequence, Snapshot.Slot, Snapshot.ActorName, Snapshot.ActorClass, Snapshot.Location,
		Snapshot.PrePivot, Snapshot.Rotation, Snapshot.Velocity, Snapshot.Physics, Snapshot.BaseName, Snapshot.Anim,
		Snapshot.Frame, Snapshot.IdleState, Snapshot.SampleTime);
}

function ReceiveProbe(int Sequence, float SentRealTime, float ServerLevelTime)
{


	if(Sequence <= LastClientProbeSequence)
	{
		++ProbeDuplicates;
		Log("CoopNet: probe duplicate side=client player=" $ PlayerName() $ " seq=" $ Sequence $ " last=" $ LastClientProbeSequence);
	}
	else
	{
		if(LastClientProbeSequence > 0 && Sequence > LastClientProbeSequence + 1)
			ProbeLost += Sequence - LastClientProbeSequence - 1;

		++ProbeReceived;
		LastClientProbeSequence = Sequence;
		Log("CoopNet: probe side=client player=" $ PlayerName() $ " seq=" $ Sequence
			$ " serverTime=" $ ServerLevelTime $ " clientTime=" $ Player.Level.TimeSeconds
			$ " serverReal=" $ SentRealTime $ " clientReal=" $ class'CoopNative'.static.GetRealTime()
			$ " received=" $ ProbeReceived $ " lost=" $ ProbeLost $ " duplicates=" $ ProbeDuplicates);
	}

	Player.ServerCoopNetProbeAck(Sequence, SentRealTime, Player.Level.TimeSeconds, ProbeReceived, ProbeLost);
}

function ReceiveAck(int Sequence, float SentRealTime, float ClientLevelTime, int ClientReceived, int ClientLost)
{
	local float RTT, PreviousAverage, Jitter, Loss;
	local int Ping;

	if(Sequence <= 0 || Sequence > NextProbeSequence)
		return;

	if(Sequence <= LastServerAckSequence)
	{
		++AckDuplicates;
		Log("CoopNet: ack duplicate side=server player=" $ PlayerName() $ " seq=" $ Sequence $ " last=" $ LastServerAckSequence);
		return;
	}

	if(LastServerAckSequence > 0 && Sequence > LastServerAckSequence + 1)
		AckLost += Sequence - LastServerAckSequence - 1;

	LastServerAckSequence = Sequence;
	++AckReceived;
	RTT = FMax(0, class'CoopNative'.static.GetRealTime() - SentRealTime);
	PreviousAverage = AverageRTT;

	if(AckReceived == 1)
	{
		AverageRTT = RTT;
		Jitter = 0;
	}
	else
	{
		AverageRTT += (RTT - AverageRTT) * RTT_SMOOTHING;
		Jitter = Abs(RTT - PreviousAverage);
	}

	if(WindowSamples == 0)
	{
		WindowMinRTT = RTT;
		WindowMaxRTT = RTT;
	}
	else
	{
		WindowMinRTT = FMin(WindowMinRTT, RTT);
		WindowMaxRTT = FMax(WindowMaxRTT, RTT);
	}

	++WindowSamples;
	if(AckReceived + AckLost > 0)
		Loss = 100.0 * AckLost / (AckReceived + AckLost);

	if(Player.PlayerReplicationInfo != None)
		Ping = Player.PlayerReplicationInfo.Ping;
	else
		Ping = -1;

	Log("CoopNet: rtt side=server player=" $ PlayerName() $ " seq=" $ Sequence
		$ " rttMs=" $ RTT * 1000 $ " pingMs=" $ Ping $ " jitterMs=" $ Jitter * 1000
		$ " avgRttMs=" $ AverageRTT * 1000 $ " minRttMs=" $ WindowMinRTT * 1000 $ " maxRttMs=" $ WindowMaxRTT * 1000
		$ " window=" $ WindowSamples $ " upReceived=" $ AckReceived $ " upLost=" $ AckLost $ " upLossPct=" $ Loss
		$ " downReceived=" $ ClientReceived $ " downLost=" $ ClientLost $ " duplicates=" $ AckDuplicates
		$ " serverTime=" $ Player.Level.TimeSeconds $ " clientTime=" $ ClientLevelTime);

	if(WindowSamples >= RTT_WINDOW)
	{
		WindowSamples = 0;
		WindowMinRTT = -1;
	}
}


function SendPawnSnapshots()
{
	local CoopGame Game;
	local PlayerController Host;
	local Pawn P, Best;
	local array<Pawn> Selected;
	local vector ViewLocation;
	local float Distance, BestDistance;
	local int i, j;
	local bool bAlreadySelected;

	Game = CoopGame(Player.Level.Game);
	if(Game == None)
		return;

	Host = Game.GetHost();
	if(Host != None && Host.Pawn != None)
		AddSnapshotPawn(Selected, Host.Pawn);

	if(Player.Pawn != None)
		AddSnapshotPawn(Selected, Player.Pawn);

	if(Player.Pawn != None)
		ViewLocation = Player.Pawn.Location;
	else if(Host != None && Host.Pawn != None)
		ViewLocation = Host.Pawn.Location;

	for(i = 0; i < NPC_SNAPSHOTS; ++i)
	{
		Best = None;
		BestDistance = 0;

		foreach Player.DynamicActors(class'Pawn', P)
		{
			if(P.bDeleteMe || P.Health <= 0 || PlayerController(P.Controller) != None)
				continue;

			bAlreadySelected = false;
			for(j = 0; j < Selected.Length; ++j)
			{
				if(Selected[j] == P)
				{
					bAlreadySelected = true;
					break;
				}
			}

			if(bAlreadySelected)
				continue;

			Distance = VSize(P.Location - ViewLocation);
			if(Best == None || Distance < BestDistance)
			{
				Best = P;
				BestDistance = Distance;
			}
		}

		if(Best == None)
			break;

		AddSnapshotPawn(Selected, Best);
	}

	++NextSnapshotSequence;
	for(i = 0; i < Selected.Length; ++i)
		SendPawnSnapshot(NextSnapshotSequence, i, Selected[i]);
}

function AddSnapshotPawn(out array<Pawn> Selected, Pawn P)
{
	local int i;

	if(P == None || P.bDeleteMe)
		return;

	for(i = 0; i < Selected.Length; ++i)
	{
		if(Selected[i] == P)
			return;
	}

	Selected[Selected.Length] = P;
}

function SendPawnSnapshot(int Sequence, int Slot, Pawn P)
{
	local PendingPawnSnapshot Snapshot;
	local string BaseName;

	Snapshot.Sequence = Sequence;
	Snapshot.Slot = Slot;
	Snapshot.ActorName = string(P.Name);
	Snapshot.ActorClass = string(P.Class.Name);
	Snapshot.Location = P.Location;
	Snapshot.PrePivot = P.PrePivot;
	Snapshot.Rotation = P.Rotation;
	Snapshot.Velocity = P.Velocity;
	Snapshot.Physics = P.Physics;
	Snapshot.IdleState = P.CurrentIdleState;
	Snapshot.SampleTime = Player.Level.TimeSeconds;
	P.GetAnimParams('', Snapshot.Anim, Snapshot.Frame);
	if(P.Base != None)
	{
		BaseName = string(P.Base.Name);
		Snapshot.BaseName = BaseName;
	}

	LogPawn("server", Sequence, Slot, Snapshot.ActorName $ ":" $ Snapshot.ActorClass, P, Snapshot.SampleTime, Snapshot.Location,
		Snapshot.PrePivot, Snapshot.Rotation, Snapshot.Velocity, Snapshot.Physics, BaseName, Snapshot.Anim, Snapshot.Frame, Snapshot.IdleState);
	PendingPawns[PendingPawns.Length] = Snapshot;
}

function ReceivePawn(int Sequence, int Slot, string ActorName, string ActorClass, vector ServerLocation, vector ServerPrePivot,
	rotator ServerRotation, vector ServerVelocity, int ServerPhysics, string ServerBase, name ServerAnim,
	float ServerFrame, int ServerIdleState, float ServerLevelTime)
{
	local Pawn P;
	local name ClientAnim;
	local string ClientBase;
	local float ClientFrame, FrameError;
	local int YawError;


	P = ResolvePawn(ActorName, ActorClass, ServerLocation);
	if(P == None)
	{
		Log("CoopNetAnim: side=client player=" $ PlayerName() $ " snapshot=" $ Sequence $ " slot=" $ Slot
			$ " actor=" $ ActorName $ " present=False posError=-1 visualError=-1 yawError=-1"
			$ " serverTime=" $ ServerLevelTime $ " clientTime=" $ Player.Level.TimeSeconds $ " serverLoc=" $ ServerLocation
			$ " serverPhys=" $ ServerPhysics $ " serverBase=" $ ServerBase $ " serverAnim=" $ ServerAnim $ " serverFrame=" $ ServerFrame);
		return;
	}

	P.GetAnimParams('', ClientAnim, ClientFrame);
	if(P.Base != None)
		ClientBase = string(P.Base.Name);

	YawError = (P.Rotation.Yaw - ServerRotation.Yaw) & 65535;
	if(YawError > 32768)
		YawError -= 65536;

	if(ClientAnim == ServerAnim)
		FrameError = ClientFrame - ServerFrame;
	else
		FrameError = -1;

	Log("CoopNetAnim: side=client player=" $ PlayerName() $ " snapshot=" $ Sequence $ " slot=" $ Slot $ " actor=" $ ActorName
		$ " present=True posError=" $ VSize(ServerLocation - P.Location)
		$ " visualError=" $ VSize((ServerLocation + ServerPrePivot) - (P.Location + P.PrePivot))
		$ " yawError=" $ Abs(YawError) $ " yawErrorDeg=" $ Abs(YawError) * 360.0 / 65536.0
		$ " frameError=" $ FrameError $ " sameAnim=" $ (ClientAnim == ServerAnim)
		$ " serverTime=" $ ServerLevelTime $ " clientTime=" $ Player.Level.TimeSeconds
		$ " serverLoc=" $ ServerLocation $ " clientLoc=" $ P.Location $ " serverPrePivot=" $ ServerPrePivot $ " clientPrePivot=" $ P.PrePivot
		$ " serverYaw=" $ ServerRotation.Yaw $ " clientYaw=" $ P.Rotation.Yaw $ " serverVel=" $ ServerVelocity $ " clientVel=" $ P.Velocity
		$ " serverPhys=" $ ServerPhysics $ " clientPhys=" $ P.Physics $ " serverBase=" $ ServerBase $ " clientBase=" $ ClientBase
		$ " serverAnim=" $ ServerAnim $ " clientAnim=" $ ClientAnim $ " serverFrame=" $ ServerFrame $ " clientFrame=" $ ClientFrame
		$ " serverIdle=" $ ServerIdleState $ " clientIdle=" $ P.CurrentIdleState);
}

function Pawn ResolvePawn(string ActorName, string ActorClass, vector ServerLocation)
{
	local Pawn P, Best;
	local float Distance, BestDistance;

	foreach Player.AllActors(class'Pawn', P)
	{
		if(string(P.Name) != ActorName || !(string(P.Class.Name) ~= ActorClass))
			continue;

		Distance = VSize(P.Location - ServerLocation);
		if(Best == None || Distance < BestDistance)
		{
			Best = P;
			BestDistance = Distance;
		}
	}

	return Best;
}

function LogPawn(string Side, int Sequence, int Slot, string ActorName, Pawn P, float SampleTime,
	vector SampleLocation, vector SamplePrePivot, rotator SampleRotation, vector SampleVelocity, int SamplePhysics,
	string SampleBase, name SampleAnim, float SampleFrame, int SampleIdleState)
{
	Log("CoopNetAnim: side=" $ Side $ " player=" $ PlayerName() $ " snapshot=" $ Sequence $ " slot=" $ Slot $ " actor=" $ ActorName
		$ " serverTime=" $ SampleTime $ " serverLoc=" $ SampleLocation $ " serverPrePivot=" $ SamplePrePivot
		$ " serverYaw=" $ SampleRotation.Yaw $ " serverVel=" $ SampleVelocity $ " serverPhys=" $ SamplePhysics
		$ " serverBase=" $ SampleBase $ " serverAnim=" $ SampleAnim $ " serverFrame=" $ SampleFrame $ " serverIdle=" $ SampleIdleState);
}
