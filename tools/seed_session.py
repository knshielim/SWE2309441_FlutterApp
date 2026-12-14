# Seeds a SIMULATED collar session (and optional owner check-ins/notes) into Firestore, and can remove it again.
# For testing and demonstration only (generation of simulated data approved by the project supervisor).
#
#   python tools/seed_session.py --csv HavaPaw_Test2_SIMULATED_readings_2026-12-06.csv --check-csv
#   python tools/seed_session.py --key C:\keys\havapaw-service-account.json --email you@example.com --csv <file>
#   python tools/seed_session.py --key ... --email ... --csv <file> --apply
#   python tools/seed_session.py --key ... --email ... --rollback          (dry run: shows what would be removed)
#   python tools/seed_session.py --key ... --email ... --rollback --apply
#
# Owner check-ins and notes (shown in the app journal and the vet PDF):
#   ... --csv <readings csv> --checkins <checkins csv> --checkins-only            (dry run)
#   ... --csv <readings csv> --checkins <checkins csv> --checkins-only --apply
#   ... --checkins-only --rollback --apply                                          (removes only the check-ins)
# Check-ins do NOT write ownerContext onto the readings, so no fake labels reach the ML export.
#
# Needs:  pip install firebase-admin
#
# What it does
#   - Writes each CSV row to users/<uid>/collarData in the same shape ingestCollarData writes
#     (UTC ISO timestamp string), plus  simulated: true  and  simBatch: <id>.
#   - Does NOT trigger onCollarReading: each reading is created without petId (the function returns
#     early) and petId is added in a second step (onDocumentCreated does not fire on updates).
#     So no push notifications, no GPT-4 calls and no baseline/alertState changes.
#   - Adds the same dailyStats increments the function would have added (copy of dailySummaryIncrements
#     in functions/lib/rules.js) and records them, so --rollback can subtract exactly the same amounts.
#   - Refuses to run if the CSV is not entirely after the latest real reading for that collar/day.
#   - Default is a dry run. Nothing is written without --apply.
import argparse
import csv
import sys
from collections import defaultdict
from datetime import datetime, timedelta, timezone

MYT = timezone(timedelta(hours=8))  # Malaysia time, same as export_readings.py
OFF_BODY_TEMP_C = 32                # rules.js OFF_BODY_TEMP_C
APP_RESTING_STEPS_CUTOFF = 150      # rules.js APP_RESTING_STEPS_CUTOFF
DEFAULT_BATCH = "test2-2026-12-06"
NUM_FIELDS = {  # CSV column -> (Firestore field, int?)
    "heartRate": ("heartRate", True),
    "bloodOxygen": ("bloodOxygen", False),
    "temperature": ("temperature", False),
    "steps": ("steps", True),
    "batteryLevel": ("batteryLevel", True),
    "accelerometerX": ("accelerometerX", False),
    "accelerometerY": ("accelerometerY", False),
    "accelerometerZ": ("accelerometerZ", False),
}


def iso_utc(dt):
    # Same format as new Date(ms).toISOString() in the Cloud Function
    u = dt.astimezone(timezone.utc)
    return u.strftime("%Y-%m-%dT%H:%M:%S.") + f"{u.microsecond // 1000:03d}Z"


def local_day(dt):
    return dt.astimezone(MYT).strftime("%Y-%m-%d")


def load_csv(path):
    rows = []
    with open(path, newline="", encoding="utf-8") as f:
        for i, r in enumerate(csv.DictReader(f), 2):
            try:
                at = datetime.strptime(r["time_myt"], "%Y-%m-%d %H:%M:%S").replace(tzinfo=MYT)
                doc = {}
                for col, (field, as_int) in NUM_FIELDS.items():
                    if r.get(col, "") != "":
                        v = float(r[col])
                        doc[field] = int(round(v)) if as_int else v
            except (KeyError, ValueError) as e:
                raise SystemExit(f"CSV line {i}: {e}")
            rows.append((at, doc))
    if not rows:
        raise SystemExit("The CSV has no readings.")
    rows.sort(key=lambda x: x[0])
    return rows


def daily_increments(reading):
    # Port of dailySummaryIncrements() in functions/lib/rules.js (skinContact is never in these readings)
    temp = reading.get("temperature")
    if temp is not None and temp < OFF_BODY_TEMP_C:
        return {"offBodyN": 1}
    inc = {}
    steps = reading.get("steps")
    if steps is not None:
        inc["stepsSum"] = steps
        inc["stepsN"] = 1
        if steps > APP_RESTING_STEPS_CUTOFF:
            inc["activeN"] = 1
    hr = reading.get("heartRate")
    if hr is not None and (steps if steps is not None else 0) <= APP_RESTING_STEPS_CUTOFF:
        inc["restHrSum"] = hr
        inc["restHrN"] = 1
    return inc or None


def totals_by_day(rows):
    out = defaultdict(lambda: defaultdict(int))
    for at, doc in rows:
        inc = daily_increments(doc)
        if inc:
            for k, v in inc.items():
                out[local_day(at)][k] += v
    return {d: dict(v) for d, v in out.items()}


def describe(rows, totals):
    first, last = rows[0][0], rows[-1][0]
    print(f"  {len(rows)} readings, {first:%Y-%m-%d %H:%M:%S} to {last:%H:%M:%S} Malaysia time")
    for day, inc in sorted(totals.items()):
        active_min = inc.get("activeN", 0) * 0.5
        print(f"  dailyStats {day}: {inc}  (adds {active_min:g} active minutes)")


def build_checkins(reading_rows, checkins_path, batch):
    """Journal entries for the simulated session. Heart rate and temperature are copied from the linked reading."""
    ids = {at.strftime("%Y-%m-%d %H:%M:%S"): (f"sim-{batch}-{i:04d}", doc) for i, (at, doc) in enumerate(reading_rows)}
    out = []
    with open(checkins_path, newline="", encoding="utf-8") as f:
        for i, r in enumerate(csv.DictReader(f), 2):
            try:
                created = datetime.strptime(r["created_myt"], "%Y-%m-%d %H:%M:%S").replace(tzinfo=MYT)
            except (KeyError, ValueError) as e:
                raise SystemExit(f"Check-ins CSV line {i}: {e}")
            kind = (r.get("kind") or "").strip()
            if kind not in ("checkin", "note"):
                raise SystemExit(f"Check-ins CSV line {i}: kind must be checkin or note")
            entry = {"kind": kind, "tag": (r.get("tag") or "").strip(), "text": (r.get("text") or "").strip(),
                     "createdAt": created}
            rt = (r.get("reading_time_myt") or "").strip()
            if rt:
                if rt not in ids:
                    raise SystemExit(f"Check-ins CSV line {i}: no reading at {rt} in the readings CSV")
                rid, doc = ids[rt]
                entry["readingId"] = rid
                if "heartRate" in doc:
                    entry["heartRate"] = doc["heartRate"]
                if "temperature" in doc:
                    entry["temperature"] = round(doc["temperature"], 1)
            out.append(entry)
    if not out:
        raise SystemExit("The check-ins CSV has no rows.")
    return out


def where(query, field, op, value):
    try:
        from google.cloud.firestore_v1.base_query import FieldFilter
        return query.where(filter=FieldFilter(field, op, value))
    except ImportError:
        return query.where(field, op, value)


def chunks(items, n):
    for i in range(0, len(items), n):
        yield items[i:i + n]


def main():
    p = argparse.ArgumentParser(description="Seed (or remove) a SIMULATED HavaPaw collar session")
    p.add_argument("--csv", help="simulated readings CSV (time_myt in Malaysia time)")
    p.add_argument("--key", help="Firebase service-account JSON (keep it out of the repo)")
    p.add_argument("--email", help="your HavaPaw login email")
    p.add_argument("--pet", default="Peach", help="pet name or id (default Peach)")
    p.add_argument("--device", default="HavaPaw-ESP32-7BCC", help="collar ID the readings are filed under")
    p.add_argument("--batch", default=DEFAULT_BATCH, help="batch id used to tag and remove the readings")
    p.add_argument("--checkins", help="owner check-ins / notes CSV (created_myt, kind, tag, text, reading_time_myt)")
    p.add_argument("--checkins-only", action="store_true", help="add only the check-ins to an already-seeded batch")
    p.add_argument("--check-csv", action="store_true", help="only check the CSV; no Firebase access")
    p.add_argument("--apply", action="store_true", help="write to Firestore (default is a dry run)")
    p.add_argument("--rollback", action="store_true", help="remove everything this batch added")
    p.add_argument("--allow-overlap", action="store_true", help="skip the 'after the real readings' check")
    args = p.parse_args()

    if args.check_csv:
        if not args.csv:
            raise SystemExit("--check-csv needs --csv")
        rows = load_csv(args.csv)
        describe(rows, totals_by_day(rows))
        if args.checkins:
            for e in build_checkins(rows, args.checkins, args.batch):
                print(f"  {e['createdAt']:%H:%M:%S} {e['kind']} {e['tag']} {e.get('heartRate', '')} {e.get('temperature', '')} {e['text']}")
        print("CSV is valid. Nothing was written.")
        return
    if not (args.key and args.email):
        raise SystemExit("--key and --email are required (or use --check-csv).")
    if not args.rollback and not args.csv:
        raise SystemExit("--csv is required unless you use --rollback.")

    import firebase_admin
    from firebase_admin import auth, credentials, firestore

    firebase_admin.initialize_app(credentials.Certificate(args.key))
    db = firestore.client()
    uid = auth.get_user_by_email(args.email).uid
    user = db.collection("users").document(uid)
    coll = user.collection("collarData")
    batch_ref = user.collection("simBatches").document(args.batch)

    ci_ref = user.collection("simBatches").document(args.batch + "-checkins")

    if args.rollback:
        rollback(db, firestore, user, coll, batch_ref, ci_ref, args)
        return

    pets = [d for d in user.collection("pets").stream() if args.pet in (d.id, (d.to_dict() or {}).get("name"))]
    if not pets:
        raise SystemExit(f"No pet called {args.pet} for {args.email}.")
    pet_doc = pets[0]
    pet_ref = pet_doc.reference

    if args.checkins_only:
        add_checkins(db, firestore, pet_doc, batch_ref, ci_ref, args)
        return

    rows = load_csv(args.csv)
    totals = totals_by_day(rows)
    print(f"Pet: {(pet_doc.to_dict() or {}).get('name')} ({pet_doc.id}), collar {args.device}, batch {args.batch}")
    describe(rows, totals)

    if batch_ref.get().exists:
        raise SystemExit(f"Batch {args.batch} already exists. Run --rollback first, or use another --batch.")

    # The simulated session must start after the latest real reading
    day0 = datetime.strptime(local_day(rows[0][0]), "%Y-%m-%d").replace(tzinfo=MYT)
    lo = iso_utc(day0).replace(".000Z", "")
    hi = iso_utc(day0 + timedelta(days=1)).replace(".000Z", "")
    real_times = []
    for d in where(where(coll, "timestamp", ">=", lo), "timestamp", "<", hi).stream():
        r = d.to_dict()
        if r.get("deviceId") == args.device and not r.get("simulated"):
            real_times.append(str(r["timestamp"]))
    if real_times:
        latest = datetime.fromisoformat(max(real_times).replace("Z", "+00:00")).astimezone(MYT)
        print(f"  latest real reading that day: {latest:%H:%M:%S} ({len(real_times)} real readings)")
        if rows[0][0] <= latest and not args.allow_overlap:
            raise SystemExit("The simulated session starts before the last real reading. Aborting.")
    else:
        print("  no real readings found for that day and collar")

    if not args.apply:
        print("Dry run only. Add --apply to write. Nothing was written.")
        return

    ids = [f"sim-{args.batch}-{i:04d}" for i in range(len(rows))]
    batch_ref.set({"status": "writing", "statsApplied": False, "count": len(rows), "petId": pet_doc.id,
                   "device": args.device, "increments": totals,
                   "createdAt": firestore.SERVER_TIMESTAMP})

    # Step 1: create without petId so onCollarReading returns early
    for part in chunks(list(zip(ids, rows)), 400):
        b = db.batch()
        for doc_id, (at, doc) in part:
            b.set(coll.document(doc_id), {**doc, "deviceId": args.device, "deviceName": args.device,
                                          "timestamp": iso_utc(at), "simulated": True, "simBatch": args.batch})
        b.commit()
    # Step 2: add petId (an update, so the create trigger does not run again)
    for part in chunks(ids, 400):
        b = db.batch()
        for doc_id in part:
            b.update(coll.document(doc_id), {"petId": pet_doc.id})
        b.commit()
    # Step 3: daily summary, and mark the batch as applied in the same commit
    b = db.batch()
    for day, inc in totals.items():
        fields = {"date": day, "updatedAt": firestore.SERVER_TIMESTAMP}
        for k, v in inc.items():
            fields[k] = firestore.Increment(v)
        b.set(pet_ref.collection("dailyStats").document(day), fields, merge=True)
    b.update(batch_ref, {"status": "applied", "statsApplied": True})
    b.commit()
    print(f"Done: {len(rows)} simulated readings written. Run with --rollback --apply to remove them.")
    if args.checkins:
        print("To add the owner check-ins now, run again with --checkins-only (and --apply).")


def add_checkins(db, firestore, pet_doc, batch_ref, ci_ref, args):
    if not (args.csv and args.checkins):
        raise SystemExit("--checkins-only needs --csv (the readings CSV) and --checkins.")
    entries = build_checkins(load_csv(args.csv), args.checkins, args.batch)
    snap = batch_ref.get()
    if not snap.exists or (snap.to_dict() or {}).get("status") != "applied":
        raise SystemExit(f"Batch {args.batch} is not applied yet. Seed the readings first.")
    if ci_ref.get().exists:
        raise SystemExit("Check-ins were already added. Run --checkins-only --rollback --apply first.")
    print(f"Pet: {(pet_doc.to_dict() or {}).get('name')} ({pet_doc.id}), batch {args.batch}: {len(entries)} journal entries")
    for e in entries:
        print(f"  {e['createdAt']:%H:%M:%S} {e['kind']} {e['tag']} {e.get('heartRate', '')} {e.get('temperature', '')} {e['text']}")
    if not args.apply:
        print("Dry run only. Add --apply to write. Nothing was written.")
        return
    journal = pet_doc.reference.collection("journal")
    b = db.batch()
    for i, e in enumerate(entries):
        b.set(journal.document(f"sim-{args.batch}-ci-{i:02d}"),
              {"petId": pet_doc.id, **e, "simulated": True, "simBatch": args.batch})
    b.set(ci_ref, {"status": "applied", "count": len(entries), "petId": pet_doc.id,
                   "createdAt": firestore.SERVER_TIMESTAMP})
    b.commit()
    print(f"Done: {len(entries)} simulated check-ins/notes written. They do not label any readings.")


def rollback(db, firestore, user, coll, batch_ref, ci_ref, args):
    snap = batch_ref.get()
    info = snap.to_dict() if snap.exists else {}
    pet_id = info.get("petId")
    if not pet_id:
        pets = [d for d in user.collection("pets").stream() if args.pet in (d.id, (d.to_dict() or {}).get("name"))]
        pet_id = pets[0].id if pets else None
    pet_ref = user.collection("pets").document(pet_id) if pet_id else None
    jdocs = list(where(pet_ref.collection("journal"), "simBatch", "==", args.batch).stream()) if pet_ref else []

    if args.checkins_only:
        print(f"Batch {args.batch}: {len(jdocs)} tagged check-ins/notes (readings are left alone)")
        if not args.apply:
            print("Dry run only. Add --apply to remove them. Nothing was changed.")
            return
        for part in chunks(jdocs, 400):
            b = db.batch()
            for d in part:
                b.delete(d.reference)
            b.commit()
        if ci_ref.get().exists:
            ci_ref.delete()
        print("Rolled back: simulated check-ins/notes deleted.")
        return

    if not snap.exists:
        print(f"No batch record for {args.batch}. Removing any readings tagged with it, no stats to undo.")
    docs = list(where(coll, "simBatch", "==", args.batch).stream())
    print(f"Batch {args.batch}: {len(docs)} tagged readings, {len(jdocs)} tagged check-ins/notes, "
          f"statsApplied={info.get('statsApplied')}")
    if not args.apply:
        print("Dry run only. Add --apply to remove them. Nothing was changed.")
        return
    if info.get("statsApplied") and pet_ref is not None:
        b = db.batch()
        for day, inc in (info.get("increments") or {}).items():
            fields = {k: firestore.Increment(-v) for k, v in inc.items()}
            b.set(pet_ref.collection("dailyStats").document(day), fields, merge=True)
        b.commit()
    for part in chunks(docs + jdocs, 400):
        b = db.batch()
        for d in part:
            b.delete(d.reference)
        b.commit()
    if snap.exists:
        batch_ref.delete()
    if ci_ref.get().exists:
        ci_ref.delete()
    print("Rolled back: simulated readings and check-ins deleted, daily summary restored.")


if __name__ == "__main__":
    sys.exit(main())
