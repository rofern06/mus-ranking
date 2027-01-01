# Mus Ranking

Project #1 (January 2027) of the [12 AI Projects experiment](https://github.com/rofern06/12-ai-projects-2027): one small software project per month built with a generative AI agent, studying what the AI accelerates, what it gets wrong, and how much supervision it needs.

**Status: in construction.** Architecture decided on 2027-01-01; no code yet. The work plan lives in this repository's issues.

## The problem

Mus is a Spanish card game played in pairs. Our group tracks every match in a spreadsheet: who played, who won, and the running win percentages. It works, but entering a match on a phone is slow, the formulas are fragile, and fixing a wrongly entered match means hunting through rows.

## Architecture (decided 2027-01-01)

- **Mobile-first web app**: everyone in the group opens the same link on their phone; nothing to install.
- **Shared database on Supabase** (free-tier PostgreSQL): matches live in one common database, so the standings update for everyone at once.
- **Why shared, not local**: the first idea was a serverless page storing data in each phone's browser. That was rejected by the human on day one: if the group plays a night he misses and someone else records the result, his phone would never see it. A common database is the whole point.
- **Accounts by email link** (magic link, no passwords to remember) for the group members.
- **Security rules**: only group members can write (add, edit or delete matches); database keys and secrets never enter this repository — configuration lives in environment variables outside git.

## January scope (closed)

- **Group login**: email-link accounts and a member list for the group.
- **Register a match in seconds from a phone**: two pairs, result, automatic date (editable).
- **Automatic standings per player**: matches, wins, win percentage and recent streak, with no formulas to babysit.
- **Correctable history**: search by player, edit or delete a wrongly entered match, with confirmation.
- **Import the existing history** from the current spreadsheet, verifying the totals against the sheet before trusting the import — no starting from zero.
- **CSV export** of the full history, so the data is never locked inside the app.
- **Professional close**: a README the human can explain, tests for standings and import, CI, and a demo by the end of the month.

## Explicitly out of scope for January

- Notifications.
- ELO ratings or "best pair" statistics.
- A native mobile app.

These may come later if time allows; they are not promised for January.

## What we are measuring

- Whether the app actually replaces the spreadsheet in real matches, or the group goes back to it.
- AI errors while importing the history and computing standings, and who catches them.
- How long it takes to reach the first genuinely useful version.
- What the shared-database decision costs in setup and supervision versus the serverless first idea.

January is a loaded month (exams, project deadlines, travel), so the plan is a base now, the main build in the second half of the month, and an honestly recorded pause if needed. Commits only for real progress.

## Licence

MIT — see [LICENSE](LICENSE).
