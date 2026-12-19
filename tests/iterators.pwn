// Run by run.py. Compares iterators with a simple model, using random operations.
#include <open.mp>
#include <pp_foreach>

#define SIZE 24

new failures;
new Iterator:List<SIZE>, Iterator:Many[4]<SIZE>;
new bool:model[SIZE];
enum Group { NO_GROUP = -1 }

main() {}

stock Check(bool:condition, const description[], a = 0, b = 0)
{
    if (condition) return;
    if (++failures <= 20) printf("FAIL: %s (%d, %d)", description, a, b);
}

stock ModelNext(value)
{
    while (++value < SIZE) if (model[value]) return value;
    return -1;
}

stock ModelPrev(value)
{
    if (value < 0) value = SIZE;
    while (--value >= 0) if (model[value]) return value;
    return -1;
}

stock Compare()
{
    new expected = -1, count;
    foreach (new i : List)
    {
        expected = ModelNext(expected);
        Check(i == expected, "foreach", i, expected);
        count++;
    }
    Check(ModelNext(expected) == -1, "foreach stopped early", expected);
    Check(count == Iter_Count(List), "Iter_Count", count, Iter_Count(List));

    expected = -1;
    foreach (new i : Reverse(List))
    {
        expected = ModelPrev(expected);
        Check(i == expected, "Reverse", i, expected);
    }
    Check(!count || ModelPrev(expected) == -1, "Reverse stopped early", expected);

    for (new i = -2; i < SIZE + 2; i++)
    {
        new bool:present = 0 <= i < SIZE && model[i];
        Check(Iter_Contains(List, i) == present, "Iter_Contains", i);
        if (0 <= i < SIZE) Check(Iter_Next(List, i) == ModelNext(i), "Iter_Next", i, Iter_Next(List, i));
        if (0 <= i < SIZE) Check(Iter_Prev(List, i) == (i ? ModelPrev(i) : -1) || i == 0, "Iter_Prev", i, Iter_Prev(List, i));
    }
    Check(Iter_First(List) == ModelNext(-1), "Iter_First", Iter_First(List));
    Check(Iter_Last(List) == ModelPrev(-1), "Iter_Last", Iter_Last(List));

    new free = -1;
    for (new i; i < SIZE && free == -1; i++) if (!model[i]) free = i;
    Check(Iter_Free(List) == free, "Iter_Free", Iter_Free(List), free);

    new value = Iter_Random(List);
    Check(count ? (0 <= value < SIZE && model[value]) : value == -1, "Iter_Random", value);
}

stock TestRandomOperations()
{
    for (new round; round < 20000; round++)
    {
        new value = random(SIZE + 4) - 2, bool:valid = 0 <= value < SIZE;
        switch (random(12))
        {
            case 0 .. 4:
            {
                Check(Iter_Add(List, value) == (valid && !model[value]), "result of Iter_Add", value);
                if (valid) model[value] = true;
            }
            case 5 .. 8:
            {
                Check(Iter_Remove(List, value) == (valid && model[value]), "result of Iter_Remove", value);
                if (valid) model[value] = false;
            }
            case 9:
            {
                new free = Iter_Free(List);
                Check(Iter_Alloc(List) == free, "Iter_Alloc", free);
                if (free != -1) model[free] = true;
            }
            case 10:
            {
                // Change the iterator while looping over it. Every value that was there from
                // start to end has to be visited once, and removed values not at all.
                new bool:before[SIZE], bool:visited[SIZE], last = -1;
                before = model;
                new expected = ModelNext(-1);
                foreach (new i : List)
                {
                    Check(i == expected, "next while changing", i, expected);
                    Check(i > last, "order while changing", i, last);
                    last = i;
                    Check(model[i], "visited a removed value", i);
                    visited[i] = true;
                    if (random(2)) Iter_Remove(List, i), model[i] = false;
                    for (new n = random(4); n > 0; n--)
                    {
                        new other = random(SIZE);
                        if (random(3)) Iter_Remove(List, other), model[other] = false;
                        else Iter_Add(List, other), model[other] = true;
                        if (other > i) before[other] = false;
                    }
                    expected = ModelNext(i);
                }
                for (new i; i < SIZE; i++) Check(!before[i] || visited[i], "skipped a value while changing", i, last);
            }
            case 11:
            {
                if (random(10) == 0) { Iter_Clear(List); for (new i; i < SIZE; i++) model[i] = false; }
                // The old way of removing the current value.
                foreach (new i : List)
                {
                    new current = i;
                    if (random(2)) Iter_SafeRemove(List, current, i), model[current] = false;
                }
            }
        }
        if (round % 4 == 0) Compare();
    }
}

stock Collect(const text[], bool:reset = false)
{
    static buffer[256];
    if (reset) buffer[0] = EOS;
    strcat(buffer, text);
    return buffer;
}

stock Add(value)
{
    new text[12];
    format(text, sizeof text, "%d ", value);
    Collect(text);
}

stock Expect(const expected[], const description[])
{
    if (strlen(Collect("")) != strlen(expected) || strcmp(Collect(""), expected))
    {
        failures++;
        printf("FAIL: %s: expected \"%s\", got \"%s\"", description, expected, Collect(""));
    }
    Collect("", true);
}

stock TestForms()
{
    Iter_Clear(List);
    foreach (new i : List) Add(i);
    Expect("", "empty iterator");
    Iter_Add(List, SIZE - 1); Iter_Add(List, 0); Iter_Add(List, 7);

    foreach (new i : List) Add(i);
    Expect("0 7 23 ", "foreach (new i : List)");
    foreach(new i:List) Add(i);
    Expect("0 7 23 ", "foreach(new i:List)");
    foreach ( new i : List ) Add(i);
    Expect("0 7 23 ", "foreach ( new i : List )");
    foreach (new Group:group : List) Add(_:group);
    Expect("0 7 23 ", "foreach (new Group:group : List)");
    foreach (List, i) Add(i);
    Expect("0 7 23 ", "foreach (List, i)");
    foreach (new i : Reverse(List)) Add(i);
    Expect("23 7 0 ", "foreach (new i : Reverse(List))");
    new value, Group:tagged, newest;
    foreach (value : List) Add(value);
    Expect("0 7 23 ", "foreach (value : List)");
    foreach (tagged : List) Add(_:tagged);
    Expect("0 7 23 ", "foreach (tagged : List)");
    foreach (newest : List) { if (newest == 7) break; }
    Check(newest == 7, "variable keeps its value after break", newest);

    Iter_Add(Many[2], 3); Iter_Add(Many[2], 1); Iter_Add(Many[3], 5);
    new x = 2;
    foreach (new i : Many[x]) Add(i);
    foreach (new i : Reverse(Many[2])) Add(i);
    foreach (new Group:i : Many[3]) Add(_:i);
    foreach (new i : Many[0]) Add(i);
    Expect("1 3 3 1 5 ", "arrays of iterators");
    Check(Iter_Count(Many[2]) == 2 && Iter_Contains(Many[2], 3) && Iter_Last(Many[2]) == 3, "functions with arrays of iterators");
    Iter_Init(Many);
    Check(!Iter_Count(Many[2]) && !Iter_Count(Many[3]) && !Iter_Contains(Many[2], 3), "Iter_Init empties every iterator");

    foreach (new a : List) foreach (new b : List) if (a != b) { Add(a); Add(b); } else continue;
    Expect("0 7 0 23 7 0 7 23 23 0 23 7 ", "nested loops on one line");

    new Iterator:Local<5>;
    Iter_Add(Local, 4);
    foreach (new i : Local) Add(i);
    for (new i = Iter_First(List); i != Iter_End(List); i = Iter_Next(List, i)) Add(i);
    Expect("4 0 7 23 ", "local iterator and manual loop");

    // Emptying the iterator ends the loop.
    foreach (new i : List) { Add(i); Iter_Clear(List); }
    Expect("0 ", "Iter_Clear inside a loop");
    Iter_Add(List, SIZE - 1); Iter_Add(List, 0); Iter_Add(List, 7);
    foreach (new i : List) { Add(i); Iter_Remove(List, 7); Iter_Remove(List, 0); Iter_Remove(List, 23); }
    Expect("0 ", "removing everything inside a loop");
    Iter_Add(List, SIZE - 1); Iter_Add(List, 0); Iter_Add(List, 7);
    foreach (new i : Reverse(List)) { Add(i); Iter_Remove(List, i); }
    Expect("23 7 0 ", "removing everything in a reversed loop");
    Check(!Iter_Count(List) && Iter_First(List) == ITER_NONE, "empty after the loop");
    Iter_Add(List, SIZE - 1); Iter_Add(List, 0); Iter_Add(List, 7);

    new seen[SIZE];
    for (new i; i < 3000; i++) seen[Iter_Random(List)]++;
    Check(seen[0] > 800 && seen[7] > 800 && seen[23] > 800, "Iter_Random is even", seen[0], seen[7]);

    // Enough values to take many steps at once.
    new Iterator:All[2]<SIZE>, all[SIZE];
    for (new i; i < SIZE; i++) Iter_Add(All[1], i);
    for (new i; i < 1000 * SIZE; i++) all[Iter_Random(All[1])]++;
    for (new i; i < SIZE; i++) Check(800 < all[i] < 1200, "Iter_Random is even with many values", i, all[i]);
}

stock FirstAbove(minimum)
{
    foreach (new i : List) if (i > minimum) return i;
    return -1;
}

// A loop can be two loops inside, which the script should never notice.
stock TestControlFlow()
{
    Iter_Clear(List);
    Iter_Add(List, 0); Iter_Add(List, 7); Iter_Add(List, 9); Iter_Add(List, 23);

    foreach (new i : List) { Add(i); if (i == 7) break; }
    foreach (new i : List) { Add(i); break; }
    foreach (new Group:i : List) { Add(_:i); if (_:i == 7) break; }
    foreach (List, i) { Add(i); if (i == 7) break; }
    foreach (new i : Reverse(List)) { Add(i); if (i == 9) break; }
    Expect("0 7 0 0 7 0 7 23 9 ", "break");

    foreach (new i : List) { if (i == 7) continue; Add(i); }
    foreach (new i : Reverse(List)) { if (i == 7) continue; Add(i); }
    Expect("0 9 23 23 9 0 ", "continue");

    foreach (new a : List)
    {
        foreach (new b : List)
        {
            if (b == 7) break;
            Add(b);
        }
        if (a == 9) break;
        Add(a);
    }
    Expect("0 0 0 7 0 ", "break in nested loops");

    Check(FirstAbove(7) == 9 && FirstAbove(23) == -1, "return", FirstAbove(7), FirstAbove(23));

    for (new n; n < 2; n++)
    {
        if (n) foreach (new i : List) { Add(i); } else Add(100);
    }
    Expect("100 0 7 9 23 ", "else after a loop");

    foreach (new i : List) { Iter_Remove(List, i); Iter_Remove(List, 7); Add(i); if (i == 9) break; }
    Expect("0 9 ", "break after removing the current value");
    Check(Iter_Count(List) == 1 && Iter_First(List) == 23, "values after that break", Iter_Count(List), Iter_First(List));

    Iter_Add(List, 0); Iter_Add(List, 7);
    foreach (new i : List) { Iter_Remove(List, i); if (i == 7) continue; Add(i); }
    Expect("0 23 ", "continue after removing the current value");

    // Arrays of iterators, with an expression as the index, and local iterators in nested loops.
    new Iterator:Local[3]<SIZE>, one = 1;
    Iter_Add(Local[2], 4); Iter_Add(Local[2], 8); Iter_Add(Many[one], 5); Iter_Add(Many[one], 6);
    foreach (new i : Local[one + 1])
    {
        foreach (new Group:j : Many[Iter_Count(Many[one]) - one]) { Add(i); Add(_:j); }
        Iter_Remove(Local[2], i);
    }
    Expect("4 5 4 6 8 5 8 6 ", "nested loops over arrays of iterators");

    Iter_Add(List, 0); Iter_Add(List, 7); Iter_Add(List, 23);
    new value, values[3];
    foreach (value : List)
    {
        Add(value);
        foreach (values[one] : List)
        {
            if (values[one] == 7) break;
        }
        Add(values[one]);
        Iter_Remove(List, value);
    }
    Expect("0 7 7 7 23 -1 ", "existing variables, nested, while removing");
    Check(value == -1 && values[0] == 0 && values[2] == 0, "existing variables after the loop", value, values[0]);
    Iter_Add(List, 0); Iter_Add(List, 7); Iter_Add(List, 23);
    foreach (value : Reverse(List)) { Add(value); if (value == 7) break; }
    Check(value == 7, "existing variable after break in Reverse", value);
    Expect("23 7 ", "existing variable with Reverse");
    foreach (value : List) {}
    Check(value == ITER_NONE, "existing variable after the loop", value);
}

#define BIG_FIRST (32740)
#define BIG_SIZE (32800)
new Iterator:Big<BIG_SIZE>, bool:bigModel[BIG_SIZE];

// Values above 32767 are stored differently.
stock TestBig()
{
    for (new round; round < 4000; round++)
    {
        new value = random(20) ? BIG_FIRST + random(BIG_SIZE - BIG_FIRST) : random(3);
        if (random(2)) Check(Iter_Add(Big, value) == !bigModel[value], "big Iter_Add", value), bigModel[value] = true;
        else Check(Iter_Remove(Big, value) == bigModel[value], "big Iter_Remove", value), bigModel[value] = false;
        if (round % 8) continue;

        new last = -1, count;
        foreach (new i : Big)
        {
            Check(bigModel[i] && i > last, "big foreach", i, last);
            Check(Iter_Prev(Big, i) == last, "big Iter_Prev", i, Iter_Prev(Big, i));
            last = i;
            count++;
        }
        Check(count == Iter_Count(Big) && Iter_Last(Big) == last, "big Iter_Last", Iter_Last(Big), last);
        foreach (new i : Big)
        {
            // Remove the current value, the next one, or both, and continue.
            if (random(30)) continue;
            new next = Iter_Next(Big, i);
            if (next != -1 && random(2)) Iter_Remove(Big, next), bigModel[next] = false;
            Iter_Remove(Big, i), bigModel[i] = false;
        }
        new left;
        for (new i = BIG_FIRST; i < BIG_SIZE; i++) left += _:bigModel[i];
        for (new i; i < 3; i++) left += _:bigModel[i];
        Check(left == Iter_Count(Big), "big Iter_Count", left, Iter_Count(Big));
    }
}

// Every way to change a small iterator twice or three times inside a loop, compared with a simple array.
#define SMALL 5
stock TestChanges()
{
    new Iterator:Small<SMALL>, bool:has[SMALL];
    for (new kind; kind < 3; kind++) for (new start = 1; start < 1 << SMALL; start++)
    for (new ops; ops < (2 * SMALL) * (2 * SMALL) * (2 * SMALL); ops++)
    {
        Iter_Clear(Small);
        for (new v; v < SMALL; v++) if ((has[v] = !!(start & 1 << v))) Iter_Add(Small, v);
        new at = -1, existing;
        #define STEP(%0) \
            at = SmallNext(has, at, kind == 2); \
            Check(_:%0 == at, "changes inside a loop", start, ops); \
            for (new o = ops, n; n < 3; n++, o /= 2 * SMALL) \
            { \
                new v = o % (2 * SMALL) / 2; \
                if (o & 1) Iter_Add(Small, v), has[v] = true; \
                else Iter_Remove(Small, v), has[v] = false; \
            }
        if (kind == 0) foreach (new i : Small) { STEP(i) }
        if (kind == 1) foreach (existing : Small) { STEP(existing) }
        if (kind == 2) { at = SMALL; foreach (new i : Reverse(Small)) { STEP(i) } }
        Check(SmallNext(has, at, kind == 2) == -1, "loop with changes stopped early", start, ops);
        if (failures > 20) return;
    }
}

stock SmallNext(const bool:has[SMALL], at, bool:reverse)
{
    do at += reverse ? -1 : 1;
    while (0 <= at < SMALL && !has[at]);
    return at < SMALL ? at : -1;
}

stock TestMoreForms()
{
    // Tags with a P, names with `new`, tagged indexes and arrays with two dimensions.
    Iter_Clear(List);
    Iter_Add(List, 2); Iter_Add(List, 5);
    foreach (new WEAPON:weapon : List) Add(_:weapon);
    foreach (new PP:p : Reverse(List)) Add(_:p);
    foreach(new PlayerText:p:List) Add(_:p);
    Expect("2 5 5 2 2 5 ", "tags with a P");
    new renew, i_new, news[2], newest[2];
    foreach (renew : List) Add(renew);
    foreach (i_new : List) Add(i_new);
    foreach (news[1] : List) Add(news[1]);
    foreach (newest[0] : List) Add(newest[0]);
    Expect("2 5 2 5 2 5 2 5 ", "variables with `new` in their name");
    new Group:group = Group:1, Iterator:Grid[2][3]<10>;
    Iter_Clear(Many[1]);
    Iter_Add(Many[1], 3);
    foreach (new i : Many[_:group]) Add(i);
    Iter_Add(Grid[1][2], 4); Iter_Add(Grid[1][2], 9); Iter_Add(Grid[0][1], 7); Iter_Add(Grid[1][0], 1);
    foreach (new i : Grid[1][2]) { Add(i); Iter_Remove(Grid[1][2], i); }
    foreach (renew : Grid[0][1]) Add(renew);
    foreach (new i : Reverse(Grid[1][0])) Add(i);
    foreach (new i : Grid[_:group][0]) Add(i);
    foreach (new i : Grid[0][0]) Add(i);
    Expect("3 4 9 7 1 1 ", "tagged index and two dimensions");
    Iter_Clear(Many[1]);
    Check(Iter_Next(List, cellmax) == -1 && Iter_Next(List, SIZE) == -1 && Iter_Next(List, cellmin) == 2, "Iter_Next with invalid values");
}

stock TestFree()
{
    // Every possible gap, in full and not so full iterators.
    for (new size; size <= SIZE; size++)
    {
        for (new gap; gap < size; gap++)
        {
            Iter_Clear(List);
            for (new i; i < size; i++) if (i != gap) Iter_Add(List, i);
            Check(Iter_Free(List) == gap, "Iter_Free with a gap", Iter_Free(List), gap);
            Iter_Add(List, gap);
            Check(Iter_Free(List) == (size == SIZE ? -1 : size), "Iter_Free without a gap", Iter_Free(List), size);
        }
    }
    Iter_Clear(List);
}

public OnGameModeInit()
{
    TestForms();
    TestControlFlow();
    TestMoreForms();
    TestChanges();
    TestFree();
    TestBig();
    Iter_Clear(List);
    TestRandomOperations();
    printf("PP_FOREACH_TEST_RESULT failures=%d", failures);
    SendRconCommand("exit");
    return 1;
}
