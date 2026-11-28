       IDENTIFICATION DIVISION.
       PROGRAM-ID. LOANVAL.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT APPL-FILE ASSIGN TO APPLIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-APPL.
           SELECT KYC-FILE ASSIGN TO KYCIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-KYC.
           SELECT BUREAU-FILE ASSIGN TO BURIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-BUREAU.
           SELECT INCOME-FILE ASSIGN TO INCIN
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-INCOME.
           SELECT DECIDED-FILE ASSIGN TO DECOUT
               ORGANIZATION IS SEQUENTIAL
               FILE STATUS IS FS-DECIDED.
       DATA DIVISION.
       FILE SECTION.
       FD  APPL-FILE
           RECORD CONTAINS 100 CHARACTERS
           RECORDING MODE IS F.
       COPY LOANAPPL.
       FD  KYC-FILE
           RECORD CONTAINS 80 CHARACTERS
           RECORDING MODE IS F.
       COPY KYCREC.
       FD  BUREAU-FILE
           RECORD CONTAINS 80 CHARACTERS
           RECORDING MODE IS F.
       COPY BUREAU.
       FD  INCOME-FILE
           RECORD CONTAINS 80 CHARACTERS
           RECORDING MODE IS F.
       COPY INCOME.
       FD  DECIDED-FILE
           RECORD CONTAINS 80 CHARACTERS
           RECORDING MODE IS F.
       COPY DECIDED.
       WORKING-STORAGE SECTION.
       01  FILE-STATUSES.
           05 FS-APPL          PIC XX.
           05 FS-KYC           PIC XX.
           05 FS-BUREAU        PIC XX.
           05 FS-INCOME        PIC XX.
           05 FS-DECIDED       PIC XX.
       01  WORK-FLAGS.
           05 APP-EOF          PIC X VALUE 'N'.
           05 KYC-EOF          PIC X VALUE 'N'.
           05 BUREAU-EOF       PIC X VALUE 'N'.
           05 INCOME-EOF       PIC X VALUE 'N'.
           05 IO-ERROR          PIC X VALUE 'N'.
       01  COUNTERS.
           05 RECORDS-READ     PIC 9(7) VALUE ZERO.
           05 APPROVED-COUNT   PIC 9(7) VALUE ZERO.
           05 REJECTED-COUNT   PIC 9(7) VALUE ZERO.
           05 REVIEW-COUNT     PIC 9(7) VALUE ZERO.
       01  CALCULATIONS.
           05 INCOME-VALUE     PIC 9(8) VALUE ZERO.
           05 SCORE-VALUE      PIC 9(3) VALUE ZERO.
           05 INCOME-DIFF      PIC 9(8) VALUE ZERO.
           05 DIFF-TIMES-100   PIC 9(11) VALUE ZERO.
           05 INCOME-TIMES-20  PIC 9(11) VALUE ZERO.
           05 INCOME-TIMES-5   PIC 9(11) VALUE ZERO.
       PROCEDURE DIVISION.
      * Open all files and stop if any open fails.
       MAIN-PROCEDURE.
           OPEN INPUT APPL-FILE
           IF FS-APPL NOT = '00'
               DISPLAY 'OPEN FAILED: APPL, STATUS ' FS-APPL
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           OPEN INPUT KYC-FILE
           IF FS-KYC NOT = '00'
               DISPLAY 'OPEN FAILED: KYC, STATUS ' FS-KYC
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           OPEN INPUT BUREAU-FILE
           IF FS-BUREAU NOT = '00'
               DISPLAY 'OPEN FAILED: BUREAU, STATUS ' FS-BUREAU
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           OPEN INPUT INCOME-FILE
           IF FS-INCOME NOT = '00'
               DISPLAY 'OPEN FAILED: INCOME, STATUS ' FS-INCOME
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           OPEN OUTPUT DECIDED-FILE
           IF FS-DECIDED NOT = '00'
               DISPLAY 'OPEN FAILED: DECIDED, STATUS ' FS-DECIDED
               MOVE 12 TO RETURN-CODE
               GOBACK
           END-IF
           PERFORM READ-KYC
           PERFORM READ-BUREAU
           PERFORM READ-INCOME
           PERFORM READ-APPLICATIONS
           IF IO-ERROR = 'Y'
               MOVE 12 TO RETURN-CODE
           ELSE
               DISPLAY 'RECORDS READ: ' RECORDS-READ
               DISPLAY 'APPROVED: ' APPROVED-COUNT
               DISPLAY 'REJECTED: ' REJECTED-COUNT
               DISPLAY 'REVIEW: ' REVIEW-COUNT
               MOVE 0 TO RETURN-CODE
           END-IF
           CLOSE APPL-FILE KYC-FILE BUREAU-FILE
                 INCOME-FILE DECIDED-FILE
           GOBACK.
      * Read every application and make one decision record.
       READ-APPLICATIONS.
           PERFORM READ-APPL
           PERFORM UNTIL APP-EOF = 'Y' OR IO-ERROR = 'Y'
               ADD 1 TO RECORDS-READ
               PERFORM ADVANCE-REFERENCES
               IF IO-ERROR NOT = 'Y'
                   PERFORM MAKE-DECISION
                   WRITE DECIDED-REC
                   IF FS-DECIDED NOT = '00'
                       DISPLAY 'WRITE FAILED, STATUS ' FS-DECIDED
                       MOVE 'Y' TO IO-ERROR
                   ELSE
                       EVALUATE DECISION-STATUS OF DECIDED-REC
                           WHEN 'APPROVED'
                               ADD 1 TO APPROVED-COUNT
                           WHEN 'REJECTED'
                               ADD 1 TO REJECTED-COUNT
                           WHEN 'REVIEW'
                               ADD 1 TO REVIEW-COUNT
                       END-EVALUATE
                   END-IF
               END-IF
               IF IO-ERROR NOT = 'Y'
                   PERFORM READ-APPL
               END-IF
           END-PERFORM.
      * Read one application and check its file status.
       READ-APPL.
           READ APPL-FILE
           EVALUATE FS-APPL
               WHEN '00'
                   CONTINUE
               WHEN '10'
                   MOVE 'Y' TO APP-EOF
               WHEN OTHER
                   DISPLAY 'READ FAILED: APPL, STATUS ' FS-APPL
                   MOVE 'Y' TO IO-ERROR
           END-EVALUATE.
      * Read one KYC reference and check its file status.
       READ-KYC.
           READ KYC-FILE
           EVALUATE FS-KYC
               WHEN '00'
                   CONTINUE
               WHEN '10'
                   MOVE 'Y' TO KYC-EOF
               WHEN OTHER
                   DISPLAY 'READ FAILED: KYC, STATUS ' FS-KYC
                   MOVE 'Y' TO IO-ERROR
           END-EVALUATE.
      * Read one bureau reference and check its file status.
       READ-BUREAU.
           READ BUREAU-FILE
           EVALUATE FS-BUREAU
               WHEN '00'
                   CONTINUE
               WHEN '10'
                   MOVE 'Y' TO BUREAU-EOF
               WHEN OTHER
                   DISPLAY 'READ FAILED: BUREAU, STATUS ' FS-BUREAU
                   MOVE 'Y' TO IO-ERROR
           END-EVALUATE.
      * Read one income reference and check its file status.
       READ-INCOME.
           READ INCOME-FILE
           EVALUATE FS-INCOME
               WHEN '00'
                   CONTINUE
               WHEN '10'
                   MOVE 'Y' TO INCOME-EOF
               WHEN OTHER
                   DISPLAY 'READ FAILED: INCOME, STATUS ' FS-INCOME
                   MOVE 'Y' TO IO-ERROR
           END-EVALUATE.
      * Advance each reference to this application's key or later.
       ADVANCE-REFERENCES.
           PERFORM UNTIL KYC-EOF = 'Y'
               OR APP-ID OF KYC-REC >= APP-ID OF LOANAPPL-REC
               OR IO-ERROR = 'Y'
               PERFORM READ-KYC
           END-PERFORM
           PERFORM UNTIL BUREAU-EOF = 'Y'
               OR APP-ID OF BUREAU-REC >= APP-ID OF LOANAPPL-REC
               OR IO-ERROR = 'Y'
               PERFORM READ-BUREAU
           END-PERFORM
           PERFORM UNTIL INCOME-EOF = 'Y'
               OR APP-ID OF INCOME-REC >= APP-ID OF LOANAPPL-REC
               OR IO-ERROR = 'Y'
               PERFORM READ-INCOME
           END-PERFORM.
      * Fill the output and apply the decision rules in order.
       MAKE-DECISION.
           MOVE SPACES TO DECIDED-REC
           MOVE APP-ID OF LOANAPPL-REC TO APP-ID OF DECIDED-REC
           MOVE NAME OF LOANAPPL-REC TO NAME OF DECIDED-REC
           MOVE LOAN-TYPE OF LOANAPPL-REC
             TO LOAN-TYPE OF DECIDED-REC
           MOVE LOAN-AMT OF LOANAPPL-REC
             TO LOAN-AMT OF DECIDED-REC
           MOVE ZERO TO INCOME-VALUE SCORE-VALUE
           IF INCOME-EOF NOT = 'Y'
               AND APP-ID OF INCOME-REC = APP-ID OF LOANAPPL-REC
               MOVE VERIFIED-INCOME OF INCOME-REC TO INCOME-VALUE
           END-IF
           IF BUREAU-EOF NOT = 'Y'
               AND APP-ID OF BUREAU-REC = APP-ID OF LOANAPPL-REC
               MOVE SCORE OF BUREAU-REC TO SCORE-VALUE
           END-IF
           MOVE INCOME-VALUE TO VERIFIED-INCOME OF DECIDED-REC
           MOVE SCORE-VALUE TO SCORE OF DECIDED-REC
           EVALUATE TRUE
               WHEN OTP-FLAG OF LOANAPPL-REC NOT = 'Y'
                   MOVE 'REJECTED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'OTP NOT VERIFIED' TO REASON OF DECIDED-REC
               WHEN KYC-EOF = 'Y'
                   MOVE 'REJECTED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'KYC FAILED' TO REASON OF DECIDED-REC
               WHEN APP-ID OF KYC-REC NOT = APP-ID OF LOANAPPL-REC
                   MOVE 'REJECTED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'KYC FAILED' TO REASON OF DECIDED-REC
               WHEN KYC-STATUS OF KYC-REC NOT = 'V'
                   MOVE 'REJECTED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'KYC FAILED' TO REASON OF DECIDED-REC
               WHEN BUREAU-EOF = 'Y'
                   MOVE 'REVIEW' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'NO BUREAU RECORD' TO REASON OF DECIDED-REC
               WHEN APP-ID OF BUREAU-REC NOT = APP-ID OF LOANAPPL-REC
                   MOVE 'REVIEW' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'NO BUREAU RECORD' TO REASON OF DECIDED-REC
               WHEN SCORE-VALUE < 650
                   MOVE 'REJECTED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'LOW CREDIT SCORE' TO REASON OF DECIDED-REC
               WHEN INCOME-EOF = 'Y'
                   MOVE 'REVIEW' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'NO INCOME RECORD' TO REASON OF DECIDED-REC
               WHEN APP-ID OF INCOME-REC NOT = APP-ID OF LOANAPPL-REC
                   MOVE 'REVIEW' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'NO INCOME RECORD' TO REASON OF DECIDED-REC
               WHEN OTHER
                   PERFORM CHECK-INCOME-RULES
           END-EVALUATE.
      * Check income mismatch and maximum loan amount rules.
       CHECK-INCOME-RULES.
           IF STATED-INCOME OF LOANAPPL-REC >= INCOME-VALUE
               COMPUTE INCOME-DIFF =
                   STATED-INCOME OF LOANAPPL-REC - INCOME-VALUE
           ELSE
               COMPUTE INCOME-DIFF =
                   INCOME-VALUE - STATED-INCOME OF LOANAPPL-REC
           END-IF
           COMPUTE DIFF-TIMES-100 = INCOME-DIFF * 100
           COMPUTE INCOME-TIMES-20 = INCOME-VALUE * 20
           COMPUTE INCOME-TIMES-5 = INCOME-VALUE * 5
           IF DIFF-TIMES-100 > INCOME-TIMES-20
               MOVE 'REVIEW' TO DECISION-STATUS OF DECIDED-REC
               MOVE 'INCOME MISMATCH' TO REASON OF DECIDED-REC
           ELSE
               IF LOAN-AMT OF LOANAPPL-REC > INCOME-TIMES-5
                   MOVE 'REJECTED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'AMOUNT EXCEEDS LIMIT'
                     TO REASON OF DECIDED-REC
               ELSE
                   MOVE 'APPROVED' TO DECISION-STATUS OF DECIDED-REC
                   MOVE 'MEETS CRITERIA' TO REASON OF DECIDED-REC
               END-IF
           END-IF.


