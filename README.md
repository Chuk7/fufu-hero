# Fufu Hero: Dani's Bottomless Belly edition

An owambe food-catching game for Abuj Connect. Pick a guest, catch the jollof, dodge the slippers.

Play: https://chuk7.github.io/fufu-hero/

- Everything is in `index.html` (no build step).
- Shared leaderboard: create a free Supabase project, run `supabase/setup.sql` in its SQL editor, then put the project URL and anon key in the `SUPA` line of `index.html`. Without keys, scores are kept on each player's device.

## Last One Standing

Live true-or-lie knockout game for a group: https://chuk7.github.io/fufu-hero/last-one-standing/

- Host opens `?host` on a laptop or TV and shares the code or WhatsApp link; players join on their phones with `?join=CODE`.
- Live play uses Supabase Realtime broadcast (no tables needed). Answers are encrypted to the host's key.
- Music in `last-one-standing/music/` is from Pixabay (Pixabay Content License, free to use in games): "Afrobeat Afro Summer" by MondaMusic, "Afrobeat" by kiravale, "Afrobeat Afro Beat" by playstarz_music.
- Test without a server: open `?host&net=local` and `?join=CODE&net=local` in tabs of the same browser.
