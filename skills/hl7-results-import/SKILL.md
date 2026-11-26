---
name: hl7-results-import
description: Generating HL7 v2 ORU^R01 pathology/point-of-care result files that Profile's PathWest importer will accept and match, and diagnosing results that land in Unmatched transactions. Use when writing test-result HL7 (patient, QC or EQA results), importing results from a form macro, or when imported results do not match a patient or provider.
---

# Skill: HL7 results import into Profile (PathWest importer)

Learned on the PCOT point-of-care demo (Nov 2026). Generators:
`Profile/Customers/PCOT/src/gen_resp_hl7.py` (patient results) and `gen_qc_hl7.py`
(QC/EQA results for dummy QC patients). Importer source:
`Profile/Common/Business/UBHL7AUSPathWestImport.pas`; patient matching is
`FindPatient` in `UBCDO_LoadUtils.pas`.

## 1. Message layout that imports (confirmed)

```
MSH|^~\&|POCTLAB|PathWest||PROFILE|<yyyymmddhhnnss+1100>||ORU^R01|<unique id>|P|2.3.1
PID|1||||SURNAME^FIRSTNAME||<yyyymmdd>|<M/F/U>|||<street>^^<suburb>^<state>^<postcode>
ORC|RE
OBR|1|<placer>|<unique filler>|<LOINC>^<text>^LN^<local>^<local text>||<collected>|<collected>|||||||<received>||<DOC>||||<DOC>||<reported>||MB|F||^^^<yyyymmdd>
OBX|1|ST|<LOINC>^<text>^LN^<local>^<local text>||Detected||Not Detected|A|||F|||<reported>
OBX|n|FT|REPORT^^LN||<report text, \.br\ for new lines>||||||F
```

- **MSH-4 must be `PathWest`.** Any other sending facility and the PathWest importer
  ignores the file, and a stricter importer rejects it (it fails on `ORC|RE`).
- **Segments end with CR only** (no LF). Write the file with `newline=''` in Python, and read
  it the same way: text mode turns the CRs into LFs.
- **MSH-10 and OBR-3 must be unique per message.** OBR-3 is the request key; a repeat
  overwrites or merges. Use a separate range per generator (e.g. LAB1..., LAB2...).
- **OBX values are stored as raw text.** Use `ST` with "Detected" / "Not Detected", not `CE`.
- **Leave PID-2/3/4 empty** and match on demographics. A `PCOT00001`-style ID in PID is
  turned into file number "1".
- Extra local OBX rows (e.g. `OBX|n|ST|QCTYPE^QC type^L||QC`) import alongside the
  analytes. A dashboard can read them back. How they are stored (concept code versus name) is
  unconfirmed, so read both.
- Files are ANSI (cp1252).

## 2. Patient matching

Practice Preferences sets the matching fields (seen: DOB always, plus Last Name, First Name,
Sex; optional IHI, File Number). Case does not matter: upper-case PID names match
mixed-case Profile names.

- **A space in the first name breaks the match (confirmed 06-Nov-26).** QC patients named
  `QCPATIENT, NSWClinic One` ... `NSWClinic Seven` stayed in Unmatched, with all of them
  offered as Best Guess, even with Sex unticked. Renaming them to `NSWClinicOne` etc. (and
  sending `QCPATIENT^NSWCLINICONE`) matched at once. For dummy or system patients, keep each
  name part one word.
- If two patients share surname, first name, DOB and sex, neither matches. Make dummy
  patients differ in the name itself.
- PID-8 sex `U` is accepted (the importer validates M, F, U, I, O) and matched a Profile
  patient whose sex is U.
- Results that fail to match go to **Unmatched transactions** (italics = patient or provider
  not matched). They are not rematched automatically after you fix the patient. Delete them,
  then import the files again.

## 3. Provider matching (OBR-16, OBR-28)

- Send `CODE^SURNAME^FIRST^^^DR^^^^^^^PR`.
- With Practice Preferences > Receiving Provider = **Surname only**, the surname matches.
  With ID on, the importer matches only on `PPPU_REFERENCECODE` (the provider's Reference
  Code), not the provider Code, and has no surname fallback.
- Two providers with the same surname fail unless one of them is dominant.
- No matching provider in OBR-16 gives a matched patient with the provider in italics.
  `SearchByDoctor` falls back to the patient's usual clinician.

## 4. Importing from a form macro

`Profile.Hl7File2Cdo(inDir, ackDir, errDir, "", "", "", True, False)` runs the same importer
as the UI (`UBFlatFileImport.MacroImportFlatFilesInternal`). It returns an empty collection,
so treat "file moved to `In\Processed` and no error file" as success. Example: PCOT
`Form Template - PoCT LFA Result Entry` (`src/lfa/OnbtnSaveMClick.vbs`).

**"^^^" is the CDO macro line separator.** Inside a form macro, build any run of three or
more carets with `String(3, "^")`, never as a literal.

## 5. Reading results back

- Pathology results are CDO transactions: `aPatient.LoadCDOTransactions(aFilter)` with
  `aFilter.Group = 2`. In an IE page use `window.external.profile.CreateCDOTransactionFilter`;
  in a macro use the global `CreateCDOTransactionFilter`.
- Walk `aTrans.Observations(1)` recursively. The OBR-4 panel term sits on the request HRC,
  and the analytes are HRIs, so tell assays apart by their analyte codes.
- **Raw HL7 is kept and readable from COM** (from source, 06-Nov-26; untested in Profile):
  `Set aRaws = aTrans.LoadRawMessages(0)` (0 = all versions, newest first; n = latest n)
  → `aRaws.Count`, `aRaws.Item(i).Message` (the text), `.Date` (import time), `.Version`
  (transaction version). The importer stores the **whole imported file** per transaction
  (`UBCDO_RawData.AddCDORawData`, table `CDO_RAWDATA`), so keep one message per file if you
  want to resend a single result. Source file name is stored but not exposed. The UI equivalent
  is "See Raw Message..." in the Clinical Record. Source: `USCDOTransactionRawMessage.pas`.
- Write a patient audit entry from a macro with `Profile.EMRAuditLogAddEntry(aPatientID, "text")`
  (e.g. to log a resend).
- Reload a transaction by its key with `Profile.LoadCDOTransaction(aTrans.CID, aTrans.ID)`.
- Example: PCOT `Form Template - PoCT Result Delivery` (`Profile/Customers/PCOT/src/build_delivery.py`,
  `src/delivery/delivery.vbs`). It routes results by clinic (`routing.csv`), writes the stored HL7 to
  destination folders, logs and audits each send, and resends. The file writes are done in the
  macro engine with FileSystemObject, not in an IE page, because FSO in the form's IE page is
  untested and may be blocked. Stub-verified only (06-Nov-26).
- In a Patient Group filter ("Any HRI" / "Most Recent HRI"), select the OBX result term
  (e.g. 94500-6 in the PATHWEST termset), never the OBR-4 panel term.

## 6. Test data hygiene

Sample HL7 files from a customer may hold real patient data. Read only their structure. Mark
generated reports "SAMPLE TEST MESSAGE - NOT A REAL RESULT" and use dummy patients.
