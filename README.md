# Turkish Super Lig Database Management System

**CMPE341 - Database Design & Management Project (Group 14)**

Atılım University — 2026–2027 Fall Semester

## Group Members

* **Hakan Dinler** – \[Student ID\]

* **Ata Türkbey** – \[Student ID\]

* **Alperen Şimşir** – \[Student ID\]

**Supervisor:** Ercüment Aydın

## About the Project

This project designs, implements, and deploys a relational database management system for the **Turkish Super Lig**. The system manages stadiums, clubs, players, referees, seasons, matches, goals, automated league standings, and player transfer audit logs, paired with a containerized web interface supporting authentication, role-based authorization, and full CRUD operations.

## Technologies Used

* **Database:** PostgreSQL 17 (`postgres:17`)

* **Containerization:** Docker & Docker Compose

* **Web Application:** Python (Flask) with `psycopg2` and `bcrypt`

## How to Run (Single Command with Docker)

Ensure **Docker Desktop** (or Docker Engine with Docker Compose) is running, then clone the repository and start the stack in detached mode:

```
git clone https://github.com/<GITHUB_USERNAME>/Turkish-football-league-group-14.git
cd Turkish-football-league-group-14
docker compose up -d

```

The single `docker compose up -d` command automatically:

1. Starts the **PostgreSQL 17** container (`superlig_db`) in the background and initializes all tables, indexes, triggers, functions, procedures, and sample records from `schema.sql`.

2. Waits until the database passes its healthcheck and starts the **Flask Web Application** container (`superlig_web`).

### Addresses to Open

* **Web Application (Local):** `http://localhost:5000`

* **Web Application (Deployed Server):** `http://<SERVER_PUBLIC_IP>:5000` *(Update with your VM Public IP / Domain once deployed)*

* **PostgreSQL Connection (DBeaver / psql):**

  * **Host:** `localhost` | **Port:** `5432`

  * **Database:** `superlig`

  * **Username:** `postgres` | **Password:** `superlig_password`

## Test Accounts (Authentication & Authorization)

User passwords are stored hashed with **bcrypt**. The web application enforces two roles with different permissions:

| Role | Username | Password | Permissions | 
| ----- | ----- | ----- | ----- | 
| **Admin** | `admin_tff` | `Admin123!` | Full access: View, Insert, Update, and Delete records (Clubs, Players, Matches, Goals) | 
| **Standard User (Viewer)** | `fan_user` | `Viewer123!` | Read-only access: View fixtures, squads, automated standings, and analytical queries | 

## Key Database Features (PostgreSQL 17)

* **9 Normalized Tables:** `Stadium`, `Club`, `Player`, `Referee`, `Season`, `Match`, `Goal`, `Standing`, and `Transfer_Audit`.

* **Modern Schema & Constraints:** `GENERATED ALWAYS AS IDENTITY` primary keys, `CHECK` constraints (`capacity > 0`, `founded_year >= 1900`, `end_year = start_year + 1`, `home_club_id <> away_club_id`, `home_goals >= 0`, `away_goals >= 0`, `minute BETWEEN 1 AND 120`), referential actions (`ON DELETE SET NULL`, `ON DELETE CASCADE`), and a `GENERATED ALWAYS AS (goals_for - goals_against) STORED` column for automatic goal difference (`goal_diff`).

* **Indexing:** B-Tree indexes (`idx_match_date`, `idx_player_club`, `idx_goal_match`, `idx_standing_points`).

* **Triggers:**

  * `trg_update_standing`: Automatically updates the `Standing` table (played, won, drawn, lost, goals, points) whenever a new match is inserted.

  * `trg_player_transfer_audit`: Automatically logs club changes into `Transfer_Audit` when a player's `club_id` is updated.

* **Functions & Procedures:**

  * `get_club_scorers(club_id)` & `get_club_squad_value(club_id)` for club scorer and squad value analytics.

  * `record_match_result(...)`, `get_club_season_points(...)`, and `transfer_player(...)` for structured data operations and transaction management.

* **Analytical Queries:** Includes multi-table `JOIN`, `GROUP BY` / `ORDER BY` (`STRING_AGG`, `FILTER`), and nested subqueries (`HAVING > AVG`, `NOT IN`, `> ALL`).

## Database Schema (ER Diagram)

```
erDiagram
    STADIUM ||--o{ CLUB : hosts
    STADIUM ||--o{ MATCH : venue_for
    CLUB ||--o{ PLAYER : employs
    CLUB ||--o{ MATCH : plays_home
    CLUB ||--o{ MATCH : plays_away
    CLUB ||--o{ STANDING : ranked_in
    SEASON ||--o{ MATCH : includes
    SEASON ||--o{ STANDING : tracks
    REFEREE ||--o{ MATCH : officiates
    MATCH ||--o{ GOAL : contains
    PLAYER ||--o{ GOAL : scores
    PLAYER ||--o{ TRANSFER_AUDIT : logged_in

```

