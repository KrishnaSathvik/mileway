# Where the data comes from

877 roads ship inside the app. They were built in December 2026 with the scripts in `scripts/data/`.

| Kind | Roads | Published length | Length measured on the map |
|---|---|---|---|
| Main Interstates | 82 | 75 | 7 |
| City Interstates (three digits, and Hawaii's H-201) | 240 | 224 | 16 |
| US highways | 208 | 162 | 46 |
| State freeways and expressways | 309 | 264 | 45 |
| Toll roads | 21 | 1 | 20 |
| Scenic roads and old Route 66 | 17 | 0 | 17 |

On December 29, 2026 every Interstate, every state road and the 52 best-known US highways were compared with their own articles: length, both ends, direction, tolls, and for Interstates the year. The corrections are in `checked.json`, `checked-main.json`, `states.json` and `states-rest-*.json`, and are applied by `shape.py`, `states.py`, `states2.py` and `facts.py`. Where the article leaves out stretches shared with other roads, the measured length stays.

## Lines, exits, towns, tolls

From Overture Maps, release 2026-12-16.0, which takes its roads from OpenStreetMap. The pieces that carry a number are joined into one line from the west or south end to the other. Where two roads share their way and the map names only one, the gap is bridged along the other. Meetings, shared stretches, tolls, states and towns are worked out from these lines.

State highways are included only when they are freeways or expressways for a large part. Ordinary state roads are not in the app.

## Heights

Terrain Tiles on AWS, sampled along each line and smoothed. For twelve roads the app shows a surveyed height that is documented elsewhere, such as 11,158 feet for I-70 (`official.py`). Tunnels and bridges can still differ from the ground by a few dozen feet.

## Directions

Interstates with even numbers run west to east and odd ones south to north, and most US highways do the same. Where the signs say otherwise, as on US 550, `turn.py` follows the signs.

## Written parts

- History: 128 roads have a written past: 80 of the 82 main Interstates, 22 US highways and 26 other roads, most of them with a name. Each was written from its Wikipedia article, read in December 2026, in Mileway's own words, and links to it. All other Interstates show the year they got their number, or the year their first part opened. Other roads show what their number says and nothing else.
- Cities: 56 metro areas, all written by hand (`citytext.txt`, built with `citytext.py`), each statement compared with the road's article.
- Rebuild order: `again.py`, `facts.py`, `stories.py`, `citytext.py`, `collect.py`, then `mapfile.py` for the four zoom groups and the merge.
- Collections and the time machine: `collect.py` and `moments.py`, each moment with its source.
- Number rules: the Interstate and US highway articles on Wikipedia, which cite AASHTO.

## Known gaps

- I-695 around Baltimore is drawn as a full ring. The Key Bridge, which fell in 2024, is being built again.
- Interstates that are still being built (I-69, I-49, I-11, I-14, I-42, I-57, I-87 in North Carolina) are drawn as they are signed today, in pieces.
- Exit lists depend on what mappers have entered. A few exits have no name or no number.
- State sign shapes: California, Colorado and the round ones are drawn like the real sign. The others use one simple plate with the state's letters.

## Building it again

Make a work folder next to the repository and run the scripts there, in this order: `pull*`, `nets`, `routes`, `lists`, `roads1`, `roads2`, `prep`, `elev`, `roads3`, `joins`, `export`, `pack`, `official`, `names`, `sights`, `network`, `outlines`, `mapbase`, `mapfile`, `merge`, `relief`, `style`, `cities`, `stories`, `collect`, `moments`, `ends`, `turn`. They need Python with numpy, scipy, shapely, pyproj, pyarrow, pyshp and Pillow, and a good deal of time: they read the whole country.
