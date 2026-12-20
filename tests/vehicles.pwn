// Players in vehicles. tests.py lets real players get in and out, and compares them with the answers here.
#include <open.mp>
#include <pp_foreach>

#define VEHICLES 4

new vehicles[VEHICLES], bot, bool:loud;

main() {}

public OnGameModeInit()
{
    AddPlayerClass(0, 0.0, 0.0, 3.0, 0.0);
    for (new i; i < VEHICLES; i++) vehicles[i] = CreateVehicle(437, 4.0 * i, 0.0, 3.0, 0.0, 1, 1, -1);
    bot = NPC_Create("Vehicle_Bot");
    return 1;
}

public OnPlayerStateChange(playerid, PLAYER_STATE:newstate, PLAYER_STATE:oldstate)
{
    if (loud) SendClientMessage(playerid, -1, "state %d", _:newstate);
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    // The player is still in the vehicle here.
    foreach (new i : PlayerInVehicle[GetPlayerVehicleID(playerid)]) if (i == playerid) printf("left from a vehicle: %d", playerid);
    return 1;
}

stock Answer(playerid, number)
{
    // Every vehicle id, also ones that don't exist.
    new text[144];
    format(text, sizeof text, "answer %d", number);
    for (new v = -1; v < MAX_VEHICLES; v++)
    {
        new bool:any, last = -1;
        foreach (new i : PlayerInVehicle[v])
        {
            if (i <= last) printf("FAIL: order in vehicle %d", v);
            last = i;
            format(text, sizeof text, "%s%c%d", text, any ? ',' : ' ', i);
            any = true;
        }
        if (any) format(text, sizeof text, "%s@%d", text, v);
    }
    SendClientMessage(playerid, -1, text);
}

public OnPlayerCommandText(playerid, cmdtext[])
{
    new a, b, c, count;
    new word = strfind(cmdtext, " ");
    if (word != -1)
    {
        a = strval(cmdtext[word + 1]);
        new next = strfind(cmdtext, " ", false, word + 1);
        if (next != -1)
        {
            b = strval(cmdtext[next + 1]);
            next = strfind(cmdtext, " ", false, next + 1);
            if (next != -1) c = strval(cmdtext[next + 1]);
        }
    }
    if (!strcmp(cmdtext, "/all", false, 4)) Answer(playerid, a);
    else if (!strcmp(cmdtext, "/put", false, 4)) PutPlayerInVehicle(a, b, c);
    else if (!strcmp(cmdtext, "/botid")) SendClientMessage(playerid, -1, "%d", bot);
    else if (!strcmp(cmdtext, "/bot", false, 4)) NPC_PutInVehicle(bot, a, b);
    else if (!strcmp(cmdtext, "/new", false, 4)) SendClientMessage(playerid, -1, "new %d", CreateVehicle(437, 0.0, 0.0, 3.0, 0.0, 1, 1, -1));
    else if (!strcmp(cmdtext, "/destroy", false, 8)) DestroyVehicle(a);
    else if (!strcmp(cmdtext, "/loud", false, 5)) loud = true;
    else if (!strcmp(cmdtext, "/move", false, 5))
    {
        // Moves everybody out of this player's vehicle. That changes the index of the loop.
        foreach (new i : PlayerInVehicle[GetPlayerVehicleID(playerid)]) PutPlayerInVehicle(i, a, ++count);
        SendClientMessage(playerid, -1, "moved %d", count);
    }
    else if (!strcmp(cmdtext, "/crush", false, 6))
    {
        // Destroys the vehicle in the loop.
        foreach (new i : PlayerInVehicle[a]) DestroyVehicle(a), count++;
        SendClientMessage(playerid, -1, "crushed %d", count);
    }
    else if (!strcmp(cmdtext, "/kickall", false, 8))
    {
        foreach (new i : PlayerInVehicle[a]) Kick(i), count++;
        SendClientMessage(playerid, -1, "kicked %d", count);
    }
    else if (!strcmp(cmdtext, "/forms", false, 6))
    {
        // Every way to write it, with break, continue and a loop inside another one.
        new sum, index = a;
        foreach (PlayerInVehicle[a], i) sum += 1;
        foreach (new WEAPON:i : PlayerInVehicle[a]) sum += _:i >= 0 ? 10 : 0;
        foreach(new i:PlayerInVehicle[index++])sum += 100;
        foreach (new i : PlayerInVehicle[a]) foreach (new j : PlayerInVehicle[a]) { if (i == j) continue; sum += 1000; }
        foreach (new i : PlayerInVehicle[a]) { if (i >= 0) { sum += 100000; break; } }
        SendClientMessage(playerid, -1, "forms %d %d", sum, index - a);
    }
    else if (!strcmp(cmdtext, "/seats", false, 6))
    {
        // What the server's own functions say.
        for (new seat; seat < 9; seat++) if (GetVehicleOccupant(a, seat) != INVALID_PLAYER_ID) count++;
        SendClientMessage(playerid, -1, "seats %d count %d", count, CountVehicleOccupants(a));
    }
    return 1;
}
