#!/usr/bin/env python3
# gen_testdata.py - generate fixed-width test data for Loan Application Processing
# Run: python tools/gen_testdata.py   (from project root)

import random
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, "data")


def pad(value, width):
    """Left-justified, space-padded fixed-width field."""
    s = str(value)
    if len(s) > width:
        s = s[:width]
    return s.ljust(width)


def num(value, width):
    """Right-justified, zero-padded numeric field."""
    s = str(value)
    if len(s) > width:
        s = s[-width:]
    return s.rjust(width, "0")


CASE_TYPES = [
    "clean",          # 1 clean approval
    "kyc_n",          # 2 KYC status N
    "no_kyc",         # 3 no KYC record
    "low_score",      # 4 score below 650
    "no_bureau",      # 5 no bureau record
    "income_mismatch",# 6 stated vs verified income differ > 20%
    "no_income",      # 7 no income record
    "high_amount",    # 8 loan amount above 5x verified income
    "otp_n",          # 9 OTP-FLAG = N
]


def make_app(idx, case):
    # base (clean) values
    stated = 1000000
    verified = 1000000
    loan_amt = 500000
    score = 720
    kyc_status = "V"
    has_kyc = True
    has_bureau = True
    has_income = True
    otp = "Y"

    if case == "kyc_n":
        kyc_status = "N"
    elif case == "no_kyc":
        has_kyc = False
    elif case == "low_score":
        score = 620
    elif case == "no_bureau":
        has_bureau = False
    elif case == "income_mismatch":
        stated = 1300000          # 30% above verified
    elif case == "no_income":
        has_income = False
    elif case == "high_amount":
        loan_amt = 6000000        # 6x verified
    elif case == "otp_n":
        otp = "N"

    app_id = "LN%06d" % idx
    pan = "PAN%07d" % idx        # dummy PAN, 10 chars

    app = {
        "app_id": app_id,
        "name": "APPLICANT %02d" % idx,
        "pan": pan,
        "loan_type": "HL",
        "loan_amt": loan_amt,
        "stated": stated,
        "mobile": "9%09d" % (100000000 + idx),
        "otp": otp,
        "case": case,
        "has_kyc": has_kyc,
        "kyc_status": kyc_status,
        "has_bureau": has_bureau,
        "score": score,
        "has_income": has_income,
        "verified": verified,
        "source": random.choice("STB"),
    }
    return app


def loan_line(app):
    return (
        pad(app["app_id"], 8) +
        pad(app["name"], 20) +
        pad(app["pan"], 10) +
        pad(app["loan_type"], 2) +
        num(app["loan_amt"], 8) +
        num(app["stated"], 8) +
        pad(app["mobile"], 10) +
        pad(app["otp"], 1) +
        " " * 33
    )


def kyc_line(app):
    return (
        pad(app["app_id"], 8) +
        pad(app["pan"], 10) +
        pad(app["kyc_status"], 1) +
        num(20250101, 8) +
        " " * 53
    )


def bureau_line(app):
    return (
        pad(app["app_id"], 8) +
        pad(app["pan"], 10) +
        num(app["score"], 3) +
        num(20250101, 8) +
        " " * 51
    )


def income_line(app):
    return (
        pad(app["app_id"], 8) +
        pad(app["pan"], 10) +
        num(app["verified"], 8) +
        pad(app["source"], 1) +
        " " * 53
    )


def decide(app, kyc, bureau, income):
    if app["otp"] != "Y":
        return "REJECTED", "OTP NOT VERIFIED"
    if kyc is None or kyc["status"] != "V":
        return "REJECTED", "KYC FAILED"
    if bureau is None:
        return "REVIEW", "NO BUREAU RECORD"
    if bureau["score"] < 650:
        return "REJECTED", "LOW CREDIT SCORE"
    if income is None:
        return "REVIEW", "NO INCOME RECORD"
    if abs(app["stated"] - income["verified"]) > 0.20 * income["verified"]:
        return "REVIEW", "INCOME MISMATCH"
    if app["loan_amt"] > 5 * income["verified"]:
        return "REJECTED", "AMOUNT EXCEEDS LIMIT"
    return "APPROVED", "MEETS CRITERIA"


def main():
    random.seed(20250101)
    os.makedirs(DATA, exist_ok=True)

    # 27 distinct applications; ensure every planted case appears at least once
    types = CASE_TYPES[:] + [
        random.choice(CASE_TYPES) for _ in range(27 - len(CASE_TYPES))
    ]
    random.shuffle(types)

    apps = [make_app(i, t) for i, t in enumerate(types, start=1)]

    # 3 exact duplicate application records
    for _ in range(3):
        apps.append(dict(random.choice(apps)))

    # shuffle all application records
    random.shuffle(apps)

    # reference records (one per distinct app_id), only where that source exists
    distinct_ids = {}
    for a in apps:
        distinct_ids[a["app_id"]] = a

    kyc_list = [a for a in distinct_ids.values() if a["has_kyc"]]
    bureau_list = [a for a in distinct_ids.values() if a["has_bureau"]]
    income_list = [a for a in distinct_ids.values() if a["has_income"]]
    random.shuffle(kyc_list)
    random.shuffle(bureau_list)
    random.shuffle(income_list)

    # write loanappl.txt
    with open(os.path.join(DATA, "loanappl.txt"), "w", newline="\n") as f:
        for a in apps:
            line = loan_line(a)
            assert len(line) == 100, len(line)
            f.write(line + "\n")

    # write kyc.txt
    with open(os.path.join(DATA, "kyc.txt"), "w", newline="\n") as f:
        for a in kyc_list:
            a2 = dict(a, kyc_status=a["kyc_status"])
            line = kyc_line(a2)
            assert len(line) == 80, len(line)
            f.write(line + "\n")

    # write bureau.txt
    with open(os.path.join(DATA, "bureau.txt"), "w", newline="\n") as f:
        for a in bureau_list:
            line = bureau_line(a)
            assert len(line) == 80, len(line)
            f.write(line + "\n")

    # write income.txt
    with open(os.path.join(DATA, "income.txt"), "w", newline="\n") as f:
        for a in income_list:
            line = income_line(a)
            assert len(line) == 80, len(line)
            f.write(line + "\n")

    # expected results (one row per application record, in loanappl.txt order)
    # build lookup by app_id for references
    kyc_ref = {a["app_id"]: {"status": a["kyc_status"]} for a in kyc_list}
    bureau_ref = {a["app_id"]: {"score": a["score"]} for a in bureau_list}
    income_ref = {a["app_id"]: {"verified": a["verified"]} for a in income_list}

    with open(os.path.join(DATA, "expected_results.csv"), "w", newline="\n") as f:
        f.write("APP-ID,EXPECTED-STATUS,EXPECTED-REASON\n")
        for a in apps:
            status, reason = decide(
                a,
                kyc_ref.get(a["app_id"]),
                bureau_ref.get(a["app_id"]),
                income_ref.get(a["app_id"]),
            )
            f.write("%s,%s,%s\n" % (a["app_id"], status, reason))

    print("Generated:")
    print("  loanappl.txt : %d records" % len(apps))
    print("  kyc.txt      : %d records" % len(kyc_list))
    print("  bureau.txt   : %d records" % len(bureau_list))
    print("  income.txt   : %d records" % len(income_list))
    print("  expected_results.csv : %d rows" % len(apps))


if __name__ == "__main__":
    main()
