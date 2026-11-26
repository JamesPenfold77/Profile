# Tiger PRD sources

Plain-text sources for the Tiger PRDs in the folder above, and the script that builds them into Word documents with the Tiger PRD template styles.

| Source | Builds |
|---|---|
| `clinic-testing.txt` | `PRD- Tiger_ Clinic testing v1.1.docx` |
| `lab-orders-and-results.txt` | `PRD- Tiger_ Lab orders and results v1.0.docx` |
| `results-inbox-and-review.txt` | `PRD- Tiger_ Results inbox and review v1.0.docx` |
| `mental-health-intake-and-screening.txt` | `PRD- Tiger_ Mental health intake and screening v1.0.docx` |
| `mental-health-assessment-and-care-plan.txt` | `PRD- Tiger_ Mental health assessment and care plan v1.0.docx` |
| `mental-health-groups-and-community-programs.txt` | `PRD- Tiger_ Mental health groups and community programs v1.0.docx` |
| `mental-health-act.txt` | `PRD- Tiger_ Mental Health Act v1.0.docx` |
| `mental-health-transitions.txt` | `PRD- Tiger_ Mental health transitions of care v1.0.docx` |
| `mental-health-outside-agencies.txt` | `PRD- Tiger_ Mental health and outside agencies v1.0.docx` |
| `task-management.txt` | `PRD- Tiger_ Task management v1.0.docx` |
| `notifications.txt` | `PRD- Tiger_ Notifications v1.0.docx` |
| `clinic-testing-nwt-coverage-review.txt` | `PRD- Tiger_ Clinic testing v1.0 - NWT coverage review.docx` |

## Edit and rebuild

1. Edit the `.txt` source. The format is described at the top of `build.py`.
2. When the version changes, update the `SUB:` line and the output file name.
3. Close the document in Word, then run from the repository root:

```powershell
python -X utf8 "Customers/Tiger/PRD/src/build.py" "docs/PRD- Tiger_ Patient registration v1.3.docx" "Customers/Tiger/PRD/src/clinic-testing.txt" "Customers/Tiger/PRD/PRD- Tiger_ Clinic testing v1.1.docx"
```

The template supplies styles, page set-up and the footer; its body is replaced. Table column widths in a source must add up to 9632.

Edits made directly in Word are not copied back to these sources. Make changes in the `.txt` file, or copy Word edits back before the next rebuild.
