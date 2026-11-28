# Turkish Super Lig Database Management System
**CMPE341 – Database Design & Management Project**  
**Atılım University – 2026–2027 Fall Semester**

## Group Members
- Hakan Dinler – [Student ID 1]
- Ata Türkbey – [Student ID 2]
- Alperen Şimşir – [Student ID 3]

**Supervisor:** Ercüment Aydın  
**Repository:** `Turkish-football-league-group-14`

---

## About the Project
This project designs and implements a relational database management system for the **Turkish Super Lig** using **PostgreSQL 17**, **Docker Compose**, and a **Python (Flask)** web application. The system manages stadiums, clubs, players, referees, seasons, matches, goals, automated league standings, and player transfer audit logs.

---

## Technologies Used
- **Database:** PostgreSQL 17 (`postgres:17-alpine`)
- **Containerization:** Docker & Docker Compose
- **Web Application:** Python (Flask) + PostgreSQL (`psycopg2`) + `bcrypt` password hashing

---

## How to Run (Single Command with Docker)

Ensure **Docker Desktop** (or Docker Engine + Docker Compose) is running, then clone the repository and execute:

```bash
git clone https://github.com/alperen-simsir/Turkish-football-league-group-14.git
cd Turkish-football-league-group-14
docker compose up --build
```

Once the containers are healthy, open your browser and navigate to:
- **Web Application URL:** `http://localhost:5000`
- **PostgreSQL Database Connection:** `localhost:5432`
  - **Database:** `superlig`
  - **User:** `postgres`
  - **Password:** `superlig_password`

---

## Test Accounts (Authentication & Authorization)

All user passwords are stored hashed with **bcrypt**. The application enforces Role-Based Access Control (RBAC) across two distinct roles:

| Role | Username | Password | Permissions |
| :--- | :--- | :--- | :--- |
| **Admin** | `admin_tff` | `Admin123!` | Full access: View, Insert, Update, and Delete Clubs, Players, Matches, and Goals |
| **Standard User (Viewer)** | `fan_alperen` | `Viewer123!` | Read-only access: View Clubs, Players, Matches, Standings, and Analytics |

---

## Key Database Features (PostgreSQL 17 — `schema.sql`)
- **9 Normalized Tables:** `Stadium`, `Club`, `Player`, `Referee`, `Season`, `Match`, `Goal`, `Standing`, and `Transfer_Audit` using `GENERATED ALWAYS AS IDENTITY` primary keys, `CHECK` constraints, and `GENERATED ALWAYS AS (goals_for - goals_against) STORED` for automatic `goal_diff`.
- **B-Tree Indexes (4):** `idx_match_date`, `idx_player_club`, `idx_goal_match`, and `idx_standing_points`.
- **Triggers (2):**
  - `trg_update_standing`: Automatically updates `Standing` (played, won, drawn, lost, goals, points) whenever a new match is inserted into `Match`.
  - `trg_player_transfer_audit`: Automatically records club changes in `Transfer_Audit` whenever a player's `club_id` is updated.
- **Functions & Procedures (5):**
  - `get_club_scorers(club_id)` and `get_club_squad_value(club_id)`
  - `record_match_result(...)`, `get_club_season_points(...)`, and `transfer_player(...)`

---

## Database Schema (ER Diagram)

```mermaid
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
