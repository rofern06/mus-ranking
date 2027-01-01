import { test } from 'node:test';
import assert from 'node:assert/strict';
import { computeStandings, validateMatch } from '../src/standings.js';
import { readSupabaseConfig } from '../src/supabaseClient.js';

const players = [
  { id: 'a', display_name: 'Ana' },
  { id: 'b', display_name: 'Berto' },
  { id: 'c', display_name: 'Carmen' },
  { id: 'd', display_name: 'Dani' },
  { id: 'e', display_name: 'Elena' },
];

const match = (id, played_on, winning_pair, pair1, pair2) => ({
  id,
  played_on,
  winning_pair,
  seats: [
    ...pair1.map((player_id) => ({ pair_number: 1, player_id })),
    ...pair2.map((player_id) => ({ pair_number: 2, player_id })),
  ],
});

test('standings: wins, percentage and streak from pair results', () => {
  const matches = [
    match('m1', '2027-01-01', 1, ['a', 'b'], ['c', 'd']),
    match('m2', '2027-01-02', 2, ['a', 'c'], ['b', 'd']),
    match('m3', '2027-01-03', 1, ['a', 'b'], ['c', 'd']),
  ];
  const table = computeStandings(players, matches);
  const byId = Object.fromEntries(table.map((row) => [row.player_id, row]));

  assert.equal(byId.a.matches_played, 3);
  assert.equal(byId.a.wins, 2);
  assert.equal(byId.a.win_percentage, 66.7);
  assert.equal(byId.a.streak, 1); // won the latest, lost the one before
  assert.equal(byId.d.wins, 1);
  assert.equal(byId.d.streak, -1);
  assert.equal(byId.e.matches_played, 0);
  assert.equal(byId.e.win_percentage, null);
  assert.equal(table[0].player_id, 'b'); // 2 wins in 2 matches = 100%
});

test('validateMatch mirrors the database constraints', () => {
  assert.deepEqual(
    validateMatch({ pair1: ['a', 'b'], pair2: ['c', 'd'], winningPair: 1 }),
    [],
  );
  assert.ok(
    validateMatch({ pair1: ['a', 'a'], pair2: ['c', 'd'], winningPair: 1 })
      .some((p) => p.includes('two seats')),
  );
  assert.ok(
    validateMatch({
      pair1: ['a', 'b'], pair2: ['c', 'd'], winningPair: 1,
      scorePair1: 2, scorePair2: 3,
    }).some((p) => p.includes('does not lead')),
  );
  assert.ok(
    validateMatch({
      pair1: ['a', 'b'], pair2: ['c', 'd'], winningPair: 2,
      scorePair1: 3,
    }).some((p) => p.includes('both pairs')),
  );
});

test('supabase config fails loudly without env vars, never defaults', () => {
  assert.throws(() => readSupabaseConfig({}), /VITE_SUPABASE_URL/);
  assert.deepEqual(
    readSupabaseConfig({ VITE_SUPABASE_URL: 'https://x.supabase.co', VITE_SUPABASE_ANON_KEY: 'anon' }),
    { url: 'https://x.supabase.co', anonKey: 'anon' },
  );
});
