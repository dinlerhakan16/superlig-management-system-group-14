-- ==========================================
-- 1. TABLOLARIN OLUŞTURULMASI (DDL - PostgreSQL 17)
-- ==========================================

CREATE TABLE Stadium (
    stadium_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    city VARCHAR(50) NOT NULL,
    capacity INT CHECK (capacity > 0)
);

CREATE TABLE Club (
    club_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    city VARCHAR(50) NOT NULL,
    founded_year INT CHECK (founded_year >= 1900),
    stadium_id INT REFERENCES Stadium(stadium_id)
);

CREATE TABLE Player (
    player_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    position VARCHAR(30),
    birth_date DATE,
    nationality VARCHAR(50),
    club_id INT REFERENCES Club(club_id) ON DELETE SET NULL,
    market_value NUMERIC(12,2) DEFAULT 1000000.00 CHECK (market_value >= 0),
    is_active BOOLEAN DEFAULT TRUE,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE Referee (
    referee_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    license_no VARCHAR(20) UNIQUE
);

CREATE TABLE Season (
    season_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    start_year INT NOT NULL,
    end_year INT NOT NULL,
    CHECK (end_year = start_year + 1)
);

CREATE TABLE Match (
    match_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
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
    goal_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    match_id INT NOT NULL REFERENCES Match(match_id) ON DELETE CASCADE,
    player_id INT NOT NULL REFERENCES Player(player_id),
    minute INT CHECK (minute BETWEEN 1 AND 120)
);

CREATE TABLE Standing (
    standing_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    season_id INT NOT NULL REFERENCES Season(season_id),
    club_id INT NOT NULL REFERENCES Club(club_id),
    played INT DEFAULT 0,
    won INT DEFAULT 0,
    drawn INT DEFAULT 0,
    lost INT DEFAULT 0,
    goals_for INT DEFAULT 0,
    goals_against INT DEFAULT 0,
    goal_diff INT GENERATED ALWAYS AS (goals_for - goals_against) STORED,
    points INT DEFAULT 0,
    UNIQUE (season_id, club_id)
);

CREATE TABLE Transfer_Audit (
    audit_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    player_id INT NOT NULL REFERENCES Player(player_id),
    old_club_id INT,
    new_club_id INT,
    changed_at TIMESTAMPTZ DEFAULT NOW()
);

-- ==========================================
-- 2. INDEX'LER (Chapter 17 Katkısı)
-- ==========================================

CREATE INDEX idx_match_date ON Match(match_date);
CREATE INDEX idx_player_club ON Player(club_id);
CREATE INDEX idx_goal_match ON Goal(match_id);
CREATE INDEX idx_standing_points ON Standing(season_id, points DESC);

-- ==========================================
-- 3. TRIGGER, FUNCTION VE PROCEDURE (Lab 8)
-- ==========================================

-- A) TRIGGER 1: Maç eklendiğinde Puan Durumunu (Standing) otomatik günceller
CREATE OR REPLACE FUNCTION fn_update_standing()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    home_pts INT := 0; away_pts INT := 0;
    home_w INT := 0; home_d INT := 0; home_l INT := 0;
    away_w INT := 0; away_d INT := 0; away_l INT := 0;
BEGIN

    IF TG_OP = 'DELETE' OR TG_OP = 'UPDATE' THEN
        IF OLD.home_goals > OLD.away_goals THEN
            home_pts := 3; home_w := 1; away_l := 1;
        ELSIF OLD.home_goals < OLD.away_goals THEN
            away_pts := 3; away_w := 1; home_l := 1;
        ELSE
            home_pts := 1; away_pts := 1; home_d := 1; away_d := 1;
        END IF;

        UPDATE Standing SET
            played        = played - 1,
            won           = won - home_w,
            drawn         = drawn - home_d,
            lost          = lost - home_l,
            goals_for     = goals_for - OLD.home_goals,
            goals_against = goals_against - OLD.away_goals,
            points        = points - home_pts
        WHERE season_id = OLD.season_id AND club_id = OLD.home_club_id;

        UPDATE Standing SET
            played        = played - 1,
            won           = won - away_w,
            drawn         = drawn - away_d,
            lost          = lost - away_l,
            goals_for     = goals_for - OLD.away_goals,
            goals_against = goals_against - OLD.home_goals,
            points        = points - away_pts
        WHERE season_id = OLD.season_id AND club_id = OLD.away_club_id;

        IF TG_OP = 'DELETE' THEN
            RETURN OLD;
        END IF;
    END IF;
    home_pts := 0; away_pts := 0;
    home_w := 0; home_d := 0; home_l := 0;
    away_w := 0; away_d := 0; away_l := 0;

    IF NEW.home_goals > NEW.away_goals THEN
        home_pts := 3; home_w := 1; away_l := 1;
    ELSIF NEW.home_goals < NEW.away_goals THEN
        away_pts := 3; away_w := 1; home_l := 1;
    ELSE
        home_pts := 1; away_pts := 1; home_d := 1; away_d := 1;
    END IF;

    INSERT INTO Standing (season_id, club_id, played, won, drawn, lost, goals_for, goals_against, points)
    VALUES (NEW.season_id, NEW.home_club_id, 1, home_w, home_d, home_l, NEW.home_goals, NEW.away_goals, home_pts)
    ON CONFLICT (season_id, club_id) DO UPDATE SET
        played        = Standing.played + 1,
        won           = Standing.won + EXCLUDED.won,
        drawn         = Standing.drawn + EXCLUDED.drawn,
        lost          = Standing.lost + EXCLUDED.lost,
        goals_for     = Standing.goals_for + EXCLUDED.goals_for,
        goals_against = Standing.goals_against + EXCLUDED.goals_against,
        points        = Standing.points + EXCLUDED.points;

    INSERT INTO Standing (season_id, club_id, played, won, drawn, lost, goals_for, goals_against, points)
    VALUES (NEW.season_id, NEW.away_club_id, 1, away_w, away_d, away_l, NEW.away_goals, NEW.home_goals, away_pts)
    ON CONFLICT (season_id, club_id) DO UPDATE SET
        played        = Standing.played + 1,
        won           = Standing.won + EXCLUDED.won,
        drawn         = Standing.drawn + EXCLUDED.drawn,
        lost          = Standing.lost + EXCLUDED.lost,
        goals_for     = Standing.goals_for + EXCLUDED.goals_for,
        goals_against = Standing.goals_against + EXCLUDED.goals_against,
        points        = Standing.points + EXCLUDED.points;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_update_standing ON Match;
CREATE TRIGGER trg_update_standing
AFTER INSERT OR UPDATE OR DELETE ON Match
FOR EACH ROW
EXECUTE FUNCTION fn_update_standing();

-- B) TRIGGER 2 (Audit Log): Oyuncunun kulübü değiştiğinde Transfer_Audit tablosuna kayıt atar
CREATE OR REPLACE FUNCTION fn_log_player_transfer()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.club_id IS DISTINCT FROM NEW.club_id THEN
        INSERT INTO Transfer_Audit (player_id, old_club_id, new_club_id)
        VALUES (NEW.player_id, OLD.club_id, NEW.club_id);
        NEW.updated_at := NOW();
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_player_transfer_audit
BEFORE UPDATE ON Player
FOR EACH ROW
EXECUTE FUNCTION fn_log_player_transfer();

-- C) FUNCTION 1 (LANGUAGE sql - RETURNS TABLE): Kulübün golcülerini listeler
CREATE OR REPLACE FUNCTION get_club_scorers(p_club_id INT)
RETURNS TABLE (player_name VARCHAR, player_position VARCHAR, total_goals BIGINT)
LANGUAGE sql
AS $$
    SELECT p.name, p.position, COUNT(g.goal_id)
    FROM Player p
    LEFT JOIN Goal g ON p.player_id = g.player_id
    WHERE p.club_id = p_club_id
    GROUP BY p.player_id, p.name, p.position
    ORDER BY COUNT(g.goal_id) DESC;
$$;

-- D) FUNCTION 2 (LANGUAGE plpgsql - Skaler): Kulübün toplam kadro değerini hesaplar
CREATE OR REPLACE FUNCTION get_club_squad_value(p_club_id INT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(market_value), 0)
    INTO v_total
    FROM Player
    WHERE club_id = p_club_id AND is_active = TRUE;

    RETURN v_total;
END;
$$;

-- E) PROCEDURE 1: Yeni maç sonucu kaydeder
CREATE OR REPLACE PROCEDURE record_match_result(
    p_date DATE,
    p_home_id INT,
    p_away_id INT,
    p_stadium_id INT,
    p_referee_id INT,
    p_season_id INT,
    p_home_goals INT,
    p_away_goals INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO Match (match_date, home_club_id, away_club_id, stadium_id, referee_id, season_id, home_goals, away_goals)
    VALUES (p_date, p_home_id, p_away_id, p_stadium_id, p_referee_id, p_season_id, p_home_goals, p_away_goals);
END;
$$;

-- F) PROCEDURE 2 (OUT Parametreli): Takımın sezon puanını döndürür
CREATE OR REPLACE PROCEDURE get_club_season_points(
    IN p_club_id INT,
    IN p_season_id INT,
    OUT p_points INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    SELECT COALESCE(points, 0)
    INTO p_points
    FROM Standing
    WHERE club_id = p_club_id AND season_id = p_season_id;
END;
$$;

-- G) PROCEDURE 3 (Transaction Kontrollü): Oyuncu transfer eder ve COMMIT yapar
CREATE OR REPLACE PROCEDURE transfer_player(
    p_player_id INT,
    p_new_club_id INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE Player
    SET club_id = p_new_club_id
    WHERE player_id = p_player_id;

    COMMIT;
END;
$$;

-- ==========================================
-- 4. ÖRNEK VERİLER (Trabzonspor Dahil & Tutarlı)
-- ==========================================

INSERT INTO Stadium (name, city, capacity) VALUES
('Atatürk Olimpiyat', 'İstanbul', 76000),
('Şükrü Saracoğlu', 'İstanbul', 50500),
('Eryaman Stadyumu', 'Ankara', 20560),
('Papara Park', 'Trabzon', 40782);

INSERT INTO Club (name, city, founded_year, stadium_id) VALUES
('Galatasaray', 'İstanbul', 1905, 1),
('Fenerbahçe', 'İstanbul', 1907, 2),
('Ankaragücü', 'Ankara', 1910, 3),
('Trabzonspor', 'Trabzon', 1967, 4);

INSERT INTO Player (name, position, birth_date, nationality, club_id, market_value) VALUES
('Mauro Icardi', 'Forward', '1993-02-19', 'Argentina', 1, 15000000.00),
('Dusan Tadic', 'Winger', '1988-11-20', 'Serbia', 2, 4500000.00),
('Ali Sowe', 'Forward', '1994-06-14', 'Gambia', 3, 2500000.00),
('Edin Visca', 'Winger', '1990-02-17', 'Bosnia', 4, 3200000.00);

INSERT INTO Referee (name, license_no) VALUES
('Halil Umut Meler', 'TR-001'),
('Ali Şansalan', 'TR-002'),
('Cüneyt Çakır', 'TR-003');

INSERT INTO Season (start_year, end_year) VALUES 
(2024, 2025), 
(2023, 2024), 
(2022, 2023);

-- Maçlar eklendikçe Trigger otomatik olarak Standing tablosunu doldurur
INSERT INTO Match (match_date, home_club_id, away_club_id, stadium_id, referee_id, season_id, home_goals, away_goals) VALUES
('2024-09-15', 1, 2, 1, 1, 1, 2, 1), -- GS 2-1 FB
('2024-09-22', 3, 1, 3, 2, 1, 0, 3), -- AG 0-3 GS
('2024-09-29', 2, 3, 2, 3, 1, 4, 0), -- FB 4-0 AG
('2024-10-06', 4, 2, 4, 1, 1, 2, 2); -- TS 2-2 FB

-- 5. Maçı Prosedür (CALL) ile ekleyelim: Ankaragücü 1-2 Trabzonspor
CALL record_match_result('2024-10-13', 3, 4, 3, 2, 1, 1, 2);

-- Goller (Tüm maç skorlarıyla birebir tutarlı)
INSERT INTO Goal (match_id, player_id, minute) VALUES
(1, 1, 23), (1, 1, 67), (1, 2, 45),                         -- Maç 1 (2-1)
(2, 1, 12), (2, 1, 78), (2, 1, 90),                         -- Maç 2 (0-3)
(3, 2, 10), (3, 2, 33), (3, 2, 55), (3, 2, 82),             -- Maç 3 (4-0)
(4, 4, 18), (4, 4, 61), (4, 2, 40), (4, 2, 88),             -- Maç 4 (2-2)
(5, 3, 29), (5, 4, 51), (5, 4, 74);                         -- Maç 5 (1-2)

-- ==========================================
-- 5. GELİŞMİŞ SORGULAR (Lab 1, 6, 7, 8 & Chapter 5)
-- ==========================================

-- Sorgu 1 (JOIN): Maçlar, Takımlar ve Stadyumlar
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

-- Sorgu 2 (Lab 1 - ||, COALESCE, DISTINCT ON): Her kulübün en değerli oyuncusu
SELECT DISTINCT ON (c.club_id)
    c.name AS club_name,
    p.name || ' (' || COALESCE(p.position, 'Bilinmiyor') || ')' AS star_player,
    p.market_value
FROM Club c
JOIN Player p ON c.club_id = p.club_id
ORDER BY c.club_id, p.market_value DESC;

-- Sorgu 3 (Lab 6 - GROUP BY & ORDER BY): Kulüp başına toplam goller
SELECT 
    c.name AS club_name, 
    COUNT(g.goal_id) AS total_goals
FROM Goal g
JOIN Player p ON g.player_id = p.player_id
JOIN Club c ON p.club_id = c.club_id
GROUP BY c.club_id, c.name
ORDER BY total_goals DESC;

-- Sorgu 4 (Lab 6 - STRING_AGG & FILTER): Kulüp golcüleri ve devre bazlı gol dağılımı
SELECT 
    c.name AS club_name,
    STRING_AGG(DISTINCT p.name, ', ') AS scorers,
    COUNT(g.goal_id) FILTER (WHERE g.minute <= 45) AS first_half_goals,
    COUNT(g.goal_id) FILTER (WHERE g.minute > 45)  AS second_half_goals
FROM Club c
LEFT JOIN Player p ON c.club_id = p.club_id
LEFT JOIN Goal g ON p.player_id = g.player_id
GROUP BY c.club_id, c.name
ORDER BY c.name;

-- Sorgu 5 (Lab 7 - Derived Table Subquery): Ortalamanın üzerinde gol atan oyuncular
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

-- Sorgu 6 (Lab 7 - NOT IN + IS NOT NULL): Hiç gol atmamış oyuncular
SELECT name, position
FROM Player
WHERE player_id NOT IN (
    SELECT player_id FROM Goal WHERE player_id IS NOT NULL
);

-- Sorgu 7 (Lab 7 - ALL Operatörü): Ankara takımlarındaki tüm oyunculardan daha değerli oyuncular
SELECT name, market_value
FROM Player
WHERE market_value > ALL (
    SELECT p.market_value
    FROM Player p
    JOIN Club c ON p.club_id = c.club_id
    WHERE c.city = 'Ankara'
);

-- Sorgu 8 (Trigger & STORED Sütun Testi): Otomatik oluşan 2024-2025 Puan Durumu
SELECT 
    c.name AS club_name, 
    st.played, st.won, st.drawn, st.lost, 
    st.goals_for, st.goals_against, st.goal_diff, st.points
FROM Standing st
JOIN Club c ON st.club_id = c.club_id
WHERE st.season_id = 1
ORDER BY st.points DESC, st.goal_diff DESC;

-- Sorgu 9 (Lab 8 - Function & Procedure Testleri)
SELECT * FROM get_club_scorers(4);
SELECT get_club_squad_value(1) AS galatasaray_kadro_degeri;
CALL get_club_season_points(4, 1, NULL);
-- Sample transfer history
DO $$
DECLARE
    test_id INT;
BEGIN
    INSERT INTO Player
        (name, position, nationality, club_id, market_value)
    VALUES
        ('Demo Player', 'Forward', 'Turkey', 1, 0)
    RETURNING player_id INTO test_id;

    UPDATE Player SET club_id = 2 WHERE player_id = test_id;
    UPDATE Player SET club_id = 3 WHERE player_id = test_id;
    UPDATE Player SET club_id = 4 WHERE player_id = test_id;
END;
$$;

bu kodu nereye yapıştırıcam onu soruyorum
