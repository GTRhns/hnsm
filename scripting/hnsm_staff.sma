/* ============================================================================
 *  HNSM Watcher - watcher vote and mix ban
 *
 *  Watcher        : admin flag hnsm_watcher_flag (core) or a temporary right
 *                   given by a vote (lost when the player leaves)
 *  Full watcher   : admin flag hnsm_fullwatcher_flag (default "d") or RCON.
 *                   Only a full watcher can ban from mixes and take temporary
 *                   rights away.
 *
 *  /watcher     any player: start a vote that makes a player a temporary watcher
 *  /rmwatcher   full watcher: take the temporary watcher right away
 *  /mixban      full watcher: ban a player from mixes (30 min / 2 h / 1 day / permanent)
 *  /unmixban    full watcher: lift the ban of a connected player
 * ========================================================================== */

#include <amxmodx>
#include <amxmisc>
#include <hnsm>

#define PLUGIN_NAME     "HNSM Watcher"
#define PLUGIN_AUTHOR   "HNSM"

#define TASK_VOTE       7900
#define VOTE_TIME       15.0
#define VOTE_COOLDOWN   60.0

new g_pFullFlag, g_pRatio;

new g_iCandidate;                       // player the running vote is about
new g_iVoteYes, g_iVoteNo;
new bool:g_bVoted[MAX_PLAYERS + 1];
new bool:g_bVoteRunning;
new Float:g_flLastVote;

new g_iBanTarget[MAX_PLAYERS + 1];      // target chosen in the ban menu, per admin

public plugin_init()
{
    register_plugin(PLUGIN_NAME, HNSM_VERSION, PLUGIN_AUTHOR);
    register_dictionary("hnsm.txt");

    g_pFullFlag = register_cvar("hnsm_fullwatcher_flag", "d");
    g_pRatio    = register_cvar("hnsm_vote_ratio",       "0.6");    // share of all players that must vote yes

    register_clcmd("say /watcher",       "Cmd_Watcher");
    register_clcmd("say_team /watcher",  "Cmd_Watcher");
    register_clcmd("say /rmwatcher",     "Cmd_RmWatcher");
    register_clcmd("say /mixban",        "Cmd_MixBan");
    register_clcmd("say /unmixban",      "Cmd_UnMixBan");
}

bool:IsFullWatcher(id)
{
    new flags[16];
    get_pcvar_string(g_pFullFlag, flags, charsmax(flags));
    new bits = read_flags(flags);
    new uf = get_user_flags(id);
    return bool:((uf & ADMIN_RCON) || (bits && (uf & bits)));
}

bool:CheckFull(id)
{
    if (IsFullWatcher(id))
        return true;
    hnsm_say(id, "NO_ACCESS");
    return false;
}

CountHumans()
{
    new n = 0;
    for (new i = 1; i <= MaxClients; i++)
        if (is_user_connected(i) && !is_user_bot(i) && !is_user_hltv(i))
            n++;
    return n;
}

// ============================================================ watcher vote
public Cmd_Watcher(id)
{
    if (g_bVoteRunning)
    {
        hnsm_say(id, "VOTE_RUNNING");
        return PLUGIN_HANDLED;
    }
    if (get_gametime() - g_flLastVote < VOTE_COOLDOWN)
    {
        hnsm_say(id, "VOTE_COOLDOWN");
        return PLUGIN_HANDLED;
    }

    new menu = menu_create("\yMake a temporary watcher", "Cand_Handler");
    new name[32], info[8], n = 0;
    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_bot(i) || is_user_hltv(i) || hnsm_is_watcher(i))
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

public Cand_Handler(id, menu, item)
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
    if (g_bVoteRunning || !is_user_connected(target) || hnsm_is_watcher(target))
        return PLUGIN_HANDLED;

    StartVote(target);
    return PLUGIN_HANDLED;
}

StartVote(target)
{
    g_bVoteRunning = true;
    g_iCandidate = target;
    g_iVoteYes = g_iVoteNo = 0;
    g_flLastVote = get_gametime();
    arrayset(g_bVoted, false, sizeof g_bVoted);

    new name[32], title[96];
    get_user_name(target, name, charsmax(name));
    hnsm_say(0, "VOTE_WATCHER_START", name);

    formatex(title, charsmax(title), "\yMake \r%s\y a temporary watcher?", name);

    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_bot(i) || is_user_hltv(i))
            continue;

        new menu = menu_create(title, "Vote_Handler");
        menu_additem(menu, "Yes", "1");
        menu_additem(menu, "No",  "0");
        menu_setprop(menu, MPROP_EXIT, MEXIT_NEVER);
        menu_display(i, menu, 0, floatround(VOTE_TIME));
    }

    remove_task(TASK_VOTE);
    set_task(VOTE_TIME + 1.0, "Task_VoteEnd", TASK_VOTE);
}

public Vote_Handler(id, menu, item)
{
    if (item == MENU_EXIT || !g_bVoteRunning || g_bVoted[id])
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new info[4], access, cb;
    menu_item_getinfo(menu, item, access, info, charsmax(info), _, _, cb);
    menu_destroy(menu);

    g_bVoted[id] = true;
    if (str_to_num(info) == 1)
        g_iVoteYes++;
    else
        g_iVoteNo++;

    // everybody answered -> finish early
    new answered = 0;
    for (new i = 1; i <= MaxClients; i++)
        if (g_bVoted[i])
            answered++;
    if (answered >= CountHumans())
    {
        remove_task(TASK_VOTE);
        Task_VoteEnd();
    }
    return PLUGIN_HANDLED;
}

public Task_VoteEnd()
{
    if (!g_bVoteRunning)
        return;
    g_bVoteRunning = false;

    for (new i = 1; i <= MaxClients; i++)
        if (is_user_connected(i) && !g_bVoted[i])
            show_menu(i, 0, "^n", 1);

    new need = max(2, floatround(float(CountHumans()) * get_pcvar_float(g_pRatio), floatround_ceil));

    if (!is_user_connected(g_iCandidate))
    {
        hnsm_say(0, "VOTE_FAILED", g_iVoteYes, need);
        return;
    }

    new name[32];
    get_user_name(g_iCandidate, name, charsmax(name));

    if (g_iVoteYes > g_iVoteNo && g_iVoteYes >= need)
    {
        hnsm_set_watcher(g_iCandidate, true);
        hnsm_say(0, "VOTE_WATCHER_OK", name);
    }
    else
        hnsm_say(0, "VOTE_FAILED", g_iVoteYes, need);
}

public Cmd_RmWatcher(id)
{
    if (!CheckFull(id))
        return PLUGIN_HANDLED;

    new menu = menu_create("\yTake temporary watcher away", "Rm_Handler");
    new name[32], info[8], n = 0;
    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || !hnsm_get_watcher(i))
            continue;
        get_user_name(i, name, charsmax(name));
        num_to_str(i, info, charsmax(info));
        menu_additem(menu, name, info);
        n++;
    }

    if (!n)
    {
        menu_destroy(menu);
        hnsm_say(id, "NO_TEMP_WATCHERS");
        return PLUGIN_HANDLED;
    }

    menu_setprop(menu, MPROP_EXIT, MEXIT_ALL);
    menu_display(id, menu);
    return PLUGIN_HANDLED;
}

public Rm_Handler(id, menu, item)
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
    if (IsFullWatcher(id) && is_user_connected(target))
    {
        hnsm_set_watcher(target, false);
        new name[32];
        get_user_name(target, name, charsmax(name));
        hnsm_say(0, "WATCHER_REMOVED", name);
    }
    return PLUGIN_HANDLED;
}

// ============================================================ mix ban
public Cmd_MixBan(id)
{
    if (!CheckFull(id))
        return PLUGIN_HANDLED;

    new menu = menu_create("\yBan from mixes", "BanPlayer_Handler");
    new name[32], info[8];
    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_bot(i) || is_user_hltv(i) || hnsm_is_banned(i))
            continue;
        get_user_name(i, name, charsmax(name));
        num_to_str(i, info, charsmax(info));
        menu_additem(menu, name, info);
    }
    menu_setprop(menu, MPROP_EXIT, MEXIT_ALL);
    menu_display(id, menu);
    return PLUGIN_HANDLED;
}

public BanPlayer_Handler(id, menu, item)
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
    if (!IsFullWatcher(id) || !is_user_connected(target))
        return PLUGIN_HANDLED;

    g_iBanTarget[id] = target;

    new menu2 = menu_create("\yBan for how long?", "BanTime_Handler");
    menu_additem(menu2, "30 minutes", "30");
    menu_additem(menu2, "2 hours",    "120");
    menu_additem(menu2, "1 day",      "1440");
    menu_additem(menu2, "Permanent",  "0");
    menu_setprop(menu2, MPROP_EXIT, MEXIT_ALL);
    menu_display(id, menu2);
    return PLUGIN_HANDLED;
}

public BanTime_Handler(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new info[8], access, cb;
    menu_item_getinfo(menu, item, access, info, charsmax(info), _, _, cb);
    menu_destroy(menu);

    new target = g_iBanTarget[id];
    if (!IsFullWatcher(id) || !is_user_connected(target))
        return PLUGIN_HANDLED;

    new minutes = str_to_num(info);
    hnsm_set_banned(target, true, minutes);

    new name[32], tm[24];
    get_user_name(target, name, charsmax(name));
    if (minutes == 0)
        copy(tm, charsmax(tm), "permanent");
    else
        formatex(tm, charsmax(tm), "%d min", minutes);
    hnsm_say(0, "MIXBAN_DONE", name, tm);
    return PLUGIN_HANDLED;
}

public Cmd_UnMixBan(id)
{
    if (!CheckFull(id))
        return PLUGIN_HANDLED;

    new menu = menu_create("\yLift mix ban", "Unban_Handler");
    new name[32], info[8], n = 0;
    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || !hnsm_is_banned(i))
            continue;
        get_user_name(i, name, charsmax(name));
        num_to_str(i, info, charsmax(info));
        menu_additem(menu, name, info);
        n++;
    }

    if (!n)
    {
        menu_destroy(menu);
        hnsm_say(id, "NO_BANNED");
        return PLUGIN_HANDLED;
    }

    menu_setprop(menu, MPROP_EXIT, MEXIT_ALL);
    menu_display(id, menu);
    return PLUGIN_HANDLED;
}

public Unban_Handler(id, menu, item)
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
    if (IsFullWatcher(id) && is_user_connected(target))
    {
        hnsm_set_banned(target, false);
        new name[32];
        get_user_name(target, name, charsmax(name));
        hnsm_say(0, "MIXBAN_LIFTED", name);
    }
    return PLUGIN_HANDLED;
}

public client_disconnected(id)
{
    g_bVoted[id] = false;
}
