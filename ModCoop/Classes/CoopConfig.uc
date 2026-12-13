class CoopConfig extends Object config(ModCoop);

/*
 * CoopConfig
 * Persistent settings of the coop menus (stored in ModCoop.ini) and the client side reconnect state.
 * Everything is accessed through the class defaults so no instance is needed.
 */

// Mod version. Every player must have the same build (the package GUIDs must match), so increase this with every release.
const MOD_VERSION = "0.89";
const LEGACY_NET_CLIENT_RATE = 40000;
const MOTION_NET_CLIENT_RATE = 500000;

var string               RecentAddresses[5]; // Most recent first, loaded from RecentAddressList (see LoadLists)
// Lists are saved as one string in their own section (CoopNative.WriteSavedString): the config writer of RC comments out values
// loaded from the file, and StaticSaveConfig put a changed string back to the value it saved first
var string               RecentAddressList;      // "address|address|..."
var string               SquadAssignmentList;    // "<player key>=<squad member class>|...", see CoopGame.PlayerKey
var config array<string> CoopLevels;       // Levels that can be selected in the host menu. Remove a level here to disable it.
var config int           LastLevelIndex;
var config int           LastMaxPlayers;
var config int           DefaultPort;

// Reconnect state (client only). Kept in memory, not saved.
var int    TravelClients;                  // Host: clients that played the last level, the next one waits for them (see CoopGame.WaitForClients)
var bool bFixedSquad; // Every client only plays its assigned squad member, set by ?CoopFixedSquad (CoopTest.bat), kept across level changes
var string ReconnectAddress;               // Address of the coop host we are playing on. Empty if not in a coop session.
var int    ReconnectAttempts;
var config int MaxReconnectAttempts;
var config float ReconnectInterval;

var config float ClientTimeout;  // Seconds without data from the host until the client considers the connection lost (System.ini default is 120)
var config float ServerTimeout;  // Same on the host for clients
var float TravelConnectTimeout;  // A client changing level waits this long for the host to finish loading
var bool bTestSaveLoaded;        // Test engineload: the load is done, the loaded game must not save and load again
var string RecoveryTestActive;  // Process-only marker: a recovery fixture must not repeat after its test restart
var int TestLoads;               // Test checkpointreturn: loads of the save so far (CoopTestReload)
var string LoadingSaveName;      // The save CoopGame loads (checkpoint or slot), for CoopNative.RemapSavedLevel
var string LoadingSaveMap;       // Its map: the clients load this one (CoopGame.ProcessServerTravel)
var string SessionPlayers;       // "|name|name|": who started this session in the lobby; nobody else joins until it ends (CoopGame.PreLogin)
var string TravelPlayers;        // "|name|name|": who changed level with the host; their leaving and arriving isn't announced (CoopGame.IsQuietArrival)
var bool bLoadingSave;           // CoopGame.LoadSavedCheckpoint started the load of the save, the next level is it
var string CheckpointSaveLevel;  // The map the checkpoint save CoopGame.CHECKPOINT_SAVE belongs to, "" without one. Lives through level changes
var float TravelSwitchDelay;     // Seconds between the travel order to the clients and the host's own level switch

// The multiplayer defaults (10000 bytes/s per client at 20 updates per second, clients on the internet even only 5000) are far too
// little for the dozens of AI of a campaign map: NPCs moved jerkily on clients because their positions were updated rarely
var config int NetClientRate;  // Bytes per second per client
var config bool bFastCombatUpdates;
var config int NetTickRate;    // Server updates per second

var config bool bDebugLog; // Log positions of players on server and clients to compare synchronization

var config bool bSoundLog; // Sound journal <log>-Sounds.log on each side (CoopNative.SetSoundLog), on while Raxus and Kashyyyk are tested

static function AddRecentAddress(string Address)
{
	local int i, Found;

	Found = ArrayCount(default.RecentAddresses) - 1;

	for(i = 0; i < ArrayCount(default.RecentAddresses); ++i)
	{
		if(default.RecentAddresses[i] ~= Address)
		{
			Found = i;
			break;
		}
	}

	// Move the entries in front of the found one (or all but the last) back by one
	for(i = Found; i > 0; --i)
		default.RecentAddresses[i] = default.RecentAddresses[i - 1];

	default.RecentAddresses[0] = Address;
	default.RecentAddressList = "";

	for(i = 0; i < ArrayCount(default.RecentAddresses); ++i)
	{
		if(default.RecentAddresses[i] != "")
			default.RecentAddressList = default.RecentAddressList $ default.RecentAddresses[i] $ "|";
	}

	class'CoopNative'.static.WriteSavedString("ModCoop.ini", "ModCoop.Lists", "RecentAddressList", default.RecentAddressList);
}

// Called after the config was loaded (CoopExtension.Init)
static function LoadLists()
{
	local string List;
	local int i;

	default.RecentAddressList = class'CoopNative'.static.ReadSavedString("ModCoop.ini", "ModCoop.Lists", "RecentAddressList");
	default.SquadAssignmentList = class'CoopNative'.static.ReadSavedString("ModCoop.ini", "ModCoop.Lists", "SquadAssignmentList");
	List = default.RecentAddressList;

	for(i = 0; i < ArrayCount(default.RecentAddresses); ++i)
	{
		default.RecentAddresses[i] = "";

		if(InStr(List, "|") != -1)
		{
			default.RecentAddresses[i] = Left(List, InStr(List, "|"));
			List = Mid(List, InStr(List, "|") + 1);
		}
		else if(List != "")
		{
			default.RecentAddresses[i] = List;
			List = "";
		}
	}
}

// Squad member class a player played before, empty if none
static function string GetSquadAssignment(string Key)
{
	local string List, Entry;

	List = default.SquadAssignmentList;

	while(List != "")
	{
		if(InStr(List, "|") != -1)
		{
			Entry = Left(List, InStr(List, "|"));
			List = Mid(List, InStr(List, "|") + 1);
		}
		else
		{
			Entry = List;
			List = "";
		}

		if(Left(Entry, Len(Key) + 1) == (Key $ "="))
			return Mid(Entry, Len(Key) + 1);
	}

	return "";
}

// The player plays this squad member from now on. Earlier entries of the player and of the squad member are removed.
static function SetSquadAssignment(string Key, string MemberClass)
{
	local string List, Entry, NewList;

	List = default.SquadAssignmentList;
	NewList = "";

	while(List != "")
	{
		if(InStr(List, "|") != -1)
		{
			Entry = Left(List, InStr(List, "|"));
			List = Mid(List, InStr(List, "|") + 1);
		}
		else
		{
			Entry = List;
			List = "";
		}

		if(Entry != "" && Left(Entry, Len(Key) + 1) != (Key $ "=") && !(Mid(Entry, InStr(Entry, "=") + 1) ~= MemberClass))
			NewList = NewList $ Entry $ "|";
	}

	default.SquadAssignmentList = NewList $ Key $ "=" $ MemberClass $ "|";
	class'CoopNative'.static.WriteSavedString("ModCoop.ini", "ModCoop.Lists", "SquadAssignmentList", default.SquadAssignmentList);
}

static function int NumRecentAddresses()
{
	local int i;

	for(i = 0; i < ArrayCount(default.RecentAddresses); ++i)
	{
		if(default.RecentAddresses[i] == "")
			break;
	}

	return i;
}

// Adds the default port if the address does not contain one
static function string NormalizeAddress(string Address)
{
	local int i;

	// Remove spaces
	i = InStr(Address, " ");

	while(i != -1)
	{
		Address = Left(Address, i) $ Mid(Address, i + 1);
		i = InStr(Address, " ");
	}

	if(Address != "" && InStr(Address, ":") == -1)
		Address = Address $ ":" $ default.DefaultPort;

	return Address;
}

static function ApplyMotionDefaults()
{
	if(default.NetClientRate == LEGACY_NET_CLIENT_RATE)
	{
		Log("CoopConnectionRate: migrating the old default 40000 to 500000 bytes/sec");
		default.NetClientRate = MOTION_NET_CLIENT_RATE;
	}
}

static function string Version()
{
	return MOD_VERSION;
}

// URL used to connect to a coop host. The version lets the host reject incompatible clients with a clear message.
// One value of the relay's status (see CoopNative.ReadRelayStatus), empty if it's not there
static function string RelayValue(string Status, string Key)
{
	local int i;

	Status = Chr(10) $ Status;
	i = InStr(Status, Chr(10) $ Key $ "=");

	if(i == -1)
		return "";

	Status = Mid(Status, i + Len(Key) + 2);
	i = InStr(Status, Chr(10));

	if(i == -1)
		return Status;

	return Left(Status, i);
}

static function string MakeConnectURL(string Address)
{
	return Address $ "?CoopVersion=" $ MOD_VERSION;
}

static function ApplyClientTimeouts()
{
	class'CoopNative'.static.SetNetTimeouts(default.ClientTimeout, default.ClientTimeout);
}

static function ApplyTravelTimeouts()
{
	class'CoopNative'.static.SetNetTimeouts(default.TravelConnectTimeout, default.TravelConnectTimeout);
}

static function BeginSession(string Address)
{
	ApplyClientTimeouts();

	default.ReconnectAddress = Address;
	default.ReconnectAttempts = 0;
}

static function EndSession()
{
	default.ReconnectAddress = "";
	default.ReconnectAttempts = 0;
	default.SessionPlayers = "";
}

defaultproperties
{
	LastMaxPlayers=2
	DefaultPort=7777
	MaxReconnectAttempts=12
	ReconnectInterval=5.0
	ClientTimeout=15.0
	ServerTimeout=30.0

	bSoundLog=True
	TravelConnectTimeout=60.0
	TravelSwitchDelay=1.5
	NetClientRate=500000
	bFastCombatUpdates=True
	NetTickRate=35
	CoopLevels(0)="GEO_01A"
	CoopLevels(1)="GEO_01B"
	CoopLevels(2)="GEO_01C"
	CoopLevels(3)="GEO_03A"
	CoopLevels(4)="GEO_03C"
	CoopLevels(5)="GEO_03D"
	CoopLevels(6)="GEO_04A"
	CoopLevels(7)="GEO_04B"
	CoopLevels(8)="GEO_04C"
	CoopLevels(9)="GEO_04D"
	CoopLevels(10)="GEO_05A"
	CoopLevels(11)="GEO_05B"
	CoopLevels(12)="GEO_05C"
	CoopLevels(13)="RAS_01A"
	CoopLevels(14)="RAS_01B"
	CoopLevels(15)="RAS_01C"
	CoopLevels(16)="RAS_02A"
	CoopLevels(17)="RAS_02B"
	CoopLevels(18)="RAS_02C"
	CoopLevels(19)="RAS_02D"
	CoopLevels(20)="RAS_02E"
	CoopLevels(21)="RAS_03A"
	CoopLevels(22)="RAS_03B"
	CoopLevels(23)="RAS_03C"
	CoopLevels(24)="RAS_04A"
	CoopLevels(25)="RAS_04B"
	CoopLevels(26)="RAS_04C"
	CoopLevels(27)="RAS_04D"
	CoopLevels(28)="YYY_01B"
	CoopLevels(29)="YYY_01C"
	CoopLevels(30)="YYY_01D"
	CoopLevels(31)="YYY_01E"
	CoopLevels(32)="YYY_35A"
	CoopLevels(33)="YYY_35B"
	CoopLevels(34)="YYY_35C"
	CoopLevels(35)="YYY_04A"
	CoopLevels(36)="YYY_04B"
	CoopLevels(37)="YYY_04C"
	CoopLevels(38)="YYY_04E"
	CoopLevels(39)="YYY_04F"
	CoopLevels(40)="YYY_05A"
	CoopLevels(41)="YYY_05B"
	CoopLevels(42)="YYY_05C"
	CoopLevels(43)="YYY_05D"
	CoopLevels(44)="YYY_05E"
	CoopLevels(45)="YYY_05F"
	CoopLevels(46)="YYY_06A"
	CoopLevels(47)="YYY_06B"
	CoopLevels(48)="YYY_06C"
	CoopLevels(49)="YYY_06D"
}
