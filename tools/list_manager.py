#!/usr/bin/env python3
"""Vote Day list manager.

  extract  Read the list (PDF with photos, or an Excel staff list) and write
           voters.json.
  upload   Compare voters.json with Firebase, show what changes, then apply.

Usage:
  pip install pymupdf
  python list_manager.py extract member_list.pdf
  python list_manager.py upload voters.json

Upload needs fb_config.json next to this script:
  {"apiKey": "...", "databaseURL": "https://....firebasedatabase.app"}
and an admin account (email + password) in the app.

Pledges, arrivals, remarks and special requests live in a separate part of the
database, so updating the list never touches them. People who drop off the
list are archived (hidden), not deleted.
"""
import argparse
import base64
import getpass
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

FIELDS = ["no", "name", "house", "phone", "phone2", "address", "box"]

# Header words that start each column. Column positions are read from the
# header row of every page, so different PDF layouts work as long as they
# use these headings. "House" and "Island" are optional.
HEADINGS = {
    "#": "no",
    "Photo": "photo",
    "House": "house",
    "Name": "name",
    "National": "nid",
    "Phone": "phone",
    "Address": "address",
    "Lives": "lives",
    "Atoll": "atoll",
    "Island": "island",
    "Constituency": "constituency",
    "Box": "box",
}


def _columns(header_words, page_width):
    """Return {key: (x0, x1)} from the words on the header row."""
    starts = []
    for w in header_words:
        key = HEADINGS.get(w[4])
        if key and key not in [k for k, _ in starts]:
            starts.append((key, w[0] - 2))
    starts.sort(key=lambda kv: kv[1])
    cols = {}
    for i, (key, x0) in enumerate(starts):
        x1 = starts[i + 1][1] if i + 1 < len(starts) else page_width
        cols[key] = (x0, x1)
    if "no" in cols:
        # Row numbers are right-aligned, so "10" starts left of the "#".
        cols["no"] = (0, cols["no"][1])
    return cols


# ---------------------------------------------------------------- extract

def _clean(text):
    text = re.sub(r"\s+", " ", text or "").strip()
    return "" if text in ("—", "-", "–") else text


def _phone(text):
    digits = re.sub(r"\D", "", text or "")
    if len(digits) == 10 and digits.startswith("960"):
        digits = digits[3:]
    return digits


def _box(text):
    text = _clean(text)
    text = text.strip(" —-–").strip()
    text = re.sub(r"\s*—\s*", " — ", text)
    return text


def extract(pdf_path, out_path):
    try:
        import pymupdf as fitz
    except ImportError:
        try:
            import fitz  # older PyMuPDF
        except ImportError:
            sys.exit("PyMuPDF is missing. Run:  pip install pymupdf")

    doc = fitz.open(pdf_path)
    voters = []
    problems = []

    for page_no, page in enumerate(doc, start=1):
        words = page.get_text("words")
        # Header row: the line that contains "Photo".
        header_y = None
        for w in words:
            if w[4] == "Photo":
                header_y = w[1]
        if header_y is None:
            continue
        cols = _columns([w for w in words if abs(w[1] - header_y) < 2],
                        page.rect.width)
        missing = [k for k in ("no", "name", "nid", "phone", "address", "box")
                   if k not in cols]
        if missing:
            problems.append(f"page {page_no}: columns not found: {missing}")
            continue

        body = [w for w in words if w[1] > header_y + 8]
        # Row anchors: the integers in the "#" column.
        anchors = sorted(
            (w[1], int(w[4]))
            for w in body
            if cols["no"][0] <= w[0] < cols["no"][1] and w[4].isdigit()
        )
        if not anchors:
            continue
        # Photos on this page, keyed by their vertical position.
        photos = []
        for img in page.get_images(full=True):
            xref = img[0]
            for r in page.get_image_rects(xref):
                photos.append((r.y0, r.y1, xref))

        for i, (top, no) in enumerate(anchors):
            y0 = top - 4
            y1 = anchors[i + 1][0] - 4 if i + 1 < len(anchors) else page.rect.height
            row_words = [w for w in body if y0 <= w[1] < y1]
            row = {}
            for key, (x0, x1) in cols.items():
                if key in ("no", "photo"):
                    continue
                parts = [w for w in row_words if x0 <= w[0] < x1]
                parts.sort(key=lambda w: (round(w[1]), w[0]))
                row[key] = " ".join(w[4] for w in parts)

            photo_b64 = None
            for (py0, py1, xref) in photos:
                mid = (py0 + py1) / 2
                if y0 <= mid < y1:
                    photo_b64 = _photo_b64(doc, xref, fitz)
                    break

            address = _clean(row["address"])
            if "house" in cols:
                # First layout: separate House column.
                house = _clean(row["house"])
            else:
                # Newer layout: the house is inside the address
                # ("Hulhumale.10554" -> "10554", "Dhaftharu.DR No 1470" ->
                # "DR No 1470"); the island is its own column.
                house = re.sub(r"^[A-Za-z' ]+\.\s*", "", address)
                island = _clean(row.get("island", ""))
                if island and island.lower() not in address.lower():
                    address = f"{island}, {address}"
            v = {
                "no": no,
                "nid": _clean(row["nid"]).upper(),
                "name": _clean(row["name"]),
                "house": house,
                "phone": _phone(row["phone"]),
                "address": address,
                "box": _box(row["box"]),
                "photo": photo_b64,
            }
            if not v["nid"] or not v["name"]:
                problems.append(f"page {page_no} row #{no}: missing ID or name")
            voters.append(v)

    # Checks
    seen = {}
    for v in voters:
        if v["nid"] in seen:
            problems.append(f"duplicate National ID {v['nid']} (#{seen[v['nid']]} and #{v['no']})")
        seen[v["nid"]] = v["no"]
    numbers = [v["no"] for v in voters]
    expected = list(range(1, len(voters) + 1))
    if numbers != expected:
        problems.append("row numbers are not a clean 1..N sequence")

    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(
            {"source": os.path.basename(pdf_path), "count": len(voters), "voters": voters},
            f, ensure_ascii=False, indent=1,
        )

    no_photo = [v for v in voters if not v["photo"]]
    no_phone = [v for v in voters if not v["phone"]]
    boxes = {}
    for v in voters:
        boxes[v["box"]] = boxes.get(v["box"], 0) + 1
    print(f"Extracted {len(voters)} people from {len(doc)} pages -> {out_path}")
    print(f"  without photo: {len(no_photo)}  " + ", ".join(f"#{v['no']} {v['name']}" for v in no_photo))
    print(f"  without phone: {len(no_phone)}")
    for b, n in sorted(boxes.items()):
        print(f"  box '{b}': {n}")
    if problems:
        print("PROBLEMS:")
        for p in problems:
            print("  - " + p)
    return voters, problems


# ---------------------------------------------------------------- Excel lists

# Header words recognised in an Excel list (case ignored).
XLSX_HEADERS = {
    "no": ("#", "no", "no.", "number", "column1", "sl", "s/n"),
    "name": ("name", "full name", "staff name"),
    "nid": ("national id", "id card", "id", "nid", "id no"),
    "house": ("desg", "designation", "position", "job title", "title", "house"),
    "phone": ("phone", "mobile", "contact", "phone number", "contact number"),
    "address": ("address",),
    "box": ("box", "department", "section", "division"),
}


def _slug(text):
    return re.sub(r"[^a-z0-9]+", "-", (text or "").lower()).strip("-")[:40]


def extract_xlsx(path, out_path):
    """Read a staff list from Excel: Name and Phone are required; designation,
    ID card, department and a row number are used when present. Without ID
    card numbers each person is keyed by their phone number, so a later list
    still matches people even if the row order changes."""
    try:
        import openpyxl
    except ImportError:
        sys.exit("openpyxl is missing. Run:  pip install openpyxl")
    ws = openpyxl.load_workbook(path, read_only=True, data_only=True).worksheets[0]
    rows = list(ws.iter_rows(values_only=True))
    if not rows:
        sys.exit("The sheet is empty.")
    head = [str(c or "").strip().lower() for c in rows[0]]
    col = {}
    for key, names in XLSX_HEADERS.items():
        for i, h in enumerate(head):
            if h in names and key not in col:
                col[key] = i
    if "name" not in col:
        sys.exit(f"No Name column found. Headers seen: {rows[0]}")

    def cell(r, key):
        i = col.get(key)
        if i is None or i >= len(r) or r[i] is None:
            return ""
        v = r[i]
        if isinstance(v, float) and v.is_integer():
            v = int(v)
        return re.sub(r"\s+", " ", str(v)).strip()

    people, problems = [], []
    for n, r in enumerate(rows[1:], start=1):
        name = cell(r, "name")
        if not name:
            continue
        phones = [_phone(p) for p in re.split(r"[/,;]| or ", cell(r, "phone"))]
        phones = [p for p in phones if p]
        no = cell(r, "no")
        people.append({
            "no": int(no) if no.isdigit() else n,
            "nid": cell(r, "nid").upper(),
            "name": name,
            "house": cell(r, "house"),
            "phone": phones[0] if phones else "",
            "phone2": phones[1] if len(phones) > 1 else "",
            "address": cell(r, "address"),
            "box": cell(r, "box"),
            "photo": None,
        })

    # Keys: ID card when there is one, else the phone number (people who share
    # a number get -1, -2 in name order), else the name.
    by_phone = {}
    for v in people:
        if not v["nid"] and v["phone"]:
            by_phone.setdefault(v["phone"], []).append(v)
    for phone, group in by_phone.items():
        group.sort(key=lambda v: v["name"].lower())
        for i, v in enumerate(group, start=1):
            v["nid"] = f"P{phone}" if len(group) == 1 else f"P{phone}-{i}"
    for v in people:
        if not v["nid"]:
            v["nid"] = "N-" + _slug(v["name"])
            problems.append(f"#{v['no']} {v['name']}: no phone, keyed by name")

    seen = {}
    for v in people:
        if v["nid"] in seen:
            problems.append(f"duplicate key {v['nid']} (#{seen[v['nid']]} and #{v['no']})")
        seen[v["nid"]] = v["no"]

    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({"source": os.path.basename(path), "count": len(people),
                   "voters": people}, f, ensure_ascii=False, indent=1)
    shared = sum(len(g) for g in by_phone.values() if len(g) > 1)
    print(f"Read {len(people)} people from {os.path.basename(path)} -> {out_path}")
    print(f"  without phone: {sum(1 for v in people if not v['phone'])}")
    print(f"  with a second number: {sum(1 for v in people if v['phone2'])}")
    print(f"  sharing a number with someone else: {shared}")
    print("  columns used: " + ", ".join(f"{k}={rows[0][i]}" for k, i in col.items()))
    if problems:
        print("PROBLEMS:")
        for p in problems:
            print("  - " + p)
    return people, problems


def _photo_b64(doc, xref, fitz):
    pix = fitz.Pixmap(doc, xref)
    if pix.alpha or pix.n > 3:
        pix = fitz.Pixmap(fitz.csRGB, pix)
    data = pix.tobytes("jpg", jpg_quality=85)
    return base64.b64encode(data).decode("ascii")


# ---------------------------------------------------------------- upload

class Firebase:
    def __init__(self, api_key, db_url):
        self.api_key = api_key
        self.db_url = db_url.rstrip("/")
        self.token = None

    def sign_in(self, email, password):
        url = ("https://identitytoolkit.googleapis.com/v1/accounts:"
               f"signInWithPassword?key={self.api_key}")
        body = {"email": email, "password": password, "returnSecureToken": True}
        res = _http("POST", url, body)
        self.token = res["idToken"]

    def _url(self, path, **params):
        params["auth"] = self.token
        return f"{self.db_url}/{path}.json?" + urllib.parse.urlencode(params)

    def get(self, path):
        return _http("GET", self._url(path))

    def patch(self, path, data):
        return _http("PATCH", self._url(path), data)


def _http(method, url, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read().decode() or "null")
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        if "Permission denied" in detail:
            sys.exit("Permission denied: this account is not an admin in the app.")
        if "API_KEY_INVALID" in detail or "API key not valid" in detail:
            sys.exit("The apiKey in fb_config.json is wrong. Copy the Web API key from "
                     "Firebase -> Project settings -> General and paste it there.")
        if "INVALID_LOGIN_CREDENTIALS" in detail or "INVALID_PASSWORD" in detail or "EMAIL_NOT_FOUND" in detail:
            sys.exit("Sign-in failed: wrong email or password.")
        sys.exit(f"Firebase error {e.code}: {detail[:300]}")


def plan_changes(new_list, remote_voters, remote_photos):
    """Return (writes, summary). Pure function so it can be tested offline."""
    remote_voters = remote_voters or {}
    remote_photos = remote_photos or {}
    writes = {}
    added, changed, restored, removed, photo_changed = [], [], [], [], []
    new_ids = set()

    for v in new_list:
        nid = v["nid"]
        new_ids.add(nid)
        rec = {k: v.get(k, "") for k in FIELDS}
        rec["archived"] = False
        old = remote_voters.get(nid)
        if old is None:
            added.append(v)
            writes[f"voters/{nid}"] = rec
        else:
            diffs = [k for k in FIELDS if old.get(k) != rec[k]]
            if old.get("archived"):
                restored.append(v)
                writes[f"voters/{nid}"] = rec
            elif diffs:
                changed.append((v, diffs))
                writes[f"voters/{nid}"] = rec
        if v.get("photo") and remote_photos.get(nid) != v["photo"]:
            writes[f"photos/{nid}"] = v["photo"]
            if old is not None:
                photo_changed.append(v)

    for nid, old in remote_voters.items():
        if nid not in new_ids and not old.get("archived"):
            removed.append(old)
            writes[f"voters/{nid}/archived"] = True

    summary = {
        "added": added, "changed": changed, "restored": restored,
        "removed": removed, "photo_changed": photo_changed,
    }
    return writes, summary


def upload(json_path, force=False, assume_yes=False):
    here = os.path.dirname(os.path.abspath(__file__))
    cfg_path = os.path.join(here, "fb_config.json")
    if not os.path.exists(cfg_path):
        sys.exit(f"Missing {cfg_path}. Create it with your apiKey and databaseURL.")
    with open(cfg_path, encoding="utf-8") as f:
        cfg = json.load(f)
    with open(json_path, encoding="utf-8") as f:
        new_list = json.load(f)["voters"]

    fb = Firebase(cfg["apiKey"], cfg["databaseURL"])
    email = input("Admin email: ").strip()
    password = getpass.getpass("Password: ")
    fb.sign_in(email, password)

    meta = fb.get("meta") or {}
    if meta.get("locked") and not force:
        sys.exit("The list is LOCKED (Go live is on). Unlock it in the app's Admin tab first.")

    print("Reading the current list from Firebase...")
    remote_voters = fb.get("voters") or {}
    remote_photos = fb.get("photos") or {}
    writes, s = plan_changes(new_list, remote_voters, remote_photos)

    first = not remote_voters
    print()
    print("First upload." if first else "Changes compared with the list in the app:")
    print(f"  added:    {len(s['added'])}")
    if not first:
        print(f"  details changed: {len(s['changed'])}")
        print(f"  photo changed:   {len(s['photo_changed'])}")
        print(f"  back on the list: {len(s['restored'])}")
        print(f"  removed (archived): {len(s['removed'])}")
        for v in s["added"][:30]:
            print(f"    + {v['nid']} {v['name']}")
        for v, diffs in s["changed"][:30]:
            print(f"    ~ {v['nid']} {v['name']}: {', '.join(diffs)}")
        for v in s["removed"][:30]:
            print(f"    - {v.get('name')} (archived, status kept)")
    if not writes:
        print("\nNothing to change. The app already has this list.")
        return

    if not assume_yes:
        ans = input("\nApply these changes? Type YES to continue: ").strip()
        if ans != "YES":
            print("Cancelled. Nothing was changed.")
            return

    writes["meta/listVersion"] = int(meta.get("listVersion") or 0) + 1
    writes["meta/updatedAt"] = {".sv": "timestamp"}
    writes["meta/source"] = os.path.basename(json_path)
    writes["meta/count"] = len(new_list)

    # Send in chunks so a slow connection does not time out.
    items = list(writes.items())
    chunk = 150
    for i in range(0, len(items), chunk):
        fb.patch("", dict(items[i:i + chunk]))
        print(f"  uploaded {min(i + chunk, len(items))}/{len(items)}")
    print("Done. Phones pick up the new list automatically.")


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    e = sub.add_parser("extract", help="PDF or Excel list -> voters.json")
    e.add_argument("pdf")
    e.add_argument("-o", "--out", default="voters.json")
    u = sub.add_parser("upload", help="voters.json -> Firebase")
    u.add_argument("json")
    u.add_argument("--force", action="store_true", help="upload even when the list is locked")
    u.add_argument("--yes", action="store_true", help="skip the confirmation prompt")
    a = ap.parse_args()
    if a.cmd == "extract":
        if a.pdf.lower().endswith((".xlsx", ".xlsm")):
            extract_xlsx(a.pdf, a.out)
        else:
            extract(a.pdf, a.out)
    else:
        upload(a.json, force=a.force, assume_yes=a.yes)


if __name__ == "__main__":
    main()
