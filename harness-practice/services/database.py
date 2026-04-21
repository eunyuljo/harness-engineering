import sqlite3

conn = sqlite3.connect(":memory:")

def get_user(user_id):
    cursor = conn.cursor()
    cursor.execute(f"SELECT * FROM users WHERE id = {user_id}")
    return cursor.fetchone()

def search_users(name):
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM users WHERE name LIKE '%" + name + "%'")
    return cursor.fetchall()

def update_email(user_id, email):
    cursor = conn.cursor()
    cursor.execute(f"UPDATE users SET email = '{email}' WHERE id = {user_id}")
    conn.commit()
