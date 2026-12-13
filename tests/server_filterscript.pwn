// Loaded and unloaded by server.pwn.
#include "server.inc"

main() {}

forward FS_Compare(const moment[]);
public FS_Compare(const moment[]) return CompareWithServer("filterscript", moment);

forward FS_Create();
public FS_Create()
{
    CreateVehicle(560, 10.0, 0.0, 3.0, 0.0, 1, 1, -1);
    CreateActor(2, 10.0, 0.0, 3.0, 0.0);
    return 1;
}
