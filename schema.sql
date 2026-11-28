-- ==========================================
-- 1. TABLOLARIN OLUŞTURULMASI (DDL)
-- ==========================================

CREATE TABLE Stadium (
    stadium_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    city VARCHAR(50) NOT NULL,
    capacity INT CHECK (capacity > 0)
);

CREATE TABLE Club (
    club_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    city VARCHAR(50) NOT NULL,
    founded_year INT CHECK (founded_year >= 1900),
    stadium_id INT REFERENCES Stadium(stadium_id)
);

CREATE TABLE Player (
    player_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    position VARCHAR(30),
    birth_date DATE,
    nationality VARCHAR(50),
    club_id INT REFERENCES Club(club_id) ON DELETE SET NULL
);

CREATE TABLE Referee (
    referee_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    license_no VARCHAR(20) UNIQUE
);

CREATE TABLE Season (
    season_id SERIAL PRIMARY KEY,
    start_year INT NOT NULL,
    end_year INT NOT NULL,
    CHECK (end_year = start_year + 1)
);

CREATE TABLE Match (
    match_id SERIAL PRIMARY KEY,
    match_date DATE NOT NULL,
    home_club_id INT NOT NULL REFERENCES Club(club_id),
    away_club_id INT NOT NULL REFERENCES Club(club_id),
    stadium_id INT REFERENCES Stadium(stadium_id),
    referee_id INT REFERENCES Referee(referee_id),
    season_id INT REFERENCES Season(season_id),
    home_goals INT DEFAULT 0 CHECK (home_goals >= 0),
    away_goals INT DEFAULT 0 CHECK (away_goals >= 0),
    CHECK (home_club_id <> away_club_id)
);

CREATE TABLE Goal (
    goal_id SERIAL PRIMARY KEY,
    match_id INT NOT NULL REFERENCES Match(match_id) ON DELETE CASCADE,
    player_id INT NOT NULL REFERENCES Player(player_id),
    minute INT CHECK (minute BETWEEN 1 AND 120)
);

CREATE TABLE Standing (
    standing_id SERIAL PRIMARY KEY,
    season_id INT NOT NULL REFERENCES Season(season_id),
    club_id INT NOT NULL REFERENCES Club(club_id),
    played INT DEFAULT 0,
    won INT DEFAULT 0,
    drawn INT DEFAULT 0,
    lost INT DEFAULT 0,
    points INT DEFAULT 0,
    UNIQUE (season_id, club_id)
);

-- ==========================================
-- 2. INDEX'LER (Chapter 17 Katkısı)
-- ==========================================

CREATE INDEX idx_match_date ON Match(match_date);
CREATE INDEX idx_player_club ON Player(club_id);
CREATE INDEX idx_goal_match ON Goal(match_id);
CREATE INDEX idx_standing_points ON Standing(season_id, points DESC);

-- ==========================================
-- 3. ÖRNEK VERİLER (Her tabloya en az 3 kayıt)
-- ==========================================

INSERT INTO Stadium (name, city, capacity) VALUES
('Atatürk Olimpiyat', 'İstanbul', 76000),
('Şükrü Saracoğlu', 'İstanbul', 50500),
('Akyazı Stadyumu', 'Trabzon', 41000),
('Türk Telekom', 'Ankara', 55000);

INSERT INTO Club (name, city, founded_year, stadium_id) VALUES
('Galatasaray', 'İstanbul', 1905, 1),
('Fenerbahçe', 'İstanbul', 1907, 2),
('Trabzonspor', 'Trabzon', 1967,3),    
('Ankaragücü', 'Ankara', 1910, 4);

INSERT INTO Player (name, position, birth_date, nationality, club_id) VALUES
('Mauro Icardi', 'Forward', '1993-02-19', 'Argentina', 1),
('Dusan Tadic', 'Winger', '1988-11-20', 'Serbia', 2),
('Anthony Nwakaeme', 'Winger', '1989-03-21', 'Nigeria', 3),
('Ali Sowe', 'Forward', '1994-06-14', 'Gambia', 4);

INSERT INTO Referee (name, license_no) VALUES
('Halil Umut Meler', 'TR-001'),
('Ali Şansalan', 'TR-002'),
('Cüneyt Çakır', 'TR-003');

INSERT INTO Season (start_year, end_year) VALUES 
(2024, 2025), 
(2023, 2024), 
(2022, 2023);

INSERT INTO Match (match_date, home_club_id, away_club_id, stadium_id, referee_id, season_id, home_goals, away_goals) VALUES
('2024-09-15', 1, 2, 1, 1, 1, 2, 1),
('2024-09-22', 3, 1, 3, 2, 1, 0, 3),
('2024-09-29', 2, 3, 2, 3, 1, 4, 0);

INSERT INTO Goal (match_id, player_id, minute) VALUES
(1, 1, 23), (1, 1, 67), (1, 2, 45),
(2, 1, 12), (2, 1, 78), (2, 1, 90),
(3, 2, 10), (3, 2, 33), (3, 2, 55);

INSERT INTO Standing (season_id, club_id, played, won, drawn, lost, points) VALUES
(1, 1, 3, 3, 0, 0, 9),
(1, 2, 3, 1, 1, 1, 4),
(1, 3, 3, 0, 1, 2, 1);

-- ==========================================
-- 4. GELİŞMİŞ SORULAR (Chapter 5 İçin)
-- ==========================================

-- Sorgu 1: JOIN (Maçlar, Takımlar ve Stadyumlar)
-- RA: π(match_id, home_name, away_name, match_date)(Match ⨝ Club_home ⨝ Club_away)
SELECT 
    m.match_date, 
    home.name AS home_team, 
    away.name AS away_team, 
    s.name AS stadium_name,
    m.home_goals, 
    m.away_goals
FROM Match m
JOIN Club home ON m.home_club_id = home.club_id
JOIN Club away ON m.away_club_id = away.club_id
JOIN Stadium s ON m.stadium_id = s.stadium_id
ORDER BY m.match_date;

-- Sorgu 2: GROUP BY & ORDER BY (Kulüp başına toplam goller)
-- RA: γ(club_id, SUM(goals))(Goal ⨝ Player)
SELECT 
    c.name AS club_name, 
    COUNT(g.goal_id) AS total_goals
FROM Goal g
JOIN Player p ON g.player_id = p.player_id
JOIN Club c ON p.club_id = c.club_id
GROUP BY c.club_id, c.name
ORDER BY total_goals DESC;

-- Sorgu 3: SUBQUERY (Ortalamanın üzerinde gol atan oyuncular)
SELECT 
    p.name AS player_name, 
    COUNT(g.goal_id) AS goals
FROM Player p
JOIN Goal g ON p.player_id = g.player_id
GROUP BY p.player_id, p.name
HAVING COUNT(g.goal_id) > (
    SELECT AVG(goal_count) 
    FROM (
        SELECT COUNT(*) AS goal_count FROM Goal GROUP BY player_id
    ) AS avg_goals
)
ORDER BY goals DESC;
