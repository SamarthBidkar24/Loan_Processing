# Loan Application Processing - File Layouts

All files are fixed-length. Column positions are 1-based and inclusive.

## LOANAPPL (LRECL 100)
| Field | Columns | Type | Notes |
|---|---|---|---|
| APP-ID | 1-8 | X(8) | Application id |
| NAME | 9-28 | X(20) | Applicant name |
| PAN | 29-38 | X(10) | PAN id |
| LOAN-TYPE | 39-40 | X(2) | Loan type code |
| LOAN-AMT | 41-48 | 9(8) | Loan amount |
| STATED-INCOME | 49-56 | 9(8) | Annual stated income |
| MOBILE | 57-66 | X(10) | Mobile number |
| OTP-FLAG | 67 | X(1) | Y/N |
| FILLER | 68-100 | X(33) | Reserved |

Copybook: `copybooks/LOANAPPL.cpy` (01 LOANAPPL-REC)

## KYC (LRECL 80)
| Field | Columns | Type | Notes |
|---|---|---|---|
| APP-ID | 1-8 | X(8) | |
| PAN | 9-18 | X(10) | |
| KYC-STATUS | 19 | X(1) | V=Verified, N=Not verified |
| KYC-DATE | 20-27 | 9(8) | CCYYMMDD |
| FILLER | 28-80 | X(53) | |

Copybook: `copybooks/KYCREC.cpy` (01 KYC-REC)

## BUREAU (LRECL 80)
| Field | Columns | Type | Notes |
|---|---|---|---|
| APP-ID | 1-8 | X(8) | |
| PAN | 9-18 | X(10) | |
| SCORE | 19-21 | 9(3) | Bureau score |
| REPORT-DATE | 22-29 | 9(8) | CCYYMMDD |
| FILLER | 30-80 | X(51) | |

Copybook: `copybooks/BUREAU.cpy` (01 BUREAU-REC)

## INCOME (LRECL 80)
| Field | Columns | Type | Notes |
|---|---|---|---|
| APP-ID | 1-8 | X(8) | |
| PAN | 9-18 | X(10) | |
| VERIFIED-INCOME | 19-26 | 9(8) | Verified annual income |
| SOURCE (copybook name SOURCE-CODE) | 27 | X(1) | S/T/B |
| FILLER | 28-80 | X(53) | |

Copybook: `copybooks/INCOME.cpy` (01 INCOME-REC)

## DECIDED (LRECL 80, VSAM KSDS key = cols 1-8)
| Field | Columns | Type | Notes |
|---|---|---|---|
| APP-ID | 1-8 | X(8) | Record key |
| NAME | 9-28 | X(20) | |
| LOAN-TYPE | 29-30 | X(2) | |
| LOAN-AMT | 31-38 | 9(8) | |
| VERIFIED-INCOME | 39-46 | 9(8) | |
| SCORE | 47-49 | 9(3) | |
| STATUS (copybook name DECISION-STATUS) | 50-59 | X(10) | APPROVED/REJECTED/REVIEW |
| REASON | 60-79 | X(20) | |
| FILLER | 80 | X(1) | |

Copybook: `copybooks/DECIDED.cpy` (01 DECIDED-REC)

## Length verification (PIC byte counts)
- LOANAPPL: 8+20+10+2+8+8+10+1+33 = 100
- KYC: 8+10+1+8+53 = 80
- BUREAU: 8+10+3+8+51 = 80
- INCOME: 8+10+8+1+53 = 80
- DECIDED: 8+20+2+8+8+3+10+20+1 = 80

## Sequential match-merge logic

The decision program reads applications in APP-ID order. Each sorted reference
file keeps its current record while applications are processed. Before deciding
an application, the program advances each reference file while its APP-ID is
less than the application APP-ID. A reference exists for that application only
when the keys are equal; a greater key or end-of-file means the reference is
missing. This reads each sorted file sequentially without searching it again.

