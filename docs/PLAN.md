# Mileway: plan

Written Dec 29, 2026, before the first line of the app.

## What it is

Open the app and you are looking at the country's roads. Pick one, see where it goes, and follow it from end to end.
No sign-up, no questions, no permission prompts on the way in.

A welcome screen on the first launch says what the app is. Then four tabs: **Map**, **Discover**, **Compare**, **Saved**. Search is reachable from all of them.

## Screens

1. Map: home map, map layers, road preview, what road am I on
2. Search: results for a number that several roads share (470), roads between two cities
3. Road page: overview, stops (with the sights), hills, connections, history
4. Ride along in 3D: driving, mountains in 3D, crossing a state line
5. Discover: home, collection, rankings, a state, a city, a city's roads explained, how numbers work, signs
6. Compare: pick roads, results
7. Saved: saved roads and places, passport
8. Time machine, poster, no connection and empty screens

Left out on purpose: turn-by-turn directions, traffic, prices, bookings, chat, accounts, GPS trip recording, the website.

## Decisions from the research

**Road shapes: Overture Maps, release 2026-12-16.0.** Its roads are OpenStreetMap roads, with the signed route numbers attached
to each piece. Pieces that carry one number are joined into one line from end to end, and that line is measured.
The check is strict: measured length against the official length. For Interstates the difference is usually under half a percent
(I-70: 2,172.7 measured, 2,171.7 official). That is what makes it possible to cover every signed Interstate
*and* every US highway with a full page, not only the famous ones.

**Lengths, end points and first years:** the FHWA Route Log for Interstates and AASHTO's log for US highways, both as listed on Wikipedia.
When the measured line and the official figure disagree by more than 2 percent, the road has usually grown since the log was
printed. Then the app shows the measured figure.

**The map: MapLibre Native**, a free map engine and the only outside library. Everything needed to look at the country ships
inside the app: hills down to a regional level, roads, state lines, towns, lettering. Finer hills, small streets and satellite
pictures load while you look at them. Without a connection the app still opens, searches and shows every road.

**Hills:** Terrain Tiles on AWS, printed in one green ink. The same data gives the climb of each road and the mountains in 3D.

**Ride along in 3D: Metal**, which comes with iOS. Mountains are built on the phone from the height data. In the first
drawing they were too smooth and the road stopped. Three changes fix that: finer heights, shading computed from heights twice as fine
as the shape itself, and a road that is laid over the land all the way to the horizon.

**Saved things** stay on the phone, in one small file.

## The look

Highway signs, not a travel app. White, asphalt, sign green as the one accent. Yellow only ever means "you are here".
Overpass, a free font drawn from US highway lettering. The black road band is how you move: it picks a road on the map,
steps through a city, and is the timeline of the ride. Dark mode keeps the same roles.

Words: no term that a first-time user would have to look up. Road words (like "beltway") are only used where the app explains them.

## Building and checking

There is no Mac here, so GitHub's Macs build the app, run the tests, walk through the flows and photograph every screen.
