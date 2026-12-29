# Where the data comes from

879 roads ship inside the app. They were built in December 2026 with the scripts in `scripts/data/`.

| Kind | Roads | Length from the official log | Length measured on the map |
|---|---|---|---|
| Main Interstates | 82 | 66 | 16 |
| City Interstates (three digits, and Hawaii's H-201) | 240 | 98 | 142 |
| US highways | 208 | 160 | 48 |
| State freeways and expressways | 311 | 0 | 311 |
| Toll roads | 21 | 0 | 21 |
| Scenic roads and old Route 66 | 17 | 0 | 17 |

An official length is used only when the measured line agrees with it within 2 percent. Otherwise the road was extended, cut or moved since the log was made, or the log and the map disagree about where it ends, and the app shows the measured length.

## Lines, exits, towns, tolls

From Overture Maps, release 2026-12-16.0, which takes its roads from OpenStreetMap. The pieces that carry a number are joined into one line from the west or south end to the other. Where two roads share their way and the map names only one, the gap is bridged along the other. Meetings, shared stretches, tolls, states and towns are worked out from these lines.

State highways are included only when they are freeways or expressways for a large part. Ordinary state roads are not in the app.

## Heights

Terrain Tiles on AWS, sampled along each line and smoothed. For twelve roads the app shows a surveyed height that is documented elsewhere, such as 11,158 feet for I-70 (`official.py`). Tunnels and bridges can still differ from the ground by a few dozen feet.

## Directions

Interstates with even numbers run west to east and odd ones south to north, and most US highways do the same. Where the signs say otherwise, as on US 550, `turn.py` follows the signs.

## Written parts

- History: 128 roads have a written past: 80 of the 82 main Interstates, 22 US highways and 26 other roads, most of them with a name. Each was written from its Wikipedia article, read in December 2026, in Mileway's own words, and links to it. All other Interstates show the year they joined the system. Other roads show what their number says and nothing else.
- Cities: 56 metro areas. Denver and Kansas City were written by hand. The others are built by rules from the map: which side of the city a road is on, where it goes on to, what it joins (`cities.py`).
- Collections and the time machine: `collect.py` and `moments.py`, each moment with its source.
- Number rules: the Interstate and US highway articles on Wikipedia, which cite AASHTO.

## Known gaps

- I-695 around Baltimore stops at the Key Bridge, which fell in 2024.
- Interstates that are still being built (I-69, I-49, I-11, I-14, I-42, I-57, I-87 in North Carolina) are drawn as they are signed today, in pieces.
- Exit lists depend on what mappers have entered. A few exits have no name or no number.
- State sign shapes: California, Colorado and the round ones are drawn like the real sign. The others use one simple plate with the state's letters.

## Building it again

Make a work folder next to the repository and run the scripts there, in this order: `pull*`, `nets`, `routes`, `lists`, `roads1`, `roads2`, `prep`, `elev`, `roads3`, `joins`, `export`, `pack`, `official`, `names`, `sights`, `network`, `outlines`, `mapbase`, `mapfile`, `merge`, `relief`, `style`, `cities`, `stories`, `collect`, `moments`, `ends`, `turn`. They need Python with numpy, scipy, shapely, pyproj, pyarrow, pyshp and Pillow, and a good deal of time: they read the whole country.
