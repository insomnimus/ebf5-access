Sound sources live in `extra-sounds/`. Each mod build runs
`dev/prepare_sounds.py` to stage the files referenced by the Embed tags
in this directory under `.tools/dev/generated/audio/`. The compiler embeds
the staged files in AccessMod.swf. Compatible 44.1 kHz MP3s are copied
unchanged. FFmpeg converts other sample rates to 44.1 kHz and takes only
the first channel of `wall-bump.wav` for the mono wall cue.

The five concrete footsteps are trimmed MP3 conversions of Kenney's
`footstep_concrete_000.ogg` through `004.ogg` from
[Impact Sounds](https://kenney.nl/assets/impact-sounds), licensed under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
