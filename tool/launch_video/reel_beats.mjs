// Measured shots and rings for the trial reels' still bodies (notes, tour) and the h5 hook.
// Every box is a fraction of the 1236x2628 store screen (docs/store-screenshots/screens), measured
// from the pixels: `tight` is the named element's own bounds. reel.mjs adds the ring's gap.
// A shot is { S, ay, py, sc }: the screen is S px tall and its point at fraction ay of its height
// sits at canvas y py; sc is how far down the caption's scrim is solid. Each beat's ay is the
// middle of its tight box and py is 950, so the ringed element's middle sits at y 950.
// ax/px are the same for x (default: the middle of the screen at x 540). Only the badge beat moves
// them, because the badge sits at the right edge of the screen.
export const ASPECT = 412 / 876;
const PY = 950;
const mid = (b) => (b.y0 + b.y1) / 2;
const beat = (screen, cap, tight, S, extra = {}) => ({ screen, cap, tight, S, ay: +mid(tight).toFixed(4), py: PY, sc: 330, ax: 0.5, px: 540, ...extra });

export const NOTES = {
  dur: 2.6,
  beats: [
    beat('n_listening', 'Talk it out.', { x0: 0.051, x1: 0.9345, y0: 0.7572, y1: 0.89 }, 2150),
    beat('n_review', 'It turns into a clean note.', { x0: 0.0494, x1: 0.9353, y0: 0.7256, y1: 0.8417 }, 2150),
    beat('n_notes', 'Every note, in one place.', { x0: 0.0453, x1: 0.9547, y0: 0.3082, y1: 0.4566 }, 2100),
    beat('m_ledger', 'Even your gastos.', { x0: 0.0898, x1: 0.9102, y0: 0.2534, y1: 0.4178 }, 2300),
  ],
};

export const TOUR = {
  dur: 2.3,
  beats: [
    beat('f1_listening_tasks', 'Say it. Typed sorts it.', { x0: 0.0485, x1: 0.9515, y0: 0.6073, y1: 0.895 }, 2100, { ay: 0.4829, py: 560 }),
    beat('home_609pm', '₱ for today, until payday.', { x0: 0.0494, x1: 0.9506, y0: 0.2694, y1: 0.3402 }, 2100),
    beat('t_swipe_done', 'Swipe it done.', { x0: 0.055, x1: 0.945, y0: 0.2504, y1: 0.3158 }, 2150),
    beat('f6_list', 'Lists that tick off.', { x0: 0.0461, x1: 0.9539, y0: 0.2066, y1: 0.484 }, 2100),
    beat('n_notes', 'Notes, from your voice.', { x0: 0.0453, x1: 0.9547, y0: 0.1553, y1: 0.4566 }, 2100),
    beat('m_budgets', "See what's left.", { x0: 0.0413, x1: 0.9587, y0: 0.5705, y1: 0.687 }, 2100),
    beat('n_listening', 'All on your phone.', { x0: 0.6731, x1: 0.9515, y0: 0.7089, y1: 0.7352 }, 2100),
  ],
};

// h5: the screen at S 2300 with the transcript's top line at y 560 (its top is at 0.4829 of the
// screen's height, measured from the pixels), a push-in of 5% over the 2.4 s hook, the ring around
// the TASK label down to the bottom of the last money card.
export const H5 = {
  screen: 'f1_listening_tasks', S: 2300, ay: 0.4829, py: 560, sc: 330,
  tight: { x0: 0.0485, x1: 0.9515, y0: 0.6073, y1: 0.895 },
  ringAt: 1.0, ringDur: 1.4,
};
