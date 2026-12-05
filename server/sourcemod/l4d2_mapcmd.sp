#pragma semicolon 1
#pragma newdecls required

#include <sourcemod>

public Plugin myinfo =
{
    name = "L4D2 Map Commands",
    author = "yanshui233 server",
    description = "Chat map switching: !maps / !map <name>",
    version = "1.0",
    url = ""
};

ConVar g_cvPublic;

static const char g_OfficialMaps[][] =
{
    "c1m1_hotel",          // 死亡中心
    "c2m1_highway",        // 黑色嘉年华
    "c3m1_plankcountry",   // 沼泽激战
    "c4m1_milltown_a",     // 暴风骤雨
    "c5m1_waterfront",     // 教区
    "c6m1_riverbank",      // 消逝
    "c7m1_docks",          // 牺牲
    "c8m1_apartment",      // 毫不留情
    "c9m1_alleys",         // 短暂时刻
    "c10m1_caves",         // 死亡丧钟
    "c11m1_greenhouse",    // 寂静时分
    "c12m1_hilltop",       // 血腥收获
    "c13m1_alpinecreek",   // 冷流
    "c14m1_junkyard"       // 最后一战
};

static const char g_CustomMaps[][] =
{
    "min_m1",
    "min_m2",
    "min_m3",
    "min_m4"
};

public void OnPluginStart()
{
    g_cvPublic = CreateConVar("sm_mapcmd_public", "0", "1 = 任何玩家都能用 !map 换图", FCVAR_NOTIFY, true, 0.0, true, 1.0);
    AutoExecConfig(true, "l4d2_mapcmd");

    RegConsoleCmd("sm_maps", CmdMaps, "列出可用的起始地图");
    RegConsoleCmd("sm_map", CmdMap, "!map <地图名> 切换地图");
    RegAdminCmd("sm_mapx", CmdMap, ADMFLAG_CHANGEMAP, "sm_mapx <地图名> 切换地图");
}

bool CanChange(int client)
{
    if (client == 0)
        return true;
    if (GetUserFlagBits(client) & ADMFLAG_CHANGEMAP)
        return true;
    return g_cvPublic.BoolValue;
}

Action CmdMap(int client, int args)
{
    if (args < 1)
    {
        ReplyToCommand(client, "[地图] 用法: !map <地图名>   例如 !map c2m1_highway 或 !map min_m1");
        ReplyToCommand(client, "[地图] 输入 !maps 查看全部地图名");
        return Plugin_Handled;
    }

    if (!CanChange(client))
    {
        ReplyToCommand(client, "[地图] 只有管理员能换图。");
        return Plugin_Handled;
    }

    char map[64];
    GetCmdArg(1, map, sizeof(map));
    ServerCommand("changelevel %s", map);
    ReplyToCommand(client, "[地图] 正在切换到 %s ...", map);
    return Plugin_Handled;
}

Action CmdMaps(int client, int args)
{
    ReplyToCommand(client, "[地图] 官方战役起始图:");
    char buf[512];
    buf[0] = '\0';
    for (int i = 0; i < sizeof(g_OfficialMaps); i++)
    {
        StrCat(buf, sizeof(buf), g_OfficialMaps[i]);
        StrCat(buf, sizeof(buf), " ");
    }
    ReplyToCommand(client, "[地图] %s", buf);

    buf[0] = '\0';
    for (int i = 0; i < sizeof(g_CustomMaps); i++)
    {
        StrCat(buf, sizeof(buf), g_CustomMaps[i]);
        StrCat(buf, sizeof(buf), " ");
    }
    ReplyToCommand(client, "[地图] 三方图 极简主义: %s", buf);
    ReplyToCommand(client, "[地图] 用法: !map <地图名>");
    return Plugin_Handled;
}
