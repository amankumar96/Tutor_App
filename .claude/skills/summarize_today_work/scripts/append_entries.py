"""Append rows to the project's Documents/work-log.xlsx "Log" sheet.

Usage:
    python append_entries.py <entries.json>

entries.json is a JSON array of objects, each with keys:
    date (YYYY-MM-DD), area, task, description, status ("Done" | "Pending" | "Blocked")

Creates the workbook (with header + formatting) if it doesn't exist yet,
otherwise appends to the existing sheet without touching prior rows.
"""

import json
import sys
from pathlib import Path

import openpyxl
from openpyxl.styles import Alignment, Font, PatternFill

LOG_PATH = Path(__file__).resolve().parents[4] / "Documents" / "work-log.xlsx"
HEADERS = ["Date", "Area", "Task", "Description", "Status"]
STATUS_COLORS = {
    "Done": Font(color="006100"),
    "Pending": Font(color="9C5700"),
    "Blocked": Font(color="9C0006"),
}


def new_workbook():
    wb = openpyxl.Workbook()
    ws = wb.active
    ws.title = "Log"
    ws.append(HEADERS)

    header_font = Font(bold=True)
    header_fill = PatternFill(start_color="DDEBF7", end_color="DDEBF7", fill_type="solid")
    for col_idx in range(1, len(HEADERS) + 1):
        cell = ws.cell(row=1, column=col_idx)
        cell.font = header_font
        cell.fill = header_fill
        cell.alignment = Alignment(vertical="center")

    ws.freeze_panes = "A2"
    widths = {"A": 12, "B": 18, "C": 32, "D": 90, "E": 10}
    for col, width in widths.items():
        ws.column_dimensions[col].width = width

    return wb, ws


def append_rows(ws, entries):
    for entry in entries:
        row = [
            entry["date"],
            entry["area"],
            entry["task"],
            entry["description"],
            entry["status"],
        ]
        ws.append(row)
        row_idx = ws.max_row

        for col_idx in range(1, len(HEADERS) + 1):
            cell = ws.cell(row=row_idx, column=col_idx)
            cell.alignment = Alignment(vertical="top", wrap_text=(col_idx == 4))

        status_cell = ws.cell(row=row_idx, column=5)
        if status_cell.value in STATUS_COLORS:
            status_cell.font = STATUS_COLORS[status_cell.value]


def main():
    if len(sys.argv) != 2:
        print("Usage: python append_entries.py <entries.json>", file=sys.stderr)
        sys.exit(1)

    entries_path = Path(sys.argv[1])
    entries = json.loads(entries_path.read_text(encoding="utf-8"))

    if LOG_PATH.exists():
        wb = openpyxl.load_workbook(LOG_PATH)
        ws = wb["Log"] if "Log" in wb.sheetnames else wb.active
    else:
        LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
        wb, ws = new_workbook()

    append_rows(ws, entries)
    wb.save(LOG_PATH)
    print(f"Appended {len(entries)} row(s) to {LOG_PATH}")


if __name__ == "__main__":
    main()
