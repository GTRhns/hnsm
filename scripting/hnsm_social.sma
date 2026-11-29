#include <amxmodx>
#include <amxmisc>
#include <reapi>
#include <hnsm>

/* ============================================================================
 *  HNSM Chat - chat and voice manager for mixes
 *
 *  While a mix is running (not in IDLE):
 *    - spectators only talk to spectators and watchers (no leaking of info)
 *    - dead players only talk to dead players / spectators during a live round
 *    - team chat (say_team) reaches only the own team
 *    - messages get the team tag and [W] for watchers
 *    - voice follows the same rules (hnsm_voice_team 1: match players hear only their team)
 *  A simple flood protection is active all the time.
 * ========================================================================== */

#include <amxmodx>
#include <amxmisc>
#include <reapi>
#include <hnsm>

#define PLUGIN_NAME     "HNSM Chat"
#define PLUGIN_AUTHOR   "HNSM"

new Float:g_flLastMsg[MAX_PLAYERS + 1];
new g_pFlood, g_pVoiceTeam;

public hnsm_chat_init()
{
    register_dictionary("hnsm.txt");

    g_pFlood     = register_cvar("hnsm_chat_flood", "0.7");   // seconds between two messages, 0 = off
    g_pVoiceTeam = register_cvar("hnsm_voice_team", "0");

    register_clcmd("say",      "Cmd_Say");
    register_clcmd("say_team", "Cmd_SayTeam");

    RegisterHookChain(RG_CSGameRules_CanPlayerHearPlayer, "RG_CanHear_Pre", false);
}

public Cmd_Say(id)     { return HandleChat(id, false); }
public Cmd_SayTeam(id) { return HandleChat(id, true); }

HandleChat(id, bool:teamChat)
{
    static msg[192];
    read_args(msg, charsmax(msg));
    remove_quotes(msg);
    trim(msg);

    if (msg[0] == EOS)
        return PLUGIN_HANDLED;

    // plugin commands are handled by their own registrations
    if (msg[0] == '/' || msg[0] == '!')
        return PLUGIN_CONTINUE;

    new Float:flood = get_pcvar_float(g_pFlood);
    new Float:now = get_gametime();
    if (flood > 0.0 && now - g_flLastMsg[id] < flood)
    {
        hnsm_say(id, "CHAT_FLOOD");
        return PLUGIN_HANDLED;
    }
    g_flLastMsg[id] = now;

    // outside of a mix the normal game chat is used
    if (hnsm_get_state() == HS_IDLE)
        return PLUGIN_CONTINUE;

    new team = hnsm_get_team(id);
    new bool:alive = bool:is_user_alive(id);

    new prefix[96], tname[32];
    prefix[0] = EOS;

    if (team == HT_NONE)
        add(prefix, charsmax(prefix), "(Spec) ");
    else if (!alive)
        add(prefix, charsmax(prefix), "*DEAD* ");

    if (hnsm_is_watcher(id))
        add(prefix, charsmax(prefix), "^4[W]^1 ");

    if (team != HT_NONE)
    {
        hnsm_get_team_name(team, tname, charsmax(tname));
        format(prefix, charsmax(prefix), "%s^1[%s] ", prefix, tname);
    }

    if (teamChat)
        add(prefix, charsmax(prefix), "(Team) ");

    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_bot(i))
            continue;
        if (!CanSee(i, id, teamChat))
            continue;
        client_print_color(i, id, "%s^3%n^1 : %s", prefix, id, msg);
    }

    server_print("[HNSM chat] %n: %s", id, msg);
    return PLUGIN_HANDLED;
}

bool:CanSee(listener, sender, bool:teamChat)
{
    if (listener == sender || hnsm_is_watcher(listener))
        return true;

    new lteam = hnsm_get_team(listener);
    new steam = hnsm_get_team(sender);

    // spectators talk among themselves
    if (steam == HT_NONE)
        return (lteam == HT_NONE);

    // a dead player must not give information to the living during the round
    if (hnsm_get_state() == HS_LIVE && !is_user_alive(sender) && lteam != HT_NONE && is_user_alive(listener))
        return false;

    if (teamChat)
        return (lteam == steam);

    return true;
}

// ============================================================ voice
public RG_CanHear_Pre(listener, sender)
{
    if (hnsm_get_state() == HS_IDLE)
        return HC_CONTINUE;

    new lteam = hnsm_get_team(listener);
    new steam = hnsm_get_team(sender);
    new bool:hear = true;

    if (steam == HT_NONE)
        hear = (lteam == HT_NONE) || hnsm_is_watcher(listener);
    else if (hnsm_get_state() == HS_LIVE && !is_user_alive(sender) && lteam != HT_NONE && is_user_alive(listener))
        hear = false;
    else if (get_pcvar_num(g_pVoiceTeam) && lteam != HT_NONE)
        hear = (lteam == steam);

    if (hear)
        return HC_CONTINUE;

    SetHookChainReturn(ATYPE_BOOL, false);
    return HC_SUPERCEDE;
}

public hnsm_chat_client_disconnected(id)
{
    g_flLastMsg[id] = 0.0;
}
/* ============================================================================
 *  HNSM Info - spectator list and speed display
 *
 *  /speclist   toggle the list of players who are watching you  (default on)
 *  /speed      toggle your horizontal speed on the screen        (default off)
 *  Both also work for the player a spectator is currently watching.
 * ========================================================================== */

#include <amxmodx>
#include <amxmisc>
#include <reapi>
#include <hnsm>

#define PLUGIN_NAME     "HNSM Info"
#define PLUGIN_AUTHOR   "HNSM"

#define TASK_INFO       7700

new bool:g_bSpecList[MAX_PLAYERS + 1];
new bool:g_bSpeed[MAX_PLAYERS + 1];
new g_iTick;

public hnsm_info_init()
{
    register_dictionary("hnsm.txt");

    register_clcmd("say /speclist",      "Cmd_SpecList");
    register_clcmd("say_team /speclist", "Cmd_SpecList");
    register_clcmd("say /rules",         "Cmd_Rules");
    register_clcmd("say_team /rules",    "Cmd_Rules");
    register_clcmd("say /hnsquery",      "Cmd_Query");
    register_clcmd("say_team /hnsquery", "Cmd_Query");
    register_clcmd("say /speed",         "Cmd_Speed");
    register_clcmd("say_team /speed",    "Cmd_Speed");

    set_task(0.2, "Task_Info", TASK_INFO, _, _, "b");
}

public hnsm_info_client_putinserver(id)
{
    g_bSpecList[id] = true;
    g_bSpeed[id] = false;
}

public Cmd_SpecList(id)
{
    g_bSpecList[id] = !g_bSpecList[id];
    hnsm_say(id, g_bSpecList[id] ? "SPECLIST_ON" : "SPECLIST_OFF");
    return PLUGIN_HANDLED;
}

public Cmd_Speed(id)
{
    g_bSpeed[id] = !g_bSpeed[id];
    hnsm_say(id, g_bSpeed[id] ? "SPEED_ON" : "SPEED_OFF");
    return PLUGIN_HANDLED;
}

// the player whose view `id` is currently looking through (itself when alive)
GetViewTarget(id)
{
    if (is_user_alive(id))
        return id;

    if (get_entvar(id, var_iuser1) == 0)
        return 0;

    new target = get_entvar(id, var_iuser2);
    return (target >= 1 && target <= MaxClients && is_user_alive(target)) ? target : 0;
}

public Task_Info()
{
    g_iTick++;
    new bool:list = (g_iTick % 5 == 0);          // spectator list once per second

    for (new id = 1; id <= MaxClients; id++)
    {
        if (!is_user_connected(id) || is_user_bot(id))
            continue;

        new target = GetViewTarget(id);
        if (!target)
            continue;

        if (g_bSpeed[id])
            ShowSpeed(id, target);

        if (list && g_bSpecList[id])
            ShowSpecList(id, target);
    }
}

ShowSpeed(id, target)
{
    new Float:vel[3];
    get_entvar(target, var_velocity, vel);
    vel[2] = 0.0;

    set_hudmessage(255, 255, 255, -1.0, 0.78, 0, 0.0, 0.3, 0.0, 0.0, 2);
    show_hudmessage(id, "%d", floatround(vector_length(vel)));
}

ShowSpecList(id, target)
{
    new text[256], name[32], count = 0;
    text[0] = EOS;

    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_alive(i))
            continue;
        if (get_entvar(i, var_iuser1) == 0 || get_entvar(i, var_iuser2) != target)
            continue;

        get_user_name(i, name, charsmax(name));
        add(text, charsmax(text), name);
        add(text, charsmax(text), "^n");
        count++;
    }

    if (!count)
        return;

    set_hudmessage(200, 200, 200, 0.01, 0.35, 0, 0.0, 1.1, 0.0, 0.0, 4);
    show_hudmessage(id, "Spectators (%d):^n%s", count, text);
}

// /hnsquery - where the current mix stands
public Cmd_Query(id)
{
    new st = hnsm_get_state();
    if (st == HS_IDLE)
    {
        hnsm_say(id, "Q_IDLE");
        return PLUGIN_HANDLED;
    }

    new nameA[32], nameB[32], tm[16];
    hnsm_get_team_name(HT_A, nameA, charsmax(nameA));
    hnsm_get_team_name(HT_B, nameB, charsmax(nameB));
    hnsm_fmt_time(hnsm_get_round_time(), tm, charsmax(tm));

    hnsm_say(id, "Q_LINE", nameA, hnsm_get_score(HT_A), nameB, hnsm_get_score(HT_B), hnsm_get_round(), hnsm_get_winscore(), tm);
    return PLUGIN_HANDLED;
}

// /rules - how a mix is played
public Cmd_Rules(id)
{
    hnsm_say(id, "RULES_HEAD");
    hnsm_say(id, "RULES_1", hnsm_get_winscore());
    hnsm_say(id, "RULES_2", get_cvar_float("hnsm_roundtime"));
    hnsm_say(id, "RULES_3");
    hnsm_say(id, "RULES_4");
    return PLUGIN_HANDLED;
}
/* ============================================================================
 *  HNSM Recontrol - hand your place in the match over to somebody else
 *
 *  /recontrol  (/rc)   a match player picks a spectator; the spectator gets a
 *                      yes/no question. On "yes" he takes the place (team and
 *                      side) and the old player becomes spectator.
 *  Only while the match is waiting, live or paused.
 * ========================================================================== */

#include <amxmodx>
#include <amxmisc>
#include <reapi>
#include <hnsm>

#define PLUGIN_NAME     "HNSM Recontrol"
#define PLUGIN_AUTHOR   "HNSM"

#define TASK_ASK        7800
#define COOLDOWN        30.0

new g_iFrom;                    // player who gives his place away
new g_iTo;                      // candidate
new Float:g_flLast[MAX_PLAYERS + 1];

public hnsm_recontrol_init()
{
    register_dictionary("hnsm.txt");

    register_clcmd("say /recontrol",      "Cmd_Recontrol");
    register_clcmd("say_team /recontrol", "Cmd_Recontrol");
    register_clcmd("say /rc",             "Cmd_Recontrol");
    register_clcmd("say_team /rc",        "Cmd_Recontrol");
}

public Cmd_Recontrol(id)
{
    new st = hnsm_get_state();
    if ((st != HS_WAIT && st != HS_LIVE && st != HS_PAUSED) || hnsm_get_team(id) == HT_NONE)
    {
        hnsm_say(id, "CANT_NOW");
        return PLUGIN_HANDLED;
    }

    if (g_iFrom)
    {
        hnsm_say(id, "RC_BUSY");
        return PLUGIN_HANDLED;
    }

    if (get_gametime() - g_flLast[id] < COOLDOWN)
    {
        hnsm_say(id, "RC_COOLDOWN");
        return PLUGIN_HANDLED;
    }

    new menu = menu_create("\yWho takes your place?", "Pick_Handler");
    new name[32], info[8], n = 0;
    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_hltv(i) || is_user_bot(i))
            continue;
        if (hnsm_get_team(i) != HT_NONE || hnsm_is_banned(i))
            continue;
        get_user_name(i, name, charsmax(name));
        num_to_str(i, info, charsmax(info));
        menu_additem(menu, name, info);
        n++;
    }

    if (!n)
    {
        menu_destroy(menu);
        hnsm_say(id, "NO_SUBS");
        return PLUGIN_HANDLED;
    }

    menu_setprop(menu, MPROP_EXIT, MEXIT_ALL);
    menu_display(id, menu);
    return PLUGIN_HANDLED;
}

public Pick_Handler(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new info[8], access, cb;
    menu_item_getinfo(menu, item, access, info, charsmax(info), _, _, cb);
    menu_destroy(menu);

    new target = str_to_num(info);
    if (g_iFrom || !is_user_connected(target) || hnsm_get_team(target) != HT_NONE || hnsm_get_team(id) == HT_NONE)
        return PLUGIN_HANDLED;

    g_iFrom = id;
    g_iTo = target;
    g_flLast[id] = get_gametime();

    new name[32], tname[32], title[96];
    get_user_name(id, name, charsmax(name));
    hnsm_get_team_name(hnsm_get_team(id), tname, charsmax(tname));

    formatex(title, charsmax(title), "\y%s asks you to take his place in \r%s", name, tname);
    new ask = menu_create(title, "Ask_Handler");
    menu_additem(ask, "Yes, I take the place", "1");
    menu_additem(ask, "No", "0");
    menu_setprop(ask, MPROP_EXIT, MEXIT_NEVER);
    menu_display(target, ask);

    hnsm_say(id, "RC_ASKED");

    remove_task(TASK_ASK);
    set_task(15.0, "Task_AskTimeout", TASK_ASK);
    return PLUGIN_HANDLED;
}

public Ask_Handler(id, menu, item)
{
    if (item == MENU_EXIT || id != g_iTo)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new info[4], access, cb;
    menu_item_getinfo(menu, item, access, info, charsmax(info), _, _, cb);
    menu_destroy(menu);

    remove_task(TASK_ASK);

    new from = g_iFrom, to = g_iTo;
    g_iFrom = g_iTo = 0;

    if (str_to_num(info) != 1)
    {
        hnsm_say(from, "RC_DECLINED");
        return PLUGIN_HANDLED;
    }

    DoSwap(from, to);
    return PLUGIN_HANDLED;
}

public Task_AskTimeout()
{
    if (g_iTo && is_user_connected(g_iTo))
        show_menu(g_iTo, 0, "^n", 1);
    if (g_iFrom)
        hnsm_say(g_iFrom, "RC_DECLINED");
    g_iFrom = g_iTo = 0;
}

DoSwap(from, to)
{
    new st = hnsm_get_state();
    new team = is_user_connected(from) ? hnsm_get_team(from) : HT_NONE;

    if ((st != HS_WAIT && st != HS_LIVE && st != HS_PAUSED) || team == HT_NONE
        || !is_user_connected(to) || hnsm_get_team(to) != HT_NONE)
        return;

    hnsm_set_team(from, HT_NONE);
    rg_set_user_team(from, TEAM_SPECTATOR, MODEL_AUTO, true, false);

    if (!hnsm_set_team(to, team))
        return;
    rg_set_user_team(to, hnsm_team_side(team) == HSIDE_T ? TEAM_TERRORIST : TEAM_CT, MODEL_AUTO, true, false);

    new a[32], b[32];
    get_user_name(from, a, charsmax(a));
    get_user_name(to, b, charsmax(b));
    hnsm_say(0, "RC_DONE", b, a);
}

public hnsm_recontrol_client_disconnected(id)
{
    if (id == g_iFrom || id == g_iTo)
    {
        remove_task(TASK_ASK);
        if (id == g_iTo && g_iFrom && is_user_connected(g_iFrom))
            hnsm_say(g_iFrom, "RC_DECLINED");
        g_iFrom = g_iTo = 0;
    }
}

public plugin_init()
{
    register_plugin("HNSM Social", HNSM_VERSION, "HNSM");
    hnsm_chat_init();
    hnsm_info_init();
    hnsm_recontrol_init();
}

public client_putinserver(id)
{
    hnsm_info_client_putinserver(id);
}

public client_disconnected(id)
{
    hnsm_chat_client_disconnected(id);
    hnsm_recontrol_client_disconnected(id);
}
