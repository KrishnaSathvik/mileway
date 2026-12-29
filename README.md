# Mileway

An iPhone app for exploring America's highways: where every road goes, what it passes, and why it has its number.

- `docs/PLAN.md`: what is being built and why it is built this way
- `docs/DATA.md`: where every fact and line comes from, and what was left out
- `CREDITS.md`: sources and licenses

## Run it

Open `Mileway.xcodeproj` in Xcode 26, pick an iPhone and press Run. Xcode fetches MapLibre, the only outside library. To run it on your own iPhone, choose your team under Signing & Capabilities first.

- `Mileway/`: the app (SwiftUI)
- `Packages/MilewayKit/`: roads, search and the wording, with tests that also run without a simulator
- `MilewayUITests/`: walks through every flow as a new user
- `scripts/screenshots.sh`: takes a picture of every screen, light and dark
- `scripts/data/`: how the road data was made
