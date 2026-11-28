# Loan Application Processing: Upload and Test Guide

This guide starts with local test data and continues through upload, sorting,
COBOL compilation, execution, and result checking. It assumes you use VS Code
with Zowe Explorer and have access to a z/OS system.

The guide explains the project files and the DD names expected by
`cobol/LOANVAL.cbl`. It does not submit jobs to z/OS. Follow your site's
procedures for job cards, compiler procedures, data set allocation, and job
submission.

## Before you start

You need:

- This project opened in VS Code.
- Python 3 installed locally.
- Zowe Explorer installed and connected to your z/OS system.
- Your TSO user ID, used below in place of `YOURID`.
- Site-approved storage values for allocating data sets, if your site requires
them.
- Access to your site's Enterprise COBOL compile and link procedure.

The project uses these local files:

- `data/loanappl.txt`, `data/kyc.txt`, `data/bureau.txt`, and
  `data/income.txt`: fixed-width input files to upload.
- `data/expected_results.csv`: local reference results. Never upload this CSV
  to z/OS.
- `cobol/LOANVAL.cbl`: the decision program.
- `copybooks/*.cpy`: the five copybooks used by the COBOL program.
- `jcl/ALLOC.jcl`: sample allocation JCL.
- `jcl/SORTALL.jcl`: JCL to sort inputs and remove duplicate APP-ID keys.
- `tools/otp_relay.py`: optional laptop-side relay for OTP outbox members.

## 1. Generate and check the local test data

1. In VS Code, open the project folder.
2. Select **Terminal > New Terminal**.
3. In the terminal, make sure the current directory is the project folder. Run:

   ```text
   python tools/gen_testdata.py
   ```

4. Read the generator summary. It should report:
   - `loanappl.txt`: 30 records
   - `kyc.txt`: 24 records
   - `bureau.txt`: 24 records
   - `income.txt`: 25 records
   - `expected_results.csv`: 30 rows
5. In the VS Code Explorer, expand `data/` and check that all five files are
   present.
6. Keep `expected_results.csv` on your computer. It is for checking the output
   after the COBOL job finishes.

The application data contains 27 distinct APP-ID values and three exact
additional duplicate records. The sort job removes duplicate keys, so the
sorted application file and decision output should contain 27 records.

## 2. Prepare the allocation JCL

1. Open `jcl/ALLOC.jcl` in VS Code.
2. Replace the sample HLQ on the `SET` statement with your TSO user ID. For
   example, if your ID is `AB12345`, the statement should use `AB12345`.
3. Review every `UNIT` and `VOL=SER` value. The checked-in file may contain
   example site values. Replace them with values approved for your system. If
   your site assigns volumes automatically, ask your administrator whether to
   omit the volume parameter.
4. Keep the data set suffixes and record sizes unchanged. This JCL allocates
   the four raw inputs, four sorted outputs, and the `DECIDED` output.
5. Save the file.

The expected data set attributes are:

| Data set suffix | Type | Format | LRECL |
|---|---|---|---:|
| `LOAN.APPL` | PS | FB | 100 |
| `LOAN.KYC` | PS | FB | 80 |
| `LOAN.BUREAU` | PS | FB | 80 |
| `LOAN.INCOME` | PS | FB | 80 |
| `LOAN.APPL.SORTED` | PS | FB | 100 |
| `LOAN.KYC.SORTED` | PS | FB | 80 |
| `LOAN.BUREAU.SORTED` | PS | FB | 80 |
| `LOAN.INCOME.SORTED` | PS | FB | 80 |
| `LOAN.DECIDED` | PS | FB | 80 |

`ALLOC.jcl` uses `DISP=(NEW,CATLG,DELETE)`. Submit it only when these data sets
do not already exist. If you need to start over, follow your site's process to
remove the old test data sets before allocating them again. Do not blindly
resubmit allocation JCL for cataloged data sets.

## 3. Connect to z/OS in Zowe Explorer

1. In VS Code, select the Zowe Explorer icon in the Activity Bar.
2. Expand the **Data Sets** view.
3. If your profile is listed, select it to connect. If you do not have a
   profile, create one using your site's Zowe connection instructions.
4. Enter your password or passphrase when prompted. Wait until the connection
   completes.
5. Expand the data set tree under your TSO user ID. You will use this view to
   inspect data sets and job output.

## 4. Allocate the input and output data sets

1. In the VS Code Explorer, right-click `jcl/ALLOC.jcl`.
2. Select the Zowe action to submit the JCL, or submit it using your site's
   normal method.
3. Wait for the job to finish. In the job list or spool view, open the job
   output and check the return code and any allocation messages.
4. If the job failed, resolve the reported issue before continuing. Common
   causes include an incorrect HLQ, an unsupported unit or volume, or data sets
   that already exist.
5. Return to the Zowe Explorer **Data Sets** view and refresh your user ID.
6. Confirm that all nine data sets from the table above appear.
7. Open each data set's properties or attributes. Confirm it is sequential
   (`PS`), fixed block (`FB`), and has the listed LRECL.

If your site does not allow allocation JCL, ask how to create these same nine
sequential data sets in Zowe Explorer. Do not create a PDS for these data
files; they are PS files.

## 5. Upload the four input text files

Upload each file to the matching existing data set. Upload as **text**, not
binary. Text upload lets Zowe perform the site's normal ASCII-to-EBCDIC
conversion. Follow this order:

1. In the VS Code Explorer, right-click `data/loanappl.txt`.
2. Select the Zowe upload action, such as **Upload File to Data Set**.
3. Select or enter `YOURID.LOAN.APPL`, replacing `YOURID` with your TSO ID.
4. If asked for transfer type, choose **Text**. Use the site's default code
   page unless your administrator instructs you otherwise.
5. Wait for the upload to finish. Confirm Zowe reports success.
6. Repeat the same process for each remaining file and target, in order:

   | Local file | Remote data set |
   |---|---|
   | `data/kyc.txt` | `YOURID.LOAN.KYC` |
   | `data/bureau.txt` | `YOURID.LOAN.BUREAU` |
   | `data/income.txt` | `YOURID.LOAN.INCOME` |

7. Do not upload `data/expected_results.csv`.
8. Refresh the Data Sets view and confirm that all four target data sets contain
   records. Uploading should replace the allocated empty data set contents; if
   Zowe offers a choice, select the existing target data set.

## 6. Check the uploaded raw files

1. Open `YOURID.LOAN.APPL` in Zowe Explorer.
2. View several records. Confirm each record is 100 bytes and begins with an
   APP-ID such as `LN000001` in columns 1–8.
3. Confirm the application data set contains 30 records.
4. Open each reference data set and confirm each record is 80 bytes.
5. Check the record counts: KYC 24, bureau 24, and income 25.
6. If a record is truncated, wrapped, or has an unexpected length, stop here.
   Correct the transfer or recreate and re-upload that input before sorting.

Some Zowe views display one record per line without showing trailing spaces.
Use the data set attributes and record viewer to verify LRECL; trailing spaces
may not be visible on screen.

## 7. Prepare and run the sort job

1. Open `jcl/SORTALL.jcl`.
2. Change its sample HLQ to your TSO user ID. Make sure it matches the HLQ used
   for allocation and upload.
3. Save the file.
4. Submit `jcl/SORTALL.jcl` using Zowe Explorer or your site's normal method.
5. Wait for the job to finish, then open its spool output.
6. Check that all four steps ran: `SORTAPPL`, `SORTKYC`, `SORTBURE`, and
   `SORTINCM`.
7. Open `SYSOUT` and `SORTMSG` for each step. Look for DFSORT completion
   messages and counts showing input, output, and removed duplicate records.
8. If a step failed, use its messages to correct the issue before continuing.
   Do not run the COBOL program against unsorted inputs.

Each step sorts columns 1–8 as character data in ascending order and uses
`SUM FIELDS=NONE` to remove duplicate keys.

## 8. Check the sorted files

1. Refresh the Data Sets view.
2. Open each `.SORTED` data set and confirm the APP-ID values are in ascending
   order.
3. Confirm `LOAN.APPL.SORTED` has 27 records after duplicate APP-ID removal.
4. Confirm each reference sorted file has one record per key present in its
   corresponding raw file. Their counts may vary because some planted cases
   intentionally have no KYC, bureau, or income record.
5. Confirm the sorted LRECL values remain 100 for applications and 80 for each
   reference file.
6. Do not edit sorted data sets manually. If sorting was wrong, correct the
   raw inputs or sort JCL and rerun the sort job.

## 9. Make the COBOL program and copybooks available

Your Zowe screenshots show that `YOURID.SOURCE` is an existing partitioned
library with organization `PO-E`, record format `FB`, and LRECL 80. Use this
same library for the COBOL program and all five copybooks. You do not need to
create another source or copybook library.

1. In the Data Sets tree, expand `YOURID.SOURCE` and confirm it is available.
2. Upload `cobol/LOANVAL.cbl` as the member `LOANVAL` in `YOURID.SOURCE`.
   If Zowe asks for the target in one field, use
   `YOURID.SOURCE(LOANVAL)`.
3. Upload each file in `copybooks/` to a member in that same library. Use the
   filename without `.cpy` as the member name:

   | Local file | Member in `YOURID.SOURCE` |
   |---|---|
   | `copybooks/LOANAPPL.cpy` | `LOANAPPL` |
   | `copybooks/KYCREC.cpy` | `KYCREC` |
   | `copybooks/BUREAU.cpy` | `BUREAU` |
   | `copybooks/INCOME.cpy` | `INCOME` |
   | `copybooks/DECIDED.cpy` | `DECIDED` |

4. For each upload, right-click the local file, choose the Zowe upload action
   for a data set member, select `YOURID.SOURCE`, enter the member name, and
   choose text transfer if prompted.
5. Refresh and expand `YOURID.SOURCE`. Open `LOANVAL` and confirm it begins with
   `IDENTIFICATION DIVISION`. Open each copybook member and confirm it has the
   matching record layout.
6. The compile job must search `YOURID.SOURCE` for `COPY` members. The matching
   DD in `COMPRUN.jcl` is `COBOL.SYSLIB`.
7. The compile and run JCL use the existing `YOURID.LOAD` library for the load
   module. Confirm it exists and is an appropriate load library before running.
   The JCL does not allocate a new load library.
8. Submit `COMPRUN.jcl` only after the source and five copybook members are in
   place and the JCL names match your HLQ.
## 10. Prepare and run the COBOL decision program

Use your site's approved run-job format and the load module produced by the
compile job. The program expects these DD names. Connect each DD name to the
listed data set in your run JCL:

| COBOL DD name | Data set |
|---|---|
| `APPLIN` | `YOURID.LOAN.APPL.SORTED` |
| `KYCIN` | `YOURID.LOAN.KYC.SORTED` |
| `BURIN` | `YOURID.LOAN.BUREAU.SORTED` |
| `INCIN` | `YOURID.LOAN.INCOME.SORTED` |
| `DECOUT` | `YOURID.LOAN.DECIDED` |

1. Ask your site for its run JCL example if you have not used the compile
   procedure before. Use the site's standard job card and load-library
   convention.
2. Set the program step to run the `LOANVAL` load module from the compile
   output library.
3. Add the five DD statements from the table. Use your TSO ID in each data set
   name. Use shared input disposition for the four sorted input files.
4. Use the already allocated `LOAN.DECIDED` PS FB data set as output with an
   exclusive disposition such as `DISP=OLD`, as required by your site's job
   standards. The program opens it for output and writes fixed 80-byte records.
5. Before submission, check every data set name carefully. A wrong name can
   make OPEN fail or direct records to an unintended data set.
6. Submit the run job. Wait for completion and open the spool output.
7. Check the job and program return codes. The program returns code 0 on
   success and code 12 if an OPEN fails. Read any displayed file status or
   READ/WRITE failure message before trying again.
8. Confirm the program displayed totals for records read, approved, rejected,
   and review. The three decision counts should add up to the records read.

## 11. Check the decision output against the expected results

1. Open `YOURID.LOAN.DECIDED` in Zowe Explorer.
2. Confirm its attributes are PS, FB, LRECL 80.
3. Confirm it contains 27 records, one for each unique application ID after
   sorting removed the three duplicate input records.
4. Check columns 1–8 for APP-ID, 9–28 for name, 29–30 for loan type,
   31–38 for amount, 39–46 for verified income, 47–49 for score, 50–59 for
   status, and 60–79 for reason.
5. Check that output APP-ID values remain in ascending order.
6. On your computer, open `data/expected_results.csv` in a text editor or
   spreadsheet. It contains 30 rows because it corresponds to the raw
   application file, including its three exact duplicate records.
7. Compare one output row for each distinct APP-ID with the CSV row for that
   APP-ID. Duplicate CSV rows for the same APP-ID should have the same expected
   status and reason; the sorted COBOL output contains only one such row.
8. Check the planted cases: clean approval, KYC not verified, missing KYC,
   low score, missing bureau, income mismatch, missing income, amount over the
   limit, and OTP not verified. Earlier rules take precedence when an
   application matches more than one case.
9. Compare the approved, rejected, and review totals from the program with the
   statuses in the 27 distinct-ID results.
10. If a row differs, record its APP-ID and actual/expected status and reason.
    Check the sorted references for that key and review the corresponding
    decision rule before changing any input or source.

## 12. Safe reruns

- The allocation job uses `DISP=(NEW,CATLG,DELETE)` and is for first-time
  creation. Do not rerun it while the data sets are cataloged.
- Re-uploading raw files replaces their contents. Confirm the target names
  before accepting an upload prompt.
- The sort job writes to the existing `.SORTED` data sets. Confirm the outputs
  are available to the job with the disposition required at your site.
- The COBOL program opens `DECIDED` for output, replacing its prior contents
  when the run starts. Save any output you need before rerunning.
- To regenerate the test data, run `python tools/gen_testdata.py` again. The
  generator uses a fixed random seed, so it creates the same test data each
  time.

## Troubleshooting checklist

- **Allocation fails:** Check the HLQ, whether the data sets already exist, and
  the site unit/volume settings. Read the allocation job messages.
- **Upload fails or records look short:** Check that you selected the existing
  target and chose text transfer. Confirm the remote LRECL.
- **Sort input or output error:** Confirm the four raw files were uploaded and
  the sorted data sets were allocated with the right LRECL.
- **COBOL OPEN fails:** Check the five DD names and data set names. Confirm
  the sorted inputs and output exist and are accessible to the job.
- **COBOL compile cannot find a copybook:** Confirm all five members are in
  the copybook library and that the compile procedure searches that library.
- **Results disagree:** Compare by unique APP-ID, verify sort output order, and
  check missing-reference and decision-rule precedence.
- **Job is still running or ended abnormally:** Open the job spool output and
  use the first error message to identify the failed step. Follow your site's
  support process if the message is unfamiliar.

## 13. Upload the COBOL program and copybooks to the existing libraries

The folders `cobol/` and `copybooks/` are local folders on your computer. On
z/OS, upload their files as separate members in the existing `YOURID.SOURCE`
library shown in your Zowe Explorer Data Sets tree. Do not create a new
`COPYLIB` or `LOADLIB` for this project when using the libraries shown in your
screenshots.

1. In the local VS Code Explorer, right-click `cobol/LOANVAL.cbl` and choose
   the Zowe upload action for a data set member.
2. Select `YOURID.SOURCE` and enter `LOANVAL` as the member name. If Zowe asks
   for a complete target name, use `YOURID.SOURCE(LOANVAL)`.
3. Upload as text. Open the remote `LOANVAL` member and confirm it contains the
   COBOL program, beginning with `IDENTIFICATION DIVISION`.
4. Repeat for every file under the local `copybooks/` folder. Select
   `YOURID.SOURCE` as the library and use the filename without `.cpy` as the
   member name.

| Local file | Complete target |
|---|---|
| `copybooks/LOANAPPL.cpy` | `YOURID.SOURCE(LOANAPPL)` |
| `copybooks/KYCREC.cpy` | `YOURID.SOURCE(KYCREC)` |
| `copybooks/BUREAU.cpy` | `YOURID.SOURCE(BUREAU)` |
| `copybooks/INCOME.cpy` | `YOURID.SOURCE(INCOME)` |
| `copybooks/DECIDED.cpy` | `YOURID.SOURCE(DECIDED)` |

5. Refresh `YOURID.SOURCE`, open each member, and check that its contents match
   the corresponding local file. The `KYCREC` member may already exist there;
   compare it with `copybooks/KYCREC.cpy` and upload again if needed.
6. Confirm the compile override in `COMPRUN.jcl` searches `YOURID.SOURCE` using
   `COBOL.SYSLIB`, and both link output and runtime STEPLIB use the existing
   `YOURID.LOAD` library.


## 14. Upload and run the VSAM status lookup

The status lookup uses IDCAMS to print one key from YOURID.LOAN.VSAM.
The REXX routine expects the VSAMIN, SYSIN, and SYSPRINT DD statements
provided by the batch JCL. Run it through STATBAT; do not test it by entering
%LOANSTAT LN000002 at the TSO READY prompt.

### Upload the REXX member

1. In the VS Code Explorer, open the local rexx/ folder.
2. Right-click LOANSTAT.rexx and choose the Zowe action to upload a file to a
   data set member.
3. Select your existing source library, for example Z86066.SOURCE.
4. Enter LOANSTAT as the member name. The remote target is
   Z86066.SOURCE(LOANSTAT).
5. Choose text transfer if Zowe asks for a transfer type.
6. In the Zowe Data Sets view, refresh Z86066.SOURCE, expand it, and open
   LOANSTAT. Check that the remote member contains the status lookup code.

### Prepare and upload the batch JCL

1. Open the local jcl/STATBATCH.jcl file in VS Code.
2. Change YOURID on the SET HLQ line to your TSO user ID. For example:
   Use Z86066 as the value, without a trailing period.
3. Replace ACCT on the JOB card if your site requires an accounting value.
4. Save the local file.
5. In Zowe Explorer, upload STATBATCH.jcl to your existing JCL PDS.
6. Enter STATBAT as the remote member name. PDS member names can be no more
   than 8 characters; STATBATCH is 9 characters. The local filename can stay
   STATBATCH.jcl.
7. Refresh the JCL PDS and confirm that the remote member is named STATBAT.
   Open it and verify the HLQ and job card before submitting.

### Submit the lookup job

1. Confirm Z86066.LOAN.VSAM exists and contains the decisions from a successful
   loan processing and VSAM load run.
2. In the Zowe Data Sets view, right-click the remote STATBAT member.
3. Choose Submit or the equivalent submit action provided by your Zowe
   Explorer version.
4. Open the Zowe Jobs view and refresh it until the STATBAT job appears.
5. Open the job, then inspect the STATAPRV, STATREJ, and STATMISS steps.
   Open each step's SYSTSPRT output to see the REXX display.
6. Expected sample lookups are:
   - LN000002: an approved decision.
   - LN000003: a rejected decision.
   - LN999999: APPLICATION NOT FOUND.
7. The first two IDs must exist in the VSAM file for their expected decisions
   to appear. If your VSAM file contains different data, replace them with IDs
   that have approved and rejected decisions.
8. If a step ends with RC 12, open that step's SYSTSPRT output and copy the
   REXX and IDCAMS messages. The allocation lines in the job log alone do not
   identify the IDCAMS error.

### Important READY-prompt note

%LOANSTAT LN000002 entered directly at READY is not the batch test. That
interactive session does not get the temporary SYSIN and SYSPRINT data sets
or the VSAMIN DD allocated by STATBATCH.jcl. Use the submitted STATBAT job
for this lookup and inspect its SYSTSPRT output if it fails.

## 15. Upload and start the ISPF loan menu

This section uploads the ISPF menu and applicant form. The panel library is
`Z86066.LOAN.PANELS`. The menu execs are in `Z86066.LOAN.REXX`. Use text
transfer so Zowe converts the local ASCII files to the system's EBCDIC
encoding. Do not create a second library if these libraries already exist.

### Create the missing libraries in Zowe Explorer

You said `Z86066.LOAN.REXX` and `Z86066.LOAN.PANELS` are not listed. Create
them as partitioned libraries before uploading members. Zowe Explorer creates
a data set from the profile context menu. Your site controls which storage
classes and space values are allowed. Do not enter a volume or unit value
unless your site tells you to.

Create `Z86066.LOAN.REXX` first:

1. In VS Code, click the Zowe Explorer icon in the left Activity Bar.
2. In the **Data Sets** view, expand the profile connected to your system.
   The profile is the entry with your z/OS connection name.
3. Right-click that profile name and choose **Create New Data Set**.
4. Enter `Z86066.LOAN.REXX` as the data set name and press Enter.
5. From the data set type list, choose **Partitioned Data Set** or the PDSE
   option if your site offers it and allows you to use it.
6. Choose **Edit Attributes**. Set the organization to partitioned, record
   format to `FB`, and record length to `80`. Use the block size default or
   `0` if the form requests a block size.
7. If asked for directory blocks, use the site's approved value. This field
   may not appear for a PDSE. If the form requires space or storage values and
   you do not know the permitted values, stop and ask your administrator.
8. Select **Allocate Data Set**. Wait for the operation to finish.
9. Refresh the Data Sets view. Search for or expand `Z86066.LOAN.REXX` and
   confirm it appears as a partitioned library.

Repeat the same process for `Z86066.LOAN.PANELS`. Set partitioned
organization, `FB`, and record length `80`. Use site-approved allocation
values. These are the two libraries required by the menu. Do not create a
separate copybook or load library for this menu task.

If Zowe reports an allocation error, copy the exact message and ask your
administrator which allocation values are required. Do not keep retrying
with guessed unit, volume, or storage-class values.

### Upload or replace the REXX execs

Upload each local file below as a separate member in `Z86066.LOAN.REXX`:

| Local file | Member name |
|---|---|
| `rexx/LOANMENU.rexx` | `LOANMENU` |
| `rexx/LOANAPP.rexx` | `LOANAPP` |
| `rexx/OFFMENU.rexx` | `OFFMENU` |

Use these steps for each file. If the member already exists, replace its
contents so the remote version matches the current local file.

1. In the local VS Code Explorer, open the `rexx/` folder.
2. Right-click the file, for example `LOANMENU.rexx`.
3. Choose the Zowe action to upload a file to a data set member.
4. Select `Z86066.LOAN.REXX` as the target library and enter the matching
   member name from the table. Do not include `.rexx` in the member name.
5. Choose **Text** transfer if Zowe asks for a transfer type. Do not choose
   binary transfer.
6. Confirm the upload or replace prompt if updating an existing member.
7. Repeat for `LOANAPP.rexx` and `OFFMENU.rexx`.

After uploading, refresh `Z86066.LOAN.REXX`. Open `LOANAPP` and check that
the first line is exactly `/* REXX */`, then confirm the rest matches the
local `rexx/LOANAPP.rexx`. Open `LOANMENU` and `OFFMENU` as well and confirm
their member names and contents are current.

### Upload the ISPF panels

Upload these panel files as members in `Z86066.LOAN.PANELS`:

| Local file | Member name | Purpose |
|---|---|---|
| `panels/MENU.pan` | `MENU` | Main menu and invalid-choice message |
| `panels/COMING.pan` | `COMING` | Message panel used by both menu options |
| `panels/APPFORM.pan` | `APPFORM` | Applicant details input form |
| `panels/DETAILOK.pan` | `DETAILOK` | Details confirmation panel |
| `panels/OTPENTRY.pan` | `OTPENTRY` | OTP entry and resend panel |
| `panels/OTPOK.pan` | `OTPOK` | OTP success message |

For each panel file:

1. In the local VS Code Explorer, open the `panels/` folder.
2. Right-click `MENU.pan` and choose the Zowe upload action for a data set
   member.
3. Select `Z86066.LOAN.PANELS` and enter `MENU` as the member name.
4. Choose **Text** transfer if prompted. If Zowe says the member exists,
   confirm replace or overwrite.
5. Repeat for `COMING.pan`, `APPFORM.pan`, `DETAILOK.pan`, `OTPENTRY.pan`,
   and `OTPOK.pan`. Use the exact matching uppercase member name from the
   table each time.
6. Refresh `Z86066.LOAN.PANELS`. Open the four remote members and check that
   their contents match the local panel files. Verify that `APPFORM` contains
   all six input fields and `OTPENTRY` contains the OTP field and resend hint.

Panel and REXX member names are uppercase and no longer than eight
characters. Upload the file contents as text, not as a binary file.

### Sign in to TSO and open ISPF

Zowe Explorer connects to z/OS through your Zowe profile for data sets and
jobs. Its **Issue TSO Command** action runs a TSO command and shows the result
in VS Code's Output panel; it is not a full-screen 3270 terminal for ISPF
panels. To interact with the menu panel, use the TN3270 terminal program
provided by your school or site. Ask your administrator which terminal
program, host, and connection settings to use if they were not provided.

1. Open your site's approved TN3270 terminal program. This may be a desktop
   application or a terminal page provided by your organization.
2. Choose the saved connection for your z/OS system. If no connection exists,
   get the host name, port, and security settings from your administrator;
   these values are site-specific.
3. At the TSO logon screen, enter user ID `Z86066` where it asks for the TSO
   user ID, then press Enter. Some terminals first ask for a command such as
   `LOGON Z86066`; follow the prompt shown by your site's terminal.
4. Enter your own password or passphrase in the password field and press
   Enter. Never put your password in a project file or share it in chat.
5. If a welcome or notice screen appears, read it and press Enter as directed.
   Continue until you see a `READY` prompt or the ISPF Primary Option Menu.
6. If you see `READY`, type `ISPF` and press Enter. If your sign-on already
   opened the ISPF Primary Option Menu, you are already in ISPF; do not type
   `ISPF` again.
7. On the ISPF Primary Option Menu, find the command field labeled
   `Option ===>` or `Command ===>`. It is usually near the top of the screen.
   Type the command below in that field and press Enter:

   ```text
   EX 'Z86066.LOAN.REXX(LOANMENU)'
   ```

### Check the menu and applicant form

1. When `LOAN APPLICATION PROCESSING` appears, move the cursor to the field
   after `Option ===>`.
2. Type `Q` and press Enter. The menu should redisplay with an invalid-choice
   message. This confirms that the menu checks input in REXX.
3. Type `1` and press Enter. The `LOAN APPLICATION` form should appear with
   fields for name, PAN, mobile, loan type, amount, and annual income.
4. Press F3 on the empty form. It should return to the menu without an error.
   Choose option `1` again. Enter an invalid name, such as `Riya2`, and press
   Enter. The form should show a NAME error and keep the values you entered.
5. Correct the name and continue checking invalid PAN, mobile, type, amount,
   and income values one at a time. Each submit should show the first
   applicable field error and preserve the entered values.
6. Enter valid sample values for all six fields and press Enter. The OTP
   verification panel should appear. With `TESTMODE = 1`, it also displays
   the test OTP. Enter it and verify the OTP success panel appears. This step
   writes one request record to `Z86066.OTP.OUTBOX`; the relay setup below
   explains how to read and deliver that request from the laptop.
7. Option `2` now opens the bank official login. Use the R7 upload and test
   steps near the end of this guide before trying an official sign-on.
   Type `X` and press Enter to exit the menu.
8. If you see `panel not found` or `exec not found`, return to Zowe Explorer
   and verify the library and member names in the upload tables. Refresh each
   library after uploading.

Zowe Explorer can issue individual TSO commands by right-clicking a profile
under **Data Sets**, **USS**, or **Jobs**, choosing **Issue TSO Command**, and
entering a command in the picker. The result appears in the Output panel. Use
the TN3270 session above for the full-screen ISPF menu. See the [Zowe data set
guide](https://docs.zowe.org/v3.4.x/user-guide/ze-working-with-data-sets/) and
[Zowe command guide](https://docs.zowe.org/stable/user-guide/ze-working-with-commands/)
for the corresponding Zowe Explorer actions.

## 16. Set up and run the laptop OTP relay

The relay runs on your Windows laptop. It is a Python program that calls the
Zowe CLI to read OTP outbox members and sends a message through Telegram. Do
not upload `tools/otp_relay.py` to z/OS. It does not run as a batch job.

### Check prerequisites

1. Open the project folder in VS Code and choose **Terminal > New Terminal**.
2. Confirm Python is available by running `python --version`. It must report
   Python 3. If the command is not recognized, install Python using your
   organization's approved process, then open a new terminal.
3. Confirm Zowe CLI is installed and signed in to the z/OSMF profile that can
   access your data sets. In the terminal, run `zowe --version`. If it is not
   recognized or the CLI has no usable z/OS connection, follow your site's
   Zowe CLI setup instructions before continuing. Zowe Explorer sign-in and
   Zowe CLI sign-in may be separate on your computer.
4. Confirm `Z86066.OTP.OUTBOX` exists and is a partitioned data set or PDSE
   suitable for 80-byte fixed records. The CLI account needs permission to
   list, view, and delete its members. If it is missing, create it in Zowe
   Explorer:

   a. In **Data Sets**, expand your connected profile and right-click the
      profile name. Choose **Create New Data Set**.
   b. Enter `Z86066.OTP.OUTBOX` and choose **Partitioned Data Set** or PDSE.
   c. Set record format to `FB` and record length to `80`. Leave block size
      at the system default if allowed.
   d. Use your site's approved storage class, space, and directory settings.
      If Zowe requires values you do not know, ask your administrator instead
      of guessing.
   e. Allocate it, refresh the Data Sets view, and check that its name and
      attributes are correct before running the relay.
5. Have a Telegram bot token and destination chat ID ready. Store them only
   in the local ignored `tools/.env` file, not in chat, JCL, or source files.

### Configure the local settings

1. In the local VS Code Explorer, expand `tools/`.
2. Copy `tools/.env.example` to a new file named `tools/.env`. Do not upload
   this file to z/OS.
3. Open `tools/.env` and set `HLQ=Z86066`.
4. Replace `TELEGRAM_BOT_TOKEN` with your bot token and
   `TELEGRAM_CHAT_ID` with the destination chat ID. Keep the values on one
   line each and do not add spaces around `=`.
5. Leave `POLL_SECONDS=3`, or change it to the number of seconds between
   outbox checks.
6. Save the file. The project `.gitignore` excludes `tools/.env`. Do not
   paste the file contents into messages or commit it.

### Safely check a request without sending or deleting it

1. Start the relay in a VS Code terminal with:

   ```text
   python tools/otp_relay.py --dry-run --keep-existing
   ```

2. Keep the terminal open. The command polls every few seconds. It does not
   send a Telegram message or delete an outbox member in dry-run mode.
3. In a separate TSO/ISPF session, open the application form and submit valid
   details so the mainframe writes a new OTP request. For the first test, use
   the test-mode setting already configured in `rexx/LOANAPP.rexx`.
4. Watch the relay terminal for a `would send` line. It should show the
   member, a masked mobile number, and asterisks instead of the OTP. If the
   line appears repeatedly, press Ctrl+C after confirming it; dry-run leaves
   the member in place, so each poll can preview it again.
5. If the relay reports an incomplete record, wait for another poll. It will
   retry that member without deleting it.

### Send and delete a request

1. Stop the dry-run with Ctrl+C.
2. Start the live relay with:

   ```text
   python tools/otp_relay.py --keep-existing
   ```

   `--keep-existing` is important when you want a request already in the
   outbox to be sent. Without it, startup deletes all existing members
   without sending them.
3. Submit a valid application while the relay is running. Check the
   destination Telegram chat for the message showing only the mobile's last
   four digits and the OTP.
4. Once Telegram confirms delivery, the relay deletes that outbox member. If
   Telegram delivery fails, the relay retries and leaves the member in place
   after it gives up. It stops retrying that member after three failed polls
   for the current relay process.
5. Press Ctrl+C in the terminal when finished. The terminal should report
   `relay stopped`.
6. Never share a screenshot or log that exposes an OTP. The relay masks OTPs
   in dry-run output and does not print the bot token or request URL.

### Startup and command reminders

- `python tools/otp_relay.py` purges all members present at startup, then
  polls for new requests. Use this only when old requests should be discarded.
- `python tools/otp_relay.py --keep-existing` processes existing and new
  requests normally.
- `python tools/otp_relay.py --dry-run --keep-existing` reads and previews
  requests but never sends or deletes them.
- The relay must be running on the laptop to poll. Closing the terminal or
  shutting down the laptop stops it. It does not run continuously on z/OS.

## 17. Upload the bank official login and status screens

Use the confirmed project libraries for these R7 files:

| Local file | Zowe Explorer target |
|---|---|
| `rexx/OFFMENU.rexx` | `Z86066.LOAN.REXX(OFFMENU)` |
| `rexx/OFFADD.rexx` | `Z86066.LOAN.REXX(OFFADD)` |
| `rexx/PWCHECK.rexx` | `Z86066.LOAN.REXX(PWCHECK)` |
| `rexx/STATLOOK.rexx` | `Z86066.LOAN.REXX(STATLOOK)` |
| `panels/OFFPW.pan` | `Z86066.LOAN.PANELS(OFFPW)` |
| `panels/OFFLOGIN.pan` | `Z86066.LOAN.PANELS(OFFLOGIN)` |
| `panels/OFFSRCH.pan` | `Z86066.LOAN.PANELS(OFFSRCH)` |
| `panels/STATUS.pan` | `Z86066.LOAN.PANELS(STATUS)` |
| `jcl/ALLOCAUD.jcl` | `Z86066.LOAN.JCL(ALLOCAUD)` |

Do not upload `docs/SECURITY_NOTES.md` or `docs/TEST_SCENARIOS.md`; they
are local project documentation. Do not change LOANAPP or submit a batch
job as part of uploading these R7 files.

### Create Z86066.LOAN.OFFICIAL in Zowe Explorer

`Z86066.LOAN.OFFICIAL` is a sequential data set, not a PDS. It stores
80-byte fixed records. Each record has an 8-byte official ID, a 10-digit
salted password check, a 6-digit salt, and 56 blank bytes. It never stores
the password itself.

1. In VS Code, click **Zowe Explorer** on the left Activity Bar.
2. Expand **Data Sets**, then expand the connected `zosmf` profile. Find the
   `Z86066` user ID node.
3. Right-click the `Z86066` node and select **Create New Data Set**. In the
   create dialog, choose a **Sequential Data Set** (PS), not a PDS or PDSE.
4. Enter this exact data set name: `Z86066.LOAN.OFFICIAL`.
5. Set **Record format** to `FB` and **Record length** or **LRECL** to `80`.
   Leave block size at the system default or use `0` if the dialog asks for a
   value that requests system-determined blocking.
6. For space or storage class, use the values your site permits. Do not guess
   a volume, unit, or storage class. Finish the allocation.
7. Refresh the `Z86066` data set tree. Select `Z86066.LOAN.OFFICIAL` and view
   its properties. Verify organization `PS`, record format `FB`, and LRECL
   `80`. Leave it empty; `OFFADD` appends the first account record.

If the create action is not on the `Z86066` node, right-click the connected
profile and look for **Create Data Set** or **Create New Data Set**, then
enter the same full name and attributes. If Zowe requests space values you
do not know, ask your system administrator for the site's permitted values.

### Allocate the audit data set once

1. In the local VS Code Explorer, open `jcl/ALLOCAUD.jcl` and confirm the job
   name is `Z86066A` and the SET line is `// SET HLQ=Z86066`.
2. Right-click `ALLOCAUD.jcl` and choose the Zowe action to upload it as a
   member of `Z86066.LOAN.JCL`. Name the member `ALLOCAUD`; use text transfer.
3. Refresh `Z86066.LOAN.JCL`, open member `ALLOCAUD`, and confirm the JCL text is
   present. Submit that member using the Zowe submit action.
4. Open the job output and check that the ALLOC step ended with RC 0. Refresh
   the data set tree and verify `Z86066.LOAN.AUDIT` exists as PS, FB, LRECL 80.
5. This JCL uses `DISP=NEW`. Submit it only once. If AUDIT already exists,
   do not resubmit it; keep the existing audit records.

### Upload the REXX and panel members

For each REXX file in the table:

1. In the local VS Code Explorer, right-click the file under `rexx/`.
2. Choose **Upload File to Data Set Member** (wording can vary by Zowe
   Explorer version).
3. Select `Z86066.LOAN.REXX`, then enter the member shown in the table, such
   as `STATLOOK` for `STATLOOK.rexx`.
4. Choose **Text** transfer if asked. If prompted that the member exists,
   confirm overwrite. Repeat for all four REXX files.

For each panel file in the table, repeat those steps using library
`Z86066.LOAN.PANELS` and its uppercase member name. Refresh both libraries,
open each new or replaced member, and check that its contents match the local
file. Do not upload the panel files as sequential data sets.

### Add the first demo official and try a status lookup

The account creation exec is `OFFADD`; it asks for an ID, a password, and a
confirmation, then appends only the salted check record. Run it from a
full-screen ISPF session. The exec attaches `Z86066.LOAN.PANELS` for its own
`OFFPW` display. At an ISPF command prompt, enter:

```text
EX 'Z86066.LOAN.REXX(OFFADD)'
```

The password and confirmation fields are hidden, so they remain visually
blank while you type. Enter the ID, press Tab to the password field, type the
password, press Tab again, then type the confirmation and press Enter.

If ISPF still reports `PANEL OFFPW NOT FOUND`, refresh the panel library in
Zowe Explorer and verify that `OFFPW` is a member of
`Z86066.LOAN.PANELS`. Also confirm that the updated `OFFADD` member was
uploaded. Do not type a password into a data set, JCL, or chat.

After an official account exists:

1. Start the menu using `EX 'Z86066.LOAN.REXX(LOANMENU)'` from ISPF.
2. Choose option `2` and sign in. Wrong IDs and passwords use the same
   message. Three failed attempts should lock access and return to the menu.
3. Enter an application ID such as `LN000002`. A key in VSAM shows its
   status fields. An ID only in APPL shows pending; an ID in neither shows
   not found.
4. Press Enter on STATUS to search again. Press F3 on the search screen to
   log out. Check `Z86066.LOAN.AUDIT` for the lookup result and failed-login
   entries; there must be no password or OTP in the records.

The check algorithm is a demo only. Use dummy credentials, never a real
password. See `docs/SECURITY_NOTES.md` and `docs/TEST_SCENARIOS.md`.

## 18. Upload and run the full loan status report

This report is available only inside the bank official menu after a
successful login. It reads the existing `Z86066.LOAN.DECIDED` file and
creates two output data sets. The report contains names, loan amounts,
verified incomes, and scores, so keep it restricted to officials.

### Upload the report program and compile JCL

1. Confirm `Z86066.SOURCE` is available in Zowe Explorer. This is the
   existing source and copybook library. Do not create a new copybook or
   load library for this report.
2. In the local VS Code Explorer, right-click `cobol/LOANRPT.cbl` and
   choose the Zowe action to upload a file to a data set member.
3. Select `Z86066.SOURCE` and enter member `LOANRPT`. Use text transfer.
   The remote source member is `Z86066.SOURCE(LOANRPT)`.
4. Right-click `jcl/COMPRPT.jcl` and upload it as member `COMPRPT` in
   `Z86066.LOAN.JCL`. The remote member is
   `Z86066.LOAN.JCL(COMPRPT)`.
5. Refresh both libraries. Open each member and make sure its contents
   match the local file. The compile JCL uses the confirmed `IGYWCL`
   procedure, searches `Z86066.SOURCE` for COPY members, and links the
   program to `Z86066.LOAD(LOANRPT)`.

### Compile and link LOANRPT

1. Submit `Z86066.LOAN.JCL(COMPRPT)` from Zowe Explorer using the same
   submission action you used for COMPRUN.
2. Open the submitted job in the Jobs view and check its spool output.
   Confirm the `COBOL` compile step and `LKED` link step completed with
   return code 0.
3. Refresh `Z86066.LOAD` and confirm the `LOANRPT` load module exists.
   If compilation fails, correct the messages before continuing.

### Upload the report job and official panels

1. Upload `jcl/LOANRPT.jcl` as member `LOANRPT` in
   `Z86066.LOAN.JCL`.
2. Upload `rexx/OFFMENU.rexx` as member `OFFMENU` in
   `Z86066.LOAN.REXX`.
3. Upload these three local panels to `Z86066.LOAN.PANELS`, using the
   member name shown:

   | Local panel | Remote member |
   |---|---|
   | `panels/OFFOPT.pan` | `OFFOPT` |
   | `panels/RPTMSG.pan` | `RPTMSG` |
   | `panels/DOWNLOAD.pan` | `DOWNLOAD` |

4. For each upload, choose text transfer, confirm overwrite if asked, then
   refresh the PDS and open the remote member to verify the text.
5. Check that the report JCL is in `Z86066.LOAN.JCL(LOANRPT)`. OFFMENU
   submits that exact member. The report compile JCL and report run JCL
   both go to `Z86066.LOAN.JCL`, as does the existing LOANRUN member.

### Optional bulk upload from the VS Code terminal

`tools/upload_all.ps1` uploads every top-level file in `cobol/`, `jcl/`,
`rexx/`, and `panels/`, then lists members in each destination library.
It sends JCL files to `Z86066.LOAN.JCL`, COBOL files to `Z86066.SOURCE`,
REXX files to `Z86066.LOAN.REXX`, and panels to `Z86066.LOAN.PANELS`.
It maps the local `STATBATCH.jcl` filename to the valid eight-character
member `STATBAT`. This script overwrites matching remote members, so use
it when you intend to refresh all of those local members together.

To run it, open **Terminal > New Terminal** in VS Code and make sure the
terminal is at the project root. Confirm Zowe CLI is installed and signed
in, then run:

```powershell
.\tools\upload_all.ps1
```

Read the terminal output. It should report each upload and then list the
members in all four libraries. The script uses Zowe CLI from your laptop;
it does not run on z/OS. Do not run it if you only intend to upload the
report files listed above.

### Generate, inspect, and download the report

1. Confirm `Z86066.LOAN.DECIDED` contains the current batch decisions and
   `Z86066.LOAD(LOANRPT)` exists.
2. Start `EX 'Z86066.LOAN.REXX(LOANMENU)'` in your full-screen TSO/ISPF
   session. Choose the bank official option and sign in.
3. From **BANK OFFICIAL MENU**, choose `2` to submit the report job.
   The message shows its job ID. If it says `NOT SUBMITTED`, check the
   TSO submission message and confirm `Z86066.LOAN.JCL(LOANRPT)` exists.
4. In Zowe Explorer, open the job using the shown job ID. The job name is
   `Z86066R`. Check the `DEL` and `RPT` step return codes and the final
   SYSOUT. The output data sets should be `Z86066.LOAN.REPORT` and
   `Z86066.LOAN.RPTCSV`, both PS, FB, LRECL 132.
5. Return to the official menu and choose `3` to browse the latest report.
   Check the title, run date and time, page number, headings, detail rows,
   status counts and loan totals, and the end marker. If DECIDED is empty,
   the report should show `NO APPLICATIONS FOUND` and zero totals.
6. Choose `4` to view the download instructions. To download from the VS
   Code terminal instead, run the displayed commands:

   ```powershell
   zowe files download ds "Z86066.LOAN.REPORT" -f report.txt
   zowe files download ds "Z86066.LOAN.RPTCSV" -f report.csv
   ```

7. Open the downloaded CSV locally. Confirm the heading row and sample
   application rows match the same records in `Z86066.LOAN.DECIDED`.
   The report and CSV do not include PAN, mobile number, password, or OTP.
