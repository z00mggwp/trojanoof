# Contributing

Everything runs in [Lune](https://github.com/lune-org/lune), Studio is not needed:

```sh
lune run build      # writes dist/TrojanOof.lua and dist/oof.luau
lune run tests/run
```

The rules are in `src/rules.luau`. A new rule needs a line in the table of `tests/run.luau` with a script that has the trick, and one with an honest script that looks alike. False alarms are worse than a missing rule: people stop reading.

Did you find a backdoor that Trojan Oof does not know? Open an issue with the lines that matter. Please do not post working links to such assets, only what the code looks like.
