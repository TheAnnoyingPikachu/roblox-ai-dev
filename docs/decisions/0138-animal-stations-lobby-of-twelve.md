# 0138: A lobby of twelve in four groups of three ranches

Date: 2026-12-01. Status: accepted (SHANNON) for the layout; the placement rule is Claude's draft. Task: STATION-216. The groups of three are replaced by decision 0151: a ranch of one's own each.

## Context

A server holds 3 players, each with a ranch behind the hub's mountains (decisions 0023, 0035). SHANNON, 2026-12-01:
"four sets of three ranches all connected with a teleporter that brings you to the hub", "the wave portal will
function as a matchmaker to enter either single player or squad waves at the legion's battlefield", "same server as
the hub can we have everything in one server? ranches and all, anyone in the lobby can join. yes riding in ranch
group and around the hub".

## Decision

- A server holds **12 players**: four groups of three ranches. Everything is on one server: the hub, the
  battlefield and the twelve ranches. A group stands apart from the others; a teleporter joins it to the hub.
- Waves are fought solo or in a **squad of three**, matched at the Wave Portal. Anyone in the lobby can join a squad.
- Riding is inside a ranch group and round the hub. The mountain passes of decision 0035 go.
- **Who gets which ranch** (`src/shared/LobbyRules.luau`, Claude's draft): a player who joins goes to the group with
  room that holds the most of their friends; with no friend here, to the emptiest group, so a friend who joins a
  moment later still finds room beside them.

## Consequences

- Fact: STATION-216 added the rule and its tests; STATION-217 built the twelve-ranch world and wired the rule in.
  Each group is a clearing with a teleporter to the hub and a pass to each of its three valleys; the hub is closed
  but for the road north and has a teleporter to the player's own group.
- Fact: the place holds about 104,000 instances, so it streams (`stations.project.json`: a client holds what is
  within about 1,024 studs of it). SHANNON, 2026-12-01: "can we make it so the other ranches arent loaded as i can
  already feel the lag?" Measured in Studio with one player at their ranch: 104,000 instances and about 25 frames a
  second before, 38,000 and 60 after. The server still holds all twelve.
- Assumption: spreading friendless players (one a group before any group gets a second) is better than filling a
  group at a time. It leaves room for friends; it also means four strangers each start alone in a group.
- Risk: twelve detailed ranches on one server is four times today's load. Not measured, on a server or a phone.

## If rejected

Delete `LobbyRules.luau` and its spec; the game is unchanged.
