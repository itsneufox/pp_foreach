"""Run with pp_kit_tests."""

import random
import time


class Riders:
    """Moves players in and out of vehicles, and remembers who should be where."""

    def __init__(self, server, count):
        self.server, self.number, self.inside = server, 0, {}
        self.players = [self.join(f"Rider_{i}") for i in range(count)]
        # A player can only get in after the vehicles are streamed in.
        time.sleep(1.5)

    def join(self, name):
        player = self.server.join(name)
        player.spawn()
        player.walk()
        return player

    def check(self, what):
        self.number += 1
        asked = next(player for player in self.players if player)
        asked.command(f"/all {self.number}")
        answer = asked.wait("message", contains=f"answer {self.number}")["text"].split()[2:]
        vehicles = {}
        for player in sorted(self.inside):
            vehicles.setdefault(self.inside[player], []).append(str(player))
        expected = [f"{','.join(vehicles[vehicle])}@{vehicle}" for vehicle in sorted(vehicles)]
        assert answer == expected, f"{what}: {answer}, and not {expected}"

    def ride(self, player, vehicle, seat):
        player.ride(vehicle, seat)
        self.inside[player.id] = vehicle
        self.settle()

    def walk(self, player):
        player.walk()
        self.inside.pop(player.id, None)
        self.settle()

    def put(self, player, vehicle, seat):
        self.players[0].command(f"/put {player.id} {vehicle} {seat}")
        self.inside[player.id] = vehicle

    def settle(self):
        # Packets of different players can arrive in any order.
        time.sleep(0.06)


def vehicles(server, moves=150, seed=None):
    riders = Riders(server, 5)
    john, ann, bob, eve, sam = riders.players
    riders.check("nobody is in a vehicle")
    riders.ride(ann, 1, 0)
    riders.ride(john, 1, 1)
    riders.ride(eve, 1, 2)
    riders.ride(bob, 3, 0)
    riders.check("two vehicles")
    assert john.ask("/forms 1") == ["forms 106333 1"]

    # The server doesn't call OnPlayerStateChange for this.
    john.ask("/loud")
    ann.collect(0)
    riders.ride(ann, 2, 0)
    riders.check("from one vehicle to another")
    assert not ann.collect(), "there was a callback, so this doesn't test what it should"

    # Also before the player's own game says so.
    riders.put(sam, 1, 3)
    riders.check("PutPlayerInVehicle")
    riders.ride(sam, 1, 3)
    riders.check("after PutPlayerInVehicle")

    # Everybody in John's vehicle, who is the first one to leave it.
    assert john.ask("/move 4") == ["moved 3"]
    riders.inside.update({player.id: 4 for player in (john, eve, sam)})
    riders.check("moved inside the loop")

    bot = int(john.ask("/botid")[0])
    john.command("/bot 4 5")
    riders.inside[bot] = 4
    time.sleep(0.3)
    riders.check("an NPC")

    john.command("/new")
    new = int(john.wait("message", contains="new ")["text"].split()[1])
    riders.put(john, new, 1)
    riders.put(ann, new, 2)
    riders.check("a new vehicle")
    assert john.ask(f"/crush {new}")[-1] == "crushed 1"
    del riders.inside[john.id], riders.inside[ann.id]
    riders.check("a destroyed vehicle")

    chance = random.Random(seed)
    for move in range(moves):
        player = chance.choice(riders.players)
        vehicle, seat = chance.randint(1, 4), riders.players.index(player)
        what = chance.choice(("ride", "ride", "put", "walk"))
        if what == "walk":
            riders.walk(player)
        else:
            getattr(riders, what)(player, vehicle, seat)
        riders.check(f"random move {move}: {player.name} {what} {vehicle}")

    # Leaving, in every way.
    for player, vehicle in ((ann, 1), (bob, 1), (eve, 2), (sam, 2)):
        riders.ride(player, vehicle, riders.players.index(player))
    riders.walk(john)
    riders.inside.pop(bot)
    john.command(f"/bot 3 0")
    riders.inside[bot] = 3
    time.sleep(0.3)
    riders.check("before leaving")
    ann.quit()
    time.sleep(0.5)
    del riders.inside[ann.id]
    riders.check("after a player left")
    assert f"left from a vehicle: {ann.id}" in server.log()
    assert john.ask("/kickall 2")[-1] == "kicked 2"
    time.sleep(0.5)
    del riders.inside[eve.id], riders.inside[sam.id]
    riders.check("after a kick inside the loop")


def tests(run):
    run("iterators", "iterators")
    run("iterators without the built-in ones", "iterators", defines={
        "PP_FOREACH_NO_PLAYERS": "", "PP_FOREACH_NO_VEHICLES": "", "PP_FOREACH_NO_ACTORS": "",
    })
    run("PawnPlus containers", "containers")
    run("players, vehicles and actors", "server", filterscripts=["server_filterscript"], autoload=False)
    run("players in vehicles", "vehicles", players=vehicles)
