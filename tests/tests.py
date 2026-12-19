"""Run with pp_kit_tests."""


def tests(run):
    run("iterators", "iterators")
    run("iterators without the built-in ones", "iterators", defines={
        "PP_FOREACH_NO_PLAYERS": "", "PP_FOREACH_NO_VEHICLES": "", "PP_FOREACH_NO_ACTORS": "",
    })
    run("PawnPlus containers", "containers")
    run("players, vehicles and actors", "server", filterscripts=["server_filterscript"], autoload=False)
