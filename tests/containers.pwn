// Run by run.py. Loops over PawnPlus containers.
#define PP_SYNTAX_FOR_LIST
#include <open.mp>
#include <pp_foreach>

#define INT_MIN cellmin

new failures;
new Iterator:List<10>, Iterator:Pool<10>, Iterator:Map<10>;
enum Group { NO_GROUP = -1 }
enum _:e_ASSIST_DATA { AssistPlayer, Float:AssistX, AssistState, AssistText[12] }
enum { ASSIST_STATE_ADMINREQUEST = 1, ASSIST_STATE_PENDING }

main() {}

stock Check(bool:condition, const description[], a = 0, b = 0)
{
    if (condition) return;
    failures++;
    printf("FAIL: %s (%d, %d)", description, a, b);
}

new got[64], gotCount;
stock Add(value) got[gotCount++] = value;

stock Expect(const description[], const expected[], count = sizeof expected)
{
    Check(gotCount == count, description, gotCount, count);
    for (new i; i < count && i < gotCount; i++) Check(got[i] == expected[i], description, got[i], expected[i]);
    gotCount = 0;
}

stock ExpectNothing(const description[])
{
    Check(!gotCount, description, gotCount);
    gotCount = 0;
}

stock List:MakeList()
{
    new List:list = list_new();
    list_add(list, 3); list_add(list, -5); list_add(list, 0); list_add(list, INT_MIN); list_add(list, 3);
    return list;
}

stock List:Pick(List:list, unused) { return unused ? list : list; }

stock TestLists()
{
    new List:list = MakeList();
    foreach (new v : List(list)) Add(v);
    foreach(new v:List(list))Add(v);
    foreach ( new v : List( list ) ) Add(v);
    foreach (new v : List(Pick(list, 1))) Add(v);
    Expect("list forms", {3, -5, 0, INT_MIN, 3, 3, -5, 0, INT_MIN, 3, 3, -5, 0, INT_MIN, 3, 3, -5, 0, INT_MIN, 3});
    foreach (new Group:g : List(list)) { new Group:copy = g; Add(_:copy); }
    Expect("list with a tag", {3, -5, 0, INT_MIN, 3});

    foreach (new v : List(list)) { if (v == -5) continue; if (v == INT_MIN) break; Add(v); }
    Expect("continue and break", {3, 0});
    foreach (new a : List(list)) foreach (new b : List(list)) if (a == -5 && b <= 0) Add(b);
    Expect("nested", {-5, 0, INT_MIN});

    foreach (new v : List(list)) { Add(v); if (v == 3 || v == 0) iter_erase(foreach_iter(v), true); }
    Expect("visited while erasing", {3, -5, 0, INT_MIN, 3});
    foreach (new v : List(list)) Add(v);
    Expect("left after erasing", {-5, INT_MIN});
    foreach (new v : List(list)) iter_set(foreach_iter(v), v + 1);
    foreach (new v : List(list)) Add(v);
    Expect("iter_set", {-4, INT_MIN + 1});
    foreach (new v : List(list)) iter_erase(foreach_iter(v), true);
    Check(!list_size(list), "erasing everything", list_size(list));
    foreach (new v : List(list)) Add(v);
    ExpectNothing("empty list");

    // Any other change does the same as with for_list, which usually ends the loop.
    list_add(list, 1); list_add(list, 2); list_add(list, 3);
    foreach (new v : List(list)) { Add(v); if (v == 1) list_remove(list, 0); }
    Expect("list_remove ends the loop", {1});
    list_delete(list);
    list = MakeList();
    new List:same = MakeList(), count;
    foreach (new v : List(list)) { count++; list_add(list, 9); }
    for_list (it : same) { count--; list_add(same, 9); }
    Check(!count, "list_add inside a loop", count);
    list_delete(same);
    list_delete(list);

    new List:floats = list_new();
    list_add(floats, -1.5); list_add(floats, 2.25);
    new Float:sum;
    foreach (new Float:f : List(floats)) sum += f;
    Check(sum == 0.75, "floats");
    list_delete(floats);

    new List:texts = list_new(), text[16];
    list_add_str(texts, "one"); list_add_str(texts, "two");
    foreach (new t : List(texts)) { iter_get_str(foreach_iter(t), text); Add(text[0]); Add(text[2]); }
    Expect("strings", {'o', 'e', 't', 'o'});
    list_delete(texts);
}

stock TestMaps()
{
    new Map:map = map_new(true);
    map_add(map, 7, 70); map_add(map, -2, -20); map_add(map, 0, 5);
    foreach (new key : Map(map)) { Add(key); Add(iter_get(foreach_iter(key))); Add(map_get(map, key)); }
    Expect("map", {-2, -20, -20, 0, 5, 5, 7, 70, 70});
    foreach (new Group:key : Map(map)) if (_:key <= 0) iter_erase(foreach_iter(key), true);
    foreach (new key : Map(map)) Add(key);
    Expect("erasing from a map", {7});
    map_delete(map);

    new Map:unordered = map_new(), sum, count;
    for (new i; i < 100; i++) map_add(unordered, i, i * 2);
    foreach (new key : Map(unordered)) { sum += key; count++; Check(iter_get(foreach_iter(key)) == key * 2, "unordered value", key); }
    Check(count == 100 && sum == 4950, "unordered map", count, sum);
    foreach (new key : Map(unordered)) if (key % 2) iter_erase(foreach_iter(key), true);
    Check(map_size(unordered) == 50, "erasing from an unordered map", map_size(unordered));
    map_delete(unordered);
}

stock TestPools()
{
    new Pool:pool = pool_new();
    new first = pool_add(pool, -1), second = pool_add(pool, 20), third = pool_add(pool, 30);
    #pragma unused first, third
    pool_remove(pool, second);
    foreach (new v : Pool(pool)) Add(v);
    Expect("pool", {-1, 30});
    foreach (new v : Pool(pool)) if (v == -1) iter_erase(foreach_iter(v), true);
    foreach (new v : Pool(pool)) Add(v);
    Expect("erasing from a pool", {30});
    pool_delete(pool);
}

stock TestArrays()
{
    new List:queue = list_new(), data[e_ASSIST_DATA];
    for (new i = 1; i <= 5; i++)
    {
        data[AssistPlayer] = i;
        data[AssistX] = i * 1.5;
        data[AssistState] = i % 2 ? ASSIST_STATE_ADMINREQUEST : ASSIST_STATE_PENDING;
        format(data[AssistText], 12, "text %d", i);
        list_add_arr(queue, data);
    }
    new requests, pending, Float:sum;
    foreach(new assist[e_ASSIST_DATA]: List(queue))
    {
        switch(assist[AssistState])
        {
            case ASSIST_STATE_ADMINREQUEST: ++requests;
            case ASSIST_STATE_PENDING: ++pending;
        }
        sum += assist[AssistX];
        Add(assist[AssistPlayer]);
        Add(assist[AssistText][5]);
    }
    Check(requests == 3 && pending == 2, "switch in an array loop", requests, pending);
    Check(sum == 22.5, "floats in an array");
    Expect("list of arrays", {1, '1', 2, '2', 3, '3', 4, '4', 5, '5'});

    // Changes to the copy stay in the copy, unless they are written back.
    foreach (new a[e_ASSIST_DATA] : List(queue)) a[AssistPlayer] = 99;
    foreach (new a[e_ASSIST_DATA] : List(queue)) { Add(a[AssistPlayer]); a[AssistPlayer] *= 10; iter_set_arr(foreach_iter(a), a); }
    foreach (new a[e_ASSIST_DATA] : List(queue)) if (a[AssistPlayer] != 30) iter_erase(foreach_iter(a), true);
    foreach (new a[e_ASSIST_DATA] : List(queue)) Add(a[AssistPlayer]);
    Expect("writing back and erasing arrays", {1, 2, 3, 4, 5, 30});
    foreach (new a[e_ASSIST_DATA] : List(queue)) foreach (new b[e_ASSIST_DATA] : List(queue)) Add(a[AssistPlayer] + b[AssistPlayer]);
    Expect("nested arrays", {60});
    list_delete(queue);

    new List:points = list_new(), Float:total;
    list_add_arr(points, Float:{1.0, 2.0, 3.0}); list_add_arr(points, Float:{4.0, 5.0, 6.5});
    foreach (new Float:pos[3] : List(points)) total += pos[0] + pos[2];
    Check(total == 14.5, "tagged arrays");
    list_delete(points);

    new Map:names = map_new(true), Pool:pool = pool_new();
    map_str_add(names, "bob", 5); map_str_add(names, "amy", 7);
    foreach (new name[8] : Map(names)) { Add(name[0]); Add(iter_get(foreach_iter(name))); }
    Expect("map with string keys", {'a', 7, 'b', 5});
    pool_add_str(pool, "x1"); pool_add_str(pool, "y2");
    foreach (new text[8] : Pool(pool)) Add(text[1]);
    Expect("pool of strings", {'1', '2'});
    new Map:data2 = map_new(true);
    data[AssistPlayer] = 41; map_add_arr(data2, 8, data);
    data[AssistPlayer] = 42; map_add_arr(data2, 9, data);
    foreach (new key : Map(data2))
    {
        new value[e_ASSIST_DATA];
        iter_get_arr(foreach_iter(key), value);
        Add(key); Add(iter_get_key(foreach_iter(key))); Add(value[AssistPlayer]);
    }
    Expect("map with array values", {8, 8, 41, 9, 9, 42});
    map_delete(names); map_delete(data2); pool_delete(pool);
}

stock Deep(List:list, depth)
{
    new sum;
    foreach (new v : List(list)) sum += depth ? Deep(list, depth - 1) : v;
    return sum;
}

stock TestLengths()
{
    // Elements that are shorter or longer than the array, after a full one.
    new source[300], List:list = list_new(), n;
    for (new i; i < sizeof source; i++) source[i] = i + 1;
    for (new size = 1; size <= sizeof source; size++)
    {
        list_add_arr(list, source);
        list_add_arr(list, source, _, size);
    }
    foreach (new a[200] : List(list))
    {
        new size = n % 2 ? n / 2 + 1 : sizeof source, wrong;
        for (new i; i < sizeof a; i++) if (a[i] != (i < size ? i + 1 : 0)) wrong++;
        Check(!wrong, "cells of a shorter element", size, wrong);
        n++;
    }
    Check(n == 2 * sizeof source, "loop over different lengths", n);
    list_clear(list);

    list_add(list, 1); list_add(list, 2); list_add(list, 3);
    Check(Deep(list, 3) == 27 * 6, "recursion", Deep(list, 3));
    n = 0;
    foreach (new v : List(list)) { n++; if (v == 2) list_delete(list); }
    Check(n == 2, "list_delete inside a loop", n);
}

// Iterators with the same names still work, also next to containers.
stock TestNames()
{
    new List:list = MakeList();
    Iter_Add(List, 1); Iter_Add(List, 4); Iter_Add(Map, 2); Iter_Add(Pool, 3);
    foreach (new i : List) Add(i);
    foreach (new i : Map) Add(i);
    foreach (new i : Pool) Add(i);
    foreach (new i : Reverse(List)) Add(i);
    Expect("iterators with these names", {1, 4, 2, 3, 4, 1});
    foreach (new i : List) foreach (new v : List(list)) if (v == 0) Add(i);
    foreach (new v : List(list)) foreach (new i : List) if (v == 0) Add(i);
    foreach (new Group:i : List) foreach (new Group:v : List(list)) if (_:v == 0) Add(_:i);
    Expect("mixed", {1, 4, 1, 4, 1, 4});
    list_delete(list);
}

public OnGameModeInit()
{
    TestLists();
    TestMaps();
    TestPools();
    TestArrays();
    TestLengths();
    TestNames();
    printf("PP_FOREACH_TEST_RESULT failures=%d", failures);
    SendRconCommand("exit");
    return 1;
}
