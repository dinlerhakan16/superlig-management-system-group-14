# Turkish Super Lig Database Management System
**CMPE341 - Database Design & Management Project**

## Group Members
- Full Name 1 (Student ID)
- Full Name 2 (Student ID)
- Full Name 3 (Student ID)
- Full Name 4 (Student ID)

## About the Project
This project aims to design and implement a relational database system for the Turkish Super Lig (Football League). The system manages stadiums, clubs, players, referees, seasons, matches, goals, transfer logs, and automated league standings, providing a web interface to interact with the data.

## Technologies Used
- **Database:** PostgreSQL 17
- **Containerization:** Docker & Docker Compose
- **Web Application:** Python (Flask) *(Under development)*

## Key Database Features (PostgreSQL 17)
- **Modern Schema Design:** Normalized relational tables using `GENERATED ALWAYS AS IDENTITY` primary keys, `CHECK` constraints, and `GENERATED ALWAYS AS ... STORED` columns for automatic goal difference (`goal_diff`) calculation.
- **Indexing:** B-Tree indexes on frequently queried columns (`match_date`, `club_id`, `match_id`, and `season_id, points DESC`).
- **Triggers:**
  - `trg_update_standing`: Automatically updates the `Standing` table (played, won, drawn, lost, goals, points) whenever a new match is inserted.
  - `trg_player_transfer_audit`: Automatically logs club changes into `Transfer_Audit` when a player's `club_id` is updated.
- **Functions & Procedures:**
  - `get_club_scorers(club_id)` & `get_club_squad_value(club_id)` for player and squad analytics.
  - `record_match_result(...)`, `get_club_season_points(...)`, and `transfer_player(...)` for structured data operations and transaction management.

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
