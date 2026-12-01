import pandas as pd
import oracledb
from getpass import getpass

password = getpass("rfm_user password: ")

connection = oracledb.connect(
    user="rfm_user",
    password=password,
    dsn="localhost:1521/xepdb1",
)
cursor = connection.cursor()

df = pd.read_csv(
    "clean_transactions.csv",
    dtype={"InvoiceNo": str, "StockCode": str},
    parse_dates=["InvoiceDate"],
)
print("Rows in CSV:", len(df))

rows = []
for r in df.itertuples(index=False):
    description = r.Description if isinstance(r.Description, str) else None
    rows.append((
        r.InvoiceNo,
        r.StockCode,
        description,
        int(r.Quantity),
        r.InvoiceDate.to_pydatetime(),
        float(r.UnitPrice),
        int(r.CustomerID),
        r.Country,
        round(float(r.TotalAmount), 2),
    ))

cursor.execute("TRUNCATE TABLE transactions")

insert_sql = """
    INSERT INTO transactions
    (invoice_no, stock_code, description, quantity, invoice_date,
     unit_price, customer_id, country, total_amount)
    VALUES (:1, :2, :3, :4, :5, :6, :7, :8, :9)
"""

batch_size = 50000
for start in range(0, len(rows), batch_size):
    batch = rows[start:start + batch_size]
    cursor.executemany(insert_sql, batch)
    print("Inserted", min(start + batch_size, len(rows)), "of", len(rows))

connection.commit()

cursor.execute("SELECT COUNT(*) FROM transactions")
print("Rows now in Oracle:", cursor.fetchone()[0])

cursor.close()
connection.close()
