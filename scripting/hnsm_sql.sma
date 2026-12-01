#include <amxmodx>
#include <sqlx>

#define HNSM_SQL_PLUGIN
#include <hnsm_sql>

#define PLUGIN "HNSM SQL"
#define VERSION "1.0"
#define AUTHOR "HNSM"

new Handle:g_hTuple;
new bool:g_bReady;
new bool:g_bOwn;
new g_pHost, g_pUser, g_pPass, g_pDb;

public plugin_init()
{
	register_plugin(PLUGIN, VERSION, AUTHOR);
	g_pHost = register_cvar("hnsm_sql_host", "127.0.0.1");
	g_pUser = register_cvar("hnsm_sql_user", "root");
	g_pPass = register_cvar("hnsm_sql_pass", "");
	g_pDb = register_cvar("hnsm_sql_db", "hns");
	register_concmd("hnsm_sql_reload", "CmdReload", ADMIN_CFG);
}

public plugin_cfg()
{
	set_task(1.0, "taskSqlTry");
}

public plugin_end()
{
	if (g_bOwn && g_hTuple != Empty_Handle)
		SQL_FreeHandle(g_hTuple);
	g_hTuple = Empty_Handle;
	g_bReady = false;
}

public plugin_natives()
{
	register_library("hnsm_sql");
	register_native("hnsm_sql_ready", "NativeReady");
	register_native("hnsm_sql_tuple", "NativeTuple");
	register_native("hnsm_sql_query", "NativeQuery");
}

public CmdReload()
{
	if (g_bOwn && g_hTuple != Empty_Handle)
		SQL_FreeHandle(g_hTuple);
	g_hTuple = Empty_Handle;
	g_bReady = false;
	g_bOwn = false;
	SqlConnect();
	return PLUGIN_HANDLED;
}

public bool:NativeReady()
{
	return g_bReady;
}

public NativeTuple()
{
	return _:g_hTuple;
}

public NativeQuery()
{
	if (!g_bReady || g_hTuple == Empty_Handle)
		return 0;
	new query[768], handler[64], data[8], len;
	get_string(1, query, charsmax(query));
	get_string(2, handler, charsmax(handler));
	len = get_param(4);
	if (len > 8)
		len = 8;
	if (len > 0)
		get_array(3, data, len);
	SQL_ThreadQuery(g_hTuple, handler, query, data, len);
	return 1;
}

#include <hnsm/sql_connect.otc>
