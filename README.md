# Loan Application Processing on z/OS

## Project overview

This project is an educational mainframe loan application workflow. It uses
REXX and ISPF for interactive screens, fixed-width sequential data sets for
applications and reference data, DFSORT for sorting and duplicate removal,
Enterprise COBOL for decisions and reports, IDCAMS and VSAM for keyed status
storage, and JES for batch scheduling and output.

The project demonstrates how a multi-step business process can be organized
around traditional z/OS components. A submitted application is validated and
verified with a one-time password demonstration, receives an application ID,
and is written together with reference records. Batch processing sorts the
inputs, applies decision rules, updates the VSAM status cluster, and refreshes
the full status report and CSV. A bank official can search individual
applications or review and download the report through an authenticated ISPF
menu.

This is a classroom demonstration. It is not a lending product, credit model,
or production security design. The sample decision rules are deliberately
simple and deterministic enough to explain and test.

## Academic project summary

### Problem statement

The project models the movement of a loan application through intake,
verification, decision processing, status lookup, and reporting on a
mainframe. It addresses practical integration concerns such as fixed-record
layouts, sorted sequential matching, batch return-code control, VSAM keys,
ISPF dialog state, and data freshness.

### Goals

- Collect and validate application details through an ISPF form.
- Demonstrate OTP verification before saving an application.
- Assign a unique application number using a serialized counter.
- Store related application, KYC, bureau, and income records in fixed-width
  files.
- Sort and deduplicate the data, then apply documented decision rules.
- Keep the VSAM decision store and printable and CSV reports synchronized
  after successful batch processing.
- Give bank officials a login, application lookup, report, audit, and download
  workflow.
- Document the build, upload, run, and verification steps so the workflow can
  be reviewed and repeated.

### Scope and exclusions

Included are the interactive panels, REXX procedures, COBOL programs, JCL,
copybooks, sample data, upload instructions, and a laptop-side OTP relay
utility. The user interface runs on the mainframe in ISPF. There is no web
application. The project does not connect to a bank, credit bureau, real KYC
service, or production SMS gateway. No real credit decision is made.

## Architecture

```mermaid
flowchart TD
    Applicant[Applicant in ISPF] --> Menu[LOANMENU and LOANAPP]
    Menu --> OTP[OTP outbox member]
    Relay[Laptop OTP relay] --> OTP
    OTP --> Applicant
    Menu --> Inputs[LOAN APPL, KYC, BUREAU, INCOME]
    Inputs --> Sort[DFSORT and deduplication]
    Sort --> Decide[COBOL LOANVAL]
    Decide --> Decided[LOAN DECIDED]
    Decided --> VSAM[IDCAMS REPRO to VSAM KSDS]
    Decided --> Report[COBOL LOANRPT]
    Report --> Outputs[LOAN REPORT and LOAN RPTCSV]
    Official[Bank official in ISPF] --> OffMenu[OFFMENU]
    OffMenu --> Search[Status lookup]
    Search --> VSAM
    OffMenu --> Outputs
    OffMenu --> Audit[LOAN AUDIT]
```

### Main components

| Component | Files | Responsibility |
|---|---|---|
| Applicant and official screens | `panels/`, `rexx/LOANMENU.rexx`, `rexx/LOANAPP.rexx`, `rexx/OFFMENU.rexx` | ISPF menus, form validation, OTP interaction, official sign-on and inquiry |
| Record definitions | `copybooks/`, `docs/LAYOUTS.md` | Fixed-length field definitions shared by the batch programs |
| Decision batch | `jcl/LOANRUN.jcl`, `cobol/LOANVAL.cbl` | Sort and deduplicate inputs, merge reference records, produce decisions |
| VSAM store | `jcl/VSAMDEF.jcl`, IDCAMS steps in `jcl/LOANRUN.jcl` | Define the KSDS once and replace its records after successful decisions |
| Report batch | `cobol/LOANRPT.cbl`, `jcl/LOANRPT.jcl`, `jcl/ALLOCRPT.jcl` | Generate the paginated report and CSV from DECIDED |
| Official lookup and audit | `rexx/STATLOOK.rexx`, `rexx/OFFMENU.rexx`, `jcl/ALLOCAUD.jcl` | Search status, distinguish pending and missing applications, append audit records |
| Laptop OTP relay | `tools/otp_relay.py`, `tools/.env.example` | Poll the outbox with Zowe CLI and relay a masked notification through Telegram |
| Local support | `tools/gen_testdata.py`, `tools/check_mainframe_files.py`, `docs/` | Generate sample data, check upload restrictions, explain test scenarios and setup |

## Application workflow

1. An applicant opens the ISPF menu and chooses Apply for loan.
2. `LOANAPP` collects name, PAN, mobile number, loan type, amount, and annual
   income. REXX validates each field before continuing.
3. The exec creates a six-digit OTP and writes an 80-byte request record to a
   new member in `Z86066.OTP.OUTBOX`. The OTP is not written to the application
   file. For the laptop relay, `tools/otp_relay.py` reads the member and sends
   it through the configured Telegram bot; it deletes the member only after a
   successful send. The interactive test setting can reveal OTPs and must
   remain disabled for a demonstration.
4. After successful OTP verification, the exec serializes application-number
   allocation with `Z86066.LOAN.CTRL`. It writes KYC, bureau, and income
   reference records before writing the application record. It then submits
   the batch job and displays the returned job identifier when available.
5. The batch job sorts each input by application ID and removes duplicate
   keys. `LOANVAL` matches the sorted files sequentially and writes one
   decision record per application.
6. IDCAMS replaces the contents of the existing VSAM KSDS. After a successful
   VSAM load and catalog listing, `LOANRUN` runs `LOANRPT` to refresh the
   report and CSV. A failure earlier in the batch skips report generation,
   leaving the previous reports intact.
7. An official can search the status store, generate or browse the report,
   and download the report data sets. The official menu compares the report's
   application total with the current DECIDED record count to flag stale
   output.

## Decision rules

The decision program evaluates these rules in order. Earlier rules take
precedence over later ones:

1. OTP flag is not `Y`: reject with `OTP NOT VERIFIED`.
2. KYC record is absent, mismatched, or not verified: reject with `KYC
   FAILED`.
3. Bureau record is absent: review with `NO BUREAU RECORD`.
4. Credit score is below 650: reject with `LOW CREDIT SCORE`.
5. Verified income record is absent: review with `NO INCOME RECORD`.
6. Absolute difference between stated and verified income is greater than
   20 percent of verified income: review with `INCOME MISMATCH`.
7. Loan amount exceeds five times verified income: reject with
   `AMOUNT EXCEEDS LIMIT`.
8. Otherwise approve with `MEETS CRITERIA`.

`DEMOCASE` in `rexx/LOANAPP.rexx` selects generated reference-data scenarios
for manual demonstration. The full case matrix is in
`docs/TEST_SCENARIOS.md`.

## Data model and layouts

All application and decision records are fixed-width. Positions are 1-based;
the authoritative layouts and copybook mappings are in `docs/LAYOUTS.md`.

| Data set | Record length | Key or purpose |
|---|---:|---|
| `Z86066.LOAN.APPL` | 100 | Application details; application ID in columns 1-8 |
| `Z86066.LOAN.KYC` | 80 | KYC result and date |
| `Z86066.LOAN.BUREAU` | 80 | Credit score and report date |
| `Z86066.LOAN.INCOME` | 80 | Verified income and source |
| `Z86066.LOAN.DECIDED` | 80 | Decision result, keyed by application ID in columns 1-8 |
| `Z86066.LOAN.VSAM` | 80 | Indexed decision records in a KSDS |
| `Z86066.LOAN.REPORT` | 132 | Human-readable report, FB |
| `Z86066.LOAN.RPTCSV` | 132 | Comma-separated report, FB |
| `Z86066.LOAN.AUDIT` | 80 | Official ID, application ID, timestamp, and result |

The report and CSV are derived from `LOAN.DECIDED`; they are not updated by
the interactive application entry step. They refresh after the successful
batch workflow, or when the official submits the standalone report job.

## Build and deployment environment

The confirmed project environment is documented in
`docs/EXISTING_SETUP.md`. The supplied JES evidence identifies user ID and HLQ
`Z86066`, source and copybook library `Z86066.SOURCE`, load library
`Z86066.LOAD`, and compile procedure `IGYWCL`. The compile procedure uses
COBOL and LKED steps. JCL library targets have changed during development;
use `docs/UPLOAD_MAP.md` and confirm the actual target in Zowe Explorer before
uploading.

The expected execution environment is z/OS with Enterprise COBOL, DFSORT,
IDCAMS, ISPF, TSO/E REXX, JES, and Zowe Explorer or Zowe CLI. Mainframe jobs
must be submitted by the project user. Local development does not run jobs on
z/OS.

### High-level setup sequence

1. Read `docs/EXISTING_SETUP.md`, `docs/LAYOUTS.md`, and
   `docs/UPLOAD_STEPS.md` before using the system.
2. Allocate the sequential input, sorted, decision, control, audit, official,
   outbox, and report data sets required by the selected workflow. Use the
   record formats listed in the documentation and the site's allocation
   policy.
3. Upload the copybooks and COBOL source to `Z86066.SOURCE`. Upload the
   programs to `Z86066.LOAD` through the documented compile jobs.
4. Upload JCL, REXX members, and panels to their mapped libraries. Text
   transfer with ASCII-to-EBCDIC conversion is expected for source and panel
   members.
5. Define the VSAM cluster once with `VSAMDEF`. Allocate report outputs once
   with `ALLOCRPT`; allocate the audit data set with `ALLOCAUD`.
6. Run the batch processing job and review all JES step return codes and
   program output. Start the interactive interface with:

   ```text
   EX 'Z86066.LOAN.REXX(LOANMENU)'
   ```

These are setup instructions, not a claim that the jobs have been run in a
new environment. Site-specific authorization, storage, volume, and job-card
requirements still apply.

### Current library-name note

The confirmed setup note reports `Z86066.JCL` from supplied system evidence,
while the current upload map sends newer JCL to `Z86066.LOAN.JCL`. The current
applicant exec also contains a submit target for `Z86066.JCL(LOANRUN)`, while
the official report menu submits `Z86066.LOAN.JCL(LOANRPT)`. Align these
targets with the actual Zowe libraries before demonstrating automatic
submission from both menus.

## Security and privacy considerations

- The official account hash is a salted rolling checksum for demonstration
  only. It is not a production password hash. A real deployment should use
  RACF or another external security manager, or an approved salted slow hash.
- Never use real passwords or personal data in the demonstration.
- Passwords must not be stored as plaintext or written to logs.
- OTPs are short-lived demonstration secrets. Keep `TESTMODE` disabled during
  reviews. The relay logs only masked mobile numbers and status, not OTPs or
  bot credentials.
- The report contains applicant names, amounts, incomes, scores, and outcomes.
  Restrict the report and CSV to authorized officials. They must not contain
  PAN or mobile values.
- The sample mobile and PAN values in data are for test use. Do not replace
  them with real customer records in a public repository.
- `tools/.env` contains local relay credentials and is excluded by
  `.gitignore`. Commit only `tools/.env.example`.

See `docs/SECURITY_NOTES.md` for additional details and known demonstration
limitations.

## Testing and evidence

Testing is split between local checks and mainframe execution:

- Run `python tools/check_mainframe_files.py` locally to check ASCII, line
  length, tabs, trailing spaces, and forbidden characters in uploadable
  source, JCL, and panel files.
- Run `python tools/gen_testdata.py` locally when fresh synthetic fixed-width
  data is needed. Keep the expected-results CSV local for comparison.
- Use `docs/TEST_SCENARIOS.md` for OTP, decision-case, batch failure,
  official lookup, and report scenarios.
- On z/OS, the operator must submit compile and batch jobs, inspect JES return
  codes and SYSOUT, verify data-set attributes and record counts in Zowe, and
  exercise panels in ISPF. Preserve job logs and screenshots as evidence.

Useful evidence for an academic evaluation includes:

1. A data-layout table or copybook excerpt for each record type.
2. A diagram of the intake-to-batch-to-report lifecycle.
3. Compiler output showing successful compile and link steps.
4. JES step return codes and DFSORT input/output record counts.
5. LOANVAL totals and examples for approval, rejection, and review.
6. IDCAMS REPRO and LISTCAT output confirming the VSAM record count.
7. Report and CSV samples that match DECIDED, including the run timestamp.
8. Screenshots of applicant validation, OTP verification, official lookup,
   and report freshness information, with personal data obscured.
9. A controlled failure-path run showing later steps are skipped and old
   report data remains unchanged.

Do not claim a test passed unless the corresponding output was captured from
the target environment. The supplied project history includes example JES
evidence; each new environment should be verified independently.

## Suggested academic report structure

1. **Abstract**: summarize the problem, system components, implementation,
   and observed results in 150-250 words.
2. **Introduction**: explain the mainframe context and why record-oriented
   batch processing is relevant to the modeled workflow.
3. **Problem definition and objectives**: define intake, validation,
   processing, lookup, and reporting requirements.
4. **Background**: describe z/OS data sets, JCL, JES, DFSORT, COBOL, REXX,
   ISPF, IDCAMS, and VSAM using authoritative references.
5. **Requirements and scope**: separate functional, data, operational, and
   security requirements from excluded production services.
6. **System analysis and design**: include the architecture, flow, sequence,
   record layouts, and decision-rule precedence.
7. **Implementation**: explain the applicant form, OTP gate, counter,
   fixed-width writes, sort and dedupe, decision matching, VSAM refresh,
   status inquiry, and report generation.
8. **Testing methodology**: describe normal, boundary, missing-reference,
   duplicate, pending, not-found, and failure-path scenarios.
9. **Results**: insert actual compile and JES evidence, data counts, decision
   examples, report excerpts, and screenshots. Label observed output with the
   environment and run date.
10. **Security, privacy, and ethics**: discuss the demo-grade password check,
    OTP handling, access boundaries, data minimization, and why this design
    is unsuitable for real financial decisions.
11. **Limitations and future work**: consider RACF integration, real approved
    identity verification, stronger OTP delivery, transactional record
    handling, scalable lookup, audit retention, and production monitoring.
12. **Conclusion**: relate measured evidence to the objectives without
    overstating the prototype's capabilities.
13. **References and appendices**: cite IBM product documentation and include
    sanitized JCL, copybook layouts, test cases, and selected spool output.

Use your institution's citation style. Cite IBM documentation for z/OS,
Enterprise COBOL, DFSORT, IDCAMS, ISPF, and REXX behavior. Distinguish the
project's design choices from facts taken from references, and label synthetic
data and demonstration results clearly.

## Repository map

```text
copybooks/   Fixed-width COBOL record definitions
cobol/       Loan decision and report programs
data/        Synthetic input data and local expected results
docs/        Layouts, setup, upload steps, security, and test scenarios
jcl/         Allocation, compile, sort, batch, VSAM, and report jobs
panels/      ISPF panel definitions
rexx/        Applicant, official, lookup, and credential procedures
tools/       Local data generator, file checker, and OTP relay
```

## License and use

No license file is currently provided. Ask the repository owner before
redistributing or reusing this code outside the project or academic review.
