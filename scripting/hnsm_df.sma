#include <amxmodx>
#include <sqlx>
#include <colorchat>

#define HNSM_DF_PLUGIN
#include <hnsm>
#include <hnsm_sql>
#include <hnsm_df>

#define PLUGIN "HNSM DF"
#define VERSION "1.0"
#define AUTHOR "HNSM"

public plugin_init()
{
	register_plugin(PLUGIN, VERSION, AUTHOR);
	register_clcmd("say /df", "CmdDf");
	register_clcmd("say_team /df", "CmdDf");
	register_clcmd("say /pts", "CmdDf");
	register_clcmd("say_team /pts", "CmdDf");
}

#include <hnsm/df_score.otc>

public plugin_natives()
{
	register_library("hnsm_df");
	register_native("hnsm_df_get", "NativeGet");
	register_native("hnsm_df_wins", "NativeWins");
	register_native("hnsm_df_loss", "NativeLoss");
	register_native("hnsm_df_rate", "NativeRate");
	register_native("hnsm_df_open", "NativeOpen");
}

public CmdDf(id)
{
	DfMenu(id);
	return PLUGIN_HANDLED;
}

public NativeGet()
{
	return g_iDf[get_param(1)];
}

public NativeWins()
{
	return g_iWins[get_param(1)];
}

public NativeLoss()
{
	return g_iLoss[get_param(1)];
}

public NativeRate()
{
	new id = get_param(1), len = get_param(3), rate[16];
	DfRate(id, rate, charsmax(rate));
	set_string(2, rate, len);
	return 1;
}

public NativeOpen()
{
	DfMenu(get_param(1));
	return 1;
}
