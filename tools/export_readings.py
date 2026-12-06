# Exports one day's collar readings from Firestore to a CSV file (for the household test write-up).
#
#   python tools/export_readings.py --key C:\keys\havapaw-service-account.json --email you@example.com
#   python tools/export_readings.py --key ... --email ... --date 2026-12-06 --device HavaPaw-ESP32-7BCC
#
# Needs:  pip install firebase-admin
# The CSV holds readings only (no tokens or personal details), so it is safe to share.
import argparse
import csv
from datetime import datetime, timedelta, timezone
from pathlib import Path

MYT = timezone(timedelta(hours=8))  # Malaysia time
FIELDS = ["time_myt", "heartRate", "bloodOxygen", "temperature", "steps", "batteryLevel",
          "skinContact", "latitude", "longitude", "accelerometerX", "accelerometerY", "accelerometerZ"]


def main():
    p = argparse.ArgumentParser(description="Export one day of HavaPaw collar readings to CSV")
    p.add_argument("--key", required=True, help="Firebase service-account JSON (keep it out of the repo)")
    p.add_argument("--email", required=True, help="your HavaPaw login email")
    p.add_argument("--date", default=datetime.now(MYT).strftime("%Y-%m-%d"), help="day in Malaysia time, YYYY-MM-DD")
    p.add_argument("--device", default="HavaPaw-ESP32-7BCC", help="collar ID")
    p.add_argument("--out", help="output CSV (default: readings_<date>.csv)")
    args = p.parse_args()

    import firebase_admin
    from firebase_admin import auth, credentials, firestore

    firebase_admin.initialize_app(credentials.Certificate(args.key))
    db = firestore.client()
    uid = auth.get_user_by_email(args.email).uid

    # Timestamps are stored as UTC ISO strings, so the Malaysian day is a UTC string range
    day = datetime.strptime(args.date, "%Y-%m-%d").replace(tzinfo=MYT)
    start = day.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")
    end = (day + timedelta(days=1)).astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S")

    docs = (db.collection("users").document(uid).collection("collarData")
            .where("timestamp", ">=", start).where("timestamp", "<", end).stream())

    rows = []
    for doc in docs:
        r = doc.to_dict()
        if r.get("deviceId") != args.device:
            continue
        t = datetime.fromisoformat(str(r["timestamp"]).replace("Z", "+00:00")).astimezone(MYT)
        row = {k: r.get(k, "") for k in FIELDS[1:]}
        row["time_myt"] = t.strftime("%Y-%m-%d %H:%M:%S")
        rows.append(row)
    rows.sort(key=lambda r: r["time_myt"])

    out = Path(args.out or f"readings_{args.date}.csv")
    with out.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=FIELDS)
        w.writeheader()
        w.writerows(rows)

    print(f"{len(rows)} readings from {args.device} on {args.date} -> {out.resolve()}")
    if rows:
        print(f"First {rows[0]['time_myt']}, last {rows[-1]['time_myt']}")


if __name__ == "__main__":
    main()
