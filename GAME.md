# AmberDinos (working title)

Melt your way through a pitch-black amber cave by torchlight, and free the dinosaurs that stare back at you.

## The loop

1. Walk up to the amber with your torch. The cave is dark, so you only see what is close.
2. Hold click (R2, or the MELT button on touch) to melt it. The crystal wall sheds a layer at a time and shards fly to you as amber.
3. A dinosaur fades into view when you get near it, and its eyes follow you. Melt it out and it eats amber for you.
4. Trade amber at the forge by the door for the next tool, from torch to plasma lance.
5. Reach the key 90 studs in. The next cave has harder amber that pays more.

The number that drives everything is melting power. Deeper amber is harder and worth more.

## How the amber works

The amber is one wall made of 1-stud columns. Each column stores how far it has been melted, and melting one drags its neighbours along so the wall always slopes and stays walkable. The server owns those numbers and sends each melt to every player, who replays it, so co-op only sends a few bytes per hit. `src/shared/Cave` holds the rules.

On screen it is a single live `EditableMesh`. Every 2.5 studs of depth has its own set of crystal facets, and the surface slides from one set to the next as it melts.

The dinosaurs come from `tools/dino/sculpt.py`, which writes `src/shared/DinoMeshes`. To rebuild them:

```sh
pip install numpy scipy scikit-image fast-simplification
python tools/dino/sculpt.py src/shared/DinoMeshes
```

## Tuning

| Change | File |
| --- | --- |
| Cave size, hardness, reveal distance | `src/shared/Config/CaveConfig.luau` |
| Tool prices, power, reach, flame colours | `src/shared/Config/ToolConfig.luau` |
| Dino colours, size, bite strength | `src/shared/Config/DinoConfig.luau` |
| Where the first cave's dinos sit | `src/shared/Cave/Layout.luau` |
| Sounds | `src/shared/Config/SoundConfig.luau` |

Chat commands in Studio: `!amber 5000`, `!tool 4`, `!dig 40`, `!free 7`, `!level 2`.

## Build checklist

- [x] Amber wall that melts in crystal layers and stays in sync between players
- [x] Torch, flame and five tool upgrades
- [x] Seven hidden dinos that reveal up close, get freed and dig
- [x] Amber counter, forge prices, key progress bar
- [x] Key at the end, then a harder cave
- [ ] Play test in Studio on computer, phone and controller
- [ ] Real sounds in place of the built-in Roblox ones
- [ ] Freed dinos follow you into the next cave
- [ ] Opening shot through the amber to the key
- [ ] Lobby and party size areas
