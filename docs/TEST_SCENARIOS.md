# Loan Batch Test Scenarios

## R5 applicant intake demo cases

Set `DEMOCASE` at the top of `rexx/LOANAPP.rexx`, upload the member, and use
the form values in the table. Every row also needs a successful OTP entry.
Use these common valid values unless the table gives a different amount:
name `TEST APPLICANT`, PAN `ABCDE1234F`, mobile `9876543210`, loan type `PL`,
and annual stated income `100000`. The application amount must be positive.

Create `Z86066.LOAN.CTRL` as a PS FB data set with LRECL 6 and one initial
record containing `000000`. Make sure the KYC, bureau, income, and
application sequential data sets exist with their documented LRECLs. These
are written by LOANAPP after OTP success. Do not reset the counter after use.

| DEMOCASE | Form inputs or case behavior | Expected final status | Expected reason |
|---:|---|---|---|
| 0 | Use amount `50000`. Random KYC, score, and income gap are generated. | Varies | KYC FAILED, LOW CREDIT SCORE, INCOME MISMATCH, or MEETS CRITERIA |
| 1 | Amount `500000`, income `100000`. Exactly five times income is allowed. | APPROVED | MEETS CRITERIA |
| 2 | Amount `50000`, income `100000`. KYC status is N. | REJECTED | KYC FAILED |
| 3 | Amount `50000`, income `100000`. Score is 500 through 640. | REJECTED | LOW CREDIT SCORE |
| 4 | Amount `100000`, income `100000`. Verified income is 45000. | REVIEW | INCOME MISMATCH |
| 5 | Amount `500001`, income `100000`. KYC and score are valid; verified income is 100000. | REJECTED | AMOUNT EXCEEDS LIMIT |
| 6 | Amount `50000`, income `100000`. No bureau record is written. | REVIEW | NO BUREAU RECORD |
| 7 | Amount `50000`, income `100000`. No KYC record is written. | REJECTED | KYC FAILED |
| 8 | Amount `50000`, income `100000`. No income record is written. | REVIEW | NO INCOME RECORD |
| Any | Cancel, let OTP expire, or enter three wrong OTPs. | No decision record | OTP not verified; counter and loan files unchanged |

The decision order is OTP gate, KYC, bureau, score, income presence, income
mismatch, loan amount limit, then approval. OTP must be verified before a
counter or loan data record is written. Cancel, expiry, or three wrong OTP
entries should leave the counter and loan data files unchanged.

For DEMOCASE 5, the amount must be greater than five times verified income.
An amount exactly equal to five times verified income is not over the limit.

## R6 batch processing checks

Before the first run, submit jcl/VSAMDEF.jcl from
Z86066.JCL(VSAMDEF) once to define the existing Z86066.LOAN.VSAM
cluster. LOANRUN never deletes or defines VSAM.

LOANRUN sorts each input directly into its existing .SORTED dataset,
runs LOANVAL from Z86066.LOAD, and only then runs IDCAMS REPRO REPLACE.
The source inputs use DISP=SHR. Each processing step is gated on all
earlier processing steps returning RC 0.

The final IEBGENER step prints the requested text with the literal
marker RC=<max RC>. JES does not substitute the running job's maximum
return code into IEBGENER in-stream text. Read the actual maximum from
the JES job status and step return-code table.

### Successful run

1. Confirm all four .SORTED datasets exist and can be overwritten.
2. Confirm Z86066.LOAD(LOANVAL), Z86066.LOAN.DECIDED, and
   Z86066.LOAN.VSAM exist with the established layouts.
3. Upload jcl/LOANRUN.jcl to Z86066.JCL(LOANRUN).
4. Submit LOANRUN from Zowe Explorer.
5. Confirm SORTAPPL, SORTKYC, SORTBURE, and SORTINCM each show RC 0.
   Their SORTMSG output reports input and output record counts.
6. Confirm RUN shows RC 0 and LOANVAL record totals.
7. Confirm REPRO and LISTCAT show RC 0 and the cluster statistics.
8. Confirm the final SYSOUT contains the ended summary line.

Expected result: sorted inputs and decision output are refreshed, and
the existing VSAM cluster is loaded with decision records.

### Missing-input run

1. Upload jcl/LOANFAIL.jcl to Z86066.JCL(LOANFAIL).
2. Verify its first SORTIN is Z86066.LOAN.MISSING.APPL.
3. Submit LOANFAIL from Zowe Explorer.
4. A missing input can fail during JCL allocation before SORTAPPL runs.
   If that happens, JES reports a JCL error and the in-job failure
   message and final summary do not run.
5. If SORTAPPL starts and returns nonzero, confirm FAILAPPL reports
   SORTAPPL and later sort, RUN, REPRO, and LISTCAT steps are skipped.
6. Confirm the existing VSAM cluster was not changed.

Expected result: the deliberately missing input does not reach LOANVAL
or VSAM. The conditional failure branch is reached only if SORTAPPL
starts and ends with a nonzero return code.

### Panel submission check

1. Confirm Z86066.JCL contains LOANRUN.
2. Upload the updated LOANAPP member and CONFIRM panel.
3. Submit a valid application and complete OTP verification.
4. Confirm the application number and Processing job value appear on
   CONFIRM. On submit failure, it should show NOT SUBMITTED. The saved
   application remains in the input data.
5. In Zowe Explorer, inspect the submitted job. Its name should be
   Z86066B.

### Review evidence

Capture the job number from CONFIRM, the JES step return codes,
DFSORT input/output counts, LOANVAL totals, IDCAMS REPRO and LISTCAT
output, and the failure information from LOANFAIL.

## R7 bank official checks

Before testing, create Z86066.LOAN.OFFICIAL as PS FB 80 and submit
ALLOCAUD once to create Z86066.LOAN.AUDIT as PS FB 80. Upload OFFPW,
OFFLOGIN, OFFSRCH, and STATUS to Z86066.LOAN.PANELS. Upload OFFADD,
OFFMENU, PWCHECK, and STATLOOK to Z86066.LOAN.REXX.

1. Run OFFADD from TSO and create one demo official. Check that a wrong
   confirmation is rejected and that the official record contains an ID,
   ten digit check, six digit salt, then blanks. Do not display the password
   or save it in a file.
2. From the main menu choose Bank official. Verify one correct sign-on
   works. Try a wrong ID and a wrong password; both must show the same
   INVALID ID OR PASSWORD message. Three failures must lock the session and
   return to the main menu. Check AUDIT for LOGINFAIL records.
3. Search an application already in VSAM and check its displayed fields
   against Z86066.LOAN.VSAM. Check AUDIT for the official ID, app ID, and
   FOUND result. Search a saved application not yet in VSAM for PENDING,
   then an unknown key for NOTFOUND.
4. For lookup ERROR handling, use a controlled missing or unavailable
   input data set, then restore it. Check that the screen names the failed
   step and RC. Do not use a production data set for this check.
5. To compare lookup sources while debugging, change METHOD at the top of
   STATLOOK from VSAM to DECIDED, upload it, and repeat a known status
   lookup. Restore VSAM afterward. Confirm every lookup result, including
   PENDING, NOTFOUND, and ERROR, is represented in AUDIT.

The official password check is demo grade only. Do not use real credentials.

## Full official status report

1. Upload `jcl/ALLOCRPT.jcl` to `Z86066.LOAN.JCL(ALLOCRPT)` and submit it
   once. Confirm both report data sets exist as FB, LRECL 132.
2. Upload `cobol/LOANRPT.cbl` to `Z86066.SOURCE(LOANRPT)` and
   `jcl/COMPRPT.jcl` to `Z86066.LOAN.JCL(COMPRPT)`.
3. Submit COMPRPT. Confirm IGYWCL compiles and links LOANRPT into
   `Z86066.LOAD(LOANRPT)` with RC 0.
4. Confirm `Z86066.LOAN.DECIDED` contains the latest batch results.
   Upload `jcl/LOANRPT.jcl` to `Z86066.LOAN.JCL(LOANRPT)`.
5. Upload the updated LOANRUN and submit it. Confirm the report step runs
   only after REPRO and LISTCAT return RC 0. Confirm a failed earlier step
   skips report generation and leaves the previous report intact.
6. After official login, open the official menu and choose option 2.
   Confirm a job id appears, or `NOT SUBMITTED` if submission failed.
   The report job is submitted from `Z86066.LOAN.JCL(LOANRPT)`.
7. In Zowe Explorer, check job `Z86066R`. Confirm RPT returns RC 0 and
   writes both report data sets with FB records of 132.
8. Confirm the official menu shows the report run time and report and
   DECIDED application counts. If the counts differ, expect the warning
   `REPORT OUT OF DATE - USE OPTION 2`.
9. Choose option 3 and check the report title, run date and time, page
   number, column headings, detail rows, summary counts and amounts, and
   end marker. With 51 or more decisions, confirm the next page begins
   with a new header. With an empty DECIDED file, confirm the no-record
   message and zero-count summary.
10. Download `Z86066.LOAN.RPTCSV` and check its header and one data row
   against DECIDED. Choose option 4 and verify the shown download commands.
   Confirm report options are not visible before official login.
