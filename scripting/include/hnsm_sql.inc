#if defined _hnsm_sql_included
	#endinput
#endif
#define _hnsm_sql_included

#if !defined HNSM_SQL_PLUGIN
	#pragma reqlib hnsm_sql
#endif

native bool:hnsm_sql_ready();
native Handle:hnsm_sql_tuple();
native hnsm_sql_query(const query[], const handler[], data[] = "", len = 0);
