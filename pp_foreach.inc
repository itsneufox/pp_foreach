// pp_foreach v1.2.0 - loop over players, vehicles, actors and your own iterators.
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
//   -2    removed by Iter_Clear
//   < -2  removed: the value itself and the one after it, so that loops can continue from here
//
// The link right before a value, when that one is not in the iterator, also says what the previous
// value is, so that nobody has to search for it. The last link does the same for the last value.
// See PP_ITER_BACK. This is only for values up to 32767, others are found by searching.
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
#define Iter_Free(%0) PP_IterFree(pp_c@%0,pp_h@%0,pp_a@%0)
#define Iter_Alloc(%0) PP_IterAlloc(pp_c@%0,pp_h@%0,pp_a@%0)
#define Iter_Random(%0) PP_IterWalk(pp_h@%0-1,pp_a@%0,pp_c@%0?random(pp_c@%0):-1)
#define Iter_First(%0) (pp_h@%0-1)
#define Iter_Last(%0) PP_IterLast(pp_c@%0,pp_a@%0)
#define Iter_Next(%0,%1) PP_IterNext(pp_h@%0,pp_a@%0,%1)
#define Iter_Prev(%0,%1) PP_IterPrev(pp_a@%0,%1)
#define Iter_Begin(%0) (-1)
#define Iter_End(%0) (-1)

// `value = links[value]`, 1, 2, 4 or 8 times. Every `lidx` does it once, and keeps the address
// of the links for the next one.
#define PP_ITER_WALK(%0) __emit(addr.u.alt links[0], load.u.pri value, %0, stor.u.pri value)

// Is it in the iterator? `%0` must be a variable.
#define PP_ITER_USED(%0) (%0 > 0 || %0 == -1)

// 0 <= value < size
#define PP_ITER_VALID() __emit(load.u.alt size, load.u.pri value, less)

// The link of `next - 1`, if that is not in the iterator. It contains the value after it, which
// is `next`, and the value before it, which can be -1. After the last value, `next` is the size.
#define PP_ITER_BACK(%0,%1) (cellmin | (%1) << 15 | (%0) + 1)
#define PP_ITER_IS_BACK(%0) (%0 < -0x40000000)
#define PP_ITER_MAX_BACK (0x7FFF)

// The link of a removed value: -(next << 15 | value). If there was nothing after it, `next` is the
// value itself, and for 0 the link is -3. Bigger iterators don't have the space for `next`.
#define PP_ITER_REMOVED(%0,%1) (size > 0x8000 ? -3 - (%0) : (%1) != -1 ? -((%1) << 15 | (%0)) : (%0) ? -((%0) << 15 | (%0)) : -3)

stock bool:PP_IterContains(const links[], value, size = sizeof links)
{
	if (!PP_ITER_VALID()) return false;
	PP_ITER_WALK(lidx);
	if (value > 0) return true;
	return value == -1;
}

stock bool:PP_IterAdd(&count, &head, links[], value, size = sizeof links)
{
	if (!PP_ITER_VALID()) return false;
	new next = links[value], before = -1;
	if (PP_ITER_USED(next)) return false;

	if (!head || head > value)
	{
		next = head - 1;
		head = value + 1;
	}
	else
	{
		before = value - 1;
		next = links[before];
		if (!next || next < -1)
		{
			// Usually it goes after the last value, which the last link knows.
			next = links[size - 1];
			if (PP_ITER_IS_BACK(next) && (next & 0x7FFF) <= value) before = (next & 0x7FFF) - 1, next = -1;
			else
			{
				do next = links[--before];
				while (!next || next < -1);
			}
		}
		links[before] = value;
	}
	links[value] = next;
	if (before != value - 1 && value <= PP_ITER_MAX_BACK) links[value - 1] = PP_ITER_BACK(before, value);
	if ((next == -1 ? (next = size) : next) != value + 1 && next <= PP_ITER_MAX_BACK) links[next - 1] = PP_ITER_BACK(value, next);
	count++;
	return true;
}

stock bool:PP_IterRemove(&count, &head, links[], value, size = sizeof links)
{
	if (!PP_ITER_VALID()) return false;
	new next = links[value], before = -1;
	if (!PP_ITER_USED(next)) return false;

	if (head > value) head = next + 1;
	else
	{
		before = value - 1;
		new link = links[before];
		if (PP_ITER_IS_BACK(link)) before = (link & 0x7FFF) - 1;
		else while (!link || link < -1) link = links[--before];
		links[before] = next;
	}
	links[value] = PP_ITER_REMOVED(value, next);
	if ((next == -1 ? (next = size) : next) <= PP_ITER_MAX_BACK) links[next - 1] = PP_ITER_BACK(before, next);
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

// new next = links[value]; links[value] = -2; value = next;
#define PP_ITER_CLEAR_NEXT() __emit(addr.u.alt links[0], load.u.pri value, idxaddr, move.alt, load.i, stor.u.pri value, const.pri -2, stor.i)

stock PP_IterClear(&count, &head, links[], size = sizeof links)
{
	#pragma unused size
	// Not 0, so that a loop that is still running ends.
	new value = head - 1, left = count;
	while (left >= 4)
	{
		PP_ITER_CLEAR_NEXT(), PP_ITER_CLEAR_NEXT(), PP_ITER_CLEAR_NEXT(), PP_ITER_CLEAR_NEXT();
		left -= 4;
	}
	while (left--) PP_ITER_CLEAR_NEXT();
	count = head = 0;
}

stock PP_IterInit(counts[], heads[], links[][], iterators = sizeof links, size = sizeof links[])
{
	for (new i; i < iterators; i++) PP_IterClear(counts[i], heads[i], links[i], size);
}

stock PP_IterFree(count, head, const links[], size = sizeof links)
{
	if (head != 1) return 0;
	if (count >= size) return -1;
	// Values are in order, so if the 8th value after this one is 8 higher, nothing is missing.
	new value, last;
	while (count > 8)
	{
		PP_ITER_WALK(lidx, lidx, lidx, lidx, lidx, lidx, lidx, lidx);
		if (value != last + 8) break;
		last = value;
		count -= 8;
	}
	while (links[last] == last + 1) last++;
	return last + 1;
}

stock PP_IterAlloc(&count, &head, links[], size = sizeof links)
{
	new value = PP_IterFree(count, head, links, size);
	if (value != -1) PP_IterAdd(count, head, links, value, size);
	return value;
}

// The value that comes `steps` after the first one, or -1 if `steps` is negative.
stock PP_IterWalk(value, const links[], steps)
{
	if (steps < 0) return -1;
	while (steps >= 8)
	{
		PP_ITER_WALK(lidx, lidx, lidx, lidx, lidx, lidx, lidx, lidx);
		steps -= 8;
	}
	if (steps & 4) PP_ITER_WALK(lidx, lidx, lidx, lidx);
	if (steps & 2) PP_ITER_WALK(lidx, lidx);
	if (steps & 1) PP_ITER_WALK(lidx);
	return value;
}

// The next value, or -1. `value` itself doesn't have to be in the iterator.
stock PP_IterNext(head, const links[], value, size = sizeof links)
{
	if (value < 0) return head - 1;
	if (value >= size) return -1;
	if (PP_IterContains(links, value, size)) return links[value];
	while (++value < size)
	{
		new link = links[value];
		if (PP_ITER_USED(link)) return value;
	}
	return -1;
}

// The previous value, or -1. Use -1 as `value` to get the last one.
stock PP_IterPrev(const links[], value, size = sizeof links)
{
	new link;
	if (PP_ITER_VALID())
	{
		if (!value) return -1;
		link = links[value - 1];
		if (link > 0) return value - 1;
		// Only right if `value` is still in the iterator.
		if (PP_ITER_IS_BACK(link) && (links[value] > 0 || links[value] == -1)) return (link & 0x7FFF) - 1;
	}
	else value = size;
	while (--value >= 0)
	{
		link = links[value];
		if (PP_ITER_USED(link)) return value;
	}
	return -1;
}

// The same for loops, where `value` was in the iterator, and may be removed by now.
stock PP_IterBack(const links[], value)
{
	if (value <= 0) return -1;
	new link = links[value - 1];
	if (link > 0) return value - 1;
	if (PP_ITER_IS_BACK(link) && (links[value] > 0 || links[value] == -1)) return (link & 0x7FFF) - 1;
	return PP_IterPrev(links, value, value + 1);
}

stock PP_IterLast(count, const links[], size = sizeof links)
{
	if (!count) return -1;
	new link = links[size - 1];
	if (PP_ITER_IS_BACK(link)) return (link & 0x7FFF) - 1;
	return PP_IterPrev(links, -1, size);
}

// Only called by loops, after the last value or when the current value was removed.
stock PP_IterResume(const links[], link, size = sizeof links)
{
	if (link >= -2) return -1;

	// Which value was it, and what was the next one?
	new value, next;
	if (PP_ITER_IS_BACK(link)) next = (link & 0x7FFFFFFF) >>> 15, value = next - 1;
	else if (size > 0x8000) value = -3 - link;
	else if (link != -3) next = -link >>> 15, value = -link & 0x7FFF;

	// That one can be removed as well. Follow them until one is still there.
	new last = value;
	while (last < next < size)
	{
		link = links[next];
		if (PP_ITER_USED(link))
		{
			// Values can have been added before it.
			for (;;)
			{
				if (next - 1 == value) return next;
				link = links[next - 1];
				if (PP_ITER_USED(link)) next--;
				else if (!PP_ITER_IS_BACK(link)) break;
				else if ((link & 0x7FFF) - 1 <= value) return next;
				else next = (link & 0x7FFF) - 1;
			}
			break;
		}
		if (link >= -2 || size > 0x8000) break;
		last = next;
		next = PP_ITER_IS_BACK(link) ? (link & 0x7FFFFFFF) >>> 15 : -link >>> 15;
	}

	// Nothing was left, but values can have been added after it.
	link = links[size - 1];
	if (PP_ITER_IS_BACK(link) && (link & 0x7FFF) - 1 <= value) return -1;
	while (++value < size)
	{
		link = links[value];
		if (PP_ITER_USED(link)) return value;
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
// the outer loop ends too. An existing variable has to keep its value then, so there the outer
// loop uses PP_IterLoop instead. It is set right before it is checked, so all loops can share it.
stock PP_IterLoop;

// Empties the rest of an array when the element of a container is shorter, because the last
// element is still there. Always returns true.
#define PP_ITER_FILL(%0) __emit(load.s.alt data, load.s.pri count, idxaddr, move.alt, zero.pri, fill %0)
stock bool:PP_IterFill(AnyTag:data[], count, size = sizeof data)
{
	if (count >= size) return true;
	for (; size - count >= 128; count += 128) PP_ITER_FILL(512);
	// Less than 128 cells are left: one `fill` for every bit of that number.
	size -= count;
	if (size & 64) PP_ITER_FILL(256), count += 64;
	if (size & 32) PP_ITER_FILL(128), count += 32;
	if (size & 16) PP_ITER_FILL(64), count += 16;
	if (size & 8) PP_ITER_FILL(32), count += 8;
	if (size & 4) PP_ITER_FILL(16), count += 4;
	if (size & 2) PP_ITER_FILL(8), count += 2;
	if (size & 1) data[count] = 0;
	return true;
}

#define foreach%1(%0) for(new PP_FE_OLD|||PP_FE_COLON|||%0|||)

// Name, i
#define PP_FE_OLD|||PP_FE_COLON|||%0,%1||| %1=_:pp_fe_c:pp_fe_i:pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%0|||;pp_fe_l:%0|||%1|||

// Moves whatever is in front of the first colon.
#define new%0|||%1|||%2:%3||| %1|||%0|||%2|||%3|||
#define PP_FE_COLON|||%0PP_FE_OLD|||%1|||%2||| pp_fe_n:PP_FE_VAR|||%1|||%2|||
// Does it start with `new`? Then %9 and %7 are empty. For variables like `newest` and `renew` they are not.
#define pp_fe_n:PP_FE_VAR|||%9new%7\32;%0|||%1||| pp_fe_q:pp_fe_w:~%9!%7^%0|||%1|||
#define pp_fe_q:pp_fe_w:~!^%0|||%1||| PP_FE_DIM|||%0|||PP_FE_ARRAY[]|||PP_FE_PLAIN|||%0|||%1|||
#define pp_fe_w:~%9!%7^%0|||%1||| PP_FE_VAR|||%9new%7 %0|||%1|||

// Is it an array, like `new data[SIZE]`? Then the first `[` is in the variable and %2 is PP_FE_ARRAY[],
// otherwise it is the one in PP_FE_ARRAY[] and %2 is PP_FE_PLAIN.
#define PP_FE_DIM|||%0[%1|||%2||| %2|||
#define PP_FE_PLAIN|||%0|||%1||| new %0 PP_FE_NEW|||PP_FE_TAG|||new %0|||%1|||

// i : Name
#define PP_FE_VAR|||%0|||%1||| (PP_IterLoop=_:(_:%0=_:pp_fe_f:pp_fe_g:%1|||));PP_IterLoop>=0;PP_IterLoop=pp_fe_e:pp_fe_h:%1|||%0|||)for(;~(_:%0)&cellmin;pp_fe_a:pp_fe_b:%0|||%1|||

// new i : Name
#define PP_FE_NEW|||PP_FE_TAG|||new%0|||%1||| =_:pp_fe_c:pp_fe_i:pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%1|||;pp_fe_l:%1|||%0|||

// new Tag:i : Name
#define PP_FE_TAG|||%9|||new%0|||%1|||%2||| PP_FE_DIM|||%1|||PP_FE_TAGGED_ARRAY[]|||PP_FE_TAGGED|||%0|||%1|||%2|||
#define PP_FE_TAGGED|||%0|||%1|||%2||| new%0:%1=%0:_:pp_fe_c:pp_fe_i:pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%2|||;pp_fe_l:%2|||%1|||

// The rest of both loops. `~i & cellmin` is a faster way to write `i >= 0`.
#define pp_fe_l:%0|||%1||| _:%1>=0;_:%1=pp_fe_o:pp_fe_p:%0|||%1|||)for(;~(_:%1)&cellmin;pp_fe_t:pp_fe_m:pp_fe_u:pp_fe_v:%0|||%1|||

// The first value.
#define pp_fe_f:pp_fe_g:%9Reverse(%0)%8||| %9PP_IterLast(pp_c@%0,pp_a@%0%8)
#define pp_fe_g:%0||| (pp_h@%0-1)

// After the inner loop: continue if the current value was removed.
#define pp_fe_e:pp_fe_h:%9Reverse(%0)%8|||%1||| (-1)
#define pp_fe_h:%0|||%1||| (_:%1<-1?((_:%1)=PP_IterResume(pp_a@%0,(_:%1))):-1)

// The same for a new variable, which doesn't have to be -1 at the end.
#define pp_fe_o:pp_fe_p:%9Reverse(%0)%8|||%1||| (-1)
#define pp_fe_p:%0|||%1||| (_:%1<-2?(PP_IterResume(pp_a@%0,(_:%1))):-1)

// The step to the next value.
#define pp_fe_r:pp_fe_s:%9Reverse(%0)%8|||%1||| (_:%1=PP_IterBack(pp_a@%0,_:%1))
#define pp_fe_s:%0|||%1||| (_:%1=pp_a@%0[_:%1])

// The step for variables that are not in an array. This is `i = links[i]` as well, but `lidx` does that in one
// instruction, without a bounds check. In an array of iterators, `Name[x]` is the offset from
// that cell to the links, so add them first. With two indexes `__emit` can't be used.
#define pp_fe_a:pp_fe_b:%0[%2]%3|||%1||| pp_fe_r:pp_fe_s:%1|||%0[%2]%3|||
#define pp_fe_b:%0|||%1||| pp_fe_t:pp_fe_m:pp_fe_u:pp_fe_v:%1|||%0|||
#define pp_fe_t:pp_fe_m:pp_fe_u:pp_fe_v:%9Reverse(%0)%8|||%1||| (_:%1=PP_IterBack(pp_a@%0,_:%1))
#define pp_fe_m:pp_fe_u:pp_fe_v:%0[%2][%4]%3|||%1||| (_:%1=pp_a@%0[%2][%4]%3[_:%1])
#define pp_fe_u:pp_fe_v:%0[%2]%3|||%1||| __emit(addr.u.pri pp_a@%0[(%2)],move.alt,load.i,add,move.alt,load.u.pri %1,lidx,stor.u.pri %1)
#define pp_fe_v:%0|||%1||| __emit(addr.u.alt pp_a@%0[0],load.u.pri %1,lidx,stor.u.pri %1)

// PawnPlus containers, only with a new variable:
//
//   foreach (new value : List(list))   foreach (new key : Map(map))   foreach (new value : Pool(pool))
//
// These replace both loops with a single one, which uses the PawnPlus iterator `pp_i@value`.
// The value is read in the condition, because every number is valid in a container.
// `| 1` makes that always true, and prevents a warning when the script only uses foreach_iter.
#define pp_fe_i:pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%9List(%0)%8|||;pp_fe_l:%7|||%1||| PP_FE_EACH|||%1|||%9list_iter(%0)%8|||iter_get|||
#define pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%9Map(%0)%8|||;pp_fe_l:%7|||%1||| PP_FE_EACH|||%1|||%9map_iter(%0)%8|||iter_get_key|||
#define pp_fe_k:pp_fe_f:pp_fe_g:%9Pool(%0)%8|||;pp_fe_l:%7|||%1||| PP_FE_EACH|||%1|||%9pool_iter(%0)%8|||iter_get|||
#define PP_FE_EACH|||%0|||%1|||%2||| 0,Iter:pp_i@%0=%1;iter_inside(pp_i@%0)&&(_:%0=%2(pp_i@%0),_:%0|1);iter_move_next(pp_i@%0)
#define pp_i@%0\32; pp_i@

// The same with an array: `new data[SIZE] : List(list)`.
#define PP_FE_ARRAY[]|||PP_FE_PLAIN|||%0[%2]%3|||%1||| new %0[%2]%3,Iter:pp_i@%0=Iter:pp_fe_x:pp_fe_y:pp_fe_z:%1|||%0|||
#define PP_FE_TAGGED_ARRAY[]|||PP_FE_TAGGED|||%4|||%0[%2]%3|||%1||| new%4:%0[%2]%3,Iter:pp_i@%0=Iter:pp_fe_x:pp_fe_y:pp_fe_z:%1|||%0|||
#define pp_fe_x:pp_fe_y:pp_fe_z:%9List(%0)%8|||%1||| PP_FE_COPY|||%1|||%9list_iter(%0)%8|||iter_get_arr|||
#define pp_fe_y:pp_fe_z:%9Map(%0)%8|||%1||| PP_FE_COPY|||%1|||%9map_iter(%0)%8|||iter_get_key_arr|||
#define pp_fe_z:%9Pool(%0)%8|||%1||| PP_FE_COPY|||%1|||%9pool_iter(%0)%8|||iter_get_arr|||
#define PP_FE_COPY|||%0|||%1|||%2||| %1;iter_inside(pp_i@%0)&&PP_IterFill(%0,%2(pp_i@%0,%0));iter_move_next(pp_i@%0)

// The PawnPlus iterator of such a loop, for everything that needs more than the value:
// iter_get(foreach_iter(key)), iter_erase(foreach_iter(value), true)
#define foreach_iter(%0) pp_i@%0

// foreach (new playerid : PlayerInVehicle[vehicleid]), also only with a new variable.
//
// This is not a real iterator: it asks the server where every connected player is. So it needs no
// memory, and it is also right when a player goes from one vehicle to another without a callback.
// The vehicle is stored once, because the player can leave it inside the loop.
// In pp_fe_d, `%9` is whatever is in front of the name. For iterators like `MyPlayerInVehicle` it is not empty.
#if !defined PP_FOREACH_NO_PLAYERS
	#define pp_fe_c:pp_fe_i:pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%9PlayerInVehicle[%0]%8|||;pp_fe_l:%7|||%1||| pp_fe_d:pp_fe_dd:~%9!|||%0|||%8|||%1|||
	#define pp_fe_d:pp_fe_dd:~!|||%0|||%8|||%1||| -1,pp_v@%1=%0%8;(_:%1=PP_IterInVehicle(pp_v@%1,_:%1))>=0;
	#define pp_fe_dd:~%9!|||%0|||%8|||%1||| pp_fe_i:pp_fe_j:pp_fe_k:pp_fe_f:pp_fe_g:%9PlayerInVehicle[%0]%8|||;pp_fe_l:%9PlayerInVehicle[%0]%8|||%1|||
	#define pp_v@%0\32; pp_v@
	// Gives an error when a script has its own one, because loops wouldn't use it.
	stock const pp_c@PlayerInVehicle = 0;
#endif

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

	// The next player in a vehicle, or -1. GetPlayerVehicleID is 0 for players who are not in one.
	stock PP_IterInVehicle(vehicleid, playerid)
	{
		if (vehicleid <= 0) return -1;
		playerid = PP_IterNext(pp_h@Character, pp_a@Character, playerid);
		while (playerid >= 0 && GetPlayerVehicleID(playerid) != vehicleid) playerid = pp_a@Character[playerid];
		return playerid;
	}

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

	// The server creates and destroys the carriages of a train by itself.
	#define PP_IS_TRAIN(%0) (%0 == 537 || %0 == 538 || %0 == 569 || %0 == 570)

	// Only changes what is wrong, so that loops can continue.
	static stock PP_ForeachSyncVehicles()
	{
		for (new i = 1; i < MAX_VEHICLES; i++)
		{
			if (IsValidVehicle(i)) Iter_Add(Vehicle, i);
			else Iter_Remove(Vehicle, i);
		}
	}

	forward PP_ForeachCreateVehicle(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren);
	public PP_ForeachCreateVehicle(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren)
	{
		if (numargs() < 9) addSiren = false;
		new vehicleid = CreateVehicle(modelid, x, y, z, angle, colour1, colour2, respawnDelay, addSiren);
		if (vehicleid > 0) Iter_Add(Vehicle, vehicleid);
		if (PP_IS_TRAIN(modelid)) PP_ForeachSyncVehicles();
		return vehicleid;
	}

	forward PP_ForeachAddStatic(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2);
	public PP_ForeachAddStatic(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2)
	{
		new vehicleid = AddStaticVehicle(modelid, x, y, z, angle, colour1, colour2);
		if (vehicleid > 0) Iter_Add(Vehicle, vehicleid);
		if (PP_IS_TRAIN(modelid)) PP_ForeachSyncVehicles();
		return vehicleid;
	}

	forward PP_ForeachAddStaticEx(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren);
	public PP_ForeachAddStaticEx(modelid, Float:x, Float:y, Float:z, Float:angle, colour1, colour2, respawnDelay, bool:addSiren)
	{
		if (numargs() < 9) addSiren = false;
		new vehicleid = AddStaticVehicleEx(modelid, x, y, z, angle, colour1, colour2, respawnDelay, addSiren);
		if (vehicleid > 0) Iter_Add(Vehicle, vehicleid);
		if (PP_IS_TRAIN(modelid)) PP_ForeachSyncVehicles();
		return vehicleid;
	}

	forward PP_ForeachDestroyVehicle(vehicleid);
	public PP_ForeachDestroyVehicle(vehicleid)
	{
		new modelid = GetVehicleModel(vehicleid), result = DestroyVehicle(vehicleid);
		if (!IsValidVehicle(vehicleid)) Iter_Remove(Vehicle, vehicleid);
		if (PP_IS_TRAIN(modelid)) PP_ForeachSyncVehicles();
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
			PP_ForeachSyncVehicles();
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
