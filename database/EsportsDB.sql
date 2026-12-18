/* ============================================================================
   ESPORTS TOURNAMENT & TEAM MANAGEMENT SYSTEM
   DB Lab Project, Microsoft SQL Server (T-SQL)

   Tracks pro gaming leagues, player transfers, match stats, sponsorships
   and prize pools.

   Run the whole file in SSMS (F5) on a fresh server. Every section is
   labelled with the lab requirement it covers:

     REQ 1  Create the database and USE it
     REQ 2  Create 10 tables (each with 6+ attributes)
     REQ 3  Insert data into every table
     REQ 4  ADD, DROP (written, not executed), VIEW and UPDATE
     REQ 5  INNER, LEFT, RIGHT, SELF and FULL OUTER JOIN
     REQ 6  DBMS implementation (constraints, procedures, functions,
            triggers, transactions)
     REQ 7  Manipulating data with DML statements
     REQ 8  Using DDL statements to create and manage tables
     REQ 9  Indexes, views and Data Control Language
   ============================================================================ */


/* ============================================================================
   REQ 1: CREATE THE DATABASE AND USE IT
   ============================================================================ */

-- Session options needed for computed columns, filtered indexes and views.
-- SSMS turns these on by default; sqlcmd does not, so they are set here.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE DATABASE EsportsDB;
GO

USE EsportsDB;
GO


/* ============================================================================
   REQ 2: CREATE 10 TABLES
   Order matters because of foreign keys: parent tables first.

   Venues                 where tournaments are played
   Teams                  pro teams
   Players                players; captain_id points back to Players (SELF JOIN)
   Referees               match officials
   Sponsors               companies that sponsor teams
   Tournaments            leagues and events, each held at a venue
   Matches                a game between two teams inside a tournament
   Match_Stats            per-player stats for each match
   Sponsorship_Contracts  links sponsors to teams with money and dates
   Merchandise_Sales      team merchandise sold
   ============================================================================ */

-- 1. Venues
CREATE TABLE Venues (
    venue_id             INT IDENTITY(1,1) PRIMARY KEY,
    venue_name           VARCHAR(100)  NOT NULL UNIQUE,
    city                 VARCHAR(60)   NOT NULL,
    country              VARCHAR(60)   NOT NULL,
    capacity             INT           NOT NULL CHECK (capacity >= 0),
    venue_type           VARCHAR(30)   NOT NULL
                         CHECK (venue_type IN ('Arena', 'Studio', 'Convention Center', 'Online')),
    opened_year          INT           CHECK (opened_year BETWEEN 1950 AND 2100),
    rental_cost_per_day  DECIMAL(10,2) NOT NULL DEFAULT 0
);

-- 2. Teams
CREATE TABLE Teams (
    team_id         INT IDENTITY(1,1) PRIMARY KEY,
    team_name       VARCHAR(80)   NOT NULL UNIQUE,
    team_tag        VARCHAR(5)    NOT NULL UNIQUE,
    region          VARCHAR(40)   NOT NULL,
    founded_year    INT           CHECK (founded_year BETWEEN 1990 AND 2100),
    coach_name      VARCHAR(80),
    total_earnings  DECIMAL(14,2) NOT NULL DEFAULT 0,
    is_active       BIT           NOT NULL DEFAULT 1
);

-- 3. Players (captain_id is the SELF-REFERENCING foreign key)
CREATE TABLE Players (
    player_id      INT IDENTITY(1,1) PRIMARY KEY,
    gamer_tag      VARCHAR(40)   NOT NULL UNIQUE,
    full_name      VARCHAR(80)   NOT NULL,
    nationality    VARCHAR(50)   NOT NULL,
    date_of_birth  DATE          NOT NULL,
    player_role    VARCHAR(30)   NOT NULL
                   CHECK (player_role IN ('IGL', 'Entry Fragger', 'Support', 'Sniper', 'Flex')),
    team_id        INT           NULL REFERENCES Teams(team_id),
    captain_id     INT           NULL REFERENCES Players(player_id),
    salary         DECIMAL(10,2) NOT NULL DEFAULT 0 CHECK (salary >= 0),
    join_date      DATE,
    status         VARCHAR(20)   NOT NULL DEFAULT 'Active'
                   CHECK (status IN ('Active', 'Benched', 'Free Agent', 'Retired')),
    CONSTRAINT CHK_Players_NotOwnCaptain CHECK (captain_id IS NULL OR captain_id <> player_id)
);

-- 4. Referees
CREATE TABLE Referees (
    referee_id           INT IDENTITY(1,1) PRIMARY KEY,
    full_name            VARCHAR(80)  NOT NULL,
    nationality          VARCHAR(50)  NOT NULL,
    certification_level  VARCHAR(10)  NOT NULL
                         CHECK (certification_level IN ('Level 1', 'Level 2', 'Level 3', 'Elite')),
    years_experience     INT          NOT NULL CHECK (years_experience >= 0),
    email                VARCHAR(100) NOT NULL UNIQUE,
    phone                VARCHAR(20),
    hourly_rate          DECIMAL(8,2) NOT NULL DEFAULT 0
);

-- 5. Sponsors
CREATE TABLE Sponsors (
    sponsor_id     INT IDENTITY(1,1) PRIMARY KEY,
    sponsor_name   VARCHAR(80)   NOT NULL UNIQUE,
    industry       VARCHAR(50)   NOT NULL,
    country        VARCHAR(50)   NOT NULL,
    contact_email  VARCHAR(100)  NOT NULL,
    website        VARCHAR(100),
    annual_budget  DECIMAL(14,2) NOT NULL DEFAULT 0
);

-- 6. Tournaments
CREATE TABLE Tournaments (
    tournament_id    INT IDENTITY(1,1) PRIMARY KEY,
    tournament_name  VARCHAR(100)  NOT NULL UNIQUE,
    game_title       VARCHAR(50)   NOT NULL,
    start_date       DATE          NOT NULL,
    end_date         DATE          NOT NULL,
    prize_pool       DECIMAL(14,2) NOT NULL DEFAULT 0 CHECK (prize_pool >= 0),
    venue_id         INT           NULL REFERENCES Venues(venue_id),
    organizer        VARCHAR(80)   NOT NULL,
    format           VARCHAR(40)   NOT NULL,
    status           VARCHAR(20)   NOT NULL DEFAULT 'Upcoming'
                     CHECK (status IN ('Upcoming', 'Ongoing', 'Completed')),
    CONSTRAINT CHK_Tournaments_Dates CHECK (end_date >= start_date)
);

-- 7. Matches
CREATE TABLE Matches (
    match_id        INT IDENTITY(1,1) PRIMARY KEY,
    tournament_id   INT          NOT NULL REFERENCES Tournaments(tournament_id),
    team1_id        INT          NOT NULL REFERENCES Teams(team_id),
    team2_id        INT          NOT NULL REFERENCES Teams(team_id),
    winner_team_id  INT          NULL REFERENCES Teams(team_id),
    referee_id      INT          NULL REFERENCES Referees(referee_id),
    match_date      DATETIME2(0) NOT NULL,
    stage           VARCHAR(30)  NOT NULL
                    CHECK (stage IN ('Group', 'Quarterfinal', 'Semifinal', 'Final')),
    best_of         TINYINT      NOT NULL DEFAULT 3 CHECK (best_of IN (1, 3, 5)),
    team1_score     TINYINT      NOT NULL DEFAULT 0,
    team2_score     TINYINT      NOT NULL DEFAULT 0,
    CONSTRAINT CHK_Matches_DifferentTeams CHECK (team1_id <> team2_id),
    CONSTRAINT CHK_Matches_Winner CHECK (winner_team_id IS NULL
                                         OR winner_team_id = team1_id
                                         OR winner_team_id = team2_id)
);

-- 8. Match_Stats
CREATE TABLE Match_Stats (
    stat_id        INT IDENTITY(1,1) PRIMARY KEY,
    match_id       INT          NOT NULL REFERENCES Matches(match_id) ON DELETE CASCADE,
    player_id      INT          NOT NULL REFERENCES Players(player_id),
    kills          INT          NOT NULL DEFAULT 0 CHECK (kills >= 0),
    deaths         INT          NOT NULL DEFAULT 0 CHECK (deaths >= 0),
    assists        INT          NOT NULL DEFAULT 0 CHECK (assists >= 0),
    damage_dealt   INT          NOT NULL DEFAULT 0,
    headshot_pct   DECIMAL(5,2) CHECK (headshot_pct BETWEEN 0 AND 100),
    is_mvp         BIT          NOT NULL DEFAULT 0,
    CONSTRAINT UQ_MatchStats_MatchPlayer UNIQUE (match_id, player_id)
);

-- 9. Sponsorship_Contracts
CREATE TABLE Sponsorship_Contracts (
    contract_id     INT IDENTITY(1,1) PRIMARY KEY,
    sponsor_id      INT           NOT NULL REFERENCES Sponsors(sponsor_id),
    team_id         INT           NOT NULL REFERENCES Teams(team_id),
    contract_type   VARCHAR(20)   NOT NULL
                    CHECK (contract_type IN ('Title', 'Jersey', 'Hardware', 'Streaming', 'Apparel')),
    start_date      DATE          NOT NULL,
    end_date        DATE          NOT NULL,
    contract_value  DECIMAL(14,2) NOT NULL CHECK (contract_value > 0),
    status          VARCHAR(20)   NOT NULL DEFAULT 'Active'
                    CHECK (status IN ('Active', 'Expired', 'Terminated')),
    CONSTRAINT CHK_Contracts_Dates CHECK (end_date > start_date)
);

-- 10. Merchandise_Sales (total_amount is a computed column)
CREATE TABLE Merchandise_Sales (
    sale_id        INT IDENTITY(1,1) PRIMARY KEY,
    team_id        INT          NOT NULL REFERENCES Teams(team_id),
    product_name   VARCHAR(80)  NOT NULL,
    category       VARCHAR(20)  NOT NULL
                   CHECK (category IN ('Jersey', 'Hoodie', 'Cap', 'Mousepad', 'Poster')),
    quantity       INT          NOT NULL CHECK (quantity > 0),
    unit_price     DECIMAL(8,2) NOT NULL CHECK (unit_price > 0),
    sale_date      DATE         NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    sales_channel  VARCHAR(20)  NOT NULL CHECK (sales_channel IN ('Online', 'Venue', 'Retail')),
    total_amount   AS (quantity * unit_price) PERSISTED
);
GO


/* ============================================================================
   REQ 3: INSERT DATA INTO EACH TABLE
   Some rows are left unmatched on purpose so the outer joins in REQ 5 show
   NULLs: teams 8 and 9 have no players, players 19 and 20 are free agents, venue 8
   hosts nothing, referee 7 has no matches and sponsor 8 has no contracts.
   ============================================================================ */

INSERT INTO Venues (venue_name, city, country, capacity, venue_type, opened_year, rental_cost_per_day) VALUES
('Nordic Arena',              'Stockholm',   'Sweden',       12000, 'Arena',             2010, 45000.00),
('Pacific Gaming Hall',       'Los Angeles', 'USA',           8000, 'Arena',             2015, 60000.00),
('Lahore Expo Centre',        'Lahore',      'Pakistan',      5000, 'Convention Center', 2010, 12000.00),
('Shibuya eSports Studio',    'Tokyo',       'Japan',         1500, 'Studio',            2018, 20000.00),
('Gulf Digital Dome',         'Riyadh',      'Saudi Arabia', 15000, 'Arena',             2021, 80000.00),
('Harbour Convention Centre', 'Sydney',      'Australia',     6000, 'Convention Center', 2012, 30000.00),
('Online Server Hub',         'Global',      'Online',           0, 'Online',            2020,  2000.00),
('Seoul Cyber Stadium',       'Seoul',       'South Korea',  10000, 'Arena',             2016, 50000.00);

INSERT INTO Teams (team_name, team_tag, region, founded_year, coach_name, total_earnings, is_active) VALUES
('Crimson Vortex', 'CRV', 'Europe',        2016, 'Lukas Brenner',  420000.00, 1),
('Iron Wolves',    'IWF', 'North America', 2015, 'Marcus Hale',    610000.00, 1),
('Desert Falcons', 'DSF', 'Middle East',   2019, 'Omar Saeed',     250000.00, 1),
('Indus Titans',   'IND', 'South Asia',    2020, 'Bilal Qureshi',  180000.00, 1),
('Neon Samurai',   'NSM', 'East Asia',     2017, 'Kenji Watanabe', 530000.00, 1),
('Southern Cross', 'SXC', 'Oceania',       2018, 'Liam Turner',     95000.00, 1),
('Jade Phoenix',   'JPX', 'East Asia',     2014, 'Chen Wei',       700000.00, 1),
('Atlas Rising',   'ATR', 'South America', 2023, 'Rafael Costa',        0.00, 1),
('Polar Storm',    'PLS', 'Europe',        2017, NULL,              35000.00, 0);

-- Captains go in first (captain_id NULL), then their teammates point at them.
INSERT INTO Players (gamer_tag, full_name, nationality, date_of_birth, player_role, team_id, captain_id, salary, join_date, status) VALUES
('Vortex',   'Erik Lindqvist',  'Sweden',       '1998-04-12', 'IGL',           1, NULL, 9500.00, '2019-01-10', 'Active'),   -- 1
('Howl',     'Jake Morrison',   'USA',          '1997-09-03', 'IGL',           2, NULL, 11000.00,'2018-06-01', 'Active'),   -- 2
('Mirage',   'Faisal Al-Harbi', 'Saudi Arabia', '2000-02-20', 'IGL',           3, NULL, 7000.00, '2020-03-15', 'Active'),   -- 3
('Shaheen',  'Ali Raza',        'Pakistan',     '2001-07-14', 'IGL',           4, NULL, 4500.00, '2020-09-01', 'Active'),   -- 4
('Ronin',    'Takeshi Mori',    'Japan',        '1999-11-30', 'IGL',           5, NULL, 9000.00, '2018-02-01', 'Active'),   -- 5
('Dingo',    'Jack Wilson',     'Australia',    '1999-05-08', 'IGL',           6, NULL, 5000.00, '2019-07-20', 'Active'),   -- 6
('Lotus',    'Li Ming',         'China',        '1996-12-01', 'IGL',           7, NULL, 12000.00,'2016-04-11', 'Active');   -- 7

INSERT INTO Players (gamer_tag, full_name, nationality, date_of_birth, player_role, team_id, captain_id, salary, join_date, status) VALUES
('Blitz',     'Jonas Weber',    'Germany',      '2003-01-22', 'Entry Fragger', 1, 1, 6000.00, '2023-02-01', 'Active'),   -- 8
('Kestrel',   'Pierre Dubois',  'France',       '2004-06-17', 'Sniper',        1, 1, 5500.00, '2024-01-05', 'Active'),   -- 9
('Rook',      'Tyler Brooks',   'Canada',       '2003-03-09', 'Support',       2, 2, 6500.00, '2023-05-12', 'Active'),   -- 10
('Static',    'Daniel Reyes',   'USA',          '2002-10-25', 'Sniper',        2, 2, 7000.00, '2022-08-30', 'Benched'),  -- 11
('Sandstorm', 'Yousef Haddad',  'Jordan',       '2004-08-02', 'Entry Fragger', 3, 3, 4000.00, '2024-02-14', 'Active'),   -- 12
('Cobra',     'Arjun Mehta',    'India',        '2003-12-19', 'Entry Fragger', 4, 4, 3500.00, '2023-06-01', 'Active'),   -- 13
('Zephyr',    'Hamza Tariq',    'Pakistan',     '2005-04-04', 'Sniper',        4, 4, 3000.00, '2024-07-01', 'Active'),   -- 14
('Kitsune',   'Haruto Sato',    'Japan',        '2004-09-27', 'Flex',          5, 5, 5000.00, '2023-11-20', 'Active'),   -- 15
('Tide',      'Noah Harris',    'New Zealand',  '2005-01-15', 'Support',       6, 6, 3200.00, '2024-03-03', 'Active'),   -- 16
('Ember',     'Park Ji-hoon',   'South Korea',  '2003-07-07', 'Entry Fragger', 7, 7, 8000.00, '2022-01-17', 'Active'),   -- 17
('Quill',     'Zhang Hao',      'China',        '2004-02-29', 'Support',       7, 7, 6000.00, '2023-09-09', 'Active'),   -- 18
('Drifter',   'Mateo Silva',    'Brazil',       '2002-05-05', 'Flex',       NULL, NULL,  0.00, NULL,         'Free Agent'), -- 19
('Echo',      'Sara Novak',     'Croatia',      '2003-08-18', 'Support',    NULL, NULL,  0.00, NULL,         'Free Agent'); -- 20

INSERT INTO Referees (full_name, nationality, certification_level, years_experience, email, phone, hourly_rate) VALUES
('Anna Kowalski',   'Poland',       'Elite',   12, 'anna.kowalski@refs.gg',  '+48-600-111-222',  95.00),
('David Kim',       'South Korea',  'Level 3',  8, 'david.kim@refs.gg',      '+82-10-2233-4455', 70.00),
('Robert Clarke',   'UK',           'Elite',   15, 'robert.clarke@refs.gg',  '+44-7700-900123', 110.00),
('Usman Farooq',    'Pakistan',     'Level 2',  5, 'usman.farooq@refs.gg',   '+92-300-1234567',  40.00),
('Khalid Mansour',  'UAE',          'Level 3',  9, 'khalid.mansour@refs.gg', '+971-50-765-4321', 80.00),
('Emily Carter',    'Australia',    'Level 2',  4, 'emily.carter@refs.gg',   '+61-412-345-678',  45.00),
('Luis Ortega',     'Mexico',       'Level 1',  1, 'luis.ortega@refs.gg',    '+52-55-1234-5678', 25.00);

INSERT INTO Sponsors (sponsor_name, industry, country, contact_email, website, annual_budget) VALUES
('VoltEdge Energy',     'Energy Drinks',    'USA',          'partners@voltedge.example',  'voltedge.example',   5000000.00),
('HyperCore Hardware',  'PC Hardware',      'Taiwan',       'esports@hypercore.example',  'hypercore.example',  8000000.00),
('Nimbus Telecom',      'Telecom',          'Pakistan',     'sponsor@nimbustel.example',  'nimbustel.example',  1500000.00),
('PixelPro Peripherals','Peripherals',      'Sweden',       'deals@pixelpro.example',     'pixelpro.example',   2500000.00),
('SwiftPay Wallet',     'Fintech',          'Saudi Arabia', 'brand@swiftpay.example',     'swiftpay.example',   3000000.00),
('Orbit Motors',        'Automotive',       'Japan',        'media@orbitmotors.example',  'orbitmotors.example',6000000.00),
('GreenLeaf Apparel',   'Apparel',          'Australia',    'team@greenleaf.example',     'greenleaf.example',   900000.00),
('Quantum Chairs',      'Gaming Furniture', 'China',        'hello@quantumchairs.example','quantumchairs.example',700000.00);

INSERT INTO Tournaments (tournament_name, game_title, start_date, end_date, prize_pool, venue_id, organizer, format, status) VALUES
('Winter Clash 2025',               'Valorant',          '2025-01-10', '2025-01-20',  500000.00, 1, 'Nordic Esports League', 'Double Elimination', 'Completed'),
('Pacific Masters 2025',            'Counter-Strike 2',  '2025-03-05', '2025-03-15',  750000.00, 2, 'Pacific Gaming Co',     'Swiss + Playoffs',   'Completed'),
('South Asia Showdown 2025',        'Valorant',          '2025-05-01', '2025-05-07',  150000.00, 3, 'Indus Esports',         'Single Elimination', 'Completed'),
('Desert Storm Invitational 2025',  'Counter-Strike 2',  '2025-08-12', '2025-08-20', 1000000.00, 5, 'Gulf Gaming Federation','Group + Playoffs',   'Completed'),
('Rising Sun Cup 2025',             'Valorant',          '2025-10-02', '2025-10-08',  300000.00, 4, 'Tokyo Pro Circuit',     'Single Elimination', 'Completed'),
('Global Online Series 2026',       'Counter-Strike 2',  '2026-02-01', '2026-02-28',  100000.00, 7, 'NetPlay Global',        'Round Robin',        'Completed'),
('World Championship 2027',         'Valorant',          '2027-01-15', '2027-02-05', 2000000.00, 6, 'World Esports Council', 'Group + Playoffs',   'Upcoming');

INSERT INTO Matches (tournament_id, team1_id, team2_id, winner_team_id, referee_id, match_date, stage, best_of, team1_score, team2_score) VALUES
(1, 1, 2, 1, 1, '2025-01-12 18:00', 'Group',        3, 2, 1),   -- 1
(1, 5, 7, 7, 2, '2025-01-14 18:00', 'Group',        3, 0, 2),   -- 2
(1, 1, 7, 1, 1, '2025-01-20 19:00', 'Final',        5, 3, 2),   -- 3
(2, 2, 6, 2, 3, '2025-03-07 17:00', 'Quarterfinal', 3, 2, 0),   -- 4
(2, 2, 5, 5, 3, '2025-03-15 20:00', 'Final',        5, 1, 3),   -- 5
(3, 4, 3, 4, 4, '2025-05-03 16:00', 'Semifinal',    3, 2, 1),   -- 6
(3, 4, 1, 4, 4, '2025-05-07 19:00', 'Final',        5, 3, 1),   -- 7
(4, 3, 7, 3, 5, '2025-08-15 18:00', 'Group',        3, 2, 1),   -- 8
(4, 3, 2, 2, 5, '2025-08-20 21:00', 'Final',        5, 1, 3),   -- 9
(5, 5, 6, 5, 2, '2025-10-08 15:00', 'Final',        5, 3, 0),   -- 10
(6, 6, 4, 6, 6, '2026-02-10 14:00', 'Group',        3, 2, 1),   -- 11
(6, 7, 6, 7, 6, '2026-02-28 14:00', 'Final',        3, 2, 0);   -- 12

-- player ids: CRV 1,8,9 | IWF 2,10,11 | DSF 3,12 | IND 4,13,14 | NSM 5,15 | SXC 6,16 | JPX 7,17,18
INSERT INTO Match_Stats (match_id, player_id, kills, deaths, assists, damage_dealt, headshot_pct, is_mvp) VALUES
(1,  1, 42, 30, 18, 8100, 31.50, 1),
(1,  8, 38, 33,  9, 7600, 28.00, 0),
(1,  9, 35, 29,  7, 7200, 45.20, 0),
(1,  2, 36, 34, 15, 7300, 26.40, 0),
(1, 10, 25, 37, 22, 5200, 18.90, 0),
(1, 11, 33, 35,  6, 6900, 40.10, 0),
(3,  1, 61, 52, 27, 12400, 29.80, 0),
(3,  8, 70, 50, 14, 13900, 33.10, 1),
(3,  7, 58, 55, 25, 11800, 27.30, 0),
(3, 17, 66, 57, 11, 13100, 35.60, 0),
(5,  2, 48, 55, 20, 9800, 24.70, 0),
(5, 10, 39, 52, 31, 8100, 19.50, 0),
(5,  5, 57, 44, 24, 11700, 30.20, 1),
(5, 15, 52, 47, 18, 10600, 36.80, 0),
(7,  4, 64, 49, 29, 12900, 32.00, 1),
(7, 13, 59, 51, 12, 12100, 34.40, 0),
(7, 14, 55, 46,  9, 11300, 48.70, 0),
(7,  1, 50, 60, 22, 10200, 27.90, 0),
(9,  3, 44, 58, 19, 9100, 25.30, 0),
(9, 12, 47, 56, 10, 9500, 30.60, 0),
(9,  2, 62, 45, 26, 12600, 28.80, 1),
(9, 11, 55, 48,  8, 11400, 43.50, 0),
(12, 7, 34, 22, 16, 6900, 30.00, 0),
(12,18, 29, 24, 21, 6100, 22.40, 0),
(12, 6, 26, 33, 13, 5500, 27.10, 0),
(12,16, 18, 31, 17, 4100, 15.80, 0),
(12,17, 40, 20, 10, 7800, 38.90, 1);

INSERT INTO Sponsorship_Contracts (sponsor_id, team_id, contract_type, start_date, end_date, contract_value, status) VALUES
(1, 2, 'Title',     '2024-01-01', '2026-12-31', 1200000.00, 'Active'),
(1, 7, 'Jersey',    '2023-06-01', '2025-05-31',  400000.00, 'Expired'),
(2, 7, 'Hardware',  '2024-03-01', '2027-02-28',  900000.00, 'Active'),
(2, 1, 'Hardware',  '2025-01-01', '2026-12-31',  350000.00, 'Active'),
(3, 4, 'Title',     '2024-07-01', '2027-06-30',  250000.00, 'Active'),
(4, 1, 'Jersey',    '2023-01-01', '2024-12-31',  200000.00, 'Expired'),
(5, 3, 'Title',     '2025-02-01', '2028-01-31',  800000.00, 'Active'),
(6, 5, 'Title',     '2022-01-01', '2026-12-31', 1500000.00, 'Active'),
(7, 6, 'Apparel',   '2024-05-01', '2026-04-30',  120000.00, 'Expired'),
(4, 2, 'Streaming', '2025-06-01', '2025-11-30',   60000.00, 'Terminated');

INSERT INTO Merchandise_Sales (team_id, product_name, category, quantity, unit_price, sale_date, sales_channel) VALUES
(1, 'CRV Pro Jersey 2025',        'Jersey',   320, 65.00, '2025-01-20', 'Venue'),
(1, 'CRV Vortex Mousepad XL',     'Mousepad', 210, 30.00, '2025-02-10', 'Online'),
(2, 'Iron Wolves Hoodie',         'Hoodie',   450, 70.00, '2025-03-15', 'Online'),
(2, 'Wolf Pack Snapback',         'Cap',      300, 25.00, '2025-08-20', 'Venue'),
(3, 'Desert Falcons Jersey',      'Jersey',   180, 55.00, '2025-08-21', 'Retail'),
(4, 'Indus Titans Home Jersey',   'Jersey',   600, 20.00, '2025-05-07', 'Venue'),
(4, 'Shaheen Signed Poster',      'Poster',   150, 10.00, '2025-05-08', 'Online'),
(5, 'Neon Samurai Kimono Hoodie', 'Hoodie',   380, 80.00, '2025-10-08', 'Venue'),
(5, 'Ronin Mousepad',             'Mousepad', 260, 28.00, '2025-11-01', 'Online'),
(6, 'Southern Cross Cap',         'Cap',      140, 22.00, '2026-02-10', 'Retail'),
(7, 'Jade Phoenix Jersey',        'Jersey',   700, 60.00, '2026-02-28', 'Online'),
(7, 'Phoenix Rising Poster',      'Poster',   500, 12.00, '2026-03-05', 'Online'),
(7, 'Lotus Signature Hoodie',     'Hoodie',   220, 85.00, '2026-03-10', 'Retail');
GO

-- Quick check: row count of every table
SELECT 'Venues' AS table_name, COUNT(*) AS total_rows FROM Venues
UNION ALL SELECT 'Teams', COUNT(*) FROM Teams
UNION ALL SELECT 'Players', COUNT(*) FROM Players
UNION ALL SELECT 'Referees', COUNT(*) FROM Referees
UNION ALL SELECT 'Sponsors', COUNT(*) FROM Sponsors
UNION ALL SELECT 'Tournaments', COUNT(*) FROM Tournaments
UNION ALL SELECT 'Matches', COUNT(*) FROM Matches
UNION ALL SELECT 'Match_Stats', COUNT(*) FROM Match_Stats
UNION ALL SELECT 'Sponsorship_Contracts', COUNT(*) FROM Sponsorship_Contracts
UNION ALL SELECT 'Merchandise_Sales', COUNT(*) FROM Merchandise_Sales;
GO


/* ============================================================================
   REQ 4: ADD, DROP, VIEW AND UPDATE
   ============================================================================ */

-- ---------- ADD: new columns on existing tables ----------
ALTER TABLE Players ADD stream_followers INT NULL;
ALTER TABLE Teams   ADD home_venue_id INT NULL
    CONSTRAINT FK_Teams_HomeVenue REFERENCES Venues(venue_id);
GO

-- ---------- UPDATE: fill the new columns and change existing data ----------
UPDATE Players SET stream_followers = 250000 WHERE gamer_tag = 'Vortex';
UPDATE Players SET stream_followers = 410000 WHERE gamer_tag = 'Howl';
UPDATE Players SET stream_followers = 180000 WHERE gamer_tag = 'Shaheen';
UPDATE Players SET stream_followers = 520000 WHERE gamer_tag = 'Lotus';
UPDATE Players SET stream_followers = 15000  WHERE stream_followers IS NULL AND status = 'Active';

UPDATE Teams SET home_venue_id = 1 WHERE team_tag = 'CRV';
UPDATE Teams SET home_venue_id = 2 WHERE team_tag = 'IWF';
UPDATE Teams SET home_venue_id = 5 WHERE team_tag = 'DSF';
UPDATE Teams SET home_venue_id = 3 WHERE team_tag = 'IND';
UPDATE Teams SET home_venue_id = 4 WHERE team_tag = 'NSM';
UPDATE Teams SET home_venue_id = 6 WHERE team_tag = 'SXC';
UPDATE Teams SET home_venue_id = 8 WHERE team_tag = 'JPX';

-- 10% raise for every active captain (a captain is a player with no captain_id who is on a team)
UPDATE Players
SET    salary = salary * 1.10
WHERE  captain_id IS NULL AND team_id IS NOT NULL AND status = 'Active';

-- Increase the prize pool of the upcoming World Championship
UPDATE Tournaments
SET    prize_pool = prize_pool + 500000
WHERE  tournament_name = 'World Championship 2027';
GO

-- ---------- VIEW: create a view and read from it ----------
CREATE VIEW vw_TeamRoster AS
SELECT  t.team_name,
        t.team_tag,
        p.gamer_tag,
        p.full_name,
        p.player_role,
        p.nationality,
        p.salary,
        p.status
FROM    Teams t
JOIN    Players p ON p.team_id = t.team_id;
GO

SELECT * FROM vw_TeamRoster ORDER BY team_name, gamer_tag;
GO

-- ---------- DROP: written for the lab, NOT executed (kept as comments) ----------
-- ALTER TABLE Players DROP COLUMN stream_followers;
-- ALTER TABLE Teams   DROP CONSTRAINT FK_Teams_HomeVenue;
-- ALTER TABLE Teams   DROP COLUMN home_venue_id;
-- DROP VIEW  vw_TeamRoster;
-- DROP TABLE Merchandise_Sales;
-- DROP DATABASE EsportsDB;


/* ============================================================================
   REQ 5: JOINS
   ============================================================================ */

-- ---------- INNER JOIN: only rows that match on both sides ----------
-- Every player who belongs to a team, with the team name
SELECT  p.gamer_tag, p.player_role, t.team_name, t.region
FROM    Players p
INNER JOIN Teams t ON p.team_id = t.team_id
ORDER BY t.team_name;

-- Full match card: tournament, both teams, winner and referee (multi-table inner join)
SELECT  m.match_id,
        tr.tournament_name,
        m.stage,
        t1.team_name AS team_1,
        t2.team_name AS team_2,
        CONCAT(m.team1_score, ' - ', m.team2_score) AS score,
        w.team_name  AS winner,
        r.full_name  AS referee
FROM    Matches m
INNER JOIN Tournaments tr ON m.tournament_id = tr.tournament_id
INNER JOIN Teams t1       ON m.team1_id = t1.team_id
INNER JOIN Teams t2       ON m.team2_id = t2.team_id
INNER JOIN Teams w        ON m.winner_team_id = w.team_id
INNER JOIN Referees r     ON m.referee_id = r.referee_id
ORDER BY m.match_date;

-- ---------- LEFT JOIN: all rows from the left table ----------
-- All players, including free agents who have no team (team_name is NULL)
SELECT  p.gamer_tag, p.status, t.team_name
FROM    Players p
LEFT JOIN Teams t ON p.team_id = t.team_id
ORDER BY t.team_name;

-- All venues and how many tournaments they hosted (Seoul Cyber Stadium shows 0)
SELECT  v.venue_name, v.city, COUNT(tr.tournament_id) AS tournaments_hosted
FROM    Venues v
LEFT JOIN Tournaments tr ON tr.venue_id = v.venue_id
GROUP BY v.venue_name, v.city
ORDER BY tournaments_hosted DESC;

-- ---------- RIGHT JOIN: all rows from the right table ----------
-- All teams, even Atlas Rising and Polar Storm which have no players
SELECT  t.team_name, p.gamer_tag, p.player_role
FROM    Players p
RIGHT JOIN Teams t ON p.team_id = t.team_id
ORDER BY t.team_name;

-- All referees, including ones who have not officiated a match
SELECT  r.full_name, r.certification_level, m.match_id, m.match_date
FROM    Matches m
RIGHT JOIN Referees r ON m.referee_id = r.referee_id
ORDER BY r.full_name;

-- ---------- SELF JOIN: Players joined to Players (rookie -> captain) ----------
SELECT  rookie.gamer_tag   AS player,
        rookie.player_role AS player_role,
        captain.gamer_tag  AS captain,
        captain.full_name  AS captain_name,
        t.team_name
FROM    Players rookie
INNER JOIN Players captain ON rookie.captain_id = captain.player_id
INNER JOIN Teams t         ON rookie.team_id = t.team_id
ORDER BY t.team_name;

-- Self join with LEFT JOIN so captains and free agents are listed too
SELECT  p.gamer_tag,
        ISNULL(c.gamer_tag, '(is captain / no captain)') AS captain
FROM    Players p
LEFT JOIN Players c ON p.captain_id = c.player_id;

-- Self join on Teams: teams from the same region (each pair listed once)
SELECT  a.team_name AS team_a, b.team_name AS team_b, a.region
FROM    Teams a
INNER JOIN Teams b ON a.region = b.region AND a.team_id < b.team_id;

-- ---------- FULL OUTER JOIN: everything from both sides ----------
-- Sponsors and contracts: shows sponsors with no deals (Quantum Chairs)
SELECT  s.sponsor_name, sc.contract_id, sc.contract_type, sc.contract_value
FROM    Sponsors s
FULL OUTER JOIN Sponsorship_Contracts sc ON s.sponsor_id = sc.sponsor_id
ORDER BY s.sponsor_name;

-- Players and teams: free agents (no team) AND teams with no players in one result
SELECT  p.gamer_tag, t.team_name
FROM    Players p
FULL OUTER JOIN Teams t ON p.team_id = t.team_id
WHERE   p.player_id IS NULL OR t.team_id IS NULL;
GO


/* ============================================================================
   REQ 6: DBMS IMPLEMENTATION
   Integrity rules, stored procedures, a function, a trigger and transactions.
   ============================================================================ */

-- ---------- 6.1 Constraints that the tables enforce ----------
SELECT  tc.TABLE_NAME, tc.CONSTRAINT_NAME, tc.CONSTRAINT_TYPE
FROM    INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
ORDER BY tc.TABLE_NAME, tc.CONSTRAINT_TYPE;

SELECT  name AS check_constraint, OBJECT_NAME(parent_object_id) AS table_name, definition
FROM    sys.check_constraints
ORDER BY table_name;
GO

-- ---------- 6.2 Scalar function: player KDA ratio ----------
CREATE FUNCTION fn_PlayerKDA (@player_id INT)
RETURNS DECIMAL(6,2)
AS
BEGIN
    DECLARE @kda DECIMAL(6,2);
    SELECT @kda = CAST(SUM(kills + assists) AS DECIMAL(10,2)) / NULLIF(SUM(deaths), 0)
    FROM   Match_Stats
    WHERE  player_id = @player_id;
    RETURN ISNULL(@kda, 0);
END;
GO

SELECT gamer_tag, dbo.fn_PlayerKDA(player_id) AS kda
FROM   Players
ORDER BY kda DESC;
GO

-- ---------- 6.3 Trigger: a captain must play for the same team ----------
CREATE TRIGGER trg_Players_CaptainSameTeam
ON Players
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM   inserted i
        JOIN   Players c ON i.captain_id = c.player_id
        WHERE  ISNULL(i.team_id, -1) <> ISNULL(c.team_id, -1)
    )
    BEGIN
        RAISERROR ('A player''s captain must be on the same team.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

-- ---------- 6.4 Stored procedure: player transfer inside a transaction ----------
-- Moves a player to a new team, clears the old captain link, assigns the new
-- team's captain and pays a transfer fee from the buying team's earnings.
CREATE PROCEDURE sp_TransferPlayer
    @player_id    INT,
    @new_team_id  INT,
    @transfer_fee DECIMAL(14,2) = 0
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM Players WHERE player_id = @player_id)
            THROW 50001, 'Player not found.', 1;
        IF NOT EXISTS (SELECT 1 FROM Teams WHERE team_id = @new_team_id AND is_active = 1)
            THROW 50002, 'Target team does not exist or is inactive.', 1;
        IF EXISTS (SELECT 1 FROM Players WHERE player_id = @player_id AND team_id = @new_team_id)
            THROW 50003, 'Player is already on that team.', 1;
        IF EXISTS (SELECT 1 FROM Players WHERE captain_id = @player_id)
            THROW 50004, 'This player is a captain. Assign a new captain before transferring.', 1;

        DECLARE @old_team_id INT = (SELECT team_id FROM Players WHERE player_id = @player_id);
        DECLARE @new_captain INT = (SELECT TOP 1 player_id FROM Players
                                    WHERE team_id = @new_team_id AND captain_id IS NULL
                                    ORDER BY join_date);

        UPDATE Players
        SET    team_id    = @new_team_id,
               captain_id = @new_captain,
               join_date  = CAST(GETDATE() AS DATE),
               status     = 'Active'
        WHERE  player_id  = @player_id;

        UPDATE Teams SET total_earnings = total_earnings - @transfer_fee WHERE team_id = @new_team_id;
        IF @old_team_id IS NOT NULL
            UPDATE Teams SET total_earnings = total_earnings + @transfer_fee WHERE team_id = @old_team_id;

        COMMIT TRANSACTION;

        SELECT p.gamer_tag, t.team_name AS new_team, c.gamer_tag AS captain
        FROM   Players p
        JOIN   Teams t ON p.team_id = t.team_id
        LEFT JOIN Players c ON p.captain_id = c.player_id
        WHERE  p.player_id = @player_id;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- ---------- 6.5 Stored procedure: tournament standings ----------
CREATE PROCEDURE sp_TournamentStandings
    @tournament_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT  t.team_name,
            COUNT(*) AS played,
            SUM(CASE WHEN m.winner_team_id = t.team_id THEN 1 ELSE 0 END) AS wins,
            SUM(CASE WHEN m.winner_team_id <> t.team_id THEN 1 ELSE 0 END) AS losses
    FROM    Matches m
    JOIN    Teams t ON t.team_id IN (m.team1_id, m.team2_id)
    WHERE   m.tournament_id = @tournament_id
    GROUP BY t.team_name
    ORDER BY wins DESC, losses ASC;
END;
GO

-- ---------- 6.6 Using them ----------
-- Free agent Drifter signs with Atlas Rising (no captain there yet, so captain stays NULL)
EXEC sp_TransferPlayer @player_id = 19, @new_team_id = 8, @transfer_fee = 0;

-- Standings for Winter Clash 2025
EXEC sp_TournamentStandings @tournament_id = 1;

-- The trigger stops a bad captain link. Wrapped in TRY/CATCH so the script keeps running.
BEGIN TRY
    UPDATE Players SET captain_id = 2 WHERE gamer_tag = 'Blitz';   -- Howl is on Iron Wolves, Blitz is on Crimson Vortex
END TRY
BEGIN CATCH
    SELECT 'Blocked by trigger: ' + ERROR_MESSAGE() AS result;
END CATCH;

-- A transaction that is rolled back on purpose: nothing changes
BEGIN TRANSACTION;
    UPDATE Teams SET total_earnings = 0;
    SELECT team_name, total_earnings FROM Teams;   -- all zero inside the transaction
ROLLBACK TRANSACTION;
SELECT team_name, total_earnings FROM Teams;       -- original values are back
GO


/* ============================================================================
   REQ 7: MANIPULATING DATA USING DML STATEMENTS
   INSERT, UPDATE, DELETE and SELECT (filtering, sorting, grouping,
   aggregates, subqueries, CASE, MERGE).
   ============================================================================ */

-- ---------- INSERT ----------
-- Single row
INSERT INTO Merchandise_Sales (team_id, product_name, category, quantity, unit_price, sale_date, sales_channel)
VALUES (8, 'Atlas Rising Launch Tee', 'Jersey', 90, 18.00, '2026-11-01', 'Online');

-- INSERT ... SELECT: give every active team without a jersey sponsor a trial deal from PixelPro
INSERT INTO Sponsorship_Contracts (sponsor_id, team_id, contract_type, start_date, end_date, contract_value, status)
SELECT  (SELECT sponsor_id FROM Sponsors WHERE sponsor_name = 'PixelPro Peripherals'),
        t.team_id, 'Jersey', '2026-12-01', '2027-11-30', 50000.00, 'Active'
FROM    Teams t
WHERE   t.is_active = 1
  AND   NOT EXISTS (SELECT 1 FROM Sponsorship_Contracts sc
                    WHERE sc.team_id = t.team_id AND sc.contract_type = 'Jersey' AND sc.status = 'Active')
  AND   t.team_tag IN ('ATR', 'SXC');

-- ---------- UPDATE ----------
-- Mark contracts whose end date has passed as Expired
UPDATE Sponsorship_Contracts
SET    status = 'Expired'
WHERE  end_date < CAST(GETDATE() AS DATE) AND status = 'Active';

-- UPDATE with a JOIN: add 10% of the prize pool to the winner of each Final
UPDATE t
SET    t.total_earnings = t.total_earnings + tr.prize_pool * 0.10
FROM   Teams t
JOIN   Matches m      ON m.winner_team_id = t.team_id AND m.stage = 'Final'
JOIN   Tournaments tr ON tr.tournament_id = m.tournament_id
WHERE  tr.tournament_name = 'Global Online Series 2026';

-- ---------- DELETE ----------
-- Remove the test sale inserted above (a DELETE that is safe to run)
DELETE FROM Merchandise_Sales
WHERE  product_name = 'Atlas Rising Launch Tee';

-- ---------- MERGE (insert or update in one statement) ----------
MERGE Referees AS target
USING (VALUES ('Sofia Rossi', 'Italy', 'Level 2', 3, 'sofia.rossi@refs.gg', '+39-333-123-4567', 42.00),
              ('Usman Farooq', 'Pakistan', 'Level 3', 6, 'usman.farooq@refs.gg', '+92-300-1234567', 55.00))
      AS src (full_name, nationality, certification_level, years_experience, email, phone, hourly_rate)
ON target.email = src.email
WHEN MATCHED THEN
    UPDATE SET certification_level = src.certification_level,
               years_experience    = src.years_experience,
               hourly_rate         = src.hourly_rate
WHEN NOT MATCHED THEN
    INSERT (full_name, nationality, certification_level, years_experience, email, phone, hourly_rate)
    VALUES (src.full_name, src.nationality, src.certification_level, src.years_experience, src.email, src.phone, src.hourly_rate);
GO

-- ---------- SELECT: filtering and sorting ----------
SELECT TOP 5 gamer_tag, full_name, salary
FROM   Players
ORDER BY salary DESC;

SELECT tournament_name, game_title, prize_pool
FROM   Tournaments
WHERE  prize_pool BETWEEN 200000 AND 1000000
  AND  game_title IN ('Valorant', 'Counter-Strike 2')
ORDER BY prize_pool DESC;

SELECT sponsor_name, industry
FROM   Sponsors
WHERE  sponsor_name LIKE '%Pro%' OR industry LIKE '%Hardware%';

SELECT gamer_tag, full_name, DATEDIFF(YEAR, date_of_birth, GETDATE()) AS age
FROM   Players
WHERE  team_id IS NULL OR status = 'Free Agent';

-- ---------- SELECT: aggregates, GROUP BY, HAVING ----------
-- Total merchandise revenue per team (only teams above 10,000)
SELECT  t.team_name, SUM(ms.quantity) AS units_sold, SUM(ms.total_amount) AS revenue
FROM    Merchandise_Sales ms
JOIN    Teams t ON t.team_id = ms.team_id
GROUP BY t.team_name
HAVING  SUM(ms.total_amount) > 10000
ORDER BY revenue DESC;

-- Player career stats across all matches
SELECT  p.gamer_tag,
        COUNT(ms.match_id)  AS matches_played,
        SUM(ms.kills)       AS total_kills,
        SUM(ms.deaths)      AS total_deaths,
        SUM(ms.assists)     AS total_assists,
        AVG(ms.headshot_pct) AS avg_headshot_pct,
        SUM(CAST(ms.is_mvp AS INT)) AS mvp_awards
FROM    Players p
JOIN    Match_Stats ms ON ms.player_id = p.player_id
GROUP BY p.gamer_tag
ORDER BY total_kills DESC;

-- Sponsorship money per team, split by contract status
SELECT  t.team_name,
        SUM(CASE WHEN sc.status = 'Active' THEN sc.contract_value ELSE 0 END) AS active_value,
        SUM(sc.contract_value) AS lifetime_value
FROM    Teams t
LEFT JOIN Sponsorship_Contracts sc ON sc.team_id = t.team_id
GROUP BY t.team_name
ORDER BY lifetime_value DESC;

-- ---------- SELECT: subqueries and CASE ----------
-- Players paid more than the average salary
SELECT gamer_tag, salary
FROM   Players
WHERE  salary > (SELECT AVG(salary) FROM Players WHERE salary > 0);

-- Teams that have never lost a Final
SELECT team_name
FROM   Teams t
WHERE  EXISTS (SELECT 1 FROM Matches m WHERE m.winner_team_id = t.team_id AND m.stage = 'Final')
  AND  NOT EXISTS (SELECT 1 FROM Matches m
                   WHERE m.stage = 'Final' AND t.team_id IN (m.team1_id, m.team2_id)
                     AND m.winner_team_id <> t.team_id);

-- Experience band for each referee
SELECT full_name,
       years_experience,
       CASE WHEN years_experience >= 10 THEN 'Veteran'
            WHEN years_experience >= 5  THEN 'Experienced'
            ELSE 'Rookie' END AS experience_band
FROM   Referees;
GO


/* ============================================================================
   REQ 8: USING DDL STATEMENTS TO CREATE AND MANAGE TABLES
   CREATE TABLE is in REQ 2. Here: ALTER (add constraint, change column,
   add default), inspect structure, and rename / truncate / drop written but
   not executed.
   ============================================================================ */

-- Widen a column
ALTER TABLE Sponsors ALTER COLUMN website VARCHAR(150) NULL;

-- Add a named CHECK constraint
ALTER TABLE Sponsors ADD CONSTRAINT CHK_Sponsors_Budget CHECK (annual_budget >= 0);

-- Add a column with a named DEFAULT constraint
ALTER TABLE Tournaments ADD entry_fee DECIMAL(8,2) NOT NULL
    CONSTRAINT DF_Tournaments_EntryFee DEFAULT 0;

-- Add a UNIQUE constraint on two columns: one contract type per sponsor-team pair per start date
ALTER TABLE Sponsorship_Contracts ADD CONSTRAINT UQ_Contract_SponsorTeamStart
    UNIQUE (sponsor_id, team_id, contract_type, start_date);
GO

-- Inspect a table's structure
EXEC sp_help 'Players';

SELECT COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH, IS_NULLABLE, COLUMN_DEFAULT
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_NAME = 'Tournaments'
ORDER BY ORDINAL_POSITION;
GO

-- Written for the lab, NOT executed:
-- EXEC sp_rename 'Venues.rental_cost_per_day', 'daily_rent', 'COLUMN';
-- TRUNCATE TABLE Merchandise_Sales;
-- ALTER TABLE Tournaments DROP CONSTRAINT DF_Tournaments_EntryFee;
-- ALTER TABLE Tournaments DROP COLUMN entry_fee;
-- DROP TABLE Match_Stats;


/* ============================================================================
   REQ 9: INDEXES, VIEWS AND DATA CONTROL LANGUAGE
   ============================================================================ */

-- ---------- 9.1 Indexes ----------
-- Foreign key lookups used by the joins
CREATE NONCLUSTERED INDEX IX_Players_TeamId        ON Players(team_id);
CREATE NONCLUSTERED INDEX IX_Players_CaptainId     ON Players(captain_id);
CREATE NONCLUSTERED INDEX IX_Matches_TournamentId  ON Matches(tournament_id);
CREATE NONCLUSTERED INDEX IX_MatchStats_PlayerId   ON Match_Stats(player_id) INCLUDE (kills, deaths, assists);

-- Composite index for searching tournaments by game and date
CREATE NONCLUSTERED INDEX IX_Tournaments_Game_Start ON Tournaments(game_title, start_date);

-- Unique index: a referee's phone number cannot repeat
CREATE UNIQUE NONCLUSTERED INDEX UX_Referees_Phone ON Referees(phone) WHERE phone IS NOT NULL;

-- Filtered index: only active contracts
CREATE NONCLUSTERED INDEX IX_Contracts_Active ON Sponsorship_Contracts(team_id, end_date)
    WHERE status = 'Active';
GO

-- List the indexes in the database
SELECT  OBJECT_NAME(i.object_id) AS table_name, i.name AS index_name, i.type_desc, i.is_unique
FROM    sys.indexes i
WHERE   OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1 AND i.name IS NOT NULL
ORDER BY table_name, index_name;
GO

-- Written for the lab, NOT executed:
-- DROP INDEX IX_Tournaments_Game_Start ON Tournaments;

-- ---------- 9.2 Views (vw_TeamRoster was created in REQ 4) ----------
CREATE VIEW vw_MatchResults AS
SELECT  m.match_id,
        tr.tournament_name,
        tr.game_title,
        m.stage,
        m.match_date,
        t1.team_name AS team_1,
        t2.team_name AS team_2,
        m.team1_score,
        m.team2_score,
        w.team_name  AS winner,
        r.full_name  AS referee
FROM    Matches m
JOIN    Tournaments tr ON tr.tournament_id = m.tournament_id
JOIN    Teams t1 ON t1.team_id = m.team1_id
JOIN    Teams t2 ON t2.team_id = m.team2_id
LEFT JOIN Teams w ON w.team_id = m.winner_team_id
LEFT JOIN Referees r ON r.referee_id = m.referee_id;
GO

CREATE VIEW vw_PlayerLeaderboard AS
SELECT  p.player_id,
        p.gamer_tag,
        t.team_name,
        COUNT(ms.stat_id) AS matches_played,
        SUM(ms.kills)     AS kills,
        SUM(ms.deaths)    AS deaths,
        SUM(ms.assists)   AS assists,
        CAST(SUM(ms.kills + ms.assists) * 1.0 / NULLIF(SUM(ms.deaths), 0) AS DECIMAL(6,2)) AS kda,
        SUM(CAST(ms.is_mvp AS INT)) AS mvp_awards
FROM    Players p
JOIN    Match_Stats ms ON ms.player_id = p.player_id
LEFT JOIN Teams t ON t.team_id = p.team_id
GROUP BY p.player_id, p.gamer_tag, t.team_name;
GO

CREATE VIEW vw_TeamFinancials AS
SELECT  t.team_id,
        t.team_name,
        t.total_earnings AS prize_earnings,
        ISNULL(sp.active_sponsorship, 0) AS active_sponsorship,
        ISNULL(mr.merch_revenue, 0)      AS merch_revenue,
        ISNULL(pl.payroll, 0)            AS monthly_payroll
FROM    Teams t
LEFT JOIN (SELECT team_id, SUM(contract_value) AS active_sponsorship
           FROM Sponsorship_Contracts WHERE status = 'Active' GROUP BY team_id) sp ON sp.team_id = t.team_id
LEFT JOIN (SELECT team_id, SUM(total_amount) AS merch_revenue
           FROM Merchandise_Sales GROUP BY team_id) mr ON mr.team_id = t.team_id
LEFT JOIN (SELECT team_id, SUM(salary) AS payroll
           FROM Players GROUP BY team_id) pl ON pl.team_id = t.team_id;
GO

CREATE VIEW vw_CaptainMentorship AS
SELECT  c.player_id  AS captain_id,
        c.gamer_tag  AS captain,
        t.team_name,
        p.player_id  AS mentee_id,
        p.gamer_tag  AS mentee,
        p.player_role AS mentee_role
FROM    Players p
JOIN    Players c ON p.captain_id = c.player_id
JOIN    Teams t   ON t.team_id = p.team_id;
GO

-- An updatable view WITH CHECK OPTION: rows changed through it must stay Upcoming
CREATE VIEW vw_UpcomingTournaments AS
SELECT tournament_id, tournament_name, game_title, start_date, end_date, prize_pool, venue_id, status
FROM   Tournaments
WHERE  status = 'Upcoming'
WITH CHECK OPTION;
GO

SELECT * FROM vw_MatchResults ORDER BY match_date;
SELECT * FROM vw_PlayerLeaderboard ORDER BY kda DESC;
SELECT * FROM vw_TeamFinancials ORDER BY prize_earnings DESC;
SELECT * FROM vw_CaptainMentorship ORDER BY team_name;

-- Update through a view
UPDATE vw_UpcomingTournaments SET prize_pool = prize_pool + 100000
WHERE  tournament_name = 'World Championship 2027';
SELECT * FROM vw_UpcomingTournaments;
GO

-- ---------- 9.3 Data Control Language (GRANT, DENY, REVOKE) ----------
-- Logins live at server level, users live inside the database.
-- esports_app is the account the web backend uses.
-- esports_analyst is a read-only account for reporting.
USE master;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'esports_app')
    CREATE LOGIN esports_app     WITH PASSWORD = 'Esports@App2025', CHECK_POLICY = OFF, DEFAULT_DATABASE = EsportsDB;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'esports_analyst')
    CREATE LOGIN esports_analyst WITH PASSWORD = 'Esports@Read2025', CHECK_POLICY = OFF, DEFAULT_DATABASE = EsportsDB;
GO

USE EsportsDB;
GO
CREATE USER esports_app     FOR LOGIN esports_app;
CREATE USER esports_analyst FOR LOGIN esports_analyst;
GO

-- A role for the application: read and write data and run procedures, but no DDL
CREATE ROLE app_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO app_role;
GRANT EXECUTE ON SCHEMA::dbo TO app_role;
ALTER ROLE app_role ADD MEMBER esports_app;

-- A role for analysts: read-only
CREATE ROLE analyst_role;
GRANT SELECT ON SCHEMA::dbo TO analyst_role;
ALTER ROLE analyst_role ADD MEMBER esports_analyst;

-- DENY: analysts may not see contract amounts or player salaries (column-level)
DENY SELECT ON Sponsorship_Contracts (contract_value) TO analyst_role;
DENY SELECT ON Players (salary) TO analyst_role;

-- GRANT then REVOKE: a temporary right to record merch sales, then taken back
GRANT INSERT ON Merchandise_Sales TO esports_analyst;
REVOKE INSERT ON Merchandise_Sales FROM esports_analyst;
GO

-- Show the permissions that are now in place
SELECT  pr.name AS principal, pe.permission_name, pe.state_desc,
        ISNULL(OBJECT_NAME(pe.major_id), pe.class_desc) AS object_name,
        COL_NAME(pe.major_id, pe.minor_id) AS column_name
FROM    sys.database_permissions pe
JOIN    sys.database_principals pr ON pe.grantee_principal_id = pr.principal_id
WHERE   pr.name IN ('app_role', 'analyst_role', 'esports_app', 'esports_analyst')
ORDER BY pr.name, pe.permission_name;

-- Test the DENY by impersonating the analyst
EXECUTE AS USER = 'esports_analyst';
    SELECT team_name, region FROM Teams;                     -- allowed
    BEGIN TRY
        SELECT contract_id, contract_value FROM Sponsorship_Contracts;   -- denied
    END TRY
    BEGIN CATCH
        SELECT 'Denied as expected: ' + ERROR_MESSAGE() AS result;
    END CATCH
REVERT;
GO

/* ===================================== END ===================================== */
