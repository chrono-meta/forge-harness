# fh-cartridges

Claude Code plugins («cartridges») that each put a script where a model without them was measured to fail. The model
still does the work; a script decides the part it gets wrong silently, and the result carries a typed status instead of
a confident sentence.

<!-- cartridge-table: copied from docs/cartridges/README.md at export time -->

All numbers are pilot-sized. The numbers in this table were measured with `claude-sonnet-5-5` on a clean runner (no
other instructions loaded), on the fixtures named in EVIDENCE.md. EVIDENCE.md also
lists what each cartridge does not do and what was not measured.

## Install

```
claude plugin marketplace add chrono-meta/fh-cartridges
claude plugin install cart-benchcheck@fh-cartridges
```

Each skill describes when it applies, so after installing you ask in plain words («is it faster now?», «will this run on
our Windows build agents?»). Each plugin's README has its lanes (self-tests) and says what it leaves unchecked.

## Requirements

- Python 3 (standard library only).
- cart-ocr's second engine and cart-winport's relocated run need macOS. Without it they report `SKIPPED` or `UNCHECKED`,
  never a pass.
- cart-ocr's PDF route needs poppler, called as an external program.

## forge-harness

The cartridges follow the module contract of [forge-harness](https://github.com/chrono-meta/forge-harness), which can
admit, load and measure them. They also work as ordinary Claude Code plugins without it.

This repository is generated from forge-harness, where the cartridges live under `plugins/cart-*`. Changes go there;
this tree is rebuilt from it on each forge-harness release, and its version numbers follow forge-harness's.

## License

MIT, see [LICENSE](LICENSE). Idea sources: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
