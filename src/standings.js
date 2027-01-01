// Pure standings calculation, shared by the app and the tests.
// The database `standings` view computes the same totals; this module adds
// the recent streak, which depends on match order (issue #4).

/**
 * @param {Array<{id: string, display_name: string}>} players
 * @param {Array<{id: string, played_on: string, winning_pair: 1|2,
 *   seats: Array<{pair_number: 1|2, player_id: string}>}>} matches
 *   Matches in any order; streaks use played_on, newest first.
 * @returns {Array<{player_id: string, display_name: string,
 *   matches_played: number, wins: number, losses: number,
 *   win_percentage: number|null, streak: number}>}
 *   streak > 0 = consecutive wins, streak < 0 = consecutive losses.
 */
export function computeStandings(players, matches) {
  const ordered = [...matches].sort((a, b) =>
    a.played_on < b.played_on ? 1 : a.played_on > b.played_on ? -1 : 0,
  );

  return players
    .map((player) => {
      const mine = ordered.filter((match) =>
        match.seats.some((seat) => seat.player_id === player.id),
      );
      const won = (match) =>
        match.seats.some(
          (seat) =>
            seat.player_id === player.id &&
            seat.pair_number === match.winning_pair,
        );
      const wins = mine.filter(won).length;
      const losses = mine.length - wins;

      let streak = 0;
      for (const match of mine) {
        const result = won(match) ? 1 : -1;
        if (streak === 0 || Math.sign(streak) === result) streak += result;
        else break;
      }

      return {
        player_id: player.id,
        display_name: player.display_name,
        matches_played: mine.length,
        wins,
        losses,
        win_percentage:
          mine.length === 0
            ? null
            : Math.round((1000 * wins) / mine.length) / 10,
        streak,
      };
    })
    .sort(
      (a, b) =>
        (b.win_percentage ?? -1) - (a.win_percentage ?? -1) ||
        b.matches_played - a.matches_played ||
        a.display_name.localeCompare(b.display_name),
    );
}

/**
 * Validate a match before sending it to Supabase. The database enforces the
 * same rules; this gives the form instant feedback (issue #3).
 * @returns {string[]} human-readable problems, empty when valid.
 */
export function validateMatch({ pair1, pair2, winningPair, scorePair1, scorePair2 }) {
  const problems = [];
  const seats = [...(pair1 ?? []), ...(pair2 ?? [])];
  if (!Array.isArray(pair1) || pair1.length !== 2) problems.push('pair 1 needs exactly 2 players');
  if (!Array.isArray(pair2) || pair2.length !== 2) problems.push('pair 2 needs exactly 2 players');
  if (new Set(seats).size !== seats.length) problems.push('a player cannot occupy two seats');
  if (winningPair !== 1 && winningPair !== 2) problems.push('winning pair must be 1 or 2');
  const hasScore1 = scorePair1 !== null && scorePair1 !== undefined;
  const hasScore2 = scorePair2 !== null && scorePair2 !== undefined;
  if (hasScore1 !== hasScore2) problems.push('score needs both pairs or neither');
  if (hasScore1 && hasScore2) {
    if (winningPair === 1 && !(scorePair1 > scorePair2)) problems.push('pair 1 won but does not lead the score');
    if (winningPair === 2 && !(scorePair2 > scorePair1)) problems.push('pair 2 won but does not lead the score');
  }
  return problems;
}
