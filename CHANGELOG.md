# Changelog

## v1.1.0 - 2026/12/19

New: `foreach` works with PawnPlus lists, maps and pools, also with arrays. See the README.

Faster:

* Loops take about 25 to 35% less time per step
* `foreach (new i : Reverse(Name))`, `Iter_Prev`, `Iter_Last`, `Iter_Random`, `Iter_Free` and `Iter_Clear` are at least twice as fast in most cases
* `Iter_Add` no longer searches when the value goes after the last one, and `Iter_Remove` rarely has to

Fixed:

* Tags with a capital `P`, such as `PlayerText:` and `WEAPON:`, didn't compile in a loop
* Some variables with `new` in their name, such as `news[1]`, didn't compile in a loop
* A loop skipped a value that was added after the current one was removed
* `Vehicle` didn't contain the carriages of trains
* `Iter_Next` read outside of the iterator for values that are too high

## v1.0.0 - 2026/12/13

First release.
