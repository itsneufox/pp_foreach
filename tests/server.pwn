// Run by run.py. Tests the built-in iterators on a live server, together with a filterscript.
#include "server.inc"

new failures, step, npcs[3], seenOnDisconnect;

main() {}

stock Check(bool:condition, const description[])
{
    if (condition) return;
    failures++;
    printf("FAIL: %s", description);
}

stock CompareBoth(const moment[])
{
    failures += CompareWithServer("gamemode", moment);
    failures += CallRemoteFunction("FS_Compare", "s", moment);
}

public OnGameModeInit()
{
    AddStaticVehicle(411, 0.0, 0.0, 3.0, 0.0, 1, 1);
    AddStaticVehicleEx(411, 5.0, 0.0, 3.0, 0.0, 1, 1, -1);
    CreateVehicle(411, 9.0, 0.0, 3.0, 0.0, 1, 1, -1);
    CreateActor(1, 0.0, 0.0, 3.0, 0.0);
    CreateActor(1, 5.0, 0.0, 3.0, 0.0);
    Check(Iter_Count(Vehicle) == 3 && Iter_Count(Actor) == 2, "vehicles and actors are added");

    // The server creates three carriages for a train, and destroys them with it.
    new train = AddStaticVehicle(538, 0.0, 50.0, 3.0, 0.0, 1, 1), valid;
    for (new i = 1; i < MAX_VEHICLES; i++)
    {
        Check(Iter_Contains(Vehicle, i) == IsValidVehicle(i), "train carriages are added");
        valid += _:IsValidVehicle(i);
    }
    Check(valid == 7 && Iter_Count(Vehicle) == 7, "number of vehicles with a train");
    DestroyVehicle(train);
    for (new i = 1; i < MAX_VEHICLES; i++) Check(Iter_Contains(Vehicle, i) == IsValidVehicle(i), "train carriages are removed");
    Check(Iter_Count(Vehicle) == 3, "number of vehicles without the train");
    SetTimer("Step", 200, true);
    return 1;
}

public OnPlayerConnect(playerid)
{
    Check(Iter_Contains(Bot, playerid) && Iter_Contains(Character, playerid) && !Iter_Contains(Player, playerid), "NPC is in Bot during OnPlayerConnect");
    return 1;
}

public OnPlayerDisconnect(playerid, reason)
{
    if (Iter_Contains(Bot, playerid) && Iter_Contains(Character, playerid)) seenOnDisconnect++;
    return 1;
}

forward Step();
public Step()
{
    // The gamemode is restarted once. A file tells the second run apart.
    new bool:restarted = bool:fexist("restarted");
    switch (++step)
    {
        case 1:
        {
            if (restarted) step = 100, CompareBoth("after the restart");
            else for (new i, name[24]; i < sizeof npcs; i++)
            {
                format(name, sizeof name, "Foreach_%d", i);
                npcs[i] = NPC_Create(name);
            }
        }
        case 2:
        {
            Check(Iter_Count(Bot) == 3, "every NPC is in Bot");
            CompareWithServer("gamemode", "with NPCs");
            SendRconCommand("loadfs server_filterscript");
        }
        case 3:
        {
            CompareBoth("after loading the filterscript");
            CallRemoteFunction("FS_Create", "");
            CreateVehicle(411, 20.0, 0.0, 3.0, 0.0, 1, 1, -1);
            CompareBoth("after creating in both scripts");
            NPC_Destroy(npcs[1]);
        }
        case 4:
        {
            Check(seenOnDisconnect == 1, "NPC is still in Bot during OnPlayerDisconnect");
            CompareBoth("after an NPC left");
            // Removing the current one inside the loop.
            new destroyed;
            foreach (new i : Vehicle) if (i % 2) DestroyVehicle(i), destroyed++;
            Check(destroyed > 1, "loop continues after destroying a vehicle");
            foreach (new i : Actor) DestroyActor(i);
            Check(!Iter_Count(Actor), "every actor is destroyed in one loop");
            foreach (new i : Bot) Kick(i);
        }
        case 6:
        {
            Check(!Iter_Count(Bot) && !Iter_Count(Character), "every NPC is kicked in one loop");
            CompareBoth("after destroying and kicking");
            CreateVehicle(411, 20.0, 0.0, 3.0, 0.0, 1, 1, -1);
            CreateVehicle(411, 30.0, 0.0, 3.0, 0.0, 1, 1, -1);
            CreateVehicle(411, 40.0, 0.0, 3.0, 0.0, 1, 1, -1);
            CreateVehicle(411, 50.0, 0.0, 3.0, 0.0, 1, 1, -1);
            CompareBoth("before the restart");
            if (failures) { Finish(); return 1; }
            fclose(fopen("restarted", io_write));
            SendRconCommand("gmx");
        }
        case 102:
        {
            Finish();
        }
    }
    return 1;
}

stock Finish()
{
    printf("PP_FOREACH_TEST_RESULT failures=%d", failures);
    SendRconCommand("exit");
}
