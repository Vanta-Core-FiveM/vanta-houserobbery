# vanta-houserobbery

House robberies for [Vanta Core](https://github.com/Vanta-Core-FiveM/vanta-core). Forked from qb-houserobbery.

- **Breaking in:** use a `lockpick` (plus a `screwdriverset`) or an `advancedlockpick` at the front door of one of
  59 houses around the map. A Vanta skill check (easier with the advanced pick) opens the door; a failed pick can
  break. Only during the day (06:00 to 22:00 on vanta-weathersync's clock) when `Config.LimitTime` is on.
- **Inside:** the door stays open for 25 minutes, so friends can follow you in. Ten cupboards, closets and shelves
  per house can be searched once each (a skill check), for 0 to 3 rewards from `Config.Rewards` (jewellery,
  thermite, crypto sticks, food, a golf club or a combat pistol...). Fingerprints are left without gloves.
- **Police:** `Config.PoliceOnDutyRequired` police on duty (0 by default), and a 20% chance per break-in to alert
  them, at most once per house while it's open.
- **vanta-target:** entering an open house, leaving it and searching the cupboards are target options (the inside
  ones are added when you go in and removed when you leave). With `setr UseTarget false` or without vanta-target,
  the `[E]` prompts are used instead. Picking the door is still done by using the lockpick item.
- The house config is a list of front doors plus one shared furniture layout per tier, instead of the same ten
  cupboards copied into every house.

## Requirements

- [vanta-core](https://github.com/Vanta-Core-FiveM/vanta-core)
- [vanta-inventory](https://github.com/Vanta-Core-FiveM/vanta-inventory) for the picks and the loot
- [vanta-smallresources](https://github.com/Vanta-Core-FiveM/vanta-smallresources), which makes lockpicks usable
- **qb-interior** (or any resource with its `CreateHouseRobbery` / `DespawnInterior` client exports, set in
  `Config.InteriorResource`): it spawns the robbery interior under the house. Without it, the door can be picked but
  nobody can go in.
- Optional: [vanta-weathersync](https://github.com/Vanta-Core-FiveM/vanta-weathersync) (time of day),
  [vanta-policejob](https://github.com/Vanta-Core-FiveM/vanta-policejob) (alerts and fingerprints)

## Installation

Put this folder in your `resources` directory and add, after `vanta-core`, `vanta-inventory` and `qb-interior`:

```cfg
ensure vanta-houserobbery
```

It also answers to the `qb-houserobbery` name. Settings, houses, furniture and rewards are in `config.lua`.
Stand in a house's interior and use `/gethroffset` to get the offset for a new searchable spot.

### For other resources

Police alerts are sent on the server as `TriggerEvent('vanta-policejob:server:Alert', source, message, coords)`
(`Config.PoliceAlertEvent`). The lockpick is picked up from vanta-smallresources's `lockpicks:UseLockpick` client
event; this resource only reacts when the player is standing at a front door, so vanta-vehiclekeys (which reacts
next to locked vehicles) isn't affected.

## Security

The server owns every house: whether it's open and until when, who went in, which cupboards were searched or are
being searched, and the loot. A client can only ask:

- **Breaking in:** the server checks the time of day, the police on duty, that you're at that door and carry the
  pick (and screwdriver set), one try every 3 seconds; the skill check must take as long as it can be played, and
  the server rolls whether a failed pick breaks and whether the police are called.
- **Going in:** only through a door that's open, standing at it.
- **Searching:** only after going in, standing at that cupboard in the interior, once per cupboard, one person at a
  time, and the server picks how many items and which. (The skill checks themselves run on the client.)

### Changes from qb-houserobbery

- **Any house could be opened from anywhere:** `qb-houserobbery:server:enterHouse` opened whatever house a client
  named, with no lockpick, no police, no distance and no time check, and put the client inside.
- **Free loot:** `qb-houserobbery:server:searchFurniture` paid whoever was within 45 m of the front door (not in
  the house), with no skill check, no timing and without having gone in. Together with the hole above, a cheater
  could empty all 59 houses in seconds, every 25 minutes.
- **Anyone could block any cupboard** for everyone with `qb-houserobbery:server:SetBusyState`.
- **The police count, the time of day, the lockpick and screwdriver checks, the break chance and the police alert
  chance were all on the client**, so a cheater robbed with no police, at any hour, without the items, never broke a
  pick and never alerted anyone.
- Bugs: the time limit never worked (the client read `Config.UseClockHours`, which doesn't exist, instead of
  `Config.LimitTime`; had it worked, the check `return`ed out of the door-prompt loop for good); the client marked
  a cupboard searched even when the server refused; the whole house config was sent to every client on load and
  replaced its own copy; the alert went through `police:server:policeAlert` from the client.
- Replaced: `qb-minigames` (a hard dependency) with the Vanta skill check; `qb-inventory:client:requiredItems` with
  vanta-inventory's. No external scripts or CDNs.

## Testing

```sh
lua tools/test_server.lua
node --check html/app.js
```

Runs the server code against fake natives (130 checks: the old events are gone, police, time of day, picks and
the screwdriver, distance, skill check timing, breaking picks, alerts, going in, searching only from inside the
interior, one person per cupboard, server-rolled loot and unique items, leaving, closing, every client file parses,
every text key exists and every house has furniture and rewards for its tier).

## Credits

Based on qb-houserobbery by Kakarot and the QBCore Framework team; their history is kept in this repository's git log.

## License

GPL-3.0, like qb-houserobbery (see LICENSE).
