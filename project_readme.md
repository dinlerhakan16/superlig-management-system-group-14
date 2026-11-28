# Turkish Super Lig Database Management System

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-336791?style=for-the-badge&logo=postgresql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?style=for-the-badge&logo=docker&logoColor=white)
![Python](https://img.shields.io/badge/Python-Flask-000000?style=for-the-badge&logo=flask&logoColor=white)
![Course](https://img.shields.io/badge/CMPE341-Group%2014-8B0000?style=for-the-badge)

**CMPE341 – Database Design & Management Project**  
Atılım University — 2026–2027 Fall Semester  
**Supervisor:** Ercüment Aydın

---

## Group Members

| Full Name | Student ID |
| :--- | :--- |
| Hakan Dinler | `[Student ID]` |
| Ata Türkbey | `[Student ID]` |
| Alperen Şimşir | `[Student ID]` |

---

## About the Project

This project aims to design, implement, and deploy a relational database system for the **Turkish Super Lig** (Football League). The system manages stadiums, clubs, players, referees, seasons, matches, goals, transfer audit logs, and automated league standings, paired with a containerized web interface supporting authentication, role-based authorization, and full CRUD operations.

---

## Technologies Used

- **Database:** PostgreSQL 17 (`postgres:17-alpine`)
- **Containerization:** Docker & Docker Compose
- **Web Application:** Python (Flask) with `psycopg2` and `bcrypt`

---

## Quick Start (Single Command with Docker)

Make sure **Docker Desktop** (or Docker Engine with Docker Compose) is running, then clone the repository and start the stack:

```bash
git clone https://github.com/<GITHUB_USERNAME>/Turkish-football-league-group-14.git
cd Turkish-football-league-group-14
docker compose up -d
```

Running `docker compose up -d` automatically:
1. Starts the **PostgreSQL 17** container (`superlig_db`) and loads all tables, constraints, indexes, triggers, functions, procedures, and sample records from `schema.sql`.
2. Waits until the database is healthy and launches the **Flask Web Application** container (`superlig_web`).

---

## Application & Database Access

| Service | Address / Details |
| :--- | :--- |
| **Web Application (Local)** | `http://localhost:5000` |
| **Web Application (Cloud Server)** | `http://<SERVER_PUBLIC_IP>:5000` *(Update once deployed)* |
| **PostgreSQL Host / Port** | `localhost:5432` |
| **Database Name** | `superlig` |
| **Database User / Password** | `postgres` / `superlig_password` |

---

## Test Accounts (Authentication & Authorization)

All user passwords are stored hashed with **bcrypt**. Two distinct roles are enforced:

| Role | Username | Password | Permissions |
| :--- | :--- | :--- | :--- |
| **Admin** | `admin_tff` | `Admin123!` | Full access: View, Insert, Update, and Delete records |
| **Standard User (Viewer)** | `fan_user` | `Viewer123!` | Read-only access: View clubs, players, matches, standings, and analytics |

---

## Key Database Features (PostgreSQL 17)

- **Modern Schema Design:** 9 normalized relational tables (`Stadium`, `Club`, `Player`, `Referee`, `Season`, `Match`, `Goal`, `Standing`, `Transfer_Audit`) using `GENERATED ALWAYS AS IDENTITY` primary keys, `CHECK` constraints, referential actions (`ON DELETE SET NULL`, `ON DELETE CASCADE`), and `GENERATED ALWAYS AS (goals_for - goals_against) STORED` for automatic goal difference (`goal_diff`) calculation.
- **Indexing:** B-Tree indexes on frequently queried columns (`idx_match_date`, `idx_player_club`, `idx_goal_match`, and `idx_standing_points`).
- **Triggers:**
  - `trg_update_standing`: Automatically updates the `Standing` table (played, won, drawn, lost, goals, points) whenever a new match is inserted.
  - `trg_player_transfer_audit`: Automatically logs club changes into `Transfer_Audit` when a player's `club_id` is updated.
- **Functions & Procedures:**
  - `get_club_scorers(club_id)` & `get_club_squad_value(club_id)` for player and squad analytics.
  - `record_match_result(...)`, `get_club_season_points(...)`, and `transfer_player(...)` for structured data operations and transaction management.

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

