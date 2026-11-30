#include <amxmodx>
#include <amxmisc>
#include <cstrike>
//#include <dhudmessage>
#include <hamsandwich>
#include <fun>
#include <colorchat>
#tryinclude <fakemeta_util>

#if !defined _fakemeta_util_included
        #assert Fakemeta Utilities function library required! Read the below instructions:   \
                1. Download it at forums.alliedmods.net/showthread.php?t=28284   \
                2. Put it into amxmodx/scripting/include/ folder   \
                3. Compile this plugin locally, details: wiki.amxmodx.org/index.php/Compiling_Plugins_%28AMX_Mod_X%29   \
                4. Install compiled plugin, details: wiki.amxmodx.org/index.php/Configuring_AMX_Mod_X#Installing
#endif

#include <fakemeta>
#include <reapi>

#define HNSM_CORE_PLUGIN
#include <hnsm>

#define PLUGIN 	"HNS Match"
#define VERSION "2.0"
#define AUTHOR 	"Linna"
#define HUDCHANNEL 1

#define SCOREATTRIB_VIP  (1 << 2)
#define BIT_BUYZONE (1<<0)
#define CS_GET_USER_MAPZONES(%1) get_pdata_int(%1, OFFSET, OFFSET_LINUX_DIFF)
#define CS_SET_USER_MAPZONES(%1,%2) set_pdata_int(%1, OFFSET, %2, OFFSET_LINUX_DIFF)
#define OFFSET_32BIT 235
#define OFFSET_64BIT 268
#define OFFSET_LINUX_DIFF 5
//#define PROCESSOR_TYPE 0
#if !defined PROCESSOR_TYPE // is automatic 32/64bit processor detection?
	#if cellbits == 32 // is the size of a cell 32 bits?
		// then considering processor as 32 bit
		#define OFFSET OFFSET_32BIT
	#else // in other case considering the size of a cell as 64 bits
		// and then considering processor as 64 bit
		#define OFFSET OFFSET_64BIT
	#endif
#else // processor type is specified by PROCESSOR_TYPE define
	#if PROCESSOR_TYPE == 0 // 32bit processor defined
		#define OFFSET OFFSET_32BIT
	#else // considering that defined 64bit processor
		#define OFFSET OFFSET_64BIT
	#endif
#endif

new prefix[33];

new gCvarPrefix;
new gCvarEnabled;
new gCvarGameName;
new gCvarSkyName;
new gCvarLights;
new gCvarVoice;
new gCvarTimer;
new gCvarSwitch;
new gCvarSlash;
new gCvarFootsteps;
new gCvarNoFlash;
new gCvarRemoveWeapons;
new gCvarRemoveObjects;
new gCvarBlockKill;
new gCvarBlockChooseTeam;
new gCvarHudColor;
new gCvarHudPosition;
new gCvarFadeColor;
new gCvarHidersKnife;
new gCvarHidersArmor;
new gCvarHidersFlashbangs;
new gCvarHidersSmokegrenade;
new gCvarHidersHegrenade;
new gCvarSeekersArmor;
new gCvarSeekersFlashbangs;
new gCvarSeekersSmokegrenade;
new gCvarSeekersHegrenade;
new gCvarMsgTimer;
new gCvarMsgTimesUp;
new gCvarMsgHiders;
new gCvarMsgSeekers;
new gCvarMsgSwitch;
new gCvarHookSound;
new gCvarHookSpeed;
new gCvarWinCount;

new gTimer;
new gHostage;
new gBuyzone;
new gFakeEnt;
new gHudSyncObj;
new gRound;
new gMaxPlayers;
new gSwitch;
new gSlash;
new g_Timer = 30;
new g_WinCount;

new gMsgSendAudio;
new gMsgHudTextArgs;
new gMsgTextMsg;
new gMsgStatusIcon;
new gMsgScreenFade;

enum {TA_T, TA_CT, TA_SIZE}

new const gIconC4[] = "c4";
new const gWeaponC4[] 	= "weapon_c4";
new const gSpawnedWithBomb[] = "triggered ^"Spawned_With_The_Bomb^"";
new const gHaveBomb[] = "#Hint_you_have_the_bomb";
new const gHostagesRescued[] = "#Hostages_Not_Rescued";
new const gTeamNames[TA_SIZE][] = {"TERRORIST", "CT"};
new const gCounterSounds[][] = {"zero","one","two","three","four","five","", "", "", "", "","", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", "", ""}
new const gEntityClassNames[][] = {"func_vip_safetyzone", "func_escapezone", "hostage_entity", "monster_scientist", "func_bomb_target", "info_bomb_target"}

new Float:gBuyzoneMin[3] = {-8192.0, -8192.0, -8192.0}
new Float:gBuyzoneMax[3] = {-8191.0, -8191.0, -8191.0}
new Float:gHostageOrigin[3] = {0.0, 0.0, -55000.0}
new Float:gHostageMin[3] = {-1.0, -1.0, -1.0}
new Float:gHostageMax[3] = {1.0, 1.0, 1.0}

new bool:gFirstspawn[33];
new bool:gIsConnected[33];
new bool:gRestartAttempt[33];
new bool:gAllowSlash;
new bool:Match_stats = false;
new bool:Match_stats_bp = false;
new bool:Match_fun = true;
new bool:Match_record = false;

new g_iRoster[33];
new g_iSideMap[3];
new bool:g_bPhaseLive;
new bool:g_bPaused;
new Float:g_flPauseStart;
new g_iAlltalkBefore;
new bool:g_bRestarting;
new bool:g_bMixClosed;
new g_iMatchRound;
new g_iRoundElapsed;
new g_fwdState, g_fwdRoundStart, g_fwdRoundEnd, g_fwdMatchEnd;
new bool:g_bWatcher[33];
new g_szBanAuth[32][40];
new g_iBanExp[32];

new g_iHookWallOrigin[33][3];
new hookorigin[33][3];
new Sbeam = 0;

new gChecks[33]
new gGoChecks[33]
new bool:gCheckpoint[33]
new gCheckpointPos[33][3]
new gLastCheckpointPos[33][3]
new iCountdown;
new Match_HP_CT = 100;
new Match_armor_CT = 100;
new Match_HP_T = 100;
new Match_armor_T = 100;
new Match_Team1_Name;	//CT
new Match_Team2_Name;	//T
new gCountCTScore = 0;
new gCountTScore = 0;
new team1_name[32];
new team2_name[32];

#define MIN_AFK_TIME 10

new g_oldangles[33][3];
new Float:g_afktime[33];
new bool:g_spawned[33] = {true, ...};
new bool:afk_stats[33];
new g_msgBarTime;

public plugin_init()
{
	register_plugin(PLUGIN, VERSION, AUTHOR)
	register_cvar("hns_version", VERSION, FCVAR_SERVER)

	gCvarEnabled = register_cvar("hns_enabled", "1")
	if(!get_pcvar_num(gCvarEnabled))
		return;

	new GameNameCvarValue[96];
	format(GameNameCvarValue, 95, "HNS Match Mod v%s", VERSION)

	gCvarPrefix = register_cvar("hns_prefix", "[HNS]")
	gCvarGameName = register_cvar("hns_gamename", GameNameCvarValue)
	gCvarSkyName = register_cvar("hns_skyname", "backalley")
	gCvarLights = register_cvar("hns_lights", "m")
	gCvarVoice = register_cvar("hns_voice", "vox")
	gCvarTimer = register_cvar("hns_timer", "30")
	gCvarSwitch = register_cvar("hns_switch", "5")
	gCvarSlash = register_cvar("hns_slash", "3")
	gCvarNoFlash = register_cvar("hns_noflash", "1")
	gCvarFootsteps = register_cvar("hns_footsteps", "1")
	gCvarRemoveWeapons = register_cvar("hns_removeweapons", "1")
	gCvarRemoveObjects = register_cvar("hns_removeobjects", "1")
	gCvarBlockKill = register_cvar("hns_block_kill", "1")
	gCvarBlockChooseTeam = register_cvar("hns_block_chooseteam", "1")
	gCvarHudColor = register_cvar("hns_hudcolor", "0 100 255")
	gCvarHudPosition = register_cvar("hns_hudposition", "-1.0 0.85")
	gCvarFadeColor = register_cvar("hns_fadecolor", "100 120 150 225")
	gCvarHidersKnife = register_cvar("hns_hiders_knife", "1")
	gCvarHidersArmor = register_cvar("hns_hiders_armor", "100")
	gCvarHidersFlashbangs = register_cvar("hns_hiders_flashbangs", "2")
	gCvarHidersSmokegrenade = register_cvar("hns_hiders_smokegrenade", "1")
	gCvarHidersHegrenade = register_cvar("hns_hiders_hegrenade", "0")
	gCvarSeekersArmor = register_cvar("hns_seekers_armor", "0")
	gCvarSeekersFlashbangs = register_cvar("hns_seekers_flashbangs", "0")
	gCvarSeekersSmokegrenade = register_cvar("hns_seekers_smokegrenade", "0")
	gCvarSeekersHegrenade = register_cvar("hns_seekers_hegrenade", "0")
	gCvarMsgTimer = register_cvar("hns_msg_timer", "秒后开始!")
	gCvarMsgTimesUp = register_cvar("hns_msg_timesup", "全军出击!")
	gCvarMsgHiders = register_cvar("hns_msg_hiders", "本回合TE胜利!")
	gCvarMsgSeekers = register_cvar("hns_msg_seekers", "本回合CT胜利!")
	gCvarMsgSwitch = register_cvar("hns_msg_switch", "交换队伍!")
	gCvarHookSound = register_cvar("hns_hook_sound", "0")	//光波声音
	gCvarHookSpeed = register_cvar("hns_hook_speed", "800")	//光波速度
	gCvarWinCount = register_cvar("hns_win_count", "7");	//赢a几回合算胜利.
	Match_Team1_Name = register_cvar("hns_team_ct_name", "[CT]");	//CT
	Match_Team2_Name = register_cvar("hns_team_t_name", "[TE]");	//T

	register_cvar("hns_afktime", "90");

	register_cvar("hnsm_roundtime", "5.0");
	register_cvar("hnsm_watcher_flag", "c");
	register_cvar("hnsm_cur_dm", "0");

	g_iSideMap[HT_A] = HSIDE_CT;
	g_iSideMap[HT_B] = HSIDE_T;
	g_fwdState      = CreateMultiForward("hnsm_state_changed", ET_IGNORE, FP_CELL, FP_CELL);
	g_fwdRoundStart = CreateMultiForward("hnsm_round_start",   ET_IGNORE, FP_CELL, FP_CELL);
	g_fwdRoundEnd   = CreateMultiForward("hnsm_round_end",     ET_IGNORE, FP_CELL, FP_CELL, FP_CELL, FP_CELL);
	g_fwdMatchEnd   = CreateMultiForward("hnsm_match_end",     ET_IGNORE, FP_CELL, FP_CELL);

	gMaxPlayers = get_maxplayers();
	gSwitch = get_pcvar_num(gCvarSwitch)
	gSlash = get_pcvar_num(gCvarSlash)
	gMsgSendAudio = get_user_msgid("SendAudio")
	gMsgHudTextArgs = get_user_msgid("HudTextArgs")
	gMsgStatusIcon = get_user_msgid("StatusIcon")
	gMsgScreenFade = get_user_msgid("ScreenFade")
	gFakeEnt = fm_create_entity("info_target")

	register_logevent("eventStartRound",2,"0=World triggered", "1=Round_Start");
	register_logevent("eventEndRound"  ,2,"0=World triggered", "1=Round_Draw", "1=Round_End");
	register_event("HLTV", "eventNewRound", "a", "1=0", "2=0");
	register_event("TextMsg", "eventRestartAttempt", "a", "2=#Game_will_restart_in");
	register_event("ResetHUD", "eventResetHud", "be");
	register_event("DeathMsg", "eventDeathMsg", "a")

	get_pcvar_string(gCvarPrefix, prefix, charsmax(prefix));

	register_message(gMsgHudTextArgs, "msgHudTextArgs");
	register_message(gMsgStatusIcon, "msgStatusIcon");
	register_message(gMsgSendAudio,"msgSendAudio");
	register_message(gMsgTextMsg,"msgTextMsg");
	register_message(gMsgScreenFade, "msgScreenFade");
	register_message(get_user_msgid("ScoreAttrib"), "MessageScoreAttrib");

	register_forward(FM_PlayerPreThink,"fwdPlayerPreThink");
	register_forward(FM_PlayerPostThink, "fwdPlayerPostThink")
	register_forward(FM_CmdStart, "fwdCmdStart");
	register_forward(FM_Think,"fwdThink");
	register_forward(FM_Touch, "fwdTouch");
	register_forward(FM_AlertMessage, "fwdAlertMessage");
	register_forward(FM_CreateNamedEntity, "fwdCreateNamedEntity");
	register_forward(FM_GetGameDescription,"fwdGetGameDescription");
	register_forward(FM_ClientKill, "fwdClientKill");

	RegisterHam(Ham_TraceAttack, "player", "fw_TraceAttack");
	RegisterHam(Ham_Spawn, "player", "fwdPlayerSpawn",1);
	RegisterHam(Ham_Touch, "worldspawn", "Ham_HookTouch", false);
	RegisterHam(Ham_Touch, "func_wall", "Ham_HookTouch", false);
	RegisterHam(Ham_Touch, "func_breakable", "Ham_HookTouch", false);
	RegisterHam(Ham_Touch, "player", "Ham_HookTouch", false);

	register_clcmd("chooseteam", "clcmd_chooseteam")
	register_clcmd("fullupdate", "clcmd_fullupdate")
	register_clcmd("buy", "clcmd_buy");
	register_clcmd("buyequip", "clcmd_buy");
	register_clcmd("+hook","hook_on");
	register_clcmd("-hook","hook_off");
	register_clcmd("say /ct","client_ct");
	register_clcmd("say /tt","client_tt");
	register_clcmd("say /spec","client_spec");

	register_clcmd("say /nc","noclip");
	register_clcmd("say /cp", "Checkpoint")
	register_clcmd("say cp", "Checkpoint")
	register_clcmd("say /gc", "GoCheckpoint")
	register_clcmd("say gc", "GoCheckpoint")
	register_clcmd("say /tp", "GoCheckpoint")
	register_clcmd("say tp", "GoCheckpoint")
	register_clcmd("say /ad", "Match_Menu")
	register_clcmd("say /pause", "CmdPause")
	register_clcmd("say_team /pause", "CmdPause")
	RegisterHookChain(RG_RoundEnd, "RG_RoundEnd_Pre", false);
	RegisterHookChain(RG_CSGameRules_FlPlayerFallDamage, "RG_FallDamage", true);
	register_clcmd("say /training", "Train_Menu")
	register_clcmd("say_team /training", "Train_Menu")
	register_clcmd("say /train", "Train_Menu")
	register_clcmd("say_team /train", "Train_Menu")
	register_clcmd("say /sp", "Match_fun_Spawon")

	register_clcmd("say /rr", "Restart_Game")
	register_clcmd("say /sx", "Restart_Game")


	set_task(1.0, "SetSky");
	set_task(1.0, "SetLights");
	g_msgBarTime = get_user_msgid( "BarTime" );
	g_WinCount = get_cvar_num("hns_win_count");
}

public plugin_natives()
{
	register_library("hnsm");
	register_native("hnsm_get_state",      "Native_GetState");
	register_native("hnsm_get_dist",       "Native_GetDist");
	register_native("hnsm_get_winscore",   "Native_GetWinScore");
	register_native("hnsm_get_round",      "Native_GetRound");
	register_native("hnsm_get_round_time", "Native_GetRoundTime");
	register_native("hnsm_get_team",       "Native_GetTeam");
	register_native("hnsm_set_team",       "Native_SetTeam");
	register_native("hnsm_team_side",      "Native_TeamSide");
	register_native("hnsm_team_count",     "Native_TeamCount");
	register_native("hnsm_get_score",      "Native_GetScore");
	register_native("hnsm_get_team_name",  "Native_GetTeamName");
	register_native("hnsm_get_captain",    "Native_GetCaptain");
	register_native("hnsm_set_captain",    "Native_SetCaptain");
	register_native("hnsm_begin_setup",    "Native_Unsupported");
	register_native("hnsm_start_duel",     "Native_Unsupported");
	register_native("hnsm_teams_ready",    "Native_Unsupported");
	register_native("hnsm_force_start",    "Native_Unsupported");
	register_native("hnsm_stop",           "Native_Stop");
	register_native("hnsm_pause",          "Native_Pause");
	register_native("hnsm_swap_sides",     "Native_Unsupported");
	register_native("hnsm_queue_swap",     "Native_Unsupported");
	register_native("hnsm_surrender",      "Native_Unsupported");
	register_native("hnsm_duel_result",    "Native_Unsupported");
	register_native("hnsm_set_score",      "Native_SetScore");
	register_native("hnsm_restart_round",  "Native_RestartRound");
	register_native("hnsm_set_team_name",  "Native_SetTeamName");
	register_native("hnsm_player_pause",   "Native_Unsupported");
	register_native("hnsm_get_watcher",    "Native_GetWatcher");
	register_native("hnsm_set_watcher",    "Native_SetWatcher");
	register_native("hnsm_is_banned",      "Native_IsBanned");
	register_native("hnsm_set_banned",     "Native_SetBanned");
}

public Native_Unsupported()
{
	return 0;
}

public Native_GetState()
{
	if (!Match_stats)
		return HS_IDLE;
	if (g_bPaused)
		return HS_PAUSED;
	if (g_bPhaseLive)
		return HS_LIVE;
	return HS_WAIT;
}

public Native_Pause()
{
	return SetMatchPause(bool:get_param(1));
}

public CmdPause(id)
{
	if (!(get_user_flags(id) & ADMIN_LEVEL_A))
	{
		ColorChat(id, BLUE, "%s 你没有权限暂停比赛.", prefix);
		return PLUGIN_HANDLED;
	}
	if (!Match_stats || !g_bPhaseLive)
	{
		ColorChat(id, BLUE, "%s 比赛还没正式开始.", prefix);
		return PLUGIN_HANDLED;
	}
	SetMatchPause(!g_bPaused);
	return PLUGIN_HANDLED;
}

SetMatchPause(bool:pause)
{
	if (pause)
	{
		if (!Match_stats || !g_bPhaseLive || g_bPaused)
			return 0;
		g_bPaused = true;
		g_flPauseStart = get_gametime();
		ApplyPauseMove(true);
		ColorChat(0, BLUE, "%s ^3比赛已暂停. 可以走动.", prefix);
		return 1;
	}
	if (!g_bPaused)
		return 0;
	new Float:paused = get_gametime() - g_flPauseStart;
	if (paused < 0.0)
		paused = 0.0;
	set_member_game(m_fRoundStartTime, Float:get_member_game(m_fRoundStartTime) + paused);
	set_member_game(m_fRoundStartTimeReal, Float:get_member_game(m_fRoundStartTimeReal) + paused);
	g_bPaused = false;
	ApplyPauseMove(false);
	ColorChat(0, BLUE, "%s ^3比赛继续.", prefix);
	return 1;
}

ApplyPauseMove(bool:pause)
{
	if (pause)
	{
		g_iAlltalkBefore = get_cvar_num("sv_alltalk");
		server_cmd("sv_alltalk 1");
	}
	else
		server_cmd("sv_alltalk %d", g_iAlltalkBefore);

	for (new i = 1; i <= gMaxPlayers; i++)
	{
		if (!is_user_alive(i))
			continue;
		set_pev(i, pev_flags, pev(i, pev_flags) & ~FL_FROZEN);
		set_user_godmode(i, pause ? 1 : 0);
		if (pause)
		{
			set_pev(i, pev_velocity, Float:{0.0, 0.0, 0.0});
			rg_remove_all_items(i);
			rg_give_item(i, "weapon_knife");
			rg_reset_maxspeed(i);
		}
		else if (gTimer > 0 && get_user_team(i) == 2)
			set_pev(i, pev_flags, pev(i, pev_flags) | FL_FROZEN);
	}
}

ClearPauseHold()
{
	for (new i = 1; i <= gMaxPlayers; i++)
	{
		if (!is_user_connected(i))
			continue;
		set_user_godmode(i, 0);
		if (is_user_alive(i))
			set_pev(i, pev_flags, pev(i, pev_flags) & ~FL_FROZEN);
	}
}

public RG_RoundEnd_Pre(const WinStatus:status, const ScenarioEventEndRound:event, const Float:tmDelay)
{
	#pragma unused status, event, tmDelay
	if (!g_bPaused)
		return HC_CONTINUE;
	SetHookChainReturn(ATYPE_BOOL, false);
	return HC_SUPERCEDE;
}

public Native_GetDist() { return HD_KNIFE; }

public Native_GetWinScore()
{
	return g_WinCount;
}

public Native_GetRound()
{
	return g_bPhaseLive ? g_iMatchRound : 0;
}

public Native_GetRoundTime()
{
	return g_bPhaseLive ? g_iRoundElapsed : 0;
}

public Native_GetTeam()
{
	new id = get_param(1);
	if (!Match_stats || id < 1 || id > MaxClients)
		return HT_NONE;
	return g_iRoster[id];
}

public Native_SetTeam()
{
	new id = get_param(1), team = get_param(2);
	if (id < 1 || id > MaxClients)
		return 0;
	if (team != HT_NONE && team != HT_A && team != HT_B)
		return 0;
	if (team != HT_NONE && IsUserBanned(id))
		return 0;
	g_iRoster[id] = team;
	return 1;
}

public Native_TeamSide()
{
	new team = get_param(1);
	if (team != HT_A && team != HT_B)
		return 0;
	return g_iSideMap[team];
}

public Native_TeamCount()
{
	new team = get_param(1), n = 0;
	for (new i = 1; i <= gMaxPlayers; i++)
		if (is_user_connected(i) && g_iRoster[i] == team)
			n++;
	return n;
}

public Native_GetScore()
{
	new team = get_param(1);
	if (team != HT_A && team != HT_B)
		return 0;
	if (g_iSideMap[team] == HSIDE_CT)
		return gCountCTScore;
	if (g_iSideMap[team] == HSIDE_T)
		return gCountTScore;
	return 0;
}

public Native_GetTeamName()
{
	new team = get_param(1), len = get_param(3), name[32];
	if (g_iSideMap[team] == HSIDE_T)
		get_pcvar_string(Match_Team2_Name, name, charsmax(name));
	else
		get_pcvar_string(Match_Team1_Name, name, charsmax(name));
	set_string(2, name, len);
	return 1;
}

public Native_GetCaptain() { return 0; }
public Native_SetCaptain() { return 0; }

public Native_Stop()
{
	return CancelMix(0, get_param(1) != 0);
}

public Native_SetScore()
{
	new team = get_param(1), score = get_param(2);
	if (team != HT_A && team != HT_B)
		return 0;
	if (g_iSideMap[team] == HSIDE_CT)
		gCountCTScore = score;
	else if (g_iSideMap[team] == HSIDE_T)
		gCountTScore = score;
	return 1;
}

public Native_RestartRound()
{
	SafeRestart();
	return 1;
}

SafeRestart()
{
	if (g_bRestarting)
		return;
	g_bRestarting = true;
	server_cmd("sv_restart 1");
	remove_task(229);
	set_task(3.0, "ClearRestartFlag", 229);
}

public ClearRestartFlag()
{
	g_bRestarting = false;
}

public Native_SetTeamName()
{
	new team = get_param(1), name[32];
	get_string(2, name, charsmax(name));
	if (g_iSideMap[team] == HSIDE_T)
		set_pcvar_string(Match_Team2_Name, name);
	else
		set_pcvar_string(Match_Team1_Name, name);
	return 1;
}

public Native_GetWatcher()
{
	new id = get_param(1);
	if (id < 1 || id > MaxClients)
		return false;
	return g_bWatcher[id];
}

public Native_SetWatcher()
{
	new id = get_param(1);
	if (id < 1 || id > MaxClients)
		return 0;
	g_bWatcher[id] = bool:get_param(2);
	return 1;
}

public Native_IsBanned()
{
	return IsUserBanned(get_param(1));
}

public Native_SetBanned()
{
	new id = get_param(1);
	new bool:banned = bool:get_param(2);
	new minutes = get_param(3);
	if (id < 1 || id > MaxClients || !is_user_connected(id))
		return 0;
	new auth[40];
	get_user_authid(id, auth, charsmax(auth));
	if (!auth[0])
		get_user_name(id, auth, charsmax(auth));
	new slot = BanFind(auth);
	if (!banned)
	{
		if (slot >= 0)
			g_szBanAuth[slot][0] = EOS;
		return 1;
	}
	if (slot < 0)
		slot = BanFind("");
	if (slot < 0)
		return 0;
	copy(g_szBanAuth[slot], charsmax(g_szBanAuth[]), auth);
	g_iBanExp[slot] = minutes > 0 ? get_systime() + minutes * 60 : 0;
	return 1;
}

public plugin_cfg()
{
	new file[64];

	get_configsdir(file, 63)
	format(file, 63, "%s/hns.cfg", file)

	if(file_exists(file))
		server_cmd("exec %s", file), server_exec()

	get_pcvar_string(gCvarPrefix, prefix, charsmax(prefix));
	g_WinCount = get_pcvar_num(gCvarWinCount);
	gSwitch = get_pcvar_num(gCvarSwitch);
	gSlash = get_pcvar_num(gCvarSlash);
	g_Timer = get_pcvar_num(gCvarTimer);
	if(Match_fun)
	{
		server_cmd("sv_alltalk 1");
		server_cmd("hns_timer 1");
		server_cmd("hns_footsteps 0");
		server_exec();
	}

	set_task(1.0, "tskCheckPlayersAFK",_,_,_,"b");
}

public plugin_precache()
{
	gHudSyncObj = CreateHudSyncObj();

	gHostage = fm_create_entity("hostage_entity");
	engfunc(EngFunc_SetOrigin, gHostage, gHostageOrigin);
	engfunc(EngFunc_SetSize, gHostage, gHostageMin, gHostageMax);
	dllfunc(DLLFunc_Spawn, gHostage);
	precache_sound("weapons/xbow_hit2.wav");

	gBuyzone =  fm_create_entity("func_buyzone");
	engfunc(EngFunc_SetSize, gBuyzone, gBuyzoneMin, gBuyzoneMax)
	dllfunc(DLLFunc_Spawn, gBuyzone)
	Sbeam = precache_model("sprites/laserbeam.spr");
}

public plugin_end()
{
    gCountCTScore = 0;
    gCountTScore = 0;
	if (g_fwdState)
		DestroyForward(g_fwdState);
	if (g_fwdRoundStart)
		DestroyForward(g_fwdRoundStart);
	if (g_fwdRoundEnd)
		DestroyForward(g_fwdRoundEnd);
	if (g_fwdMatchEnd)
		DestroyForward(g_fwdMatchEnd);
}

public client_ct(id)
{
	if(!is_user_connected(id))
	{
		return PLUGIN_HANDLED;
	}

	if(Match_stats_bp && !Match_stats)
	{
		if(!(cs_get_user_team(id) == CS_TEAM_CT))
		{
			if(cs_get_user_team(id) == CS_TEAM_SPECTATOR)
			{
				spawn(id);
			}
			cs_set_user_team(id,CS_TEAM_CT);
			set_pev(id, pev_effects, 0);
			set_pev(id, pev_movetype, MOVETYPE_WALK);
			set_pev(id, pev_deadflag, DEAD_NO);
			set_pev(id, pev_takedamage, DAMAGE_AIM);
			set_pev(id, pev_flags, pev(id, pev_flags) & ~FL_FROZEN);
			ColorChat(id, BLUE,"%s ^1您已转移到^4CT^1阵营.", prefix);
		}
		else
		{
			ColorChat(id, BLUE,"%s ^1你本来就是^4CT^1,还转移个P呀!", prefix);
		}
	}
	else
	{
		ColorChat(id, BLUE,"%s BP模式未开启,不能转移阵营!", prefix);
	}
	return PLUGIN_HANDLED;
}

public client_tt(id)
{
	if(!is_user_connected(id))
	{
		return PLUGIN_HANDLED;
	}

	if(Match_stats_bp && !Match_stats)
	{
		if(!(cs_get_user_team(id) == CS_TEAM_T))
		{
			if(cs_get_user_team(id) == CS_TEAM_SPECTATOR)
			{
				spawn(id);
			}
			cs_set_user_team(id,CS_TEAM_T);
			set_pev(id, pev_effects, 0);
			set_pev(id, pev_movetype, MOVETYPE_WALK);
			set_pev(id, pev_deadflag, DEAD_NO);
			set_pev(id, pev_takedamage, DAMAGE_AIM);
			set_pev(id, pev_flags, pev(id, pev_flags) & ~FL_FROZEN);
			ColorChat(id, RED,"%s ^1您已转移到^3T^1阵营.", prefix);
		}
		else
		{
			ColorChat(id, RED,"%s ^1你本来就是^3T,^1还转移个P呀!", prefix);
		}

	}
	else
	{
		ColorChat(id, BLUE,"%s BP模式未开启,不能转移阵营!", prefix);
	}
	return PLUGIN_HANDLED;
}

public client_spec(id)
{
	if(!is_user_connected(id))
	{
		return PLUGIN_HANDLED;
	}

	if(Match_stats_bp && !Match_stats)
	{
		if (!(cs_get_user_team(id) == CS_TEAM_SPECTATOR))
		{
			user_kill(1);
			client_cmd(id, ";specmode 4");
			cs_set_user_team(id,CS_TEAM_SPECTATOR);
			set_pev(id, pev_solid, SOLID_NOT);
			set_pev(id, pev_movetype, MOVETYPE_FLY);
			set_pev(id, pev_effects, EF_NODRAW);
			set_pev(id, pev_deadflag, DEAD_DEAD);
			ColorChat(id, BLUE,"%s 您已转移到观战阵营.", prefix);
		}
		else
		{
			ColorChat(id, BLUE,"%s 你本来就是观战,还转移个P呀!", prefix);
		}
	}
	else
	{
		ColorChat(id, BLUE,"%s BP模式未开启,不能转移阵营!", prefix);
	}
	return PLUGIN_HANDLED;
}

public MessageScoreAttrib(iMsgID, iDest, iReceiver)
{
	new iPlayer = get_msg_arg_int(1);
	if(is_user_alive(iPlayer) && (get_user_flags(iPlayer) & ADMIN_KICK))
	{
		set_msg_arg_int(2, ARG_BYTE, SCOREATTRIB_VIP);
	}
}

public tskCheckPlayersAFK()
{
	for(new id = 1; id <= gMaxPlayers; id++)
	{
		new msg[520];
		if(!Match_stats && !Match_fun)
		{
			set_hudmessage(255, 255, 255, -1.0,  0.0,  0, 0.0, 1.02, 0.0, 0.0, 0);
			//formatex(msg,charsmax(msg) ,"正常模式");
		}
		else if(Match_stats)
		{
			get_pcvar_string(Match_Team1_Name, team1_name, charsmax(team1_name));
			get_pcvar_string(Match_Team2_Name, team2_name, charsmax(team2_name));
			set_hudmessage(0, 255, 255, -1.0,  0.0,  0, 0.0, 1.02, 0.0, 0.0, 0);
			formatex(msg,charsmax(msg) ,"%s %d:%d %s", team1_name, gCountCTScore, gCountTScore, team2_name);
		}
		else if(Match_fun)
		{
			msg[0] = 0;
		}
		else if(Match_stats_bp)
		{
			set_hudmessage(255, 255, 0, -1.0,  0.0,  0, 0.0, 1.02, 0.0, 0.0, 0);
			formatex(msg,charsmax(msg) ,"拼刀选队");
		}
		if (msg[0])
			show_hudmessage(id, msg);

		if(is_user_connected(id))
		{
			if (is_user_alive(id) && !is_user_bot(id) && !is_user_hltv(id) && g_spawned[id] && gTimer <= 0)
			{
				new newangle[3];
				get_user_origin(id, newangle);

				if(newangle[0] == g_oldangles[id][0] && newangle[1] == g_oldangles[id][1] && newangle[2] == g_oldangles[id][2] )
				{
					g_afktime[id] += 1.0;
					check_afktime(id);
				}
				else
				{
					g_oldangles[id][0] = newangle[0];
					g_oldangles[id][1] = newangle[1];
					g_oldangles[id][2] = newangle[2];
					afk_stats[id] = false;
					g_afktime[id] = 0.0;
				}
			}
			new name[32];
			get_user_name(id, name, charsmax(name));

			// client_print(id, print_chat,"检测afk: %f 倒计时: %d 状态: %s", g_afktime[id], gTimer, afk_stats[id] ? "true" : "false")
			if(afk_stats[id] && is_user_alive(id))
			{
				new CurHp = get_user_health(id);
				set_user_health(id, CurHp-10);
				set_dhudmessage(255, 0, 0, -1.0, 0.50, 0, 0.0, 1.0, 0.0, 0.0);
				show_dhudmessage(id, "正在进行挂机制裁,每秒 -10hp ,请移动你的位置!");
				if(get_user_health(id) < 30)
				{
					ColorChat(0, BLUE,"^4%s ^1在一个位置站立不动超过^3 90 ^1秒,正在遭受系统制裁! 当前血量: ^3%d", name, get_user_health(id))
				}
			}
			else if(!is_user_alive(id))
			{
				afk_stats[id] = false;
				g_afktime[id] = 0.0;
			}
		}
	}
	return PLUGIN_HANDLED;
}

check_afktime(id)
{
	new maxafktime = get_cvar_num("hns_afktime");
	if (maxafktime < MIN_AFK_TIME)
	{
		maxafktime = MIN_AFK_TIME;
		set_cvar_num("hns_afktime", MIN_AFK_TIME);
	}

	if (g_afktime[id] > maxafktime)
	{
		afk_stats[id] = true;
	}

	if( g_afktime[id] >= 60 && !afk_stats[id] )
	{
		//ColorChat(id, BLUE,"你在当前位置已挂机将近^3 2 ^1分钟,马上就会受到系统制裁,请移动你的位置!");
		set_dhudmessage(255, 0, 0, -1.0, 0.45, 0, 0.0, 1.0, 0.0, 0.0);
		show_dhudmessage(id, "你在当前位置已挂机将近 90 秒,马上就会受到系统制裁,请移动你的位置!");
	}
}


public fw_TraceAttack(victim, attacker, Float:damage, Float:direction[3], tr, damage_type)
{
	if(!Match_stats_bp)
	{
	  new clip, bpammo
	  new weapon = get_user_weapon(attacker, clip, bpammo)
		if(cs_get_user_team(attacker) == CS_TEAM_T && cs_get_user_team(victim) == CS_TEAM_CT && weapon == CSW_KNIFE)
		{
			ColorChat(attacker, BLUE,"BP模式未开启, 土匪不能攻击警察!");
			return HAM_SUPERCEDE;
		}
	}
	return HAM_IGNORED;
}

public Checkpoint(id)
{
	if(Match_fun)
	{
		if (gCheckpoint[id])
		{
			gLastCheckpointPos[id][0]=gCheckpointPos[id][0]
			gLastCheckpointPos[id][1]=gCheckpointPos[id][1]
			gLastCheckpointPos[id][2]=gCheckpointPos[id][2]

		}

		pev(id, pev_origin, gCheckpointPos[id])
		gCheckpointPos[id][2] += 5
		gCheckpoint[id]=true
		gChecks[id]++

		return PLUGIN_HANDLED
	}
	return PLUGIN_HANDLED
}

public GoCheckpoint(id)
{
	if(Match_fun)
	{
		if (!gCheckpoint[id])
		{
			ColorChat(id, BLUE,"%s You don't have a checkpoint", prefix)

			return PLUGIN_CONTINUE
		}
		move_to_check(id)
		gGoChecks[id]++

		set_pev(id, pev_flags, pev(id, pev_flags) | FL_DUCKING)
		engfunc(EngFunc_SetSize, id, {-16, -16, -18}, {16, 16, 18})

		return PLUGIN_HANDLED
	}
	return PLUGIN_HANDLED
}

public Train_Menu(id)
{
	if (!is_user_connected(id))
		return PLUGIN_HANDLED;
	if (Match_stats)
	{
		ColorChat(id, BLUE, "%s 比赛中不能打开训练菜单.", prefix);
		return PLUGIN_HANDLED;
	}

	new menu = menu_create("训练菜单", "Train_MenuHandler");
	new ghost[48];
	formatex(ghost, charsmax(ghost), "穿墙: \w[%s\w]", IsNoclip(id) ? "\y开" : "\r关");

	menu_additem(menu, "存点", "1");
	menu_additem(menu, "读点", "2");
	menu_additem(menu, ghost, "3");
	menu_additem(menu, "复活", "4");
	menu_additem(menu, "闪光弹", "5");
	menu_additem(menu, "烟雾弹", "6");
	menu_display(id, menu, 0);
	return PLUGIN_HANDLED;
}

public Train_MenuHandler(id, menu, item)
{
	menu_destroy(menu);
	if (item == MENU_EXIT || !is_user_connected(id) || Match_stats)
		return PLUGIN_HANDLED;

	switch (item)
	{
		case 0: Train_Save(id);
		case 1: Train_Load(id);
		case 2: Train_Ghost(id);
		case 3: Train_Respawn(id);
		case 4: Train_Nade(id, 1);
		case 5: Train_Nade(id, 0);
	}
	Train_Menu(id);
	return PLUGIN_HANDLED;
}

Train_Save(id)
{
	if (!is_user_alive(id))
	{
		ColorChat(id, BLUE, "%s 活着才能存点.", prefix);
		return;
	}
	pev(id, pev_origin, gCheckpointPos[id]);
	gCheckpointPos[id][2] += 5;
	gCheckpoint[id] = true;
	ColorChat(id, BLUE, "%s 已存点.", prefix);
}

Train_Load(id)
{
	if (!is_user_alive(id))
	{
		ColorChat(id, BLUE, "%s 活着才能读点.", prefix);
		return;
	}
	if (!gCheckpoint[id])
	{
		ColorChat(id, BLUE, "%s 还没有存点.", prefix);
		return;
	}
	move_to_check(id);
	set_pev(id, pev_flags, pev(id, pev_flags) | FL_DUCKING);
	engfunc(EngFunc_SetSize, id, {-16, -16, -18}, {16, 16, 18});
	ColorChat(id, BLUE, "%s 已读点.", prefix);
}

bool:IsNoclip(id)
{
	return pev(id, pev_movetype) == MOVETYPE_NOCLIP;
}

SetNoclip(id, bool:on)
{
	set_pev(id, pev_movetype, on ? MOVETYPE_NOCLIP : MOVETYPE_WALK);
	set_user_noclip(id, on);
}

Train_Ghost(id)
{
	if (!is_user_alive(id))
		return;
	new bool:on = !IsNoclip(id);
	SetNoclip(id, on);
	if (!on)
		set_pev(id, pev_flags, pev(id, pev_flags) | FL_DUCKING);
	ColorChat(id, GREEN, "^4[Mix]^1 穿墙: %s", on ? "开" : "关");
}

Train_Respawn(id)
{
	spawn(id);
}

Train_Nade(id, flash)
{
	if (!is_user_alive(id))
		return;
	if (flash)
	{
		fm_give_item(id, "weapon_flashbang");
		cs_set_user_bpammo(id, CSW_FLASHBANG, 1);
	}
	else
		fm_give_item(id, "weapon_smokegrenade");
}

stock move_to_check(id)
{
	new vVelocity[3]
	set_pev( id, pev_velocity, vVelocity )

	engfunc(EngFunc_SetOrigin, id, gCheckpointPos[id])

	return PLUGIN_CONTINUE
}

public Ham_HookTouch(ent, id)
{
	if(is_user_alive(id))
	{
		pev(id, pev_origin, g_iHookWallOrigin[id]);
		if(is_user_alive(ent))
		{
			pev(ent, pev_origin, hookorigin[id]);
		}
	}
}

public fwdPlayerSpawn(id)
{
	if(is_user_connected(id))
	{
		if(gFirstspawn[id])
		{
			if(Match_stats)
			{
				if (is_user_alive(id))
				{
					ColorChat(id, BLUE,"比赛正在进行中, 系统已为你移动至观察者!")
					cs_set_user_team(id,CS_TEAM_SPECTATOR);
					set_pev(id, pev_solid, SOLID_NOT);
					set_pev(id, pev_movetype, MOVETYPE_FLY);
					set_pev(id, pev_effects, EF_NODRAW);
					set_pev(id, pev_deadflag, DEAD_DEAD);
					client_cmd(id, ";specmode 4");
				}
			}
		}
		gFirstspawn[id] = false;

		if(Match_fun && is_user_alive(id))
		{
			set_user_godmode(id, 1)
		}
	}
}

public noclip(id)
{
	if (!is_user_alive(id) || Match_stats)
		return PLUGIN_HANDLED;

	new bool:on = !IsNoclip(id);
	SetNoclip(id, on);
	if (!on)
		set_pev(id, pev_flags, pev(id, pev_flags) | FL_DUCKING);
	ColorChat(id, GREEN, "^4[Mix]^1 穿墙: %s", on ? "开" : "关");
	return PLUGIN_HANDLED;
}

public RG_FallDamage(id)
{
	if (Match_stats || !is_user_connected(id))
		return HC_CONTINUE;
	new dmg = floatround(Float:GetHookChainReturn(ATYPE_FLOAT));
	if (dmg > 0)
		ColorChat(id, GREEN, "^4[Mix]^1 当前掉落血量：%d", dmg);
	return HC_CONTINUE;
}

public hook_on(id)
{
	if(!is_user_alive(id))
		return PLUGIN_HANDLED;

	if (IsNoclip(id))
		SetNoclip(id, false);

	if(Match_fun)
		antihook(id);

	return PLUGIN_HANDLED;
}

public antihook(id)
{
	get_user_origin(id,hookorigin[id],3)

	if (get_pcvar_num(gCvarHookSound) == 1)
	{
		emit_sound(id,CHAN_STATIC,"weapons/xbow_hit2.wav",1.0,ATTN_NORM,0,PITCH_NORM);
	}

	set_task(0.1,"hook_task",id,"",0,"ab");
	hook_task(id);

	return PLUGIN_CONTINUE;
}

public hook_off(id)
{
	remove_hook(id);
	return PLUGIN_HANDLED;
}


public hook_task(id)
{
	if(!is_user_alive(id))
	{
		remove_hook(id);
		return;
	}

	new Float:hookPos[3];
	hookPos[0] = float(hookorigin[id][0]);
	hookPos[1] = float(hookorigin[id][1]);
	hookPos[2] = float(hookorigin[id][2]);
	message_begin(MSG_PVS_R, SVC_TEMPENTITY, hookPos);
	{
		write_byte(TE_KILLBEAM);
		write_short(id);
	}
	message_end();

	message_begin(MSG_PVS_R, SVC_TEMPENTITY, hookPos);
	{
		write_byte(TE_BEAMENTPOINT);
		write_short(id);
		write_coord(hookorigin[id][0]);         // origin
		write_coord(hookorigin[id][1]);         // origin
		write_coord(hookorigin[id][2]);         // origin
		write_short(Sbeam);             // sprite index
		write_byte(1);                      // start frame
		write_byte(1);                      // framerate
		write_byte(2);                      // life
		write_byte(18);                     // width
		write_byte(0);                      // noise
		write_byte(random_num(1,255))       // r
		write_byte(random_num(1,255))       // g
		write_byte(random_num(1,255))       // b
		write_byte(200);                    // brightness
		write_byte(0);                      // speed
	}
	message_end();

	static origin[3], Float:velocity[3], distance, i;
	get_user_origin(id, origin);
	distance = get_distance(hookorigin[id], origin);

	set_pev(id , pev_gaitsequence , 6);


	if(distance > 50)
	{
		if(vector_length(Float:g_iHookWallOrigin[id]))
		{
			arrayset(g_iHookWallOrigin[id], 0, sizeof(g_iHookWallOrigin[]));
		}
		for(i = 0; i < 3; i++)
		{
			velocity[i] = (hookorigin[id][i] - origin[i]) * (1.5 * (float(get_pcvar_num(gCvarHookSpeed))) / distance);
		}
	}
	else if(distance > 10)
	{
		if(vector_length(Float:g_iHookWallOrigin[id]))
		{
			arrayset(g_iHookWallOrigin[id], 0, sizeof(g_iHookWallOrigin[]));
		}
		for(i = 0; i < 3; i++)
		{
			velocity[i] = (hookorigin[id][i] - origin[i]) * (float(get_pcvar_num(gCvarHookSpeed)/2) / (distance + 20));
		}
	}
	else
	{
		if(vector_length(Float:g_iHookWallOrigin[id]))
		{
			set_pev(id, pev_origin, g_iHookWallOrigin[id]);
			velocity = Float:{0.0, 0.0, 0.0};
		}
	}
	set_pev(id , pev_velocity, velocity);
}

public remove_hook(id)
{
	if(task_exists(id))
		remove_task(id);
	remove_beam(id);
}

public remove_beam(id)
{
	message_begin(MSG_BROADCAST,SVC_TEMPENTITY);
	write_byte(99); // TE_KILLBEAM
	write_short(id);
	message_end();
}

public StartMatch(id)
{
	if(Match_stats)
	{
		ColorChat(id, BLUE,"%s ^3比赛已开始, 如果你想重新开始比赛请结束本场比赛!", prefix);
		return PLUGIN_HANDLED;
	}
	else
	{
		iCountdown = 5;
	}

	Match_stats = true;
	Match_fun = false;
	set_cvar_num("hns_timer", g_Timer);
	Match_stats_bp = false;
	g_bMixClosed = false;
	g_bPhaseLive = false;
	g_iMatchRound = 0;
	g_iRoundElapsed = 0;
	AutoAssignIdle();
	AssignRosters();
	FireState(HS_IDLE, HS_WAIT);

	if(Match_fun)
	{
		ColorChat(id, BLUE,"%s ^3请关闭热身模式后,再开启比赛!!", prefix);
		return PLUGIN_HANDLED;
	}
	set_task(1.0, "hud_start", 228, _, _, "a", 5);
	set_task(6.9, "func_live", 228, _, _, "a", 1);
	set_task(9.0, "hud_live", 228,_,_,"a",1);
	for( new i = 1; i < gMaxPlayers; i++ )
	{
		set_task(0.5, "MsgBar",i);
	}

	if(get_user_godmode(id))
	{
		set_user_godmode(id, 0);
	}

	new name[32];
	get_user_name(id, name, charsmax(name));
	ColorChat(0, BLUE, "%s ^3%s ^4启动了比赛, 全队语音已关闭, 进度条结束后正式开始!", prefix, name);
	return PLUGIN_HANDLED;
}

public MsgBar(id)
{
	message_begin( MSG_ONE , g_msgBarTime , {0,0,0} , id);
	write_short(6);
	message_end();
}

public pov_record()
{
	new jogador[32], numjogadores, i;

	get_players(jogador, numjogadores, "h");

	new time_date[32];
	new map_name[32];

	get_mapname ( map_name, 31 );

	get_time("%d-%m-%Y_%H-%M",time_date,31);

	for(i = 0; i < numjogadores; i++)
	{
		if(is_user_connected(jogador[i]))
		{
			if(cs_get_user_team(jogador[i]) != CS_TEAM_SPECTATOR)
			{
				new demo[256];

				formatex(demo, sizeof(demo), "HNS_Match_%s_%s", time_date, map_name);

				client_cmd(jogador[i], "stop");

				while(replace(demo,255,"/","_")) {}
				while(replace(demo,255,"\","_")) {}
				while(replace(demo,255,":","_")) {}
				while(replace(demo,255,"*","_")) {}
				while(replace(demo,255,"?","_")) {}
				while(replace(demo,255,">","_")) {}
				while(replace(demo,255,"<","_")) {}
				while(replace(demo,255,"|","_")) {}

				client_cmd(jogador[i], "record ^"%s.dem.dem^"", demo);
			}
		}
	}
}

public hud_finish_ct()
{
	get_pcvar_string(Match_Team1_Name, team1_name, charsmax(team1_name));
	set_hudmessage(0, 128, 0, -1.0, 0.40, 2, 0.1, 10.0, 0.01, 0.01, -1)
	show_hudmessage(0, "比赛结束! ^n^n恭喜最终胜利队伍: %s", team1_name);
}

public hud_finish_t()
{
	get_pcvar_string(Match_Team2_Name, team2_name, charsmax(team2_name));
	set_hudmessage(0, 128, 0, -1.0, 0.40, 2, 0.1, 10.0, 0.01, 0.01, -1)
	show_hudmessage(0, "比赛结束! ^n^n恭喜最终胜利队伍: %s", team2_name);
}

public hud_start()
{
	if(iCountdown > 0)
	{
		set_dhudmessage(255, 20, 0, -1.0, 0.3,  1, 0.1, 1.0, 0.0005, 1.0);
		show_dhudmessage(0, "比赛将在 %d 秒后开始!^nCT血量: %d | T血量: %d^nCT护甲: %d | T护甲: %d^nDemo录制: %s",iCountdown, Match_HP_CT, Match_HP_T, Match_armor_CT, Match_armor_T, Match_record ? "开启" : "关闭");
		iCountdown--;
	}
}

public hud_live()
{
	set_dhudmessage(20, 255, 0, -1.0, 0.40, 2, 0.0, 10.0, 0.15, 1.5);
	show_dhudmessage(0, "比赛开始^nGL & HF 祝你好运!");
}

public func_live()
{
	if(Match_record)
	{
		pov_record();
	}

	gCountCTScore = 0;
	gCountTScore = 0;
	server_cmd("mp_autoteambalance 0"); //队伍平衡
	SafeRestart();
	server_cmd( "sv_alltalk 0" );
	server_cmd( "mp_freezetime 0" );
	server_cmd( "mp_timelimit 999" );
	server_cmd( "hns_win_count %d", g_WinCount);
	g_bPhaseLive = true;
	g_bPaused = false;
	g_iMatchRound = 0;
	g_iRoundElapsed = 0;
	FireState(HS_WAIT, HS_LIVE);
	server_cmd("mp_roundtime %.2f", get_cvar_float("hnsm_roundtime"));
	server_cmd( "hns_footsteps 1");
	return PLUGIN_CONTINUE;
}

public Match_Menu(id)
{
	if (!(get_user_flags(id) & ADMIN_LEVEL_A))
	{
		ColorChat(id, BLUE,"%s 你没有权限执行此菜单.", prefix);
		return PLUGIN_HANDLED;
	}
	new title[128];
	formatex(title, charsmax(title),"HNS Match \rv%s by %s", VERSION, AUTHOR);
	new menu = menu_create(title, "Match_MenuHandler");
	new msgbp[32], msgfun[32];

	formatex(msgfun, charsmax(msgfun),"热身模式: \w[%s\w]", Match_fun ? "\yON":"\rOFF");
	formatex(msgbp, charsmax(msgbp),"BP   模式: \w[%s\w]^n", Match_stats_bp ? "\yON":"\rOFF");

	menu_additem(menu, "开始比赛", "1");
	menu_additem(menu, "停止比赛", "2");
	menu_additem(menu, g_bPaused ? "继续比赛^n" : "暂停比赛^n", "3");
	menu_additem(menu, "比赛设定", "4");
	menu_additem(menu, "更换地图^n", "4");
	menu_additem(menu, msgfun, "5");
	menu_additem(menu, msgbp, "6");
	menu_additem(menu, "AmxModMenu", "7");

	menu_display(id, menu, 0);
	return PLUGIN_HANDLED;
}

public Match_MenuHandler(id, menu, item)
{
	switch(item)
	{
		case 0:
		{
			if(!Match_stats)
			{
				StartMatch(id);
			}
		}
		case 1:
		{
			CancelMix(id);
			Match_Menu(id);
		}
		case 2:
		{
			if (!Match_stats || !g_bPhaseLive)
				ColorChat(id, BLUE, "%s 比赛还没正式开始.", prefix);
			else
				SetMatchPause(!g_bPaused);
			Match_Menu(id);
		}
		case 3:
		{
			Match_Cvars_Menu(id);
		}
		case 4:
		{
			client_cmd(id, "amx_mapmenu");
		}
		case 5:
		{
			Match_fun = !Match_fun;
			if(Match_fun)
			{
				ColorChat(0, BLUE, "%s ^3热身模式已开启, 存点读点 无敌 光波等功能已启用.", prefix)
				SafeRestart();
				server_cmd("sv_alltalk 1");
				server_cmd("hns_timer 1");
				server_cmd("hns_footsteps 0");
			}
			else
			{
				ColorChat(0, BLUE, "%s ^3热身模式已关闭.", prefix)
				SafeRestart();
				server_cmd("sv_alltalk 1");
				set_cvar_num("hns_timer",g_Timer);
				server_cmd("hns_footsteps 1");
			}
			Match_Menu(id);
		}
		case 6:
		{
			Match_stats_bp = !Match_stats_bp;
			if(Match_stats_bp)
			{
				SafeRestart();
				server_cmd("sv_alltalk 1");
				server_cmd("mp_autoteambalance 0"); //队伍平衡
				new players[32], inum
				get_players(players, inum, "ch")

				for (new i = 0; i < inum; i++)
				{
					cs_set_user_team(players[i],CS_TEAM_SPECTATOR);
					set_pev(players[i], pev_solid, SOLID_NOT);
					set_pev(players[i], pev_movetype, MOVETYPE_FLY);
					set_pev(players[i], pev_effects, EF_NODRAW);
					set_pev(players[i], pev_deadflag, DEAD_DEAD);
					client_cmd(players[i], ";specmode 4");
				}

				ColorChat(0, BLUE, "%s ^3BP模式已开启, 双方阵营可以互相砍到对方,该模式下输入^4/ct /tt /spec^3可切换阵营!", prefix);
			}
			else
			{
				server_cmd("mp_autoteambalance 1"); //队伍平衡
				server_cmd("sv_alltalk 1");
				ColorChat(0, BLUE, "%s ^3BP模式已关闭!", prefix);
			}
			Match_Menu(id);
		}
		case 7:
		{
			client_cmd(id, "amxmodmenu");
		}
	}
	return PLUGIN_HANDLED;
}

public Match_Cvars_Menu(id)
{
	new menu = menu_create("比赛设定", "Match_CvarsHandler");
	new msghpct[64], msgapct[64],msghpt[64], msgapt[64], msgrec[64], msgTimer[32], msgWinCount[32];

	formatex(msghpct, charsmax(msghpct), "CT HP: \y%d", Match_HP_CT);
	formatex(msgapct, charsmax(msgapct), "CT AP: \y%d^n", Match_armor_CT);

	formatex(msghpt, charsmax(msghpt), "T HP: \y%d", Match_HP_T);
	formatex(msgapt, charsmax(msgapt), "T AP: \y%d^n", Match_armor_T);

	formatex(msgrec, charsmax(msgrec), "比赛录制Demo: \w[%s\w]^n", Match_record ? "\yON":"\rOFF")

	formatex(msgTimer, charsmax(msgTimer), "冻结时间: \y%d \d(全局)", g_Timer);
	formatex(msgWinCount, charsmax(msgWinCount), "胜利回合: \y%d", g_WinCount);

	menu_additem(menu, msghpct, "1");
	menu_additem(menu, msgapct, "2");
	menu_additem(menu, msghpt, "3");
	menu_additem(menu, msgapt, "4");
	menu_additem(menu, msgrec, "5");
	menu_additem(menu, msgTimer, "6");
	menu_additem(menu, msgWinCount, "7");

	menu_display(id, menu , 0);
	return PLUGIN_HANDLED;
}

public Match_CvarsHandler(id, menu, item)
{
	switch(item)
	{
		case 0:
		{
			if(!Match_stats)
			{
				Match_HP_CT += 10;

				if(Match_HP_CT > 200)
				{
					Match_HP_CT = 100;
				}
			}
			else
			{
				ColorChat(id, BLUE,"比赛已经开始了,你改个蛋蛋设置!");
			}
			Match_Cvars_Menu(id)
		}

		case 1:
		{
			if(!Match_stats)
			{
				Match_armor_CT += 10;

				if(Match_armor_CT > 200)
				{
					Match_HP_CT = 100;
				}
			}
			else
			{
				ColorChat(id, BLUE,"比赛已经开始了,你改个蛋蛋设置!");
			}
			Match_Cvars_Menu(id);
		}
		case 2:
		{
			if(!Match_stats)
			{
				Match_HP_T += 10;

				if(Match_HP_T > 200)
				{
					Match_HP_T = 100;
				}
			}
			else
			{
				ColorChat(id, BLUE,"比赛已经开始了,你改个蛋蛋设置!");
			}
			Match_Cvars_Menu(id);
		}

		case 3:
		{
			if(!Match_stats)
			{
				Match_armor_T += 10;

				if(Match_armor_T >200)
				{
					Match_armor_T = 100;
				}
			}
			else
			{
				ColorChat(id, BLUE,"比赛已经开始了,你改个蛋蛋设置!");
			}
			Match_Cvars_Menu(id);
		}

		case 4:
		{
			if(!Match_stats)
			{
				Match_record = !Match_record;
			}
			else
			{
				ColorChat(id, BLUE,"比赛已经开始了,你改个蛋蛋设置!");
			}
			Match_Cvars_Menu(id);
		}

		case 5:
		{
			if(g_Timer == 1)
			{
				g_Timer += 4;
			}
			else
			{
				g_Timer += 5;
			}

			if(g_Timer > 30)
			{
				g_Timer = 1;
			}
			set_cvar_num("hns_timer",g_Timer);
			Match_Cvars_Menu(id);
		}

		case 6:
		{
			if(!Match_stats)
			{
				if(g_WinCount < 21)
				{
					g_WinCount++;
				}
				else
				{
					g_WinCount = get_cvar_num("hns_win_count")
				}
			}
			else
			{
				ColorChat(id, BLUE,"比赛已经开始了,你改个蛋蛋设置!");
			}
			Match_Cvars_Menu(id);
		}
	}
	return PLUGIN_HANDLED;
}

public Match_stats_hud()
{
	for(new i=1;i<=gMaxPlayers;i++)
	{
		new msg[520];
		if(!Match_stats && !Match_fun)
		{
			set_dhudmessage(255, 255, 255, -1.0,  0.0,  0, 0.0, 1.02, 0.0, 0.0);
			formatex(msg,charsmax(msg) ,"正常模式");
		}
		else if(Match_stats)
		{
			get_pcvar_string(Match_Team1_Name, team1_name, charsmax(team1_name));
			get_pcvar_string(Match_Team2_Name, team2_name, charsmax(team2_name));
			set_dhudmessage(0, 255, 255, -1.0,  0.0,  0, 0.0, 1.02, 0.0, 0.0);
			formatex(msg,charsmax(msg) ,"%s %d:%d %s", team1_name, gCountCTScore, gCountTScore, team2_name);
		}
		else if(Match_fun)
		{
			msg[0] = 0;
		}
		if (msg[0])
			show_dhudmessage(i, msg);
	}
}

public Restart_Game(id)
{
	if( get_user_flags( id ) & ADMIN_BAN )
	{
		new name[32];
		get_user_name(id, name, charsmax(name));
		ColorChat(0, BLUE,"^3%s ^1刷新了一回合!", name)
		SafeRestart();
	}
	else
	{
		ColorChat(id, BLUE,"无权执行");
	}
}


public SetSky()
{
	set_cvar_num("sv_skycolor_r", 0)
	set_cvar_num("sv_skycolor_g", 0)
	set_cvar_num("sv_skycolor_b", 0)

	new SkyName[32]
	get_pcvar_string(gCvarSkyName, SkyName, 31)

	if(strlen(SkyName) > 0)
		server_cmd("sv_skyname %s", SkyName)
}

public SetLights()
{
	new Lights[32]
	get_pcvar_string(gCvarLights, Lights, 31)

	if(strlen(Lights) > 0)
		engfunc(EngFunc_LightStyle, 0, Lights)

	set_task(10.0, "SetLights")
}

public eventStartRound()
{
	if(gRound == 0 || !PlayersInBothTeams())
		return PLUGIN_CONTINUE;

	gTimer = get_pcvar_num(gCvarTimer)
	set_pev(gFakeEnt, pev_nextthink, get_gametime() + 0.09);

	if(gSlash <= 0)
		gAllowSlash = true;

	if(Match_stats)
	{
		get_pcvar_string(Match_Team1_Name, team1_name, charsmax(team1_name));
		get_pcvar_string(Match_Team2_Name, team2_name, charsmax(team2_name));
		ColorChat(0, BLUE, "%s %d:%d %s", team1_name, gCountCTScore, gCountTScore, team2_name, team1_name )
	}
	if (g_bPhaseLive)
	{
		g_iMatchRound++;
		g_iRoundElapsed = 0;
		new ret;
		ExecuteForward(g_fwdRoundStart, ret, g_iMatchRound, RosterOnSide(HSIDE_T));
	}
	return PLUGIN_CONTINUE;
}


public eventEndRound()
{
	if(gRound == 0 || g_bRestarting)
		return PLUGIN_CONTINUE;

	new WinMsg[192], HudR, HudG, HudB, Float:HudX, Float:HudY;

	switch(GetWinningTeam())
	{
		case 1:
		{
			AnnounceRound(1);
			get_pcvar_string(gCvarMsgHiders, WinMsg, 191)
			GetHudColor(HudR, HudG, HudB)
			GetHudPosition(HudX, HudY)

			set_hudmessage(HudR, HudG, HudB, HudX, HudY, 0, 0.0, 5.0, 0.0, 0.0, HUDCHANNEL);
			ShowSyncHudMsg(0, gHudSyncObj, "%s", WinMsg)

			gSlash--;
			gSwitch--;
			client_cmd(0, "spk radio/terwin.wav")

			if(Match_stats)
			{
				gCountTScore++;
				if(gCountTScore >= get_pcvar_num(gCvarWinCount))
				{
					get_pcvar_string(Match_Team1_Name, team1_name, charsmax(team1_name));
					get_pcvar_string(Match_Team2_Name, team2_name, charsmax(team2_name));
					CloseMix();
					server_cmd("sv_alltalk 1");
					SafeRestart();
					set_task(2.0, "hud_finish_t");
					set_dhudmessage(0, 128, 0, -1.0, 0.40, 1, 0.0, 10.0, 0.15, 1.5);
					show_dhudmessage(0, "比赛结束! ^n^n恭喜胜利队伍: %s", team2_name);
					ColorChat(0, BLUE,"%s ^1当前比分: ^3%s %d^1:^3%d %s ^1恭喜 ^3%s ^1获得本轮比赛胜利.比赛已结束!", prefix, team1_name, gCountCTScore, gCountTScore, team2_name, team2_name);
					return PLUGIN_HANDLED;
				}
			}
		}

		case 2:
		{
			AnnounceRound(2);
			get_pcvar_string(gCvarMsgSeekers, WinMsg, 191)
			GetHudColor(HudR, HudG, HudB)
			GetHudPosition(HudX, HudY)

			set_hudmessage(HudR, HudG, HudB, HudX, HudY, 0, 0.0, 5.0, 0.0, 0.0, HUDCHANNEL);
			ShowSyncHudMsg(0, gHudSyncObj, "%s", WinMsg)

			SwapTeams();
			gAllowSlash = false;
			gSwitch = get_pcvar_num(gCvarSwitch)
			gSlash = get_pcvar_num(gCvarSlash)
			client_cmd(0, "spk radio/ctwin.wav")

			if(Match_stats)
			{
				gCountCTScore++;

				new CurScore_CT, CurScore_T;

				CurScore_CT = gCountCTScore;
				CurScore_T = gCountTScore;

				gCountTScore = CurScore_CT;
				gCountCTScore = CurScore_T;

				get_pcvar_string(Match_Team1_Name, team1_name, charsmax(team1_name));
				get_pcvar_string(Match_Team2_Name, team2_name, charsmax(team2_name));

				new winCount = get_pcvar_num(gCvarWinCount);
				if(gCountCTScore >= winCount)
				{
					CloseMix();
					server_cmd("sv_alltalk 1");
					SafeRestart();
					set_task(2.0, "hud_finish_ct");
					ColorChat(0, BLUE,"%s ^1当前比分: ^3%s %d^1:^3%d %s ^1恭喜 ^3%s ^1获得本轮比赛胜利.比赛已结束!", prefix, team1_name, gCountCTScore, gCountTScore, team2_name, team1_name);
					return PLUGIN_HANDLED;
				}
				else if(gCountTScore >= winCount)
				{
					CloseMix();
					server_cmd("sv_alltalk 1");
					SafeRestart();
					set_task(2.0, "hud_finish_t");
					ColorChat(0, BLUE,"%s ^1当前比分: ^3%s %d^1:^3%d %s ^1恭喜 ^3%s ^1获得本轮比赛胜利.比赛已结束!", prefix, team1_name, gCountCTScore, gCountTScore, team2_name, team2_name);
					return PLUGIN_HANDLED;
				}
			}
		}

		case 3:
		{
			AnnounceRound(3);
			get_pcvar_string(gCvarMsgSwitch, WinMsg, 191)
			GetHudColor(HudR, HudG, HudB)
			GetHudPosition(HudX, HudY)

			set_hudmessage(HudR, HudG, HudB, HudX, HudY, 0, 0.0, 5.0, 0.0, 0.0, HUDCHANNEL);
			ShowSyncHudMsg(0, gHudSyncObj, "%d %s", get_pcvar_num(gCvarSwitch), WinMsg)

			SwapTeams();
			gAllowSlash = false;
			gSwitch = get_pcvar_num(gCvarSwitch)
			gSlash = get_pcvar_num(gCvarSlash)

			if(Match_stats)
			{
				gCountTScore++;

				new CurScore_CT, CurScore_T;

				CurScore_CT = gCountCTScore;
				CurScore_T = gCountTScore;

				gCountTScore = CurScore_CT;
				gCountCTScore = CurScore_T;
			}
			client_cmd(0, "spk radio/terwin.wav")
		}
	}

	return PLUGIN_CONTINUE;
}

public eventNewRound()
{
	if(get_pcvar_num(gCvarRemoveObjects) && gRound == 0)
		RemoveEntities();

	gRound++
	return PLUGIN_CONTINUE;
}

public eventRestartAttempt()
{
	new players[32], num;
	get_players(players, num, "a");

	for (new i; i < num; ++i)
		gRestartAttempt[players[i]] = true;
}

public eventResetHud(id)
{
	if(gRestartAttempt[id])
	{
		gRestartAttempt[id] = false;
		return;
	}

	eventPlayerSpawn(id);

	g_spawned[id] = false;

	new sid[1];
	sid[0] = id;
	set_task(0.75, "delayedSpawn",_, sid, 1);
	return;
}


public delayedSpawn(sid[])
{
	get_user_origin(sid[0], g_oldangles[sid[0]]);
	g_spawned[sid[0]] = true;
	return PLUGIN_HANDLED;
}

public eventPlayerSpawn(id)
	set_task(0.1, "GiveItems", id);

public eventDeathMsg()
{
	new id = read_data(2)

	if(gTimer > 0 && get_user_team(id) == 2)
		set_pev(id, pev_flags, pev(id, pev_flags) & ~FL_FROZEN);
	client_cmd(id, ";specmode 4");
}

public GiveItems(id)
{
	if(!is_user_connected(id))
		return;

	if(Match_stats)
	{
		if(cs_get_user_team(id) == CS_TEAM_CT)
		{
			set_user_health(id, Match_HP_CT)
			set_user_armor(id, Match_armor_CT)
		}
		else if(cs_get_user_team(id) == CS_TEAM_T)
		{
			set_user_health(id, Match_HP_T)
			set_user_armor(id, Match_armor_T)
		}
	}
	/*else
	{
		set_user_health(id, 100)
		set_user_armor(id, 100)
	}*/

	cs_reset_user_model(id)
	fm_strip_user_weapons(id)

	switch(get_user_team(id))
	{
		case 1:
		{
			if(get_pcvar_num(gCvarHidersKnife))
				fm_give_item(id, "weapon_knife")

			if(get_pcvar_num(gCvarHidersFlashbangs))
			{
				fm_give_item(id, "weapon_flashbang")
				cs_set_user_bpammo(id, CSW_FLASHBANG, get_pcvar_num(gCvarHidersFlashbangs))
			}

			if(get_pcvar_num(gCvarHidersSmokegrenade))
				fm_give_item(id, "weapon_smokegrenade")

			if(get_pcvar_num(gCvarHidersHegrenade))
				fm_give_item(id, "weapon_hegrenade")

			if(get_pcvar_num(gCvarHidersArmor))
				cs_set_user_armor(id, get_pcvar_num(gCvarHidersArmor), CS_ARMOR_KEVLAR)
		}

		case 2:
		{
			fm_give_item(id, "weapon_knife")

			if(get_pcvar_num(gCvarSeekersFlashbangs))
			{
				fm_give_item(id, "weapon_flashbang")
				cs_set_user_bpammo(id, CSW_FLASHBANG, get_pcvar_num(gCvarSeekersFlashbangs))
			}

			if(get_pcvar_num(gCvarSeekersSmokegrenade))
				fm_give_item(id, "weapon_smokegrenade")

			if(get_pcvar_num(gCvarSeekersHegrenade))
				fm_give_item(id, "weapon_hegrenade")

			if(get_pcvar_num(gCvarSeekersArmor))
				cs_set_user_armor(id, get_pcvar_num(gCvarSeekersArmor), CS_ARMOR_KEVLAR)
		}
	}
}

public msgSendAudio(msg_id, msg_dest, msg_entity)
{
	static message[10];
	get_msg_arg_string( 2, message, sizeof message - 1 );

	switch(message[7])
	{
		case 'c', 't', 'r': return PLUGIN_HANDLED;
	}

	return PLUGIN_CONTINUE;
}

public msgTextMsg(msg_id, msg_dest, msg_entity)
{
	static message[3];
	get_msg_arg_string( 2, message, sizeof message - 1 );

	switch(message[1])
	{
		case 'C', 'T', 'R': return PLUGIN_HANDLED;
	}

	static buffer[32];
	get_msg_arg_string(2, buffer, sizeof buffer - 1);

	if(equali(buffer, gHostagesRescued))
		return 1;

	return PLUGIN_CONTINUE;
}

public msgHudTextArgs()
{
	static arg[24];
	get_msg_arg_string(1, arg, 23);

	if (equal(arg, gHaveBomb))
		return PLUGIN_HANDLED;

	return PLUGIN_CONTINUE;
}

public msgStatusIcon()
{
	if (get_msg_arg_int(1) == 0)
		return PLUGIN_CONTINUE;

	static arg[4];
	new icon[8];
	get_msg_arg_string(2, icon, 7)
	get_msg_arg_string(2, arg, 3);

	if (equal(arg, gIconC4) || equal(icon, "buyzone"))
		return PLUGIN_HANDLED;

	return PLUGIN_CONTINUE;
}


public msgScreenFade(msgid, dest, id)
{
	if(is_user_alive(id) && get_pcvar_num(gCvarNoFlash) == get_user_team(id))
	{
		static data[4];
		data[0] = get_msg_arg_int(4);
		data[1] = get_msg_arg_int(5)
		data[2] = get_msg_arg_int(6);
		data[3] = get_msg_arg_int(7)

		if(data[0] == 255 && data[1] == 255 && data[2] == 255 && data[3] > 199)
			return PLUGIN_HANDLED;
	}

	return PLUGIN_CONTINUE
}

public fwdPlayerPreThink(id)
{
	if(!is_user_alive(id))
		return FMRES_IGNORED;

	if(get_pcvar_num(gCvarFootsteps) == get_user_team(id))
		set_pev(id, pev_flTimeStepSound, 999);

	return FMRES_IGNORED;
}

public fwdPlayerPostThink(id)
{
	if(is_user_alive(id))
		CS_SET_USER_MAPZONES(id, CS_GET_USER_MAPZONES(id) & ~BIT_BUYZONE)
}


public fwdCmdStart(id, handle)
{
	if(!is_user_alive(id))
		return FMRES_IGNORED;

	static temp, weapon;
	weapon = get_user_weapon(id, temp, temp);

	if(weapon == CSW_KNIFE && get_user_team(id) == 1)
	{
		if(Match_stats_bp)
		{
			static button
			button = get_uc(handle, UC_Buttons);

			if(button & IN_ATTACK && !gAllowSlash)
				button = (button & ~IN_ATTACK) | IN_ATTACK2;

			set_uc(handle, UC_Buttons, button);

			return FMRES_SUPERCEDE;
		}
	}

	else if(weapon == CSW_KNIFE && get_user_team(id) == 2)
	{
		static button
		button = get_uc(handle, UC_Buttons);

		if(button & IN_ATTACK && !gAllowSlash)
			button = (button & ~IN_ATTACK) | IN_ATTACK2;

		set_uc(handle, UC_Buttons, button);

		return FMRES_SUPERCEDE;
	}

	return FMRES_IGNORED;
}

public fwdTouch(ptr, ptd)
{
	if(!get_pcvar_num(gCvarRemoveWeapons) || !pev_valid(ptr) || !is_user_connected(ptd))
		return FMRES_IGNORED;

	new classname[32];
	pev(ptr, pev_classname, classname, 31);

	if(equali(classname,"weaponbox"))
		engfunc(EngFunc_RemoveEntity, ptr);

	else if(containi(classname,"weapon_") != -1)
		engfunc(EngFunc_RemoveEntity, ptr);

	return FMRES_IGNORED;
}


public fwdCreateNamedEntity(iClassname)
{
	static szClassname[sizeof gWeaponC4 + 1];

	engfunc(EngFunc_SzFromIndex, iClassname, szClassname, sizeof gWeaponC4);

	if (equal(szClassname, gWeaponC4))
		return FMRES_SUPERCEDE;

	return FMRES_IGNORED;
}

public fwdAlertMessage(at_type, message[])
{
	if(at_type != _:at_logged)
		return FMRES_IGNORED;

	if(contain(message, gSpawnedWithBomb) != -1)
	{
		static players[32], num;
		get_players(players, num, "ae", gTeamNames[TA_T]);

		for (new i; i < num; ++i)
			set_pev(players[i], pev_body, 0);

		return FMRES_SUPERCEDE;
	}

	return FMRES_IGNORED;
}

public fwdGetGameDescription()
{
	new GameName[32]
	get_pcvar_string(gCvarGameName, GameName, 31);
	forward_return(FMV_STRING, GameName)

	return FMRES_SUPERCEDE;
}

public fwdClientKill(id)
{
	if(get_pcvar_num(gCvarBlockKill))
		return FMRES_SUPERCEDE;

	return FMRES_IGNORED;
}

public fwdThink(ent)
{
	if(!pev_valid(ent))
		return FMRES_IGNORED;

	if(ent == gFakeEnt)
		FakeFrame(ent);

	return FMRES_IGNORED;
}

public client_connect(id)
	gIsConnected[id] = true;

/*public client_disconnect(id)
{
	remove_hook(id);
	gFirstspawn[id] = true;
	gIsConnected[id] = false;
}*/
public client_disconnected(id)
{
	remove_hook(id);
	gFirstspawn[id] = true;
	gIsConnected[id] = false;
	g_iRoster[id] = HT_NONE;
	g_bWatcher[id] = false;
}

public client_putinserver(id)
{
	gFirstspawn[id] = true;
	g_afktime[id] = 0.0;
	afk_stats[id] = false;

	set_task(1.0, "TaskAutoTeam", id);
	set_task(3.0, "Match_fun_Spawon",id);
}

public TaskAutoTeam(id)
{
	if (!is_user_connected(id) || is_user_hltv(id) || is_user_bot(id))
		return;
	if (Match_stats)
		return;
	PutOnSmallerSide(id);
}

AutoAssignIdle()
{
	for (new id = 1; id <= gMaxPlayers; id++)
	{
		if (!is_user_connected(id) || is_user_hltv(id) || is_user_bot(id))
			continue;
		PutOnSmallerSide(id);
	}
}

PutOnSmallerSide(id)
{
	new CsTeams:team = cs_get_user_team(id);
	if (team == CS_TEAM_T || team == CS_TEAM_CT)
		return;

	new iT, iCT;
	for (new i = 1; i <= gMaxPlayers; i++)
	{
		if (!is_user_connected(i) || is_user_hltv(i))
			continue;
		new CsTeams:side = cs_get_user_team(i);
		if (side == CS_TEAM_T)
			iT++;
		else if (side == CS_TEAM_CT)
			iCT++;
	}

	new CsTeams:pick;
	if (iT < iCT)
		pick = CS_TEAM_T;
	else if (iCT < iT)
		pick = CS_TEAM_CT;
	else
		pick = random_num(0, 1) ? CS_TEAM_T : CS_TEAM_CT;

	if (team == CS_TEAM_SPECTATOR)
		spawn(id);
	cs_set_user_team(id, pick);
	set_pev(id, pev_effects, 0);
	set_pev(id, pev_movetype, MOVETYPE_WALK);
	set_pev(id, pev_deadflag, DEAD_NO);
	set_pev(id, pev_takedamage, DAMAGE_AIM);
	if (!is_user_alive(id))
		spawn(id);
	if (pick == CS_TEAM_CT)
		ColorChat(id, BLUE, "%s ^1已自动分配到^4CT^1.", prefix);
	else
		ColorChat(id, RED, "%s ^1已自动分配到^3T^1.", prefix);
}

public Match_fun_Spawon(id)
{
	if(Match_fun && !is_user_alive(id))
	{
		ColorChat(id, BLUE,"服务器正在进行热身模式, 系统已为你复活!")
		spawn(id);
	}
}

public Match_fun_Spawons(id)
{
	spawn(id);
	ColorChat(id, BLUE,"123")
}

public clcmd_chooseteam(id)
{
	if(get_pcvar_num(gCvarBlockChooseTeam))
		return PLUGIN_HANDLED;

	return PLUGIN_CONTINUE;
}

public clcmd_buy(id)
	return PLUGIN_HANDLED;

public clcmd_fullupdate(id)
	return PLUGIN_HANDLED_MAIN;

GetWinningTeam()
{
	new WinId;

	for(new i = 1; i <= gMaxPlayers; i++)
	{
		if(is_user_alive(i) && get_user_team(i) == 1)
		{
			WinId = 1;

			if(get_pcvar_num(gCvarSwitch) && gSwitch <= 0)
				WinId = 3

			return WinId;
		}

		else if(is_user_alive(i) && get_user_team(i) == 2)
			WinId = 2;
	}

	return WinId;
}

PlayersInBothTeams()
{
	new Count;

	for(new i = 1; i <= gMaxPlayers; i++)
	{
		if(get_user_team(i) == 1)
			Count = 1

		if(get_user_team(i) == 2)
			Count = 2

		if(Count == 2)
			return 1;
	}

	return 0;
}

GetHudPosition(&Float:x, &Float:y)
{
	new Position[19], PositionX[6], PositionY[6]

	get_pcvar_string(gCvarHudPosition, Position, 18)
	parse(Position, PositionX, 6, PositionY, 6)

	x = str_to_float(PositionX)
	y = str_to_float(PositionY)
}

GetHudColor(&r, &g, &b)
{
	new Colors[16], Red[4], Green[4], Blue[4]
	get_pcvar_string(gCvarHudColor, Colors, 15)

	parse(Colors, Red, 3, Green, 3, Blue, 3)
	r = str_to_num(Red)
	g = str_to_num(Green)
	b = str_to_num(Blue)
}

GetFadeColor(&r, &g, &b, &a)
{
	new Colors[16], Red[4], Green[4], Blue[4], Alpha[4];
	get_pcvar_string(gCvarFadeColor, Colors, 15)

	parse(Colors, Red, 3, Green, 3, Blue, 3, Alpha, 3)
	r = str_to_num(Red)
	g = str_to_num(Green)
	b = str_to_num(Blue)
	a = str_to_num(Alpha)
}

SwapTeams()
{
	for(new i = 1; i <= gMaxPlayers; i++)
	{
		switch(get_user_team(i))
		{
			case 1: cs_set_user_team(i, 2)
			case 2: cs_set_user_team(i, 1)
		}
	}
	new tmp = g_iSideMap[HT_A];
	g_iSideMap[HT_A] = g_iSideMap[HT_B];
	g_iSideMap[HT_B] = tmp;
}

FakeFrame(entid)
{
	if (g_bPaused)
	{
		set_pev(entid, pev_nextthink, get_gametime() + 1.0);
		return PLUGIN_HANDLED;
	}

	if(gTimer > 0)
	{
		new TimerMsg[192], HudR, HudG, HudB, Float:HudX, Float:HudY;
		get_pcvar_string(gCvarMsgTimer, TimerMsg, 31)
		GetHudColor(HudR, HudG, HudB)
		GetHudPosition(HudX, HudY)

		set_hudmessage(HudR, HudG, HudB, HudX, HudY, 0, 0.0, 1.0, 0.0, 0.0, HUDCHANNEL);
		ShowSyncHudMsg(0, gHudSyncObj, "%i %s", gTimer, TimerMsg);

		if(get_pcvar_num(gCvarTimer) <= 30)
		{
			switch(GetVoiceType())
			{
				case 1: client_cmd(0, "spk vox/%s.wav", gCounterSounds[gTimer])
				case 2: client_cmd(0, "spk fvox/%s", gCounterSounds[gTimer]);
			}
		}

		for(new i = 1; i <= gMaxPlayers; i++)
		{
			if(get_user_team(i) == 2 && is_user_alive(i))
			{
				FadeScreen(i, 1)
				set_pev(i, pev_flags, pev(i, pev_flags) | FL_FROZEN)
				set_pev(i, pev_velocity, Float:{0.0,0.0,0.0})
			}
		}
	}

	else if(gTimer == 0)
	{
		if(get_pcvar_num(gCvarTimer) > 0)
		{
			new TimesUpMsg[192], HudR, HudG, HudB, Float:HudX, Float:HudY;
			get_pcvar_string(gCvarMsgTimesUp, TimesUpMsg, 31)
			GetHudColor(HudR, HudG, HudB)
			GetHudPosition(HudX, HudY)

			set_hudmessage(HudR, HudG, HudB, HudX, HudY, 0, 0.0, 2.0, 0.0, 0.0, HUDCHANNEL);
			ShowSyncHudMsg(0, gHudSyncObj, "%s", TimesUpMsg);

			for(new i = 1; i <= gMaxPlayers; i++)
			{
				if(get_user_team(i) == 2 && is_user_alive(i))
				{
					FadeScreen(i, 0)
					set_pev(i, pev_flags, pev(i, pev_flags) & ~FL_FROZEN);
				}
			}
		}

		if(gSlash == 0)
			ColorChat(0, BLUE, "[HNS] Seekers have lost %d rounds in a row, they can now use slash!", get_pcvar_num(gCvarSlash))
	}

	if (g_bPhaseLive)
		g_iRoundElapsed++;
	gTimer--;
	set_pev(entid, pev_nextthink, get_gametime() + 1.0);
	return PLUGIN_HANDLED;
}

GetVoiceType()
{
	new Type[5]
	get_pcvar_string(gCvarVoice, Type, 4)

	if(equal(Type, "vox"))
		return 1;

	else if(equal(Type, "fvox"))
		return 2;

	return 0;
}

FadeScreen(id, amount)
{
	new Red, Green, Blue, Alpha
	GetFadeColor(Red, Green, Blue, Alpha)

	message_begin(MSG_ONE, gMsgScreenFade, {0, 0, 0}, id);
	write_short(1 << amount * 15);
	write_short(1 << amount * 15);
	write_short(1 << 12);
	write_byte(Red);
	write_byte(Green);
	write_byte(Blue);
	write_byte(Alpha);
	message_end();
}

RemoveEntities()
{
	for(new i; i < sizeof gEntityClassNames; i++)
	{
		new ent;

		while((ent = engfunc(EngFunc_FindEntityByString, ent, "classname", gEntityClassNames[i])) != 0)
		{
			if(!pev_valid(ent) || ent == gHostage)
				continue;

			else
				engfunc(EngFunc_RemoveEntity, ent);
		}
	}
}

FireState(old, neu)
{
	if (!g_fwdState)
		return;
	new ret;
	ExecuteForward(g_fwdState, ret, old, neu);
}

AnnounceRound(kind)
{
	if (!g_bPhaseLive || !g_fwdRoundEnd)
		return;
	new winner = (kind == 2) ? RosterOnSide(HSIDE_CT) : RosterOnSide(HSIDE_T);
	new ret;
	ExecuteForward(g_fwdRoundEnd, ret, g_iMatchRound, winner, kind != 2, g_iRoundElapsed);
}

CancelMix(id, bool:silent = false)
{
	if (!Match_stats && !g_bPhaseLive)
	{
		if (id > 0 && is_user_connected(id))
			ColorChat(id, BLUE, "%s 比赛还没开始", prefix);
		return 0;
	}

	remove_task(228);
	g_bMixClosed = true;
	new old = g_bPhaseLive ? HS_LIVE : HS_WAIT;
	Match_stats = false;
	Match_stats_bp = false;
	g_bPaused = false;
	ClearPauseHold();
	g_bPhaseLive = false;
	gCountCTScore = 0;
	gCountTScore = 0;
	new ret;
	if (g_fwdMatchEnd)
		ExecuteForward(g_fwdMatchEnd, ret, HT_NONE, false);
	FireState(old, HS_IDLE);
	server_cmd("sv_alltalk 1");
	server_cmd("mp_freezetime 0");
	SafeRestart();

	if (!silent)
	{
		new name[32];
		if (id > 0 && is_user_connected(id)) get_user_name(id, name, charsmax(name));
		else copy(name, charsmax(name), "比赛管理");
		ColorChat(0, BLUE, "%s %s 结束了比赛", prefix, name);
	}
	return 1;
}

CloseMix()
{
	if (g_bMixClosed || (!Match_stats && !g_bPhaseLive))
		return;
	g_bMixClosed = true;
	new old = g_bPhaseLive ? HS_LIVE : HS_WAIT;
	new winner = HT_NONE;
	new need = g_WinCount;
	if (need < 1)
		need = get_pcvar_num(gCvarWinCount);
	if (need > 0 && gCountCTScore >= need)
		winner = RosterOnSide(HSIDE_CT);
	else if (need > 0 && gCountTScore >= need)
		winner = RosterOnSide(HSIDE_T);
	Match_stats = false;
	Match_stats_bp = false;
	g_bPaused = false;
	ClearPauseHold();
	g_bPhaseLive = false;
	new ret;
	if (g_fwdMatchEnd)
		ExecuteForward(g_fwdMatchEnd, ret, winner, false);
	FireState(old, HS_IDLE);
}

AssignRosters()
{
	g_iSideMap[HT_A] = HSIDE_CT;
	g_iSideMap[HT_B] = HSIDE_T;
	for (new i = 1; i <= gMaxPlayers; i++)
	{
		if (!is_user_connected(i))
		{
			g_iRoster[i] = HT_NONE;
			continue;
		}
		switch (get_user_team(i))
		{
			case 2: g_iRoster[i] = HT_A;
			case 1: g_iRoster[i] = HT_B;
			default: g_iRoster[i] = HT_NONE;
		}
	}
}

RosterOnSide(side)
{
	if (g_iSideMap[HT_A] == side)
		return HT_A;
	if (g_iSideMap[HT_B] == side)
		return HT_B;
	return HT_NONE;
}

bool:IsUserBanned(id)
{
	if (id < 1 || id > MaxClients || !is_user_connected(id))
		return false;
	new auth[40];
	get_user_authid(id, auth, charsmax(auth));
	if (!auth[0])
		get_user_name(id, auth, charsmax(auth));
	new slot = BanFind(auth);
	if (slot < 0)
		return false;
	if (g_iBanExp[slot] > 0 && g_iBanExp[slot] <= get_systime())
	{
		g_szBanAuth[slot][0] = 0;
		return false;
	}
	return true;
}

BanFind(const auth[])
{
	for (new i = 0; i < sizeof g_szBanAuth; i++)
	{
		if (!auth[0])
		{
			if (!g_szBanAuth[i][0])
				return i;
		}
		else if (equal(g_szBanAuth[i], auth))
			return i;
	}
	return -1;
}
