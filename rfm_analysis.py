import pandas as pd
import numpy as np

raw = pd.read_csv("online_retail.csv", encoding="ISO-8859-1")

log = []
log.append(("Raw rows", len(raw)))

df = raw.copy()
df["InvoiceNo"] = df["InvoiceNo"].astype(str)
df["InvoiceDate"] = pd.to_datetime(df["InvoiceDate"])

before = len(df)
df = df.dropna(subset=["CustomerID"])
log.append(("Removed missing CustomerID", before - len(df)))

before = len(df)
df = df.drop_duplicates()
log.append(("Removed duplicate rows", before - len(df)))

df["CustomerID"] = df["CustomerID"].astype(int)

is_refund = df["InvoiceNo"].str.startswith("C")
refunds = df[is_refund].copy()
sales = df[~is_refund].copy()
log.append(("Refund rows kept separately", len(refunds)))

before = len(sales)
sales = sales[(sales["Quantity"] > 0) & (sales["UnitPrice"] > 0)]
log.append(("Removed zero or negative quantity/price", before - len(sales)))

sales["TotalAmount"] = sales["Quantity"] * sales["UnitPrice"]
log.append(("Clean sales rows", len(sales)))

pd.DataFrame(log, columns=["Step", "Rows"]).to_csv("data_quality_report.csv", index=False)
sales.to_csv("clean_transactions.csv", index=False)
refunds.to_csv("refunds.csv", index=False)

snapshot_date = sales["InvoiceDate"].max() + pd.Timedelta(days=1)

rfm = sales.groupby("CustomerID").agg(
    LastPurchase=("InvoiceDate", "max"),
    Frequency=("InvoiceNo", "nunique"),
    Monetary=("TotalAmount", "sum"),
).reset_index()

rfm["Recency"] = (snapshot_date - rfm["LastPurchase"]).dt.days
rfm["Monetary"] = rfm["Monetary"].round(2)
rfm = rfm.drop(columns=["LastPurchase"])

rfm["R"] = pd.qcut(rfm["Recency"].rank(method="first"), 5, labels=[5, 4, 3, 2, 1]).astype(int)
rfm["F"] = pd.cut(rfm["Frequency"], bins=[0, 1, 2, 4, 9, np.inf], labels=[1, 2, 3, 4, 5]).astype(int)
rfm["M"] = pd.qcut(rfm["Monetary"].rank(method="first"), 5, labels=[1, 2, 3, 4, 5]).astype(int)

conditions = [
    (rfm["R"] >= 4) & (rfm["F"] >= 4),
    (rfm["R"] >= 3) & (rfm["F"] >= 3),
    (rfm["R"] <= 2) & (rfm["F"] >= 3),
    (rfm["R"] >= 4) & (rfm["F"] <= 2),
    (rfm["R"] <= 2) & (rfm["F"] <= 2),
]
labels = ["Champions", "Loyal", "At Risk", "Potential Loyalist", "Lost"]
rfm["Segment"] = np.select(conditions, labels, default="Needs Attention")

rfm.to_csv("rfm_results.csv", index=False)

summary = rfm.groupby("Segment").agg(
    Customers=("CustomerID", "count"),
    Revenue=("Monetary", "sum"),
    AvgRecency=("Recency", "mean"),
    AvgFrequency=("Frequency", "mean"),
).round(2).sort_values("Revenue", ascending=False)

print(summary)
summary.to_csv("segment_summary.csv")

hand_check = rfm.sample(20, random_state=42).sort_values("CustomerID")
hand_check.to_csv("hand_check_sample.csv", index=False)

print(pd.DataFrame(log, columns=["Step", "Rows"]))
