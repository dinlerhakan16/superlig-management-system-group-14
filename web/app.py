import os
import time
from functools import wraps
import bcrypt
import psycopg2
from psycopg2.extras import RealDictCursor
from flask import Flask, render_template, request, redirect, url_for, session, flash, abort

app = Flask(__name__)
app.secret_key = os.environ.get("SECRET_KEY", "cmpe341-superlig-secret-key")
DATABASE_URL = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:superlig_password@db:5432/superlig",
)


def get_db_connection(retries=10, delay=2):
    for attempt in range(retries):
        try:
            return psycopg2.connect(DATABASE_URL, cursor_factory=RealDictCursor)
        except psycopg2.OperationalError:
            if attempt == retries - 1:
                raise
            time.sleep(delay)


def init_auth_table():
    """Creates app_users table in PostgreSQL (if missing) and seeds bcrypt-hashed test accounts."""
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("""
        CREATE TABLE IF NOT EXISTS app_users (
            user_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
            username VARCHAR(50) UNIQUE NOT NULL,
            password_hash VARCHAR(255) NOT NULL,
            role VARCHAR(20) NOT NULL CHECK (role IN ('admin', 'viewer')),
            created_at TIMESTAMPTZ DEFAULT NOW()
        );
    """)
    seed_users = [
    ("admin_tff", "Admin123!", "admin"),
    ("user", "Viewer123!", "viewer"),
    ("viewer2", "Viewer456!", "viewer"),
    ]
    for username, plain_pw, role in seed_users:
        cur.execute("SELECT 1 FROM app_users WHERE username = %s", (username,))
        if not cur.fetchone():
            pw_hash = bcrypt.hashpw(plain_pw.encode("utf-8"), bcrypt.gensalt(rounds=12)).decode("utf-8")
            cur.execute(
                "INSERT INTO app_users (username, password_hash, role) VALUES (%s, %s, %s)",
                (username, pw_hash, role),
            )
    conn.commit()
    cur.close()
    conn.close()


def login_required(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        if "user_id" not in session:
            flash("Please log in to access the system.", "warning")
            return redirect(url_for("login"))
        return f(*args, **kwargs)
    return decorated


def admin_required(f):
    @wraps(f)
    def decorated(*args, **kwargs):
        if "user_id" not in session:
            return redirect(url_for("login"))
        if session.get("role") != "admin":
            abort(403, description="Forbidden: Admin privileges are required for this operation.")
        return f(*args, **kwargs)
    return decorated


# -------------------- AUTH ROUTES --------------------

@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")

        conn = get_db_connection()
        cur = conn.cursor()
        cur.execute(
            "SELECT user_id, username, password_hash, role FROM app_users WHERE username = %s",
            (username,),
        )
        user = cur.fetchone()
        cur.close()
        conn.close()

        if user and bcrypt.checkpw(password.encode("utf-8"), user["password_hash"].encode("utf-8")):
            session["user_id"] = user["user_id"]
            session["username"] = user["username"]
            session["role"] = user["role"]
            flash(f"Welcome, {user['username']} ({user['role']})!", "success")
            return redirect(url_for("dashboard"))
        else:
            flash("Invalid username or password.", "danger")

    return render_template("login.html")


@app.route("/register", methods=["POST"])
def register():
    username = request.form.get("username", "").strip()
    password = request.form.get("password", "")

    if not username or len(password) < 4:
        flash("Username and password (min 4 characters) are required.", "danger")
        return redirect(url_for("login"))

    pw_hash = bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=12)).decode("utf-8")

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute(
            "INSERT INTO app_users (username, password_hash, role) VALUES (%s, %s, 'viewer')",
            (username, pw_hash),
        )
        conn.commit()
        flash("Viewer account created! You can now log in.", "success")
    except psycopg2.IntegrityError:
        conn.rollback()
        flash("Username already exists. Please choose another.", "danger")
    finally:
        cur.close()
        conn.close()

    return redirect(url_for("login"))


@app.route("/logout")
def logout():
    session.clear()
    flash("You have been logged out.", "info")
    return redirect(url_for("login"))


# -------------------- DASHBOARD --------------------

@app.route("/")
@login_required
def dashboard():
    conn = get_db_connection()
    cur = conn.cursor()

    cur.execute("SELECT * FROM Stadium ORDER BY stadium_id;")
    stadiums = cur.fetchall()

    cur.execute("SELECT * FROM Season ORDER BY start_year DESC;")
    seasons = cur.fetchall()

    cur.execute("SELECT * FROM Referee ORDER BY referee_id;")
    referees = cur.fetchall()

    cur.execute("""
        SELECT c.club_id, c.name, c.city, c.founded_year,
               c.stadium_id, s.name AS stadium_name
        FROM Club c
        LEFT JOIN Stadium s ON c.stadium_id = s.stadium_id
        ORDER BY c.club_id;
    """)
    clubs = cur.fetchall()

    cur.execute("""
        SELECT p.player_id, p.name, p.position, p.birth_date,
               p.nationality, p.club_id, p.market_value, p.is_active,
               c.name AS club_name
        FROM Player p
        LEFT JOIN Club c ON p.club_id = c.club_id
        ORDER BY p.player_id;
    """)
    players = cur.fetchall()

    # Query 1 (Multi-Table JOIN): Matches
    cur.execute("""
        SELECT m.match_id, m.match_date, m.home_goals, m.away_goals,
               home.name AS home_team, away.name AS away_team,
               s.name AS stadium_name, r.name AS referee_name,
               se.start_year || '-' || se.end_year AS season_label
        FROM Match m
        JOIN Club home ON m.home_club_id = home.club_id
        JOIN Club away ON m.away_club_id = away.club_id
        LEFT JOIN Stadium s ON m.stadium_id = s.stadium_id
        LEFT JOIN Referee r ON m.referee_id = r.referee_id
        LEFT JOIN Season se ON m.season_id = se.season_id
        ORDER BY m.match_date DESC, m.match_id DESC;
    """)
    matches = cur.fetchall()

    # Automated Standings (populated by trg_update_standing)
    cur.execute("""
        SELECT se.start_year || '-' || se.end_year AS season_label,
               c.name AS club_name, st.played, st.won, st.drawn, st.lost,
               st.goals_for, st.goals_against, st.goal_diff, st.points
        FROM Standing st
        JOIN Club c ON st.club_id = c.club_id
        JOIN Season se ON st.season_id = se.season_id
        ORDER BY se.start_year DESC, st.points DESC, st.goal_diff DESC;
    """)
    standings = cur.fetchall()

    # Transfer Audit Log (populated by trg_player_transfer_audit)
    cur.execute("""
        SELECT ta.audit_id, p.name AS player_name,
               oc.name AS old_club, nc.name AS new_club,
               ta.changed_at
        FROM Transfer_Audit ta
        JOIN Player p ON ta.player_id = p.player_id
        LEFT JOIN Club oc ON ta.old_club_id = oc.club_id
        LEFT JOIN Club nc ON ta.new_club_id = nc.club_id
        ORDER BY ta.changed_at DESC;
    """)
    transfers = cur.fetchall()

    # Query 2 (GROUP BY & ORDER BY): Total Goals per Club
    cur.execute("""
        SELECT c.name AS club_name, COUNT(g.goal_id) AS total_goals
        FROM Goal g
        JOIN Player p ON g.player_id = p.player_id
        JOIN Club c ON p.club_id = c.club_id
        GROUP BY c.club_id, c.name
        ORDER BY total_goals DESC;
    """)
    club_goals = cur.fetchall()

    # Query 3 (Subquery): Players Scoring Above Average
    cur.execute("""
        SELECT p.name AS player_name, COUNT(g.goal_id) AS goals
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
    """)
    above_avg_scorers = cur.fetchall()

    cur.close()
    conn.close()

    return render_template(
        "dashboard.html",
        clubs=clubs,
        players=players,
        matches=matches,
        stadiums=stadiums,
        seasons=seasons,
        referees=referees,
        standings=standings,
        transfers=transfers,
        club_goals=club_goals,
        above_avg_scorers=above_avg_scorers,
    )


# -------------------- CLUBS CRUD (ADMIN ONLY) --------------------

@app.route("/clubs/add", methods=["POST"])
@admin_required
def add_club():
    name = request.form["name"].strip()
    city = request.form["city"].strip()
    founded_year = int(request.form["founded_year"])
    stadium_id = int(request.form["stadium_id"])

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute(
            "INSERT INTO Club (name, city, founded_year, stadium_id) VALUES (%s, %s, %s, %s)",
            (name, city, founded_year, stadium_id),
        )
        conn.commit()
        flash(f"Club '{name}' added successfully.", "success")
    except psycopg2.Error as e:
        conn.rollback()
        flash(f"Error adding club: {e.pgerror or str(e)}", "danger")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


@app.route("/clubs/update/<int:club_id>", methods=["POST"])
@admin_required
def update_club(club_id):
    name = request.form["name"].strip()
    city = request.form["city"].strip()
    founded_year = int(request.form["founded_year"])
    stadium_id = int(request.form["stadium_id"])

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute(
            """UPDATE Club
               SET name = %s, city = %s, founded_year = %s, stadium_id = %s
               WHERE club_id = %s""",
            (name, city, founded_year, stadium_id, club_id),
        )
        conn.commit()
        flash(f"Club '{name}' updated.", "success")
    except psycopg2.Error as e:
        conn.rollback()
        flash(f"Error updating club: {e.pgerror or str(e)}", "danger")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


@app.route("/clubs/delete/<int:club_id>", methods=["POST"])
@admin_required
def delete_club(club_id):
    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute("DELETE FROM Club WHERE club_id = %s", (club_id,))
        conn.commit()
        flash("Club deleted successfully.", "success")
    except psycopg2.IntegrityError:
        conn.rollback()
        flash("Cannot delete this club because it is referenced in Match or Standing records.", "warning")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


# -------------------- PLAYERS CRUD (ADMIN ONLY) --------------------

@app.route("/players/add", methods=["POST"])
@admin_required
def add_player():
    name = request.form["name"].strip()
    position = request.form["position"].strip()
    birth_date = request.form.get("birth_date") or None
    nationality = request.form["nationality"].strip()
    club_id = int(request.form["club_id"])
    market_value = float(request.form.get("market_value", 1000000))

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute(
            """INSERT INTO Player (name, position, birth_date, nationality, club_id, market_value)
               VALUES (%s, %s, %s, %s, %s, %s)""",
            (name, position, birth_date, nationality, club_id, market_value),
        )
        conn.commit()
        flash(f"Player '{name}' added successfully.", "success")
    except psycopg2.Error as e:
        conn.rollback()
        flash(f"Error adding player: {e.pgerror or str(e)}", "danger")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


@app.route("/players/update/<int:player_id>", methods=["POST"])
@admin_required
def update_player(player_id):
    name = request.form["name"].strip()
    position = request.form["position"].strip()
    nationality = request.form["nationality"].strip()
    club_id = int(request.form["club_id"])
    market_value = float(request.form.get("market_value", 0))

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        # Updating club_id automatically fires trg_player_transfer_audit!
        cur.execute(
            """UPDATE Player
               SET name = %s, position = %s, nationality = %s, club_id = %s, market_value = %s
               WHERE player_id = %s""",
            (name, position, nationality, club_id, market_value, player_id),
        )
        conn.commit()
        flash(f"Player '{name}' updated (club changes are automatically logged to Transfer_Audit).", "success")
    except psycopg2.Error as e:
        conn.rollback()
        flash(f"Error updating player: {e.pgerror or str(e)}", "danger")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


@app.route("/players/delete/<int:player_id>", methods=["POST"])
@admin_required
def delete_player(player_id):
    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute("DELETE FROM Player WHERE player_id = %s", (player_id,))
        conn.commit()
        flash("Player deleted successfully.", "success")
    except psycopg2.IntegrityError:
        conn.rollback()
        flash("Cannot delete this player because they have linked Goal or Transfer_Audit records.", "warning")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


# -------------------- MATCHES CRUD (ADMIN ONLY) --------------------

@app.route("/matches/add", methods=["POST"])
@admin_required
def add_match():
    match_date = request.form["match_date"]
    home_club_id = int(request.form["home_club_id"])
    away_club_id = int(request.form["away_club_id"])
    stadium_id = int(request.form["stadium_id"])
    referee_id = int(request.form["referee_id"])
    season_id = int(request.form["season_id"])
    home_goals = int(request.form.get("home_goals", 0))
    away_goals = int(request.form.get("away_goals", 0))

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        # Inserting a Match automatically fires trg_update_standing!
        cur.execute(
            """INSERT INTO Match
               (match_date, home_club_id, away_club_id, stadium_id, referee_id, season_id, home_goals, away_goals)
               VALUES (%s, %s, %s, %s, %s, %s, %s, %s)""",
            (match_date, home_club_id, away_club_id, stadium_id, referee_id, season_id, home_goals, away_goals),
        )
        conn.commit()
        flash("Match recorded! Standing table was automatically updated by trigger.", "success")
    except psycopg2.Error as e:
        conn.rollback()
        flash(f"Error recording match (home and away clubs must differ; goals >= 0): {e.pgerror or str(e)}", "danger")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


@app.route("/matches/update/<int:match_id>", methods=["POST"])
@admin_required
def update_match(match_id):
    home_goals = int(request.form["home_goals"])
    away_goals = int(request.form["away_goals"])

    conn = get_db_connection()
    cur = conn.cursor()
    try:
        cur.execute(
            "UPDATE Match SET home_goals = %s, away_goals = %s WHERE match_id = %s",
            (home_goals, away_goals, match_id),
        )
        conn.commit()
        flash("Match score updated.", "success")
    except psycopg2.Error as e:
        conn.rollback()
        flash(f"Error updating match: {e.pgerror or str(e)}", "danger")
    finally:
        cur.close()
        conn.close()
    return redirect(url_for("dashboard"))


@app.route("/matches/delete/<int:match_id>", methods=["POST"])
@admin_required
def delete_match(match_id):
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("DELETE FROM Match WHERE match_id = %s", (match_id,))
    conn.commit()
    cur.close()
    conn.close()
    flash("Match deleted successfully (related goals removed via ON DELETE CASCADE).", "success")
    return redirect(url_for("dashboard"))


if __name__ == "__main__":
    init_auth_table()
    app.run(host="0.0.0.0", port=5000, debug=False)
