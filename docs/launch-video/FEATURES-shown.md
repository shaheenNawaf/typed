# Features the videos show (checklist, 2026-12-20)

If any of these change in the app, the videos that show it need a re-record or a re-render. The screens come from the demo app (`tool/launch_video/demo_main.dart`) and the real app screenshots.

| Feature | What the video shows | Where |
|---|---|---|
| Voice logging of expenses | One memo, "grab 180, lunch 250, kape 140", becomes 3 entries ("3 entries logged · ₱570.00") | Money ad, trial reels (money body), formats A, C and E, slideshow slide 3 |
| Taglish understanding | "Taglish is fine." / "Taglish? Gets niya." / "naiintindihan Taglish ko." | Trial reels (day body, hooks), UGC cuts, format E #1 |
| Per-day budget until payday | "₱1,228 a day hanggang sahod", "Your ₱ for today, until payday." (payday on the 15th and 30th, 4 days left) | Money ad, formats A and E #2, trial reel h4, slideshow slide 4, Home 6:09 PM screen |
| Spending by category | "kalahati, Food" (Food 53%, ₱2,711 of ₱5,090 for the month) | Format A, slideshow slide 2, money ad |
| Category limits (budgets) | "may limit per category, kita mo agad kung magkano pa natitira"; Food budget at 68% | Format D (end), slideshow slide 5, tour reel |
| Works offline | "Naka-airplane mode? Gumagana pa rin." / "gumagana kahit naka-airplane mode" | Format E #3, trial reel hook |
| Voice reminder with a date | "uy bayad mo na Meralco?" → said into the app → "naka-remind na. bukas." → paid the next day | Format B |
| Voice to tasks | "Say it. Typed sorts it." (f1 listening screen) | Tour reel, UGC cuts |
| Ticking tasks off / swipe done | "Swipe it done.", "Lists that tick off.", F's ticks and Done | Format F, tour reel, checklist outro |
| Voice notes | "Talk it out." → "It turns into a clean note." → "Every note, in one place." | Notes reel |
| Note → checklist that logs money | "List saved · ₱250.00 logged" | UGC cuts, day reel |
| Day view / time jumps | "It tidies itself.", "Day sorted.", "Nothing falls through." (clock pill rolls) | Day reel |
| One app for notes, tasks and money | "3 apps para sa notes, to-do at gastos? Isa lang."; outro chips Notes · Tasks · Money | Trial reel hook, checklist outro |
| Speed vs typing | Typing 3 expenses vs saying them, with timers | Format C |
| Free, no account | Slideshow slide 6 only if build.py says "Free" and "No account" | Slideshow slide 6 |

## Changed in the app since the videos (2026-12-20, branch rich-notes)

The renders were made before these. The demo app runs the real screens, so a re-record picks them up.

| Change | Videos it touches |
|---|---|
| Home title is the month ("December"), not the weekday; week-strip day names 15% larger | Every Home shot: Home 6:09 PM screen, day reel, tour reel, slideshow slide 4 |
| The "UNTIL PAYDAY" label is gone from the money card (it shows only with items to review). The ₱ a day figure is unchanged | Money ad, formats A and E #2, trial reel h4, slideshow slide 4 |
| The now pill on the timeline is a dot; Home no longer shows the time (the phone's status bar does) | Day reel: the "clock pill rolls" time-jump beat has nothing to roll |
| Notes are rich text: headings, bold, highlight, real checkboxes; an Aa formatting row and a new Task icon in the editor bar | Notes reel ("It turns into a clean note"), any editor shot |

## In the app, not in any video yet

| Feature | What it looks like |
|---|---|
| Rich notes without markdown | Typing "- " starts bullets, "[] " a checkbox, "# " a heading; Enter continues a list; Aa for bold, highlight and more |
| Subtasks | Steps inside a task (the demo already seeds them under "Pick up Mia from ballet") |
| Dictating into an open note | "Adding to Trip · As tasks / As written" |
| Voice memo with tasks and money together | "Call Ate Joy at 4, then 180 for Grab" saves the list and logs the ₱180 |

Demo state used on screen: dark theme, payday 15th and 30th, cutoff budget ₱10,000, budgets Food ₱4,000 and Transport ₱1,000 a month, Finance opening on Advanced / Month, clock pinned to Fri 11 Dec 6:09 PM.
