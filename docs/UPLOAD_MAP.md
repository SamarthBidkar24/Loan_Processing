# Upload Map

Upload source and JCL members as text. The user ID and existing libraries
below are based on the supplied Zowe and JES evidence. Data files are
sequential data sets and have no member name.

## Fixed-width input data

| Local file | Remote target |
|---|---|
| data/loanappl.txt | Z86066.LOAN.APPL |
| data/kyc.txt | Z86066.LOAN.KYC |
| data/bureau.txt | Z86066.LOAN.BUREAU |
| data/income.txt | Z86066.LOAN.INCOME |

Do not upload data/expected_results.csv or tools/gen_testdata.py.

## COBOL and copybooks

| Local file | Remote member |
|---|---|
| cobol/LOANVAL.cbl | Z86066.SOURCE(LOANVAL) |
| cobol/LOANRPT.cbl | Z86066.SOURCE(LOANRPT) |
| copybooks/LOANAPPL.cpy | Z86066.SOURCE(LOANAPPL) |
| copybooks/KYCREC.cpy | Z86066.SOURCE(KYCREC) |
| copybooks/BUREAU.cpy | Z86066.SOURCE(BUREAU) |
| copybooks/INCOME.cpy | Z86066.SOURCE(INCOME) |
| copybooks/DECIDED.cpy | Z86066.SOURCE(DECIDED) |

## REXX

| Local file | Remote member |
|---|---|
| rexx/LOANMENU.rexx | Z86066.LOAN.REXX(LOANMENU) |
| rexx/LOANAPP.rexx | Z86066.LOAN.REXX(LOANAPP) |
| rexx/OFFMENU.rexx | Z86066.LOAN.REXX(OFFMENU) |
| rexx/LOANSTAT.rexx | Z86066.SOURCE(LOANSTAT) |
| rexx/STATLOOK.rexx | Z86066.LOAN.REXX(STATLOOK) |
| rexx/LOOKTEST.rexx | Z86066.LOAN.REXX(LOOKTEST) |
| rexx/STATTEST.rexx | Z86066.LOAN.REXX(STATTEST) |
| rexx/PWCHECK.rexx | Z86066.LOAN.REXX(PWCHECK) |
| rexx/NORMCRED.rexx | Z86066.LOAN.REXX(NORMCRED) |
| rexx/PWTEST.rexx | Z86066.LOAN.REXX(PWTEST) |
| rexx/OFFADD.rexx | Z86066.LOAN.REXX(OFFADD) |

LOANAPP uses OTPENTRY and CONFIRM and writes OTP requests to new members of
Z86066.OTP.OUTBOX. After OTP verification it assigns an application number,
writes reference records and the application, then submits LOANRUN and
shows the captured job number on CONFIRM.

LOANMENU sets the LNMENU ISPF profile marker while it owns the panel and exec
libraries. LOANAPP, OFFMENU, and OFFADD check the marker. When started
directly, each attaches the libraries it needs and removes only its own
definitions before returning. LOANSTAT is a line-mode exec and displays no
ISPF panels.

The archived OTP intake files under rexx/old/ are retained for reference and
are not part of the current upload flow.

OFFMENU uses an internal lookup subroutine and the LOOKRES variable so its
result survives internal CALL statements. METHOD defaults to DECIDED and can
be set to VSAM. VSAM lookup uses unique temporary data set names. LOOKTEST
calls STATLOOK for both methods and displays and logs each result without
panels. STATTEST displays fixed sample values on STATUS. Set LOGDEBUG to 1 in
OFFMENU to append safe panel and lookup diagnostics to Z86066.LOAN.DEBUG.

For official account setup and login changes, upload NORMCRED, PWCHECK,
OFFADD, OFFMENU, and PWTEST together. The OFFPW and OFFLOGIN password fields
use matching hidden, case-sensitive input attributes.

OFFMENU keeps the full report options inside the authenticated official
session. It submits the report from `Z86066.LOAN.JCL(LOANRPT)`, matching the
JCL target in this map. Upload OFFMENU, OFFOPT, RPTMSG, and DOWNLOAD together
when updating the official report menu. The menu compares the report total
with the current DECIDED record count and shows the report run time.

## ISPF panels

| Local file | Remote member |
|---|---|
| panels/MENU.pan | Z86066.LOAN.PANELS(MENU) |
| panels/COMING.pan | Z86066.LOAN.PANELS(COMING) |
| panels/APPFORM.pan | Z86066.LOAN.PANELS(APPFORM) |
| panels/DETAILOK.pan | Z86066.LOAN.PANELS(DETAILOK) |
| panels/OTPENTRY.pan | Z86066.LOAN.PANELS(OTPENTRY) |
| panels/OTPOK.pan | Z86066.LOAN.PANELS(OTPOK) |
| panels/CONFIRM.pan | Z86066.LOAN.PANELS(CONFIRM) |
| panels/OFFPW.pan | Z86066.LOAN.PANELS(OFFPW) |
| panels/OFFLOGIN.pan | Z86066.LOAN.PANELS(OFFLOGIN) |
| panels/OFFSRCH.pan | Z86066.LOAN.PANELS(OFFSRCH) |
| panels/STATUS.pan | Z86066.LOAN.PANELS(STATUS) |
| panels/OFFOPT.pan | Z86066.LOAN.PANELS(OFFOPT) |
| panels/RPTMSG.pan | Z86066.LOAN.PANELS(RPTMSG) |
| panels/DOWNLOAD.pan | Z86066.LOAN.PANELS(DOWNLOAD) |

After changing the applicant or OTP flow, upload APPFORM, OTPENTRY, CONFIRM,
and LOANAPP together. The OTPENTRY test line uses only OTPSHOW; its label is
part of that variable and is blank outside test mode. LOANAPP defaults to
TESTMODE 0. OTPOK remains available but is not used by the current flow.

## JCL

| Local file | Remote member |
|---|---|
| jcl/ALLOC.jcl | Z86066.LOAN.JCL(ALLOC) |
| jcl/COMPRUN.jcl | Z86066.LOAN.JCL(COMPRUN) |
| jcl/LOANFAIL.jcl | Z86066.LOAN.JCL(LOANFAIL) |
| jcl/LOANRUN.jcl | Z86066.LOAN.JCL(LOANRUN) |
| jcl/VSAMDEF.jcl | Z86066.LOAN.JCL(VSAMDEF) |
| jcl/SORTALL.jcl | Z86066.LOAN.JCL(SORTALL) |
| jcl/STATBATCH.jcl | Z86066.LOAN.JCL(STATBAT) |
| jcl/VSAMLOAD.jcl | Z86066.LOAN.JCL(VSAMLOAD) |
| jcl/ALLOCAUD.jcl | Z86066.LOAN.JCL(ALLOCAUD) |
| jcl/ALLOCDBG.jcl | Z86066.LOAN.JCL(ALLOCDBG) |
| jcl/COMPRPT.jcl | Z86066.LOAN.JCL(COMPRPT) |
| jcl/LOANRPT.jcl | Z86066.LOAN.JCL(LOANRPT) |
| jcl/ALLOCRPT.jcl | Z86066.LOAN.JCL(ALLOCRPT) |

All files in `jcl/` are uploaded to `Z86066.LOAN.JCL`. This is the same
library used by the report submission in `rexx/OFFMENU.rexx` and by
LOANAPP for LOANRUN. `tools/upload_all.ps1` uploads the top-level members
from `cobol/`, `jcl/`, `rexx/`, and `panels/`, then lists each target library.

Compile LOANRPT from `Z86066.SOURCE(LOANRPT)` with IGYWCL and link it to
`Z86066.LOAD(LOANRPT)`. No separate copybook or load library is used.
Submit ALLOCRPT once to allocate the fixed report and CSV data sets. LOANRUN
refreshes both reports only after all input, decision, VSAM, and LISTCAT
steps succeed. LOANRPT writes into the preallocated data sets with DISP=OLD.

STATBATCH is stored in the JCL library as STATBAT because member names are
limited to 8 characters. The old OTP batch JCL is archived under rexx/old/.

Create the sequential Z86066.LOAN.OFFICIAL data set as FB 80 before using
OFFADD. Submit ALLOCAUD once to create Z86066.LOAN.AUDIT before status
lookups or login failures can be audited. OFFICIAL records contain a salted
demo check, never plaintext passwords.
