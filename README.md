# pp_foreach

`foreach` for open.mp: loop over players, NPCs, vehicles, actors, your own lists, and PawnPlus lists, maps and pools.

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

## Usage

```pawn
foreach (new i : Player)            // Every player
foreach (new i : Reverse(Vehicle))  // From high to low
foreach (new value : List(list))    // A PawnPlus list
```

You can add and remove values inside a loop, including the current one.

Make your own iterators for anything else:

```pawn
new Iterator:Admins<MAX_PLAYERS>;

Iter_Add(Admins, playerid);
foreach (new i : Admins) SendClientMessage(i, -1, "Hello admin!");
```

| What | Examples |
|---|---|
| [Built-in iterators](https://github.com/itsneufox/pp_foreach/wiki/Built-in-iterators) | `Player`, `Bot`, `Character`, `Vehicle`, `Actor` |
| [Your own iterators](https://github.com/itsneufox/pp_foreach/wiki/Your-own-iterators) | `Iterator:Admins<MAX_PLAYERS>` |
| [Functions](https://github.com/itsneufox/pp_foreach/wiki/Functions) | `Iter_Add`, `Iter_Remove`, `Iter_Contains`, `Iter_Random` |
| [PawnPlus containers](https://github.com/itsneufox/pp_foreach/wiki/PawnPlus-containers) | `List(list)`, `Map(map)`, `Pool(pool)` |

Loops are as fast as in the standalone versions of foreach, and slightly faster than in YSI. Adding and removing is faster than in all of them. See the [comparison](https://github.com/itsneufox/pp_foreach/wiki/Speed).

## Documentation

Everything else is in the [wiki](https://github.com/itsneufox/pp_foreach/wiki), with [examples](https://github.com/itsneufox/pp_foreach/wiki/Examples) and [troubleshooting](https://github.com/itsneufox/pp_foreach/wiki/Troubleshooting). If you used another foreach or y_iterate before, see [what is different](https://github.com/itsneufox/pp_foreach/wiki/Moving-from-foreach-or-y_iterate).

## Tests

`setup.py` builds a test server from public downloads, on Linux or Windows:

```bash
python3 tests/setup.py test-server
python3 tests/run.py --server-root test-server --include-dir test-server/deps
```

On 64-bit Linux this needs the 32-bit versions of libc, libstdc++ and libatomic.

## AI disclosure

AI tools assisted with parts of the code and documentation. Review the source and test the library on your own server before using it in production.
