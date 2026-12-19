# Changelog

## Unreleased

Everything works as before, but faster:

* Loops take about 25 to 35% less time per step
* `foreach (new i : Reverse(Name))`, `Iter_Prev`, `Iter_Last`, `Iter_Random`, `Iter_Free` and `Iter_Clear` are at least twice as fast in most cases
* `Iter_Add` no longer searches when the value goes after the last one, and `Iter_Remove` rarely has to

## v1.0.0 - 2026/12/13

First release.
