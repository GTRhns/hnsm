#include <amxmodx>
#include <amxmisc>
#include <cstrike>
#include <fun>
#include <fakemeta>
#include <reapi>
#include <colorchat>

#define HNSM_TRAIN_PLUGIN
#include <hnsm_training>
#include <hnsm>

#define PLUGIN "HNSM Training"
#define VERSION "1.0"
#define AUTHOR "HNSM"

new bool:g_checkpoint[33];
new Float:g_checkpoint_pos[33][3];
new bool:g_hook_held[33];
new HookChain:g_pm_move;

public plugin_init()
{
	register_plugin(PLUGIN, VERSION, AUTHOR);
	register_clcmd("say /training", "Train_Menu");
	register_clcmd("say_team /training", "Train_Menu");
	register_clcmd("say /train", "Train_Menu");
	register_clcmd("say_team /train", "Train_Menu");
	g_pm_move = RegisterHookChain(RG_PM_Move, "PM_HookFly", true);
}

public plugin_natives()
{
	register_library("hnsm_train");
	register_native("hnsm_train_allowed", "Native_Allowed");
	register_native("hnsm_train_is_noclip", "Native_IsNoclip");
	register_native("hnsm_train_set_noclip", "Native_SetNoclip");
	register_native("hnsm_train_save", "Native_Save");
	register_native("hnsm_train_load", "Native_Load");
	register_native("hnsm_train_respawn", "Native_Respawn");
	register_native("hnsm_train_nade", "Native_Nade");
	register_native("hnsm_train_hook_press", "Native_HookPress");
	register_native("hnsm_train_hook_release", "Native_HookRelease");
}

public client_disconnected(id)
{
	g_hook_held[id] = false;
	g_checkpoint[id] = false;
}

public hnsm_state_changed(old_state, new_state)
{
	#pragma unused old_state
	if (new_state == HS_IDLE)
		return;
	for (new id = 1; id <= MaxClients; id++)
	{
		if (!is_user_connected(id))
			continue;
		g_hook_held[id] = false;
		SetTrainingNoclip(id, false);
	}
}

public bool:Native_Allowed()
{
	return bool:(hnsm_get_state() == HS_IDLE);
}

bool:TrainingAllowed(id, bool:notify = true)
{
	if (hnsm_get_state() == HS_IDLE)
		return true;
	if (notify)
		ColorChat(id, BLUE, "^4[Mix]^1 比赛中不能使用训练功能.");
	return false;
}

public bool:Native_IsNoclip()
{
	new id = get_param(1);
	if (id < 1 || id > MaxClients || !is_user_connected(id))
		return false;
	return bool:(pev(id, pev_movetype) == MOVETYPE_NOCLIP);
}

public Native_SetNoclip()
{
	new id = get_param(1);
	if (id < 1 || id > MaxClients || !is_user_connected(id))
		return 0;
	SetTrainingNoclip(id, bool:get_param(2));
	return 1;
}

SetTrainingNoclip(id, bool:on)
{
	if (on)
	{
		set_pev(id, pev_movetype, MOVETYPE_NOCLIP);
		set_user_noclip(id, 1);
		set_pev(id, pev_solid, SOLID_NOT);
	}
	else
	{
		g_hook_held[id] = false;
		set_pev(id, pev_movetype, MOVETYPE_WALK);
		set_user_noclip(id, 0);
		set_pev(id, pev_solid, SOLID_SLIDEBOX);
		set_pev(id, pev_flags, pev(id, pev_flags) | FL_DUCKING);
	}
}

public Native_Save()
{
	new id = get_param(1);
	return SaveTrainingPoint(id);
}

SaveTrainingPoint(id)
{
	if (!TrainingAllowed(id) || !is_user_alive(id))
	{
		if (is_user_connected(id) && !is_user_alive(id))
			ColorChat(id, BLUE, "%s 活着才能存点.", "^4[Mix]^1");
		return 0;
	}
	pev(id, pev_origin, g_checkpoint_pos[id]);
	g_checkpoint_pos[id][2] += 5.0;
	g_checkpoint[id] = true;
	ColorChat(id, BLUE, "%s 已存点.", "^4[Mix]^1");
	return 1;
}

public Native_Load()
{
	return LoadTrainingPoint(get_param(1));
}

LoadTrainingPoint(id)
{
	
	if (!TrainingAllowed(id) || !is_user_alive(id))
	{
		if (is_user_connected(id) && !is_user_alive(id))
			ColorChat(id, BLUE, "%s 活着才能读点.", "^4[Mix]^1");
		return 0;
	}
	if (!g_checkpoint[id])
	{
		ColorChat(id, BLUE, "%s 还没有存点.", "^4[Mix]^1");
		return 0;
	}
	set_pev(id, pev_velocity, Float:{0.0, 0.0, 0.0});
	engfunc(EngFunc_SetOrigin, id, g_checkpoint_pos[id]);
	set_pev(id, pev_flags, pev(id, pev_flags) | FL_DUCKING);
	engfunc(EngFunc_SetSize, id, Float:{-16.0, -16.0, -18.0}, Float:{16.0, 16.0, 18.0});
	ColorChat(id, BLUE, "%s 已读点.", "^4[Mix]^1");
	return 1;
}

public Native_Respawn()
{
	return RespawnTrainingPlayer(get_param(1));
}

RespawnTrainingPlayer(id)
{
	if (!TrainingAllowed(id) || !is_user_connected(id) || cs_get_user_team(id) == CS_TEAM_SPECTATOR)
		return 0;
	rg_round_respawn(id);
	return 1;
}

public Native_Nade()
{
	return GiveTrainingNade(get_param(1), bool:get_param(2));
}

GiveTrainingNade(id, bool:flash)
{
	if (!TrainingAllowed(id) || !is_user_alive(id))
		return 0;
	if (flash)
	{
		rg_give_item(id, "weapon_flashbang");
		rg_set_user_bpammo(id, CSW_FLASHBANG, 1);
	}
	else
	{
		rg_give_item(id, "weapon_smokegrenade");
	}
	return 1;
}

public bool:Native_HookPress()
{
	return bool:HookPress(get_param(1));
}

public pub_train_hook_press(id)
{
	return HookPress(id);
}

HookPress(id)
{
	if (!is_user_alive(id) || !Native_IsNoclipFor(id))
		return 0;
	g_hook_held[id] = true;
	return 1;
}

bool:Native_IsNoclipFor(id)
{
	return bool:(pev(id, pev_movetype) == MOVETYPE_NOCLIP);
}

public Native_HookRelease()
{
	return HookRelease(get_param(1));
}

public pub_train_hook_release(id)
{
	return HookRelease(id);
}

HookRelease(id)
{
	if (id >= 1 && id <= 32)
		g_hook_held[id] = false;
	return 1;
}

public PM_HookFly(const PlayerMove:pmove, server)
{
	#pragma unused pmove, server
	new id = get_pmove(pm_player_index) + 1;
	if (id < 1 || id > MaxClients || !g_hook_held[id] || get_pmove(pm_movetype) != MOVETYPE_NOCLIP)
		return;
	new speed = get_cvar_num("hns_hook_speed");
	if (speed < 1)
		speed = 800;
	new Float:velocity[3];
	velocity_by_aim(id, speed, velocity);
	set_pmove(pm_velocity, velocity);
}

public hnsm_train_toggle_noclip(id)
{
	if (!TrainingAllowed(id) || !is_user_alive(id))
		return PLUGIN_HANDLED;
	new bool:on = !Native_IsNoclipFor(id);
	SetTrainingNoclip(id, on);
	ColorChat(id, GREEN, "^4[Mix]^1 穿墙: %s", on ? "开" : "关");
	return PLUGIN_HANDLED;
}

public Train_Menu(id)
{
	if (!is_user_connected(id))
		return PLUGIN_HANDLED;
	if (!TrainingAllowed(id))
		return PLUGIN_HANDLED;
	new menu = menu_create("训练菜单", "Train_MenuHandler");
	new ghost[48];
	formatex(ghost, charsmax(ghost), "穿墙: \w[%s\w]", Native_IsNoclipFor(id) ? "\y开" : "\r关");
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
	if (item == MENU_EXIT || !is_user_connected(id) || !TrainingAllowed(id))
		return PLUGIN_HANDLED;
	switch (item)
	{
		case 0: SaveTrainingPoint(id);
		case 1: LoadTrainingPoint(id);
		case 2: hnsm_train_toggle_noclip(id);
		case 3: RespawnTrainingPlayer(id);
		case 4: GiveTrainingNade(id, true);
		case 5: GiveTrainingNade(id, false);
	}
	Train_Menu(id);
	return PLUGIN_HANDLED;
}
