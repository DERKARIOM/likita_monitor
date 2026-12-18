# Alarm sounds

The official files from the Likita Care brief (`sons/` folder) were not
available, so these are **stand-ins** with the expected names:

| File | Source | License (as stated by the source) |
| --- | --- | --- |
| `alarm-critical.wav` | [BigSoundBank](https://bigsoundbank.com/), ["Electronic alarm buzzer 1"](https://bigsoundbank.com/electronic-alarm-buzzer-1-s0035.html) (ID 0035), by Joseph Sardin | BigSoundBank free licence; credit appreciated (https://bigsoundbank.com/droit.html) |
| `alarm-technical.wav` | SFXMint, "UI beep 60" | CC0 1.0 per third-party listings, check on sfxmint |

To use the official files, overwrite these two files with the ones from
`sons/` (same names), then rebuild. No code change is needed.

If a file is missing the app keeps working, shows "Son indisponible" /
"Fichier son manquant" in the sound bar, and alarms are visual only.
