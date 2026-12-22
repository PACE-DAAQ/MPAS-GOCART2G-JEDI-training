:::{admonition} Which case am I running?
:class: note

All run commands on this page read their settings from
`setups/case_settings.sh` in this repository. Source it once in every new terminal, from the top of your
copy of the tutorial repository:

```bash
export TUTORIAL_CASE=lowres        # or 60km
source setups/case_settings.sh
```

| Setting | 60 km case (`60km`) | Low-resolution case (`lowres`) |
|---|---|---|
| MPAS mesh | `x1.163842` (163,842 cells, ~60 km spacing) | `x1.40962` (40,962 cells, ~120 km spacing) |
| Analysis time | 2024-08-13 00 UTC (6-h window) | 2024-07-22 18 UTC (6-h window), Canadian wildfire smoke |
| Ensemble size (3DEnVar) | 60 members | 60 members |
| Static B correlations | one per species (`univariate`) | one shared by all species (`duplicated`) |
| Localization (3DEnVar) | 1200 km / 30 km | 600 km / 30 km |
| MPI tasks / PBS resources | 256 tasks, 4 nodes, ~30 min | 128 tasks, 1 node, a few minutes |
| Data folder | `$TUTORIAL_DATA/60km` | `$TUTORIAL_DATA/120km` |

The low-resolution case runs on one node in a few minutes, which makes it better for a classroom.
`lowres` is the default. So far only the 120 km data are staged in `$TUTORIAL_DATA`.
:::
