// pp_foreach v1.0.0 - loop over players, vehicles, actors and your own iterators.
//
// An iterator is a list of unique numbers from 0 to its size - 1, always in ascending order:
//
//   new Iterator:Admins<MAX_PLAYERS>;
//   Iter_Add(Admins, playerid);
//   foreach (new i : Admins) { ... }

#if defined _pp_foreach_included
	#endinput
#endif
#define _pp_foreach_included

#if defined _INC_y_iterate || defined _FOREACH_LOCAL_VERSION || defined _FOREACH_INC_TEST
	#error pp_foreach replaces foreach and y_iterate: include only one of them
#endif

#include <open.mp>
#include <PawnPlus>

// Define PP_FOREACH_NO_PLAYERS, PP_FOREACH_NO_VEHICLES or PP_FOREACH_NO_ACTORS before
// including pp_foreach to leave out those built-in iterators.

#define ITER_NONE (-1)
#define INVALID_ITERATOR_SLOT (-1)

// ---------------------------------------------------------------------------
// Storage
// ---------------------------------------------------------------------------

// `Iterator:Name<10>` declares the count `pp_c@Name`, the first value + 1 `pp_h@Name` and
// the links `pp_a@Name[10]`. The prefixes also work for arrays: `Name[5]` becomes `pp_a@Name[5]`.
//
// The link of a value is:
//
//   > 0   the next value (which can't be 0, since that is always the first one)
//   0     not in the iterator
//   -1    in the iterator, and the last value
//   -2    removed, and there was no value after it
//   < -2  removed: -2 - (the value after it), so that loops can continue from here
//
// This way everything starts out as 0, and no iterator has to be initialised.
#define Iterator:%0<%1> pp_c@%0,pp_h@%0,pp_a@%0[%1]
#define IteratorArray:%0<%1> Iterator:%0<%1>

// Strip spaces from the generated names.
#define pp_c@%0\32; pp_c@
#define pp_h@%0\32; pp_h@
#define pp_a@%0\32; pp_a@

// ---------------------------------------------------------------------------
// Functions
// ---------------------------------------------------------------------------

#define Iter_Add(%0,%1) PP_IterAdd(pp_c@%0,pp_h@%0,pp_a@%0,%1)
#define Iter_Remove(%0,%1) PP_IterRemove(pp_c@%0,pp_h@%0,pp_a@%0,%1)
#define Iter_SafeRemove(%0,%1,%2) PP_IterSafeRemove(pp_c@%0,pp_h@%0,pp_a@%0,%1,%2)
#define Iter_Contains(%0,%1) PP_IterContains(pp_a@%0,%1)
#define Iter_Count(%0) (pp_c@%0)
#define Iter_Clear(%0) PP_IterClear(pp_c@%0,pp_h@%0,pp_a@%0)
#define Iter_Init(%0) PP_IterInit(pp_c@%0,pp_h@%0,pp_a@%0)
#define Iter_Free(%0) PP_IterFree(pp_a@%0)
#define Iter_Alloc(%0) PP_IterAlloc(pp_c@%0,pp_h@%0,pp_a@%0)
#define Iter_Random(%0) PP_IterRandom(pp_c@%0,pp_h@%0,pp_a@%0)
#define Iter_First(%0) (pp_h@%0-1)
#define Iter_Last(%0) PP_IterPrev(pp_a@%0,-1)
#define Iter_Next(%0,%1) PP_IterNext(pp_h@%0,pp_a@%0,%1)
#define Iter_Prev(%0,%1) PP_IterPrev(pp_a@%0,%1)
#define Iter_Begin(%0) (-1)
#define Iter_End(%0) (-1)

stock bool:PP_IterContains(const links[], value, size = sizeof links)
{
	return 0 <= value < size && links[value] && links[value] > -2;
}

// The last value before `value`, or -1.
stock PP_IterBefore(head, const links[], value)
{
	if (!head || head > value) return -1;
	while (!links[--value] || links[value] < -1) {}
	return value;
}

stock bool:PP_IterAdd(&count, &head, links[], value, size = sizeof links)
{
	if (!(0 <= value < size) || (links[value] && links[value] > -2)) return false;

	new before = PP_IterBefore(head, links, value);
	if (before == -1)
	{
		links[value] = head ? head - 1 : -1;
		head = value + 1;
	}
	else
	{
		links[value] = links[before];
		links[before] = value;
	}
	count++;
	return true;
}

stock bool:PP_IterRemove(&count, &head, links[], value, size = sizeof links)
{
	if (!PP_IterContains(links, value, size)) return false;

	new before = PP_IterBefore(head, links, value), next = links[value];
	if (before == -1) head = next + 1;
	else links[before] = next;
	links[value] = next == -1 ? -2 : -2 - next;
	count--;
	return true;
}

// Other libraries need this to remove the current value of a loop, and change `current` to
// the value before it. Here the loop can just continue from the removed value.
stock bool:PP_IterSafeRemove(&count, &head, links[], value, &current, size = sizeof links)
{
	if (!PP_IterRemove(count, head, links, value, size)) return false;
	current = value;
	return true;
}

stock PP_IterClear(&count, &head, links[], size = sizeof links)
{
	// Not 0, so that a loop that is still running ends.
	for (new i; i < size; i++) links[i] = -2;
	count = head = 0;
}

stock PP_IterInit(counts[], heads[], links[][], iterators = sizeof links, size = sizeof links[])
{
	for (new i; i < iterators; i++) PP_IterClear(counts[i], heads[i], links[i], size);
}

stock PP_IterFree(const links[], size = sizeof links)
{
	for (new i; i < size; i++)
	{
		if (!links[i] || links[i] < -1) return i;
	}
	return -1;
}

stock PP_IterAlloc(&count, &head, links[], size = sizeof links)
{
	new value = PP_IterFree(links, size);
	if (value != -1) PP_IterAdd(count, head, links, value, size);
	return value;
}

stock PP_IterRandom(count, head, const links[])
{
	if (count <= 0) return -1;
	new value = head - 1;
	for (new i = random(count); i > 0; i--) value = links[value];
	return value;
}

// The next value, or -1. `value` itself doesn't have to be in the iterator.
stock PP_IterNext(head, const links[], value, size = sizeof links)
{
	if (value < 0) return head - 1;
	if (PP_IterContains(links, value, size)) return links[value];
	while (++value < size)
	{
		if (links[value] && links[value] > -2) return value;
	}
	return -1;
}

// The previous value, or -1. Use -1 as `value` to get the last one.
stock PP_IterPrev(const links[], value, size = sizeof links)
{
	if (value < 0 || value > size) value = size;
	while (--value >= 0)
	{
		if (links[value] && links[value] > -2) return value;
	}
	return -1;
}

// Only called by loops, after the last value or when the current value was removed.
stock PP_IterResume(const links[], link)
{
	while (link < -2)
	{
		// Follow the values after the removed ones, until one is still there.
		new value = -2 - link;
		link = links[value];
		if (link && link > -2) return value;
	}
	return -1;
}

// ---------------------------------------------------------------------------
// foreach
// ---------------------------------------------------------------------------

// foreach (new i : Name)        foreach (new Tag:i : Name)      foreach (i : Name)
// foreach (new i : Name[x])     foreach (new i : Reverse(Name)) foreach (Name, i)
//
// The macros below try each form in turn. When one doesn't match, the name that is
// left behind is still valid there: `new`, or a tag in front of an expression.
//
// A new variable gets two loops, because that is the fastest:
//
//   for (new i = first; i >= 0; i = resume) for (; i >= 0; i = next) { ... }
//
// The inner one does all the work, and ends at any negative link. The outer one then continues
// if that was because the current value was removed. After a `break`, `i` is not negative, and
// the outer loop ends too. An existing variable has to keep its value then, so it gets one loop.
#define foreach%1(%0) for(new PP_FE_OLD|||PP_FE_COLON|||%0|||)

// Name, i
#define PP_FE_OLD|||PP_FE_COLON|||%0,%1||| %1=_:pp_fe_f:pp_fe_g:%0|||;pp_fe_l:%0|||%1|||

// Moves whatever is in front of the first colon.
#define new%0|||%1|||%2:%3||| %1|||%0|||%2|||%3|||
#define PP_FE_COLON|||%0PP_FE_OLD|||%1|||%2||| pp_fe_n:PP_FE_VAR|||%1|||%2|||
// Does it start with `new`? For a variable like `newest`, %7 is not empty.
#define pp_fe_n:PP_FE_VAR|||%9new%7\32;%0|||%1||| pp_fe_x@%7:PP_FE_VAR|||%9new%7 %0|||%1|||
#define pp_fe_x@:PP_FE_VAR|||%9new%7\32;%0|||%1||| new %0 PP_FE_NEW|||PP_FE_TAG|||new %0|||%1|||

// i : Name
#define PP_FE_VAR|||%0|||%1||| (_:%0=_:pp_fe_f:pp_fe_g:%1|||);(_:%0>=0||(_:%0=pp_fe_e:pp_fe_h:%1|||%0|||)>=0);pp_fe_r:pp_fe_s:%1|||%0|||

// new i : Name
#define PP_FE_NEW|||PP_FE_TAG|||new%0|||%1||| =_:pp_fe_f:pp_fe_g:%1|||;pp_fe_l:%1|||%0|||

// new Tag:i : Name
#define PP_FE_TAG|||%9PP_FE_NEW|||new%0|||%1|||%2||| new%0:%1=%0:(_:pp_fe_f:pp_fe_g:%2|||);pp_fe_l:%2|||%1|||

// The rest of both loops. `~i & cellmin` is a faster way to write `i >= 0`.
#define pp_fe_l:%0|||%1||| _:%1>=0;_:%1=pp_fe_o:pp_fe_p:%0|||%1|||)for(;~(_:%1)&cellmin;pp_fe_t:pp_fe_u:pp_fe_v:%0|||%1|||

// The first value.
#define pp_fe_f:pp_fe_g:%9Reverse(%0)%8||| PP_IterPrev(pp_a@%0,-1)
#define pp_fe_g:%0||| (pp_h@%0-1)

// When there is no next value: was the current one removed, or is this the end?
#define pp_fe_e:pp_fe_h:%9Reverse(%0)%8|||%1||| (-1)
#define pp_fe_h:%0|||%1||| PP_IterResume(pp_a@%0,_:%1)

// The same for the outer loop, without a call when nothing was removed.
#define pp_fe_o:pp_fe_p:%9Reverse(%0)%8|||%1||| (-1)
#define pp_fe_p:%0|||%1||| (_:%1<-2?PP_IterResume(pp_a@%0,(_:%1)):-1)

// The step to the next value.
#define pp_fe_r:pp_fe_s:%9Reverse(%0)%8|||%1||| (_:%1=PP_IterPrev(pp_a@%0,_:%1))
#define pp_fe_s:%0|||%1||| (_:%1=pp_a@%0[_:%1])

// The same for the inner loop. This is `i = links[i]` as well, but `lidx` does that in one
// instruction, without a bounds check. In an array of iterators, `Name[x]` is the offset from
// that cell to the links, so add them first.
#define pp_fe_t:pp_fe_u:pp_fe_v:%9Reverse(%0)%8|||%1||| (_:%1=PP_IterPrev(pp_a@%0,_:%1))
#define pp_fe_u:pp_fe_v:%0[%2]%3|||%1||| __emit(addr.u.pri pp_a@%0[%2],move.alt,load.i,add,move.alt,load.u.pri %1,lidx,stor.u.pri %1)
#define pp_fe_v:%0|||%1||| __emit(addr.u.alt pp_a@%0[0],load.u.pri %1,lidx,stor.u.pri %1)

// ---------------------------------------------------------------------------
// Built-in iterators
// ---------------------------------------------------------------------------

#if defined PP_FOREACH_NO_PLAYERS && defined PP_FOREACH_NO_VEHICLES && defined PP_FOREACH_NO_ACTORS
	#endinput
#endif

// Everything is registered directly with PawnPlus. Callbacks keep working if the script
// uses another hooking library, and the handlers below run before the script's own hooks.
static stock PP_ForeachCallback(const callback[], const handler[])
{
	if (!pawn_public_exists(callback)) pawn_create_callback(callback, expr_const(1));
	pawn_register_callback(callback, handler);
}

forward _pp@on_init@PPForeach();
public _pp@on_init@PPForeach()
{
	// Lets the handlers call the native that they hook.
	pp_native_hook_recursive(false);

	#if !defined PP_FOREACH_NO_PLAYERS
		PP_ForeachCallback("OnPlayerConnect", "PP_ForeachConnect");
		PP_ForeachCallback("OnPlayerDisconnect", "PP_ForeachDisconnect");
		for (new i; i < MAX_PLAYERS; i++)
		{
			if (IsPlayerConnected(i)) PP_ForeachConnect(i);
		}
	#endif

	#if !defined PP_FOREACH_NO_VEHICLES
		pawn_add_hook("CreateVehicle", "-", "PP_ForeachCreateVehicle");
		pawn_add_hook("AddStaticVehicle", "-", "PP_ForeachAddStatic");
		pawn_add_hook("AddStaticVehicleEx", "-", "PP_ForeachAddStaticEx");
		pawn_add_hook("DestroyVehicle", "-", "PP_ForeachDestroyVehicle");
	#endif

	#if !defined PP_FOREACH_NO_ACTORS
		pawn_add_hook("CreateActor", "-", "PP_ForeachCreateActor");
		pawn_add_hook("DestroyActor", "-", "PP_ForeachDestroyActor");
	#endif

	#if !defined PP_FOREACH_NO_VEHICLES || !defined PP_FOREACH_NO_ACTORS
		PP_ForeachCallback("OnGameModeExit", "PP_ForeachGameModeExit");
		PP_ForeachSync();
	#endif
	return 1;
}

#if !defined PP_FOREACH_NO_PLAYERS
	new Iterator:Player<MAX_PLAYERS>;
	new Iterator:Bot<MAX_PLAYERS>;
	new Iterator:Character<MAX_PLAYERS>;

	#define pp_c@NPC pp_c@Bot
	#define pp_h@NPC pp_h@Bot
	#define pp_a@NPC pp_a@Bot

	forward PP_ForeachConnect(playerid);
	public PP_ForeachConnect(playerid)
	{
		if (IsPlayerNPC(playerid)) Iter_Remove(Player, playerid), Iter_Add(Bot, playerid);
		else Iter_Remove(Bot, playerid), Iter_Add(Player, playerid);
		Iter_Add(Character, playerid);
		return 0;
	}

	forward PP_ForeachDisconnect(playerid, reason);
	public PP_ForeachDisconnect(playerid, reason)
	{
		// Continue after every OnPlayerDisconnect is done, so that they all still see the player.
		wait_ticks(1);
		// Somebody else may have joined with this id already.
		if (IsPlayerConnected(playerid)) return 0;
		Iter_Remove(Player, playerid);
		Iter_Remove(Bot, playerid);
		Iter_Remove(Character, playerid);
		return 0;
	}
#endif

#if !defined PP_FOREACH_NO_VEHICLES
	new Iterator:Vehicle<MAX_VEHICLES>;

	forward PP_ForeachCreateVehicle(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren);
	public PP_ForeachCreateVehicle(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren)
	{
		new vehicleid = CreateVehicle(modelid, x, y, z, angle, colour1, colour2, respawnDelay, addSiren);
		if (vehicleid > 0) Iter_Add(Vehicle, vehicleid);
		return vehicleid;
	}

	forward PP_ForeachAddStatic(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2);
	public PP_ForeachAddStatic(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2)
	{
		new vehicleid = AddStaticVehicle(modelid, x, y, z, angle, colour1, colour2);
		if (vehicleid > 0) Iter_Add(Vehicle, vehicleid);
		return vehicleid;
	}

	forward PP_ForeachAddStaticEx(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren);
	public PP_ForeachAddStaticEx(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren)
	{
		new vehicleid = AddStaticVehicleEx(modelid, x, y, z, angle, colour1, colour2, respawnDelay, addSiren);
		if (vehicleid > 0) Iter_Add(Vehicle, vehicleid);
		return vehicleid;
	}

	forward PP_ForeachDestroyVehicle(vehicleid);
	public PP_ForeachDestroyVehicle(vehicleid)
	{
		new result = DestroyVehicle(vehicleid);
		if (!IsValidVehicle(vehicleid)) Iter_Remove(Vehicle, vehicleid);
		return result;
	}
#endif

#if !defined PP_FOREACH_NO_ACTORS
	new Iterator:Actor<MAX_ACTORS>;

	forward PP_ForeachCreateActor(skin, Float:x, Float:y, Float:z, Float:angle);
	public PP_ForeachCreateActor(skin, Float:x, Float:y, Float:z, Float:angle)
	{
		new actorid = CreateActor(skin, x, y, z, angle);
		Iter_Add(Actor, actorid);
		return actorid;
	}

	forward PP_ForeachDestroyActor(actorid);
	public PP_ForeachDestroyActor(actorid)
	{
		new result = DestroyActor(actorid);
		if (!IsValidActor(actorid)) Iter_Remove(Actor, actorid);
		return result;
	}
#endif

#if !defined PP_FOREACH_NO_VEHICLES || !defined PP_FOREACH_NO_ACTORS
	static stock PP_ForeachSync()
	{
		#if !defined PP_FOREACH_NO_VEHICLES
			Iter_Clear(Vehicle);
			for (new i = 1; i < MAX_VEHICLES; i++)
			{
				if (IsValidVehicle(i)) Iter_Add(Vehicle, i);
			}
		#endif
		#if !defined PP_FOREACH_NO_ACTORS
			Iter_Clear(Actor);
			for (new i; i < MAX_ACTORS; i++)
			{
				if (IsValidActor(i)) Iter_Add(Actor, i);
			}
		#endif
	}

	// A filterscript stays loaded when the gamemode restarts, but vehicles and actors don't.
	forward PP_ForeachGameModeExit();
	public PP_ForeachGameModeExit()
	{
		wait_ticks(1);
		PP_ForeachSync();
		return 0;
	}
#endif
