# XORA widgets: design rules

Apple's discipline, XORA's own look. Every card on the desktop, lock screen,
and phone follows these rules. A card that breaks one doesn't ship.

## What a card is for
1. **One job.** A card answers one question at a glance: what time is it,
   what's playing, what's next, is my phone near. If it needs two answers,
   it's two cards.
2. **Glanceable in one second.** The answer is the biggest thing on the card.
   Everything else is quieter.
3. **Tap goes deeper.** Tapping opens the app behind the card. The card itself
   holds only the two or three actions people use most (play/pause, next).

## How it looks
4. **Three type levels, never more.** Label (small, quiet), primary (large),
   secondary (medium, 60-65% opacity). Numbers use even-width digits so a
   ticking clock or timer never jiggles.
5. **Small labels in capitals with letter spacing; everything else in
   sentence case.**
6. **Concentric corners.** Anything inside a card has a corner radius of the
   card's radius minus its padding, so curves stay parallel.
7. **One accent.** The XORA accent color appears once per card, on the main
   action. Everything else is white at different strengths.
8. **Glass with a floor.** Cards are tinted glass. With no graphics chip,
   the same card is solid; it never looks broken or washed out.

## How it behaves
9. **Never empty, never broken.** Every card has a designed state for
   "nothing here" (Not Playing, No events today, No phone nearby) that keeps
   the same size, so the desktop never jumps.
10. **Calm motion.** Changes crossfade in about 200 ms. Nothing moves by
    itself while idle. Reduce Motion turns all of it into instant changes.
11. **Feedback on every press.** Buttons dim on hover and shrink slightly on
    press, about 120 ms.

## What it costs (part of the hard budget)
12. **Event-driven, not polling.** Music, phone and calendar cards update when
    something changes. Nothing checks in the background on a loop.
13. **Clocks tick once a minute, on the minute.**
14. **Hidden means asleep.** Covered or off-screen cards stop all timers.
15. **No new processes.** Cards run inside the desktop that's already running.
