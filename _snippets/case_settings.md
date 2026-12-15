:::{admonition} Which case am I running?
:class: note

All run commands on this page read their settings from
`setups/case_settings.sh` in this repository. Source it once in every new terminal, from the top of your
copy of the tutorial repository:

```bash
export TUTORIAL_CASE=60km          # "lowres" is coming soon
source setups/case_settings.sh
```

| Setting | 60 km case (available) | Low-resolution case (coming soon) |
|---|---|---|
| MPAS mesh | `x1.163842` (163,842 cells, ~60 km spacing) | TBD |
| Analysis time | 2024-08-13 00 UTC (6-h window) | TBD |
| Ensemble size (3DEnVar) | 60 members | TBD |
| MPI tasks / PBS resources | 256 tasks, 4 nodes, ~30 min | TBD |
| Data folder | `$TUTORIAL_DATA/60km` | `$TUTORIAL_DATA/<lowres>` |

The low-resolution case will run on one node in a few minutes, which makes it better for a classroom.
When it is ready, only `setups/case_settings.sh` and this table need to change.
:::
