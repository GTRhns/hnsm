#if defined _hnsm_df_included
	#endinput
#endif
#define _hnsm_df_included

#if !defined HNSM_DF_PLUGIN
	#pragma reqlib hnsm_df
#endif

native hnsm_df_get(id);
native hnsm_df_wins(id);
native hnsm_df_loss(id);
native hnsm_df_rate(id, dest[], len);
native hnsm_df_open(id);
