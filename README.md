# Mus Ranking

Project #1 (January 2027) of the [12 AI Projects experiment](https://github.com/rofern06/12-ai-projects-2027): one small software project per month built with a generative AI agent, studying what the AI accelerates, what it gets wrong, and how much supervision it needs.

**Status: in construction.** No code yet — this README records the agreed scope before building starts.

## The problem

Mus is a Spanish card game played in pairs. Our group tracks every match in a spreadsheet: who played, who won, and the running win percentages. It works, but entering a match on a phone is slow, the formulas are fragile, and fixing a wrongly entered match means hunting through rows.

## January scope (closed)

- **Register a match in seconds from a phone**: two pairs, result, automatic date (editable).
- **Automatic standings per player**: matches, wins, win percentage and recent streak, with no formulas to babysit.
- **Correctable history**: search by player, edit or delete a wrongly entered match, with confirmation.
- **Import the existing history** from the current spreadsheet, verifying the totals against the sheet before trusting the import — no starting from zero.
- **CSV export** of the full history, so the data is never locked inside the app.
- **Professional close**: a README the human can explain, tests for standings and import, CI, and a demo by the end of the month.

## Explicitly out of scope for January

- Login/accounts for the whole group.
- Notifications.
- ELO ratings or "best pair" statistics.
- A native mobile app.

These may come later if time allows; they are not promised for January.

## What we are measuring

- Whether the app actually replaces the spreadsheet in real matches, or the group goes back to it.
- AI errors while importing the history and computing standings, and who catches them.
- How long it takes to reach the first genuinely useful version.

January is a loaded month (exams, project deadlines, travel), so the plan is a base now, the main build in the second half of the month, and an honestly recorded pause if needed. Commits only for real progress.

## Licence

MIT — see [LICENSE](LICENSE).
