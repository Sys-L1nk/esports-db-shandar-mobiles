// Fixed, read-only queries shown on the "SQL Showcase" page.
// The SQL text is sent to the browser too, so the page shows exactly what ran.

const queries = [
  // ---------------- Joins ----------------
  {
    key: 'inner-join',
    group: 'Joins',
    title: 'INNER JOIN: players with their team',
    description: 'Only players that belong to a team. Free agents are left out because they have no matching team row.',
    sql: `SELECT  p.gamer_tag, p.player_role, t.team_name, t.region
FROM    Players p
INNER JOIN Teams t ON p.team_id = t.team_id
ORDER BY t.team_name, p.gamer_tag;`,
  },
  {
    key: 'inner-join-matchcard',
    group: 'Joins',
    title: 'INNER JOIN: full match card (6 tables)',
    description: 'Matches joined to Tournaments, Teams three times (team 1, team 2, winner) and Referees.',
    sql: `SELECT  m.match_id, tr.tournament_name, m.stage,
        t1.team_name AS team_1, t2.team_name AS team_2,
        CONCAT(m.team1_score, ' - ', m.team2_score) AS score,
        w.team_name AS winner, r.full_name AS referee
FROM    Matches m
INNER JOIN Tournaments tr ON m.tournament_id = tr.tournament_id
INNER JOIN Teams t1       ON m.team1_id = t1.team_id
INNER JOIN Teams t2       ON m.team2_id = t2.team_id
INNER JOIN Teams w        ON m.winner_team_id = w.team_id
INNER JOIN Referees r     ON m.referee_id = r.referee_id
ORDER BY m.match_date;`,
  },
  {
    key: 'left-join',
    group: 'Joins',
    title: 'LEFT JOIN: all players, even free agents',
    description: 'Every row from Players is kept. Players with no team show NULL in team_name.',
    sql: `SELECT  p.gamer_tag, p.status, t.team_name
FROM    Players p
LEFT JOIN Teams t ON p.team_id = t.team_id
ORDER BY t.team_name, p.gamer_tag;`,
  },
  {
    key: 'left-join-venues',
    group: 'Joins',
    title: 'LEFT JOIN: tournaments hosted per venue',
    description: 'Venues that never hosted a tournament still appear, with a count of 0.',
    sql: `SELECT  v.venue_name, v.city, COUNT(tr.tournament_id) AS tournaments_hosted
FROM    Venues v
LEFT JOIN Tournaments tr ON tr.venue_id = v.venue_id
GROUP BY v.venue_name, v.city
ORDER BY tournaments_hosted DESC;`,
  },
  {
    key: 'right-join',
    group: 'Joins',
    title: 'RIGHT JOIN: all teams, even with no players',
    description: 'Every row from Teams (the right table) is kept. Teams without players show NULL player columns.',
    sql: `SELECT  t.team_name, p.gamer_tag, p.player_role
FROM    Players p
RIGHT JOIN Teams t ON p.team_id = t.team_id
ORDER BY t.team_name;`,
  },
  {
    key: 'right-join-referees',
    group: 'Joins',
    title: 'RIGHT JOIN: referees and their matches',
    description: 'Referees who have not officiated any match are still listed.',
    sql: `SELECT  r.full_name, r.certification_level, m.match_id, m.match_date
FROM    Matches m
RIGHT JOIN Referees r ON m.referee_id = r.referee_id
ORDER BY r.full_name;`,
  },
  {
    key: 'self-join',
    group: 'Joins',
    title: 'SELF JOIN: rookies paired with their captain',
    description: 'Players is joined to itself. captain_id in one copy matches player_id in the other.',
    sql: `SELECT  rookie.gamer_tag   AS player,
        rookie.player_role AS player_role,
        captain.gamer_tag  AS captain,
        captain.full_name  AS captain_name,
        t.team_name
FROM    Players rookie
INNER JOIN Players captain ON rookie.captain_id = captain.player_id
INNER JOIN Teams t         ON rookie.team_id = t.team_id
ORDER BY t.team_name;`,
  },
  {
    key: 'self-join-region',
    group: 'Joins',
    title: 'SELF JOIN: teams from the same region',
    description: 'Teams joined to Teams on region. a.team_id < b.team_id lists each pair once.',
    sql: `SELECT  a.team_name AS team_a, b.team_name AS team_b, a.region
FROM    Teams a
INNER JOIN Teams b ON a.region = b.region AND a.team_id < b.team_id;`,
  },
  {
    key: 'full-join',
    group: 'Joins',
    title: 'FULL OUTER JOIN: sponsors and contracts',
    description: 'All sponsors and all contracts. Sponsors with no contract show NULL contract columns.',
    sql: `SELECT  s.sponsor_name, sc.contract_id, sc.contract_type, sc.contract_value, sc.status
FROM    Sponsors s
FULL OUTER JOIN Sponsorship_Contracts sc ON s.sponsor_id = sc.sponsor_id
ORDER BY s.sponsor_name;`,
  },
  {
    key: 'full-join-unmatched',
    group: 'Joins',
    title: 'FULL OUTER JOIN: only the unmatched rows',
    description: 'Players without a team and teams without players, in one result.',
    sql: `SELECT  p.gamer_tag, t.team_name
FROM    Players p
FULL OUTER JOIN Teams t ON p.team_id = t.team_id
WHERE   p.player_id IS NULL OR t.team_id IS NULL;`,
  },

  // ---------------- Views ----------------
  {
    key: 'vw-roster',
    group: 'Views',
    title: 'vw_TeamRoster',
    description: 'Team names with each player on the roster.',
    sql: 'SELECT * FROM vw_TeamRoster ORDER BY team_name, gamer_tag;',
  },
  {
    key: 'vw-results',
    group: 'Views',
    title: 'vw_MatchResults',
    description: 'Readable match results with team names, winner and referee.',
    sql: 'SELECT * FROM vw_MatchResults ORDER BY match_date DESC;',
  },
  {
    key: 'vw-leaderboard',
    group: 'Views',
    title: 'vw_PlayerLeaderboard',
    description: 'Career kills, deaths, assists, KDA and MVP awards per player.',
    sql: 'SELECT * FROM vw_PlayerLeaderboard ORDER BY kda DESC;',
  },
  {
    key: 'vw-financials',
    group: 'Views',
    title: 'vw_TeamFinancials',
    description: 'Prize earnings, active sponsorship value, merch revenue and payroll per team.',
    sql: 'SELECT * FROM vw_TeamFinancials ORDER BY prize_earnings DESC;',
  },
  {
    key: 'vw-mentorship',
    group: 'Views',
    title: 'vw_CaptainMentorship',
    description: 'A view built on the self join: each captain and the players they mentor.',
    sql: 'SELECT * FROM vw_CaptainMentorship ORDER BY team_name, mentee;',
  },
  {
    key: 'vw-upcoming',
    group: 'Views',
    title: 'vw_UpcomingTournaments',
    description: 'Updatable view WITH CHECK OPTION. Only upcoming tournaments.',
    sql: 'SELECT * FROM vw_UpcomingTournaments;',
  },

  // ---------------- Reports (aggregates, subqueries, function) ----------------
  {
    key: 'merch-revenue',
    group: 'Reports',
    title: 'GROUP BY + HAVING: merch revenue per team',
    description: 'Total units and revenue per team, only teams above 10,000.',
    sql: `SELECT  t.team_name, SUM(ms.quantity) AS units_sold, SUM(ms.total_amount) AS revenue
FROM    Merchandise_Sales ms
JOIN    Teams t ON t.team_id = ms.team_id
GROUP BY t.team_name
HAVING  SUM(ms.total_amount) > 10000
ORDER BY revenue DESC;`,
  },
  {
    key: 'kda-function',
    group: 'Reports',
    title: 'Scalar function: dbo.fn_PlayerKDA',
    description: 'Calls the user-defined function for every player.',
    sql: `SELECT gamer_tag, dbo.fn_PlayerKDA(player_id) AS kda
FROM   Players
ORDER BY kda DESC;`,
  },
  {
    key: 'above-avg-salary',
    group: 'Reports',
    title: 'Subquery: players paid above average',
    description: 'The inner query finds the average salary of paid players.',
    sql: `SELECT gamer_tag, salary
FROM   Players
WHERE  salary > (SELECT AVG(salary) FROM Players WHERE salary > 0)
ORDER BY salary DESC;`,
  },
  {
    key: 'sponsorship-split',
    group: 'Reports',
    title: 'CASE inside SUM: sponsorship value per team',
    description: 'Active value next to lifetime value for each team.',
    sql: `SELECT  t.team_name,
        SUM(CASE WHEN sc.status = 'Active' THEN sc.contract_value ELSE 0 END) AS active_value,
        SUM(sc.contract_value) AS lifetime_value
FROM    Teams t
LEFT JOIN Sponsorship_Contracts sc ON sc.team_id = t.team_id
GROUP BY t.team_name
ORDER BY lifetime_value DESC;`,
  },
  {
    key: 'prize-by-game',
    group: 'Reports',
    title: 'Aggregates: prize pool by game',
    description: 'COUNT, SUM, AVG and MAX over tournaments grouped by game title.',
    sql: `SELECT  game_title,
        COUNT(*)        AS tournaments,
        SUM(prize_pool) AS total_prize_pool,
        AVG(prize_pool) AS avg_prize_pool,
        MAX(prize_pool) AS biggest_prize_pool
FROM    Tournaments
GROUP BY game_title;`,
  },
  {
    key: 'indexes',
    group: 'Reports',
    title: 'System catalog: indexes in the database',
    description: 'Lists the indexes created in REQ 9.',
    sql: `SELECT  OBJECT_NAME(i.object_id) AS table_name, i.name AS index_name, i.type_desc, i.is_unique
FROM    sys.indexes i
WHERE   OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1 AND i.name IS NOT NULL
ORDER BY table_name, index_name;`,
  },
];

module.exports = queries;
