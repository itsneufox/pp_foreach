// Shared by server.pwn and server_filterscript.pwn: compares the built-in iterators with the server.
#include <open.mp>
#include <pp_foreach>

stock CompareWithServer(const script[], const moment[])
{
    new problems;
    for (new i; i < MAX_PLAYERS; i++)
    {
        new bool:connected = IsPlayerConnected(i), bool:npc = connected && IsPlayerNPC(i);
        if (Iter_Contains(Character, i) != connected) problems++;
        if (Iter_Contains(Bot, i) != npc || Iter_Contains(NPC, i) != npc) problems++;
        if (Iter_Contains(Player, i) != (connected && !npc)) problems++;
    }
    for (new i; i < MAX_VEHICLES; i++) if (Iter_Contains(Vehicle, i) != IsValidVehicle(i)) problems++;
    for (new i; i < MAX_ACTORS; i++) if (Iter_Contains(Actor, i) != IsValidActor(i)) problems++;
    if (problems) printf("FAIL: %s differs from the server %s (%d)", script, moment, problems);
    printf("%s %s: %d bots, %d vehicles, %d actors", script, moment, Iter_Count(Bot), Iter_Count(Vehicle), Iter_Count(Actor));
    return problems;
}
