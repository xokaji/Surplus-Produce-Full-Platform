import psycopg2

def setup_test_db():
    conn = psycopg2.connect(
        host="localhost",
        port=5432,
        user="postgres",
        password="225225",
        dbname="postgres"
    )
    conn.autocommit = True
    cur = conn.cursor()
    cur.execute("SELECT 1 FROM pg_database WHERE datname='SurplusSystem_FunctionalTest'")
    exists = cur.fetchone()
    if not exists:
        cur.execute('CREATE DATABASE "SurplusSystem_FunctionalTest"')
        print("Database SurplusSystem_FunctionalTest created successfully.")
    else:
        print("Database SurplusSystem_FunctionalTest already exists.")
    cur.close()
    conn.close()

if __name__ == "__main__":
    setup_test_db()
