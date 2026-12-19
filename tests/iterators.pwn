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
                foreach (new i : List)
                {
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

    Iter_Add(List, 0); Iter_Add(List, 7);
    new value;
    foreach (value : List) {}
    Check(value == ITER_NONE, "existing variable after the loop", value);
}

public OnGameModeInit()
{
    TestForms();
    TestControlFlow();
    Iter_Clear(List);
    TestRandomOperations();
    printf("PP_FOREACH_TEST_RESULT failures=%d", failures);
    SendRconCommand("exit");
    return 1;
}
