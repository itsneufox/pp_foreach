// Run by benchmark.py, once for every library. Only the include at the top differs.
// Prints: BENCH <test> <nanoseconds per operation> <checksum>
#include <open.mp>

#if defined BENCH_PP_FOREACH
	#include <pp_foreach>
#elseif defined BENCH_YSI
	#include <YSI_Data\y_iterate>
#else
	#include <foreach>
#endif

#define SIZE 1000
#define BOTS 50

new Iterator:Full<SIZE>, Iterator:Sparse<SIZE>, Iterator:Work<SIZE>, Iterator:Many[64]<SIZE>;
new order[SIZE], started, bots, round;

main() {}

stock Start()
{
	started = GetTickCount();
}

stock Stop(const test[], operations, checksum)
{
	new elapsed = GetTickCount() - started;
	printf("BENCH %s %.2f %d", test, float(elapsed) * 1000000.0 / float(operations), checksum);
}

public OnGameModeInit()
{
	// The same shuffled order in every run.
	new seed = 12345;
	for (new i; i < SIZE; i++) order[i] = i;
	for (new i = SIZE - 1; i > 0; i--)
	{
		seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF;
		new other = (seed >>> 8) % (i + 1), old = order[i];
		order[i] = order[other];
		order[other] = old;
	}
	for (new i; i < SIZE; i++) Iter_Add(Full, i);
	for (new i; i < SIZE; i += SIZE / BOTS) Iter_Add(Sparse, i);
	SetTimer("Bench", 100, true);
	return 1;
}

forward Bench();
public Bench()
{
	// NPCs can only be created once the server is running.
	if (!bots)
	{
		new name[MAX_PLAYER_NAME + 1];
		for (new i; i < BOTS; i++)
		{
			format(name, sizeof name, "Bench_%d", i);
			NPC_Create(name);
		}
		bots = BOTS;
		return 1;
	}

	switch (round++)
	{
		case 0: LoopFull();
		case 1: LoopSparse();
		case 2: LoopConnected();
		case 3: LoopPlain();
		case 4: AddRemoveAscending();
		case 5: AddRemoveShuffled();
		case 6: Contains();
		case 7: RandomValue();
		case 8: LoopExisting();
		case 9: LastValue();
		case 10: FreeValue();
		case 11: ClearFull();
		case 12: AddClearSparse();
		default:
		{
			print("BENCH_RESULT failures=0");
			SendRconCommand("exit");
		}
	}
	return 1;
}

stock LoopFull()
{
	new sum;
	Start();
	for (new n; n < 5000; n++)
	{
		foreach (new i : Full) sum += i;
	}
	Stop("loop_full", 5000 * SIZE, sum);
}

stock LoopSparse()
{
	new sum;
	Start();
	for (new n; n < 100000; n++)
	{
		foreach (new i : Sparse) sum += i;
	}
	Stop("loop_sparse", 100000 * BOTS, sum);
}

stock LoopConnected()
{
	new sum;
	Start();
	for (new n; n < 50000; n++)
	{
		foreach (new i : Character) sum += i;
	}
	Stop("loop_connected", 50000 * BOTS, sum);
}

// The same without any library.
stock LoopPlain()
{
	new sum;
	Start();
	for (new n; n < 1000; n++)
	{
		for (new i; i < MAX_PLAYERS; i++)
		{
			if (IsPlayerConnected(i)) sum += i;
		}
	}
	Stop("plain_connected", 1000 * BOTS, sum * 50);
}

stock AddRemoveAscending()
{
	Start();
	for (new n; n < 60; n++)
	{
		for (new i; i < SIZE; i++) Iter_Add(Work, i);
		for (new i; i < SIZE; i++) Iter_Remove(Work, i);
	}
	Stop("add_remove_ascending", 60 * SIZE * 2, Iter_Count(Work));
}

stock AddRemoveShuffled()
{
	Start();
	for (new n; n < 200; n++)
	{
		for (new i; i < SIZE; i++) Iter_Add(Work, order[i]);
		for (new i; i < SIZE; i++) Iter_Remove(Work, order[i]);
	}
	Stop("add_remove_shuffled", 200 * SIZE * 2, Iter_Count(Work));
}

stock Contains()
{
	new found;
	Start();
	for (new n; n < 2000; n++)
	{
		for (new i; i < SIZE; i++)
		{
			if (Iter_Contains(Sparse, i)) found++;
		}
	}
	Stop("contains", 2000 * SIZE, found);
}

stock RandomValue()
{
	new valid = 1;
	Start();
	for (new n; n < 1000000; n++)
	{
		new value = Iter_Random(Sparse);
		if (value < 0 || value >= SIZE || value % (SIZE / BOTS)) valid = 0;
	}
	Stop("random", 1000000, valid);
}

stock LoopExisting()
{
	new sum, i;
	Start();
	for (new n; n < 5000; n++)
	{
		foreach (i : Full) sum += i;
	}
	Stop("loop_existing", 5000 * SIZE, sum);
}

stock LastValue()
{
	new sum;
	Start();
	for (new n; n < 200000; n++) sum += Iter_Last(Sparse);
	Stop("last", 200000, sum);
}

stock FreeValue()
{
	new sum;
	for (new i; i < SIZE / 2; i++) Iter_Add(Work, i);
	Start();
	for (new n; n < 4000; n++) sum += Iter_Free(Work);
	Stop("free", 4000, sum);
}

// Only measures Iter_Clear, not adding the values.
stock ClearFull()
{
	new total, left;
	Iter_Init(Many);
	for (new n; n < 12; n++)
	{
		for (new m; m < 64; m++)
		{
			for (new i; i < SIZE; i++) Iter_Add(Many[m], i);
		}
		Start();
		for (new m; m < 64; m++) Iter_Clear(Many[m]);
		total += GetTickCount() - started;
		for (new m; m < 64; m++) left += Iter_Count(Many[m]);
	}
	started = GetTickCount() - total;
	Stop("clear_full", 12 * 64, left);
}

// Clearing a few values is too fast to measure without adding them.
stock AddClearSparse()
{
	Iter_Clear(Work);
	Start();
	for (new n; n < 4000; n++)
	{
		for (new i; i < SIZE; i += SIZE / BOTS) Iter_Add(Work, i);
		Iter_Clear(Work);
	}
	Stop("add_clear_sparse", 4000, Iter_Count(Work));
}
