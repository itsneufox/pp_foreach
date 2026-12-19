# pp_foreach

`foreach` for open.mp: loop over players, NPCs, vehicles, actors and your own lists.

```pawn
#include <pp_foreach>

foreach (new i : Player)
{
    SendClientMessage(i, -1, "Hello!");
}
```

It uses the same syntax as the old `foreach` and YSI's `y_iterate`, so most scripts only have to change the include.

## Installation

1. Copy `pp_foreach.inc` into your include folder
2. Install [PawnPlus](https://github.com/IS4Code/PawnPlus) (include and plugin)
3. Include it: `#include <pp_foreach>`

On Linux, compile with `-Z+`. Tested with version 3.10.11 of the compiler, older ones may not work.

## Built-in iterators

| Name | Contains |
|---|---|
| `Player` | Connected players, without NPCs |
| `Bot` or `NPC` | Connected NPCs |
| `Character` | Both |
| `Vehicle` | Vehicles |
| `Actor` | Actors |

* They are updated automatically, also for vehicles and actors that another script creates
* Players are added before your `OnPlayerConnect`, and removed after every `OnPlayerDisconnect`

## Loops

```pawn
foreach (new i : Player)            // The usual way
foreach (new Group:group : Groups)  // With a tag
foreach (i : Player)                // With an existing variable
foreach (new i : Reverse(Player))   // From high to low
foreach (new i : Friends[playerid]) // One iterator of an array
foreach (Player, i)                 // The oldest syntax also works
```

You can add and remove values inside a loop, including the current one:

```pawn
foreach (new i : Vehicle)
{
    DestroyVehicle(i);
}
```

## Your own iterators

An iterator is a list of unique numbers from 0 to its size - 1. They are always looped over in ascending order.

```pawn
new Iterator:Admins<MAX_PLAYERS>;
new Iterator:Friends[MAX_PLAYERS]<MAX_PLAYERS>; // An array of iterators

Iter_Add(Admins, playerid);
Iter_Add(Friends[playerid], friendid);
```

They don't have to be initialised. Names can have up to 26 characters.

| Function | Result |
|---|---|
| `Iter_Add(Name, value)` | `true`, or `false` if it was there already or doesn't fit |
| `Iter_Remove(Name, value)` | `true`, or `false` if it wasn't there |
| `Iter_Contains(Name, value)` | `true` or `false` |
| `Iter_Count(Name)` | The number of values |
| `Iter_Clear(Name)` | Removes every value |
| `Iter_Free(Name)` | The lowest value that isn't in it |
| `Iter_Alloc(Name)` | The same, and adds it |
| `Iter_Random(Name)` | A random value |
| `Iter_First(Name)`, `Iter_Last(Name)` | The lowest and highest value |
| `Iter_Next(Name, value)`, `Iter_Prev(Name, value)` | The value after or before another one |

Functions that return a value return `ITER_NONE` (-1) when there is none.

## Coming from foreach or y_iterate

* Replace the include. Don't include both
* `Iter_Init` is not needed anymore. It still works, and empties an array of iterators
* `Iter_SafeRemove` is not needed anymore, but still works
* Not included: the streaming iterators (such as `PlayerPlayersStream`), and YSI's special iterators and `iterfunc`

## Options

Define these before including pp_foreach to leave out built-in iterators:

* `PP_FOREACH_NO_PLAYERS`: `Player`, `Bot`, `NPC` and `Character`
* `PP_FOREACH_NO_VEHICLES`: `Vehicle`
* `PP_FOREACH_NO_ACTORS`: `Actor`

## Speed

Compared with the public versions of [samp-foreach](https://github.com/karimcambridge/samp-foreach), [Open-GTO foreach](https://github.com/Open-GTO/foreach) and [YSI](https://github.com/pawn-lang/YSI-Includes):

| Nanoseconds per operation | pp_foreach | samp-foreach | Open-GTO foreach | YSI y_iterate |
|---|---:|---:|---:|---:|
| Loop, 1000 of 1000 values | **13** | **13** | **13** | 15 |
| Loop, 50 of 1000 values | **14** | 16 | **14** | 16 |
| Loop over 50 connected NPCs (`Character`) | **14** | 16 | **15** | 16 |
| Loop with an existing variable, 1000 of 1000 values | **17** | **17** | **16** | 18 |
| Add and remove 1000 values, in order | **142** | 4,842 | 4,925 | 200 |
| Add and remove 1000 values, shuffled | **215** | 5,858 | 5,928 | 282 |
| `Iter_Contains` | **45** | **45** | **46** | 50 |
| `Iter_Random`, 50 of 1000 values | **190** | 577 | 588 | 509 |
| `Iter_Last`, 50 of 1000 values | **60** | 395 | 405 | 90 |
| `Iter_Free`, the first 500 of 1000 used | **2,500** | 10,250 | 10,750 | 11,250 |
| `Iter_Clear`, 1000 of 1000 values | **7,812** | 20,833 | 19,531 | 16,927 |
| Add 50 of 1000 values and `Iter_Clear` | **12,250** | 52,000 | 52,250 | 27,750 |

AMD Ryzen 7 5800X 8-Core Processor, Linux, 7 runs, median. Bold: the fastest, and anything within 10% of it.
Without a library, checking every id with `IsPlayerConnected`: 440 per connected NPC.

* **Loops are as fast** as in the standalone versions, and slightly faster than in YSI
* **Adding and removing is much faster** than in the standalone versions, and faster than in YSI
* `Iter_Random`, `Iter_Last`, `Iter_Free` and `Iter_Clear` are faster than in all of them. `Iter_Contains` is about the same
* This is for scripts compiled with `-d3`. With other options the differences can be smaller

Check it yourself. This downloads the other libraries at fixed commits, runs the same [script](tests/benchmark.pwn) with each of them, checks that they all get the same results, and prints the table above:

```bash
python3 tests/benchmark.py --server-root /path/to/openmp-server --include-dir /path/to/includes
```

YSI also needs [amx_assembly](https://github.com/Zeex/amx_assembly) in one of the include folders.

The numbers depend on your computer, so compare the columns instead of the exact times.

## Tests

`setup.py` builds a test server from public downloads, on Linux or Windows:

```bash
python3 tests/setup.py test-server
python3 tests/run.py --server-root test-server --include-dir test-server/deps
```

On 64-bit Linux this needs the 32-bit versions of libc, libstdc++ and libatomic.

## AI disclosure

AI tools assisted with parts of the code and documentation. Review the source and test the library on your own server before using it in production.
