#include <amxmodx>
#include <amxmisc>
#include <reapi>
#include <colorchat>
#include <hnsm>

/* ============================================================================
 *  HNSM Maps - map list and per-map rules
 *
 *  configs/hnsm/maps.ini     one map per line:  mapname [category]
 *  configs/hnsm/maps/<map>.cfg
 *                            executed when a mix reaches the knife / wait / live
 *                            phase on that map. Use it for map specific rules,
 *                            e.g.  hnsm_roundtime 3   hnsm_t_flash 2   hnsm_t_smoke 0
 *
 *  /maps   prints the list (everybody); a watcher can pick a map from the menu
 *          to change the level while no mix is running.
 * ========================================================================== */

#include <amxmodx>
#include <amxmisc>
#include <hnsm>

#define PLUGIN_NAME     "HNSM Maps"
#define PLUGIN_AUTHOR   "HNSM"

#define MAX_MAPS        96
#define TASK_MAPCFG     7500
#define TASK_CHANGE     7501

new g_szMap[MAX_MAPS][32];
new g_szCat[MAX_MAPS][24];
new Float:g_flRound[MAX_MAPS];
new g_iFreeze[MAX_MAPS];
new g_iFlash[MAX_MAPS];
new g_iSmoke[MAX_MAPS];
new g_iCount;
new g_iMapPage[33];
new g_iPick[33];
new g_iNom[33];
new g_iVotes[MAX_MAPS];
new g_iEdit[33];
new Float:g_flEditRound[33];
new g_iEditFreeze[33];
new g_iEditFlash[33];
new g_iEditSmoke[33];
new bool:g_bMapReg;

new Float:g_flDefRound[3] = {3.0, 2.5, 4.5};
new g_iDefFreeze[3] = {5, 5, 30};
new g_iDefFlash[3] = {1, 1, 2};
new g_iDefSmoke[3] = {1, 1, 1};

MapReg()
{
    if (g_bMapReg)
        return;
    register_menucmd(register_menuid("HnsMaps"), 1023, "MapsCmd");
    register_menucmd(register_menuid("HnsMapPick"), 1023, "MapPickCmd");
    register_menucmd(register_menuid("HnsMapSwitch"), 1023, "MapSwitchCmd");
    register_menucmd(register_menuid("HnsMapAdmin"), 1023, "MapAdminCmd");
    g_bMapReg = true;
}

public hnsm_maps_init()
{
    register_dictionary("hnsm.txt");

    register_clcmd("say /maps",      "Cmd_Maps");
    register_clcmd("say_team /maps", "Cmd_Maps");
    MapReg();

    LoadList();
}

public hnsm_maps_open(id)
{
    MapReg();
    g_iMapPage[id] = 0;
    MapsHome(id);
    return 1;
}

bool:MapStaff(id)
{
    return bool:(get_user_flags(id) & ADMIN_LEVEL_A);
}

MapsHome(id)
{
    new sz[384], iLen;
    iLen = formatex(sz, charsmax(sz), "\yMaps^n^n");
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r1. \w提名地图^n");
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r2. \y切换地图^n");
    if (MapStaff(id))
        iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r3. \r管理地图^n");
    else
        iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\d3. 管理地图^n");
    formatex(sz[iLen], charsmax(sz) - iLen, "^n\r0. \w返回");
    show_menu(id, MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_0, sz, -1, "HnsMaps");
}

public MapsCmd(id, key)
{
    if (!is_user_connected(id) || key == 9)
        return PLUGIN_HANDLED;
    if (key == 0)
    {
        g_iMapPage[id] = 1;
        g_iPick[id] = 0;
        MapList(id);
    }
    else if (key == 1)
    {
        if (!MapStaff(id))
        {
            ColorChat(id, BLUE, "^4[HNS]^1 你没有权限切换地图");
            MapsHome(id);
            return PLUGIN_HANDLED;
        }
        g_iMapPage[id] = 2;
        g_iPick[id] = -1;
        MapSwitch(id);
    }
    else if (key == 2)
    {
        if (!MapStaff(id))
        {
            ColorChat(id, BLUE, "^4[HNS]^1 你没有权限管理地图");
            MapsHome(id);
            return PLUGIN_HANDLED;
        }
        g_iMapPage[id] = 3;
        MapAdmin(id);
    }
    return PLUGIN_HANDLED;
}

MapList(id)
{
    new page = g_iPick[id];
    if (page < 0)
        page = 0;
    new pages = (g_iCount + 6) / 7;
    if (pages < 1)
        pages = 1;
    if (page >= pages)
        page = pages - 1;
    g_iPick[id] = page;
    new sz[512], iLen, iKeys = MENU_KEY_0;
    iLen = formatex(sz, charsmax(sz), "\y提名地图 \d[%d/%d]^n^n", page + 1, pages);
    new start = page * 7;
    for (new n = 0; n < 7 && start + n < g_iCount; n++)
    {
        new i = start + n;
        new col[4];
        copy(col, charsmax(col), equali(g_szCat[i], "skill") ? "\y" : "\w");
        iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r%d. %s%s \d[%s]^n", n + 1, col, g_szMap[i], g_szCat[i]);
        iKeys |= (1 << n);
    }
    if (pages > 1)
    {
        iLen += formatex(sz[iLen], charsmax(sz) - iLen, "^n\r8. \w上一页^n\r9. \w下一页^n");
        iKeys |= MENU_KEY_8|MENU_KEY_9;
    }
    formatex(sz[iLen], charsmax(sz) - iLen, "^n\r0. \w返回");
    show_menu(id, iKeys, sz, -1, "HnsMapPick");
}

public MapPickCmd(id, key)
{
    if (!is_user_connected(id))
        return PLUGIN_HANDLED;
    if (key == 9)
    {
        MapsHome(id);
        return PLUGIN_HANDLED;
    }
    new pages = (g_iCount + 6) / 7;
    if (pages < 1)
        pages = 1;
    if (key == 7)
    {
        if (g_iPick[id] > 0)
            g_iPick[id]--;
        MapList(id);
        return PLUGIN_HANDLED;
    }
    if (key == 8)
    {
        if (g_iPick[id] < pages - 1)
            g_iPick[id]++;
        MapList(id);
        return PLUGIN_HANDLED;
    }
    new idx = g_iPick[id] * 7 + key;
    if (idx < 0 || idx >= g_iCount)
        return PLUGIN_HANDLED;
    g_iNom[id] = idx + 1;
    g_iVotes[idx]++;
    ColorChat(0, BLUE, "^4[HNS]^1 %n 提名了 ^3%s", id, g_szMap[idx]);
    MapsHome(id);
    return PLUGIN_HANDLED;
}

MapSwitch(id)
{
    new sz[512], iLen, name[32];
    if (g_iPick[id] >= 0 && g_iPick[id] < g_iCount)
        copy(name, charsmax(name), g_szMap[g_iPick[id]]);
    else
        copy(name, charsmax(name), "未选择");
    new idx = g_iPick[id];
    new Float:fl = idx >= 0 ? g_flRound[idx] : g_flDefRound[0];
    new freeze = idx >= 0 ? g_iFreeze[idx] : g_iDefFreeze[0];
    new flash = idx >= 0 ? g_iFlash[idx] : g_iDefFlash[0];
    new smoke = idx >= 0 ? g_iSmoke[idx] : g_iDefSmoke[0];
    iLen = formatex(sz, charsmax(sz), "\y切换地图^n^n");
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r1. \w选择地图: %s%s^n^n", idx >= 0 ? "\y" : "\d", name);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r2. \w回合时间: \y%.1f^n", fl);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r3. \w冻结时间: \y%d^n", freeze);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r4. \w闪光弹: %s%d^n", flash ? "\y" : "\r", flash);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r5. \w烟雾弹: %s%d^n^n", smoke ? "\y" : "\r", smoke);
    if (idx >= 0 && hnsm_get_state() == HS_IDLE)
        iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r6. \r确认切换^n");
    else
        iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\d6. 确认切换^n");
    formatex(sz[iLen], charsmax(sz) - iLen, "^n\r0. \w返回");
    show_menu(id, MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_4|MENU_KEY_5|MENU_KEY_6|MENU_KEY_0, sz, -1, "HnsMapSwitch");
}

public MapSwitchCmd(id, key)
{
    if (!is_user_connected(id) || !MapStaff(id))
        return PLUGIN_HANDLED;
    if (key == 9)
    {
        MapsHome(id);
        return PLUGIN_HANDLED;
    }
    if (key == 0)
    {
        g_iMapPage[id] = 4;
        g_iEdit[id] = 0;
        MapList(id);
        return PLUGIN_HANDLED;
    }
    new idx = g_iPick[id];
    if (idx < 0 || idx >= g_iCount)
    {
        MapSwitch(id);
        return PLUGIN_HANDLED;
    }
    if (key == 1)
    {
        g_flRound[idx] += 0.5;
        if (g_flRound[idx] > 7.0)
            g_flRound[idx] = 1.5;
        ColorChat(id, BLUE, "^4[HNS]^1 回合时间: %.1f", g_flRound[idx]);
    }
    else if (key == 2)
    {
        g_iFreeze[idx] += 5;
        if (g_iFreeze[idx] > 30)
            g_iFreeze[idx] = 5;
        ColorChat(id, BLUE, "^4[HNS]^1 冻结时间: %d", g_iFreeze[idx]);
    }
    else if (key == 3)
    {
        g_iFlash[idx]++;
        if (g_iFlash[idx] > 4)
            g_iFlash[idx] = 0;
        ColorChat(id, BLUE, "^4[HNS]^1 闪光弹: %d", g_iFlash[idx]);
    }
    else if (key == 4)
    {
        g_iSmoke[idx]++;
        if (g_iSmoke[idx] > 5)
            g_iSmoke[idx] = 0;
        ColorChat(id, BLUE, "^4[HNS]^1 烟雾弹: %d", g_iSmoke[idx]);
    }
    else if (key == 5)
    {
        if (hnsm_get_state() != HS_IDLE)
        {
            ColorChat(id, BLUE, "^4[HNS]^1 比赛中不能换图");
            MapSwitch(id);
            return PLUGIN_HANDLED;
        }
        ColorChat(0, BLUE, "^4[HNS]^1 即将换到 ^3%s^1  回合 %.1f  冻结 %d  闪 %d  烟 %d", g_szMap[idx], g_flRound[idx], g_iFreeze[idx], g_iFlash[idx], g_iSmoke[idx]);
        new data[1];
        data[0] = idx;
        set_task(3.0, "Task_ChangeMap", TASK_CHANGE, data, sizeof data);
        return PLUGIN_HANDLED;
    }
    MapSwitch(id);
    return PLUGIN_HANDLED;
}

MapAdmin(id)
{
    new map[32], idx = -1;
    get_mapname(map, charsmax(map));
    for (new i = 0; i < g_iCount; i++)
    {
        if (equali(g_szMap[i], map))
        {
            idx = i;
            break;
        }
    }
    g_iEdit[id] = idx;
    new Float:fl = idx >= 0 ? g_flRound[idx] : get_cvar_float("hnsm_roundtime");
    new freeze = idx >= 0 ? g_iFreeze[idx] : get_cvar_num("hns_timer");
    new flash = idx >= 0 ? g_iFlash[idx] : get_cvar_num("hns_hiders_flashbangs");
    new smoke = idx >= 0 ? g_iSmoke[idx] : get_cvar_num("hns_hiders_smokegrenade");
    new cat[16];
    if (idx >= 0)
        copy(cat, charsmax(cat), g_szCat[idx]);
    else
        copy(cat, charsmax(cat), "无");
    new sz[512], iLen;
    iLen = formatex(sz, charsmax(sz), "\yMaps后台管理^n^n");
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r1. \y地图: %s^n", map);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r2. \y当前配置: %s^n^n", cat);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r3. \w地图时间: \y%.1f^n", fl);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r4. \w烟雾弹: %s%d^n", smoke ? "\y" : "\r", smoke);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r5. \w闪光弹: %s%d^n^n", flash ? "\y" : "\r", flash);
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r6. \w后台INI配置^n");
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r7. \wHNS护甲配置^n");
    iLen += formatex(sz[iLen], charsmax(sz) - iLen, "\r8. \r写入INI固定配置^n");
    formatex(sz[iLen], charsmax(sz) - iLen, "^n\r0. \w返回");
    show_menu(id, MENU_KEY_1|MENU_KEY_2|MENU_KEY_3|MENU_KEY_4|MENU_KEY_5|MENU_KEY_6|MENU_KEY_7|MENU_KEY_8|MENU_KEY_0, sz, -1, "HnsMapAdmin");
}

public MapAdminCmd(id, key)
{
    if (!is_user_connected(id) || !MapStaff(id))
        return PLUGIN_HANDLED;
    if (key == 9)
    {
        MapsHome(id);
        return PLUGIN_HANDLED;
    }
    new idx = g_iEdit[id];
    if (key == 1 && idx >= 0)
    {
        if (equali(g_szCat[idx], "default"))
            copy(g_szCat[idx], charsmax(g_szCat[]), "skill");
        else if (equali(g_szCat[idx], "skill"))
            copy(g_szCat[idx], charsmax(g_szCat[]), "boost");
        else
            copy(g_szCat[idx], charsmax(g_szCat[]), "default");
        ColorChat(id, BLUE, "^4[HNS]^1 当前配置: %s", g_szCat[idx]);
    }
    else if (key == 2 && idx >= 0)
    {
        g_flRound[idx] += 0.5;
        if (g_flRound[idx] > 7.0)
            g_flRound[idx] = 1.5;
        ColorChat(id, BLUE, "^4[HNS]^1 地图时间: %.1f", g_flRound[idx]);
    }
    else if (key == 3 && idx >= 0)
    {
        g_iSmoke[idx]++;
        if (g_iSmoke[idx] > 5)
            g_iSmoke[idx] = 0;
        ColorChat(id, BLUE, "^4[HNS]^1 烟雾弹: %d", g_iSmoke[idx]);
    }
    else if (key == 4 && idx >= 0)
    {
        g_iFlash[idx]++;
        if (g_iFlash[idx] > 4)
            g_iFlash[idx] = 0;
        ColorChat(id, BLUE, "^4[HNS]^1 闪光弹: %d", g_iFlash[idx]);
    }
    else if (key == 5)
    {
        g_iMapPage[id] = 5;
        g_iEdit[id] = 0;
        MapList(id);
        return PLUGIN_HANDLED;
    }
    else if (key == 6)
    {
        if (callfunc_begin("hnsm_armor_open", "hnsm_match.amxx") == 1)
        {
            callfunc_push_int(id);
            callfunc_end();
        }
        return PLUGIN_HANDLED;
    }
    else if (key == 7)
    {
        MapSave();
        ColorChat(id, BLUE, "^4[HNS]^1 已写入 maps.ini");
    }
    MapAdmin(id);
    return PLUGIN_HANDLED;
}

MapSave()
{
    new path[128];
    get_localinfo("amxx_configsdir", path, charsmax(path));
    format(path, charsmax(path), "%s/hnsm/maps.ini", path);
    new f = fopen(path, "wt");
    if (!f)
        return;
    fprintf(f, "; map roundtime freezetime flash smoke^n");
    new wrote[3];
    for (new sec = 0; sec < 3; sec++)
    {
        new name[16];
        if (sec == 1)
            copy(name, charsmax(name), "skill");
        else if (sec == 2)
            copy(name, charsmax(name), "boost");
        else
            copy(name, charsmax(name), "default");
        fprintf(f, "^n[%s]^n", name);
        for (new i = 0; i < g_iCount; i++)
        {
            if (!equali(g_szCat[i], name))
                continue;
            if (g_flRound[i] == g_flDefRound[sec] && g_iFreeze[i] == g_iDefFreeze[sec] && g_iFlash[i] == g_iDefFlash[sec] && g_iSmoke[i] == g_iDefSmoke[sec])
                fprintf(f, "%s^n", g_szMap[i]);
            else
                fprintf(f, "%s %.1f %d %d %d^n", g_szMap[i], g_flRound[i], g_iFreeze[i], g_iFlash[i], g_iSmoke[i]);
            wrote[sec]++;
        }
    }
    fclose(f);
}

LoadList()
{
    g_iCount = 0;
    new g_iSection, path[128], line[96];
    get_localinfo("amxx_configsdir", path, charsmax(path));
    format(path, charsmax(path), "%s/hnsm/maps.ini", path);

    new fp = fopen(path, "rt");
    if (!fp)
        return;

    while (!feof(fp) && g_iCount < MAX_MAPS)
    {
        fgets(fp, line, charsmax(line));
        trim(line);
        if (line[0] == EOS || line[0] == ';' || line[0] == '/' || line[0] == '#')
            continue;

        if (line[0] == '[')
        {
            new end = contain(line, "]");
            if (end > 1)
                line[end] = EOS;
            if (equali(line, "[skill"))
                g_iSection = 1;
            else if (equali(line, "[boost"))
                g_iSection = 2;
            else
                g_iSection = 0;
            continue;
        }

        new map[32], sRound[8], sFreeze[8], sFlash[8], sSmoke[8];
        parse(line, map, charsmax(map), sRound, charsmax(sRound), sFreeze, charsmax(sFreeze), sFlash, charsmax(sFlash), sSmoke, charsmax(sSmoke));
        if (!map[0] || map[0] == '[')
            continue;

        copy(g_szMap[g_iCount], charsmax(g_szMap[]), map);
        if (g_iSection == 1)
            copy(g_szCat[g_iCount], charsmax(g_szCat[]), "skill");
        else if (g_iSection == 2)
            copy(g_szCat[g_iCount], charsmax(g_szCat[]), "boost");
        else
            copy(g_szCat[g_iCount], charsmax(g_szCat[]), "default");

        g_flRound[g_iCount] = sRound[0] ? str_to_float(sRound) : g_flDefRound[g_iSection];
        g_iFreeze[g_iCount] = sFreeze[0] ? str_to_num(sFreeze) : g_iDefFreeze[g_iSection];
        g_iFlash[g_iCount] = sFlash[0] ? str_to_num(sFlash) : g_iDefFlash[g_iSection];
        g_iSmoke[g_iCount] = sSmoke[0] ? str_to_num(sSmoke) : g_iDefSmoke[g_iSection];
        g_iCount++;
    }
    fclose(fp);
    ApplyMapRules();
}

ApplyMapRules()
{
    new map[32], found = -1;
    get_mapname(map, charsmax(map));
    for (new i = 0; i < g_iCount; i++)
    {
        if (equali(g_szMap[i], map))
        {
            found = i;
            break;
        }
    }

    new Float:flRound = g_flDefRound[0];
    new freeze = g_iDefFreeze[0], flash = g_iDefFlash[0], smoke = g_iDefSmoke[0];
    if (found >= 0)
    {
        flRound = g_flRound[found];
        freeze = g_iFreeze[found];
        flash = g_iFlash[found];
        smoke = g_iSmoke[found];
    }
    set_cvar_float("hnsm_roundtime", flRound);
    set_cvar_num("hns_timer", freeze);
    set_cvar_num("hns_hiders_flashbangs", flash);
    set_cvar_num("hns_hiders_smokegrenade", smoke);
}

// ============================================================ /maps
public Cmd_Maps(id)
{
    if (g_iCount == 0)
    {
        hnsm_say(id, "NO_MAPS");
        return PLUGIN_HANDLED;
    }

    console_print(id, "^n=== HNSM MAPS ===");
    for (new i = 0; i < g_iCount; i++)
        console_print(id, "%2d. %-28s %s", i + 1, g_szMap[i], g_szCat[i]);

    hnsm_say(id, "MAPS_CONSOLE", g_iCount);

    if (hnsm_is_watcher(id) && hnsm_get_state() == HS_IDLE)
        ShowMapMenu(id);

    return PLUGIN_HANDLED;
}

ShowMapMenu(id)
{
    new menu = menu_create("\yChange map", "Map_Handler");
    new info[8], text[64];

    for (new i = 0; i < g_iCount; i++)
    {
        num_to_str(i, info, charsmax(info));
        if (g_szCat[i][0])
            formatex(text, charsmax(text), "%s \d[%s]", g_szMap[i], g_szCat[i]);
        else
            copy(text, charsmax(text), g_szMap[i]);
        menu_additem(menu, text, info);
    }

    menu_setprop(menu, MPROP_EXIT, MEXIT_ALL);
    menu_display(id, menu);
}

public Map_Handler(id, menu, item)
{
    if (item == MENU_EXIT)
    {
        menu_destroy(menu);
        return PLUGIN_HANDLED;
    }

    new info[8], access, cb;
    menu_item_getinfo(menu, item, access, info, charsmax(info), _, _, cb);
    menu_destroy(menu);

    new idx = str_to_num(info);
    if (!hnsm_is_watcher(id) || hnsm_get_state() != HS_IDLE || idx < 0 || idx >= g_iCount)
        return PLUGIN_HANDLED;

    hnsm_say(0, "MAP_CHANGING", g_szMap[idx]);

    new data[1];
    data[0] = idx;
    set_task(3.0, "Task_ChangeMap", TASK_CHANGE, data, sizeof data);
    return PLUGIN_HANDLED;
}

public Task_ChangeMap(data[])
{
    server_cmd("changelevel %s", g_szMap[data[0]]);
}

// ============================================================ per-map rules
public hnsm_state_changed(old_state, new_state)
{
    if (new_state == HS_KNIFE || new_state == HS_WAIT || new_state == HS_LIVE)
    {
        // run after the core has executed its own cfg, so map rules win
        remove_task(TASK_MAPCFG);
        set_task(0.3, "Task_MapCfg", TASK_MAPCFG, _, _, "", 0);
    }
}

public Task_MapCfg()
{
    new map[32], path[160];
    get_mapname(map, charsmax(map));
    get_localinfo("amxx_configsdir", path, charsmax(path));
    ApplyMapRules();
    format(path, charsmax(path), "%s/hnsm/maps/%s.cfg", path, map);

    if (!file_exists(path))
        return;

    server_cmd("exec addons/amxmodx/configs/hnsm/maps/%s.cfg", map);
    server_exec();

    // keep the client round clock equal to our timer after map rules changed it
    new st = hnsm_get_state();
    if (st == HS_WAIT || st == HS_LIVE)
        set_cvar_float("mp_roundtime", floatclamp(get_cvar_float("hnsm_roundtime"), 1.0, 9.0));
}
/* ============================================================================
 *  HNSM Tweaks - small extras taken from the public OpenHNS / GTR feature lists
 *
 *  - last hider supplies: when only one T is left alive in a live mix he gets
 *    extra grenades (hnsm_last_he / hnsm_last_flash / hnsm_last_smoke)
 *  - /showdmg   show the damage you deal (per player, default off)
 *  - /aa10 /aa100  watcher: set sv_airaccelerate to 10 / 100
 *  - /specall /ttall /ctall  watcher: move every player (only while no mix runs)
 *  - hider whistle: T holds +use, plays a sound every hnsm_whistle_time seconds
 * ========================================================================== */

#include <amxmodx>
#include <amxmisc>
#include <reapi>
#include <hnsm>

#define PLUGIN_NAME     "HNSM Tweaks"
#define PLUGIN_AUTHOR   "HNSM"

new g_pLastHe, g_pLastFlash, g_pLastSmoke;
new g_pWhistle, g_pWhistleTime, g_pWhistleSound, g_pLastPub;

new bool:g_bShowDmg[MAX_PLAYERS + 1];
new Float:g_flNextWhistle[MAX_PLAYERS + 1];
new bool:g_bLastGiven;
new TeamName:g_iPrevTeam[MAX_PLAYERS + 1];   // team before /np

public hnsm_tweaks_init()
{
    register_dictionary("hnsm.txt");

    g_pLastHe       = register_cvar("hnsm_last_he",      "0");
    g_pLastFlash    = register_cvar("hnsm_last_flash",   "1");
    g_pLastSmoke    = register_cvar("hnsm_last_smoke",   "1");
    g_pLastPub      = register_cvar("hnsm_last_pub",     "0");   // also in public rounds (no mix)
    g_pWhistle      = register_cvar("hnsm_whistle",      "1");
    g_pWhistleTime  = register_cvar("hnsm_whistle_time", "15.0");
    g_pWhistleSound = register_cvar("hnsm_whistle_sound", "buttons/bell1.wav");

    register_clcmd("say /showdmg",      "Cmd_ShowDmg");
    register_clcmd("say_team /showdmg", "Cmd_ShowDmg");
    register_clcmd("say /aa10",         "Cmd_Aa10");
    register_clcmd("say /aa100",        "Cmd_Aa100");
    register_clcmd("say /specall",      "Cmd_SpecAll");
    register_clcmd("say /ttall",        "Cmd_TtAll");
    register_clcmd("say /ctall",        "Cmd_CtAll");
    register_clcmd("say /bld",          "Cmd_Blend");
    register_clcmd("say /np",           "Cmd_NoPlay");
    register_clcmd("say /noplay",       "Cmd_NoPlay");
    register_clcmd("say /ip",           "Cmd_Play");
    register_clcmd("say /play",         "Cmd_Play");
    register_clcmd("say /blend",        "Cmd_Blend");

    RegisterHookChain(RG_CBasePlayer_Killed,     "RG_Killed_Post",   true);
    RegisterHookChain(RG_CBasePlayer_TakeDamage, "RG_Damage_Post",   true);
    RegisterHookChain(RG_CBasePlayer_PreThink,   "RG_PreThink_Post", true);
    RegisterHookChain(RG_CSGameRules_RestartRound, "RG_Restart_Post", true);
}

public hnsm_tweaks_precache()
{
    new snd[64];
    get_cvar_string("hnsm_whistle_sound", snd, charsmax(snd));
    if (!snd[0])
        copy(snd, charsmax(snd), "buttons/bell1.wav");
    precache_sound(snd);
}

public hnsm_tweaks_client_connect(id)
{
    g_bShowDmg[id] = false;
    g_flNextWhistle[id] = 0.0;
    g_iPrevTeam[id] = TEAM_UNASSIGNED;
}

// ============================================================ last hider supplies
public RG_Restart_Post()
{
    g_bLastGiven = false;
}

public RG_Killed_Post(victim, killer, gib)
{
    if (g_bLastGiven)
        return;

    new st = hnsm_get_state();
    if (st != HS_LIVE && !(st == HS_IDLE && get_pcvar_num(g_pLastPub) && !get_cvar_num("hnsm_cur_dm")))
        return;

    if (get_member(victim, m_iTeam) != TEAM_TERRORIST)
        return;

    new alive = 0, last = 0;
    for (new i = 1; i <= MaxClients; i++)
    {
        if (is_user_alive(i) && get_member(i, m_iTeam) == TEAM_TERRORIST)
        {
            alive++;
            last = i;
        }
    }

    if (alive != 1)
        return;

    g_bLastGiven = true;

    GiveGrenades(last, "weapon_hegrenade",  get_pcvar_num(g_pLastHe));
    GiveGrenades(last, "weapon_flashbang",  get_pcvar_num(g_pLastFlash));
    GiveGrenades(last, "weapon_smokegrenade", get_pcvar_num(g_pLastSmoke));
    hnsm_say(last, "TW_LAST_T");
}

GiveGrenades(id, const item[], count)
{
    for (new i = 0; i < count; i++)
        rg_give_item(id, item);
}

// ============================================================ /showdmg
public Cmd_ShowDmg(id)
{
    g_bShowDmg[id] = !g_bShowDmg[id];
    hnsm_say(id, g_bShowDmg[id] ? "TW_DMG_ON" : "TW_DMG_OFF");
    return PLUGIN_HANDLED;
}

public RG_Damage_Post(victim, inflictor, attacker, Float:damage, damageBits)
{
    if (attacker < 1 || attacker > MaxClients || attacker == victim)
        return;

    if (!g_bShowDmg[attacker] || damage < 1.0)
        return;

    set_hudmessage(255, 120, 0, -1.0, 0.45, 0, 0.0, 0.8, 0.0, 0.1, -1);
    show_hudmessage(attacker, "-%d", floatround(damage));
}

// ============================================================ air acceleration
public Cmd_Aa10(id)  { SetAa(id, 10);  return PLUGIN_HANDLED; }
public Cmd_Aa100(id) { SetAa(id, 100); return PLUGIN_HANDLED; }

SetAa(id, value)
{
    if (!hnsm_is_watcher(id))
    {
        hnsm_say(id, "NO_ACCESS");
        return;
    }

    server_cmd("sv_airaccelerate %d", value);
    hnsm_say(0, "TW_AA", value);
}

// ============================================================ move everybody
public Cmd_SpecAll(id) { MoveAll(id, TEAM_SPECTATOR); return PLUGIN_HANDLED; }
public Cmd_TtAll(id)   { MoveAll(id, TEAM_TERRORIST); return PLUGIN_HANDLED; }
public Cmd_CtAll(id)   { MoveAll(id, TEAM_CT);        return PLUGIN_HANDLED; }

MoveAll(id, TeamName:team)
{
    if (!hnsm_is_watcher(id))
    {
        hnsm_say(id, "NO_ACCESS");
        return;
    }

    if (hnsm_get_state() != HS_IDLE)
    {
        hnsm_say(id, "CANT_NOW");
        return;
    }

    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_hltv(i))
            continue;

        rg_set_user_team(i, team);
    }

    hnsm_say(0, "TW_MOVED");
}

// /np - step out to spectators, /ip - come back to the team you had
public Cmd_NoPlay(id)
{
    if (hnsm_get_state() != HS_IDLE || hnsm_get_team(id) != HT_NONE)
    {
        hnsm_say(id, "CANT_NOW");
        return PLUGIN_HANDLED;
    }

    new TeamName:t = get_member(id, m_iTeam);
    if (t != TEAM_TERRORIST && t != TEAM_CT)
        return PLUGIN_HANDLED;

    g_iPrevTeam[id] = t;
    rg_set_user_team(id, TEAM_SPECTATOR);
    hnsm_say(id, "TW_NP");
    return PLUGIN_HANDLED;
}

public Cmd_Play(id)
{
    if (hnsm_get_state() != HS_IDLE)
    {
        hnsm_say(id, "CANT_NOW");
        return PLUGIN_HANDLED;
    }

    if (get_member(id, m_iTeam) != TEAM_SPECTATOR)
        return PLUGIN_HANDLED;

    new TeamName:t = g_iPrevTeam[id];
    if (t != TEAM_TERRORIST && t != TEAM_CT)
        t = TEAM_CT;

    rg_set_user_team(id, t);
    hnsm_say(id, "TW_IP");
    return PLUGIN_HANDLED;
}

// /bld - shuffle everybody who is on a team into two even teams
public Cmd_Blend(id)
{
    if (!hnsm_is_watcher(id))
    {
        hnsm_say(id, "NO_ACCESS");
        return PLUGIN_HANDLED;
    }

    if (hnsm_get_state() != HS_IDLE)
    {
        hnsm_say(id, "CANT_NOW");
        return PLUGIN_HANDLED;
    }

    new ids[MAX_PLAYERS], n = 0;
    for (new i = 1; i <= MaxClients; i++)
    {
        if (!is_user_connected(i) || is_user_hltv(i))
            continue;

        new TeamName:t = get_member(i, m_iTeam);
        if (t == TEAM_TERRORIST || t == TEAM_CT)
            ids[n++] = i;
    }

    // Fisher-Yates shuffle
    for (new i = n - 1; i > 0; i--)
    {
        new j = random_num(0, i);
        new tmp = ids[i];
        ids[i] = ids[j];
        ids[j] = tmp;
    }

    for (new i = 0; i < n; i++)
        rg_set_user_team(ids[i], (i % 2) ? TEAM_CT : TEAM_TERRORIST);

    hnsm_say(0, "TW_BLEND");
    return PLUGIN_HANDLED;
}

// ============================================================ whistle
public RG_PreThink_Post(id)
{
    if (!get_pcvar_num(g_pWhistle) || !is_user_alive(id))
        return;

    if (get_member(id, m_iTeam) != TEAM_TERRORIST)
        return;

    if (!(get_entvar(id, var_button) & IN_USE))
        return;

    new Float:now = get_gametime();
    if (now < g_flNextWhistle[id])
        return;

    g_flNextWhistle[id] = now + get_pcvar_float(g_pWhistleTime);

    new snd[64];
    get_pcvar_string(g_pWhistleSound, snd, charsmax(snd));
    emit_sound(id, CHAN_VOICE, snd, VOL_NORM, ATTN_NORM, 0, PITCH_NORM);
}
/* ============================================================================
 *  HNSM Extras - small quality-of-life announcements
 *   - remaining-time warnings (60 / 30 / 10 s) during a live round
 *   - match point / tied-at-point notice at the start of a round
 *   - round result line with how long the hiders survived
 *   - short sounds for round end and match end (hnsm_sounds 0 disables)
 * ========================================================================== */

#include <amxmodx>
#include <reapi>
#include <hnsm>

new g_pSounds, g_pRoundTime;
new bool:g_bWarned[3];

public hnsm_extras_init()
{
    register_dictionary("hnsm.txt");

    g_pSounds    = register_cvar("hnsm_sounds", "1");
    g_pRoundTime = get_cvar_pointer("hnsm_roundtime");

    set_task(1.0, "Task_Tick", 0, _, _, "b");
}

PlaySound(const snd[])
{
    if (!get_pcvar_num(g_pSounds))
        return;
    client_cmd(0, "spk ^"%s^"", snd);
}

public hnsm_round_start(round, t_team)
{
    g_bWarned[0] = g_bWarned[1] = g_bWarned[2] = false;

    new need = hnsm_get_winscore();
    new a = hnsm_get_score(HT_A), b = hnsm_get_score(HT_B);

    if (a == need - 1 && b == need - 1)
        hnsm_say(0, "EX_DECIDER");
    else if (a == need - 1 || b == need - 1)
    {
        new name[32];
        hnsm_get_team_name(a > b ? HT_A : HT_B, name, charsmax(name));
        hnsm_say(0, "EX_MATCHPOINT", name);
    }
}

public Task_Tick()
{
    if (hnsm_get_state() != HS_LIVE || !g_pRoundTime)
        return;

    new total = floatround(get_pcvar_float(g_pRoundTime) * 60.0);
    new left  = total - hnsm_get_round_time();

    new idx = -1;
    if (left <= 10 && left > 0)       idx = 2;
    else if (left <= 30 && left > 10) idx = 1;
    else if (left <= 60 && left > 30) idx = 0;

    if (idx < 0 || g_bWarned[idx])
        return;

    g_bWarned[idx] = true;
    // only announce the threshold we are actually crossing
    hnsm_say(0, "EX_TIMELEFT", idx == 0 ? 60 : (idx == 1 ? 30 : 10));
    if (idx == 2)
        PlaySound("fvox/blip.wav");
}

public hnsm_round_end(round, winner_team, bool:t_won, elapsed)
{
    if (winner_team == HT_NONE)
        return;

    new name[32], m[16];
    hnsm_get_team_name(winner_team, name, charsmax(name));
    hnsm_fmt_time(elapsed, m, charsmax(m));
    hnsm_say(0, "EX_ROUNDRESULT", name, t_won ? "T" : "CT", m);
    PlaySound("buttons/bell1.wav");
}

public hnsm_match_end(winner_team, bool:surrender)
{
    PlaySound("ambience/xtal_down1.wav");
}

public plugin_init()
{
    register_plugin("HNSM Tools", HNSM_VERSION, "HNSM");
    hnsm_maps_init();
    hnsm_tweaks_init();
    hnsm_extras_init();
}

public plugin_precache()
{
    hnsm_tweaks_precache();
}

public plugin_cfg()
{
    new file[128];
    get_configsdir(file, charsmax(file));
    format(file, charsmax(file), "%s/hnsm/tweaks.cfg", file);
    if (file_exists(file))
        server_cmd("exec %s", file);
}

public client_connect(id)
{
    hnsm_tweaks_client_connect(id);
}
