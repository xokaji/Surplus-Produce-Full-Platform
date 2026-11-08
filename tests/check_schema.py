import psycopg2

conn = psycopg2.connect(
    host="localhost",
    port=5432,
    user="postgres",
    password="225225",
    dbname="SurplusSystem_FunctionalTest"
)
cur = conn.cursor()
cur.execute("SELECT column_name, is_nullable FROM information_schema.columns WHERE table_name='Users'")
for row in cur.fetchall():
    print(row)
cur.close()
conn.close()
