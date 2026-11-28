       IDENTIFICATION DIVISION.
       PROGRAM-ID. LOANRPT.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT DEC-FILE ASSIGN TO DECIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-DEC.
           SELECT RPT-FILE ASSIGN TO "REPORT"
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-RPT.
           SELECT CSV-FILE ASSIGN TO RPTCSV
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-CSV.
       DATA DIVISION.
       FILE SECTION.
       FD DEC-FILE RECORD CONTAINS 80 CHARACTERS
           RECORDING MODE IS F.
       COPY DECIDED.
       FD RPT-FILE RECORD CONTAINS 132 CHARACTERS
           RECORDING MODE IS F.
       01 RPT-REC PIC X(132).
       FD CSV-FILE RECORD CONTAINS 132 CHARACTERS
           RECORDING MODE IS F.
       01 CSV-REC PIC X(132).
       WORKING-STORAGE SECTION.
       01 FILE-STATUS-VALUES.
          05 FS-DEC PIC XX.
          05 FS-RPT PIC XX.
          05 FS-CSV PIC XX.
       01 FLAGS.
          05 EOF-FLAG PIC X VALUE 'N'.
          05 IO-ERROR PIC X VALUE 'N'.
       01 COUNTERS.
          05 TOTAL-COUNT PIC 9(7) VALUE ZERO.
          05 PAGE-COUNT PIC 99 VALUE ZERO.
          05 PAGE-NUMBER PIC 9(5) VALUE ZERO.
          05 APPROVED-COUNT PIC 9(7) VALUE ZERO.
          05 REJECTED-COUNT PIC 9(7) VALUE ZERO.
          05 REVIEW-COUNT PIC 9(7) VALUE ZERO.
          05 OTHER-COUNT PIC 9(7) VALUE ZERO.
       01 TOTALS.
          05 APPROVED-AMT PIC 9(15) VALUE ZERO.
          05 REJECTED-AMT PIC 9(15) VALUE ZERO.
          05 REVIEW-AMT PIC 9(15) VALUE ZERO.
          05 OTHER-AMT PIC 9(15) VALUE ZERO.
       01 RUN-VALUES.
          05 CURRENT-STAMP PIC X(21).
          05 RUN-DATE PIC X(8).
          05 RUN-TIME PIC X(6).
       01 EDIT-VALUES.
          05 AMT-EDIT PIC ZZZ,ZZZ,ZZ9.
          05 INC-EDIT PIC ZZZ,ZZZ,ZZ9.
          05 TOT-EDIT PIC ZZZ,ZZZ,ZZZ,ZZZ,ZZ9.
          05 COUNT-EDIT PIC Z,ZZZ,ZZ9.
          05 SUMMARY-NAME PIC X(8).
          05 SUMMARY-COUNT PIC 9(7).
       01 DETAIL-VALUES.
          05 D-APP PIC X(8).
          05 D-NAME PIC X(20).
          05 D-TYPE PIC X(2).
          05 D-AMT PIC X(13).
          05 D-INCOME PIC X(13).
          05 D-SCORE PIC X(3).
          05 D-STATUS PIC X(10).
          05 D-REASON PIC X(20).
       01 CSV-VALUES.
          05 C-APP PIC X(8).
          05 C-NAME PIC X(20).
          05 C-TYPE PIC X(2).
          05 C-AMT PIC X(8).
          05 C-INCOME PIC X(8).
          05 C-SCORE PIC X(3).
          05 C-STATUS PIC X(10).
          05 C-REASON PIC X(20).
       01 DETAIL-LINE PIC X(132).
       PROCEDURE DIVISION.
      * Open all files and stop if an open fails.
       MAIN-PARA.
           OPEN INPUT DEC-FILE
           IF FS-DEC NOT = '00'
               DISPLAY 'OPEN DECIN FAILED ' FS-DEC
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           OPEN OUTPUT RPT-FILE
           IF FS-RPT NOT = '00'
               DISPLAY 'OPEN REPORT FAILED ' FS-RPT
               MOVE 12 TO RETURN-CODE
               CLOSE DEC-FILE
               GOBACK
           END-IF
           OPEN OUTPUT CSV-FILE
           IF FS-CSV NOT = '00'
               DISPLAY 'OPEN RPTCSV FAILED ' FS-CSV
               MOVE 12 TO RETURN-CODE
               CLOSE DEC-FILE RPT-FILE
               GOBACK
           END-IF
           MOVE FUNCTION CURRENT-DATE TO CURRENT-STAMP
           MOVE CURRENT-STAMP(1:8) TO RUN-DATE
           MOVE CURRENT-STAMP(9:6) TO RUN-TIME
           PERFORM WRITE-CSV-HEADER
           PERFORM READ-DECISION
           IF EOF-FLAG = 'Y' AND IO-ERROR NOT = 'Y'
               PERFORM REPORT-HEADER
               MOVE SPACES TO RPT-REC
               MOVE 'NO APPLICATIONS FOUND' TO RPT-REC
               PERFORM WRITE-REPORT
           ELSE
               IF IO-ERROR NOT = 'Y'
                   PERFORM REPORT-HEADER
                   PERFORM UNTIL EOF-FLAG = 'Y' OR IO-ERROR = 'Y'
                       PERFORM PROCESS-RECORD
                       IF EOF-FLAG NOT = 'Y' AND IO-ERROR NOT = 'Y'
                           PERFORM READ-DECISION
                       END-IF
                   END-PERFORM
               END-IF
           END-IF
           IF IO-ERROR NOT = 'Y'
               PERFORM WRITE-SUMMARY
               MOVE SPACES TO RPT-REC
               MOVE '*** END OF REPORT ***' TO RPT-REC
               PERFORM WRITE-REPORT
           END-IF
           DISPLAY 'APPLICATIONS: ' TOTAL-COUNT
           DISPLAY 'APPROVED: ' APPROVED-COUNT
           DISPLAY 'REJECTED: ' REJECTED-COUNT
           DISPLAY 'REVIEW: ' REVIEW-COUNT
           DISPLAY 'OTHER: ' OTHER-COUNT
           CLOSE DEC-FILE RPT-FILE CSV-FILE
           IF FS-DEC NOT = '00' OR FS-RPT NOT = '00'
               OR FS-CSV NOT = '00'
               DISPLAY 'CLOSE FAILED'
               MOVE 'Y' TO IO-ERROR
           END-IF
           IF IO-ERROR = 'Y'
               MOVE 12 TO RETURN-CODE
           ELSE
               MOVE 0 TO RETURN-CODE
           END-IF
           GOBACK.
      * Read one decision record and check the read status.
       READ-DECISION.
           READ DEC-FILE
           EVALUATE FS-DEC
               WHEN '00'
                   CONTINUE
               WHEN '10'
                   MOVE 'Y' TO EOF-FLAG
               WHEN OTHER
                   DISPLAY 'READ DECIN FAILED ' FS-DEC
                   MOVE 'Y' TO IO-ERROR
           END-EVALUATE.
      * Write the CSV column names once.
       WRITE-CSV-HEADER.
           MOVE SPACES TO CSV-REC
           STRING 'APPID,NAME,TYPE,AMOUNT,VERIFIED_INCOME,SCORE,'
             DELIMITED BY SIZE 'STATUS,REASON' DELIMITED BY SIZE
             INTO CSV-REC
           END-STRING
           WRITE CSV-REC
           IF FS-CSV NOT = '00'
               DISPLAY 'WRITE CSV HEADER FAILED ' FS-CSV
               MOVE 'Y' TO IO-ERROR
           END-IF.
      * Start a page with the title, time, headings, and page number.
       REPORT-HEADER.
           ADD 1 TO PAGE-NUMBER
           MOVE ZERO TO PAGE-COUNT
           MOVE SPACES TO RPT-REC
           STRING 'LOAN APPLICATION STATUS REPORT'
               DELIMITED BY SIZE INTO RPT-REC
           END-STRING
           PERFORM WRITE-REPORT
           MOVE SPACES TO RPT-REC
           STRING 'RUN DATE ' DELIMITED BY SIZE
               RUN-DATE DELIMITED BY SIZE ' TIME ' DELIMITED BY SIZE
               RUN-TIME DELIMITED BY SIZE '  PAGE ' DELIMITED BY SIZE
               PAGE-NUMBER DELIMITED BY SIZE INTO RPT-REC
           END-STRING
           PERFORM WRITE-REPORT
           MOVE SPACES TO RPT-REC
           STRING 'APP-ID   NAME                 TYPE AMOUNT'
             DELIMITED BY SIZE ' VERIFIED-INCOME SCORE STATUS REASON'
             DELIMITED BY SIZE INTO RPT-REC
           END-STRING
           PERFORM WRITE-REPORT.
      * Format one decision into report and CSV rows.
       PROCESS-RECORD.
           ADD 1 TO TOTAL-COUNT
           IF PAGE-COUNT = 50
               PERFORM REPORT-HEADER
           END-IF
           ADD 1 TO PAGE-COUNT
           MOVE APP-ID OF DECIDED-REC TO D-APP C-APP
           MOVE NAME OF DECIDED-REC TO D-NAME C-NAME
           MOVE LOAN-TYPE OF DECIDED-REC TO D-TYPE C-TYPE
           MOVE LOAN-AMT OF DECIDED-REC TO AMT-EDIT
           MOVE FUNCTION TRIM(AMT-EDIT) TO D-AMT
           MOVE LOAN-AMT OF DECIDED-REC TO C-AMT
           MOVE VERIFIED-INCOME OF DECIDED-REC TO INC-EDIT
           MOVE FUNCTION TRIM(INC-EDIT) TO D-INCOME
           MOVE VERIFIED-INCOME OF DECIDED-REC TO C-INCOME
           MOVE SCORE OF DECIDED-REC TO D-SCORE C-SCORE
           MOVE DECISION-STATUS OF DECIDED-REC TO D-STATUS C-STATUS
           MOVE REASON OF DECIDED-REC TO D-REASON C-REASON
           PERFORM FORMAT-DETAIL
           MOVE SPACES TO RPT-REC
           MOVE DETAIL-LINE TO RPT-REC
           PERFORM WRITE-REPORT
           PERFORM FORMAT-CSV
           IF FS-CSV = '00'
               WRITE CSV-REC
               IF FS-CSV NOT = '00'
                   DISPLAY 'WRITE RPTCSV FAILED ' FS-CSV
                   MOVE 'Y' TO IO-ERROR
               END-IF
           END-IF
           PERFORM ADD-TOTALS
           CONTINUE.
      * Build a readable detail row with comma-edited amounts.
       FORMAT-DETAIL.
           MOVE SPACES TO DETAIL-LINE
           STRING D-APP DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-NAME DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-TYPE DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-AMT DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-INCOME DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-SCORE DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-STATUS DELIMITED BY SIZE ' ' DELIMITED BY SIZE
             D-REASON DELIMITED BY SIZE INTO DETAIL-LINE
           END-STRING.
      * Build one comma-separated row with trailing spaces removed.
       FORMAT-CSV.
           MOVE SPACES TO CSV-REC
           STRING FUNCTION TRIM(C-APP TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-NAME TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-TYPE TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-AMT TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-INCOME TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-SCORE TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-STATUS TRAILING) DELIMITED BY SIZE
             ',' DELIMITED BY SIZE
             FUNCTION TRIM(C-REASON TRAILING) DELIMITED BY SIZE
             INTO CSV-REC
           END-STRING
           CONTINUE.
      * Add each record to the matching status count and amount.
       ADD-TOTALS.
           EVALUATE DECISION-STATUS OF DECIDED-REC
               WHEN 'APPROVED'
                   ADD 1 TO APPROVED-COUNT
                   ADD LOAN-AMT OF DECIDED-REC TO APPROVED-AMT
               WHEN 'REJECTED'
                   ADD 1 TO REJECTED-COUNT
                   ADD LOAN-AMT OF DECIDED-REC TO REJECTED-AMT
               WHEN 'REVIEW'
                   ADD 1 TO REVIEW-COUNT
                   ADD LOAN-AMT OF DECIDED-REC TO REVIEW-AMT
               WHEN OTHER
                   ADD 1 TO OTHER-COUNT
                   ADD LOAN-AMT OF DECIDED-REC TO OTHER-AMT
           END-EVALUATE.
      * Write the total counts and loan amounts after all details.
       WRITE-SUMMARY.
           MOVE SPACES TO RPT-REC
           MOVE TOTAL-COUNT TO COUNT-EDIT
           STRING 'SUMMARY TOTAL APPLICATIONS: ' DELIMITED BY SIZE
             FUNCTION TRIM(COUNT-EDIT) DELIMITED BY SIZE
             INTO RPT-REC
           END-STRING
           PERFORM WRITE-REPORT
           MOVE 'APPROVED' TO SUMMARY-NAME
           MOVE APPROVED-COUNT TO SUMMARY-COUNT
           MOVE APPROVED-AMT TO TOT-EDIT
           PERFORM WRITE-STATUS-SUMMARY
           MOVE 'REJECTED' TO SUMMARY-NAME
           MOVE REJECTED-COUNT TO SUMMARY-COUNT
           MOVE REJECTED-AMT TO TOT-EDIT
           PERFORM WRITE-STATUS-SUMMARY
           MOVE 'REVIEW' TO SUMMARY-NAME
           MOVE REVIEW-COUNT TO SUMMARY-COUNT
           MOVE REVIEW-AMT TO TOT-EDIT
           PERFORM WRITE-STATUS-SUMMARY
           MOVE 'OTHER' TO SUMMARY-NAME
           MOVE OTHER-COUNT TO SUMMARY-COUNT
           MOVE OTHER-AMT TO TOT-EDIT
           PERFORM WRITE-STATUS-SUMMARY.
      * Write a status count and its total loan amount.
       WRITE-STATUS-SUMMARY.
           MOVE SPACES TO RPT-REC
           MOVE SUMMARY-COUNT TO COUNT-EDIT
           STRING FUNCTION TRIM(SUMMARY-NAME) DELIMITED BY SIZE
             ' COUNT ' DELIMITED BY SIZE
             FUNCTION TRIM(COUNT-EDIT) DELIMITED BY SIZE
             ' TOTAL LOAN AMOUNT ' DELIMITED BY SIZE
             FUNCTION TRIM(TOT-EDIT) DELIMITED BY SIZE
             INTO RPT-REC
           END-STRING
           PERFORM WRITE-REPORT.
      * Write one report row and check its file status.
       WRITE-REPORT.
           WRITE RPT-REC
           IF FS-RPT NOT = '00'
               DISPLAY 'WRITE REPORT FAILED ' FS-RPT
               MOVE 'Y' TO IO-ERROR
           END-IF.
