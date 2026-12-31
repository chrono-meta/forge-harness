# Cartridges

Cartridges are Claude Code plugins that each put a script where a model without them was measured to fail. The model
still does the work; a script decides the part it gets wrong silently, and the result carries a typed status instead of
a confident sentence. In forge-harness's module contract a cartridge is a **module**
([`fh_module_contract.md`](../../knowledge/shared/harness-core/fh_module_contract.md)): it may add constraints and
may never weaken the core floor.

They are **opt-in**. Installing forge-harness, or adding its marketplace, loads none of them; you install the one you
need.

| cartridge | what the script decides | measured (details in [EVIDENCE.md](EVIDENCE.md)) |
|---|---|---|
| [cart-ocr](../../plugins/cart-ocr) | OCR of scans, photos and screenshots: sum row, calibrated second engine, look-alike characters, a status per field | silent wrong values 6 / 7 / 7 → 0 / 0 / 1 (shipped version 1 / 0 / 0) |
| [cart-serialcanon](../../plugins/cart-serialcanon) | serial fiction against a typed canon: overdue foreshadowing, passed decision deadlines, names used too early | planted defects 10 / 18 → 18 / 18 |
| [cart-benchcheck](../../plugins/cart-benchcheck) | before/after benchmark claims: outliers counted (not removed), Mann-Whitney U, `~` for no change | «% faster» on no-change data 7 / 9 → 0 / 9 |
| [cart-winport](../../plugins/cart-winport) | Python scripts for Windows build agents: pinned machine paths, locale-codec I/O, a relocated run under cp949 | held-out scripts 6 / 12 → 12 / 12 |

All numbers are pilot-sized. They were measured with `claude-sonnet-5-5` on a clean runner (no other instructions
loaded), on the fixtures named in EVIDENCE.md. EVIDENCE.md also lists what each cartridge does not do and what was not
measured.

## Install

```
claude plugin marketplace add chrono-meta/forge-harness
claude plugin install cart-benchcheck@forge-harness
```

Each skill describes when it applies, so after installing you ask in plain words («is it faster now?», «will this run on
our Windows build agents?»). Each plugin's README has its lanes (self-tests) and says what it leaves unchecked.

The npm package (`@chrono-meta/fh-gate`) does not contain the cartridges. They install from this repository through the
marketplace, and their versions move with forge-harness's version.

[chrono-meta/fh-cartridges](https://github.com/chrono-meta/fh-cartridges) holds the cartridges alone, as a copy
generated from these folders ([EXPORT.md](EXPORT.md)).

## Requirements

- Python 3 (standard library only).
- cart-ocr's second engine and cart-winport's relocated run need macOS. Without it they report `SKIPPED` or
  `UNCHECKED`, never a pass.
- cart-ocr's PDF route needs poppler, called as an external program.

## How the layer is kept separate from the core

`scripts/test_cartridge_layer_lanes.sh` checks, on every run of the suite:

- each cartridge passes the module check and runs standalone;
- each one is admitted by `scripts/cartridge_admit.py` with the hash pinned in `scripts/cartridge_layer.pins`;
- no cartridge carries a hook, a server, a settings file or an inline hook in its `plugin.json`;
- no file outside the layer names a cartridge, apart from Markdown, the marketplace listing and the paths listed in
  `scripts/cartridge_layer.allow`, each with its reason;
- npm packs none of them;
- the core checks that walk the plugin folders exit 0 with the cartridges and without them;
- 14 planted defects (13 bad cartridges, and a README that loses the count without them) are refused, each by the
  check named for it.

What the lane does not see: a reference built at run time (a name assembled from pieces), a change that re-pins its
own hash in the same pull request (the pin makes re-admission visible in the diff; it does not judge the change), and
whether a cartridge fires for the right request.

## Idea sources

[ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md). The cartridges are under forge-harness's MIT license.
