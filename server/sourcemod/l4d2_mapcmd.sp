#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>

public Plugin myinfo =
{
    name = "L4D2 Map List",
    author = "l4d2-serve",
    description = "Chat command !maps to list playable starting maps",
    version = "1.1",
    url = ""
};

static const char g_OfficialMaps[][] =
{
    "c1m1_hotel", "c2m1_highway", "c3m1_plankcountry", "c4m1_milltown_a",
    "c5m1_waterfront", "c6m1_riverbank", "c7m1_docks", "c8m1_apartment",
    "c9m1_alleys", "c10m1_caves", "c11m1_greenhouse", "c12m1_hilltop",
    "c13m1_alpinecreek", "c14m1_junkyard"
};

public void OnPluginStart()
{
    // !map <name> itself comes from SourceMod basecommands (admin flag: changemap).
    RegConsoleCmd("sm_maps", CmdMaps, "List available starting maps");
}

Action CmdMaps(int client, int args)
{
    char buf[512];
    buf[0] = '\0';
    for (int i = 0; i < sizeof(g_OfficialMaps); i++)
    {
        StrCat(buf, sizeof(buf), g_OfficialMaps[i]);
        StrCat(buf, sizeof(buf), " ");
    }
    ReplyToCommand(client, "[map] official: %s", buf);
    ReplyToCommand(client, "[map] custom:   min_m1 min_m2 min_m3 min_m4");
    ReplyToCommand(client, "[map] usage:    !map <mapname>  (admin)");
    return Plugin_Handled;
}
