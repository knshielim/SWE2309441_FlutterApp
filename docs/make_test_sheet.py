# Builds docs/HavaPaw_Household_Test_Sheet.pdf: a printable sheet for the short household test.
from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

OUT = Path(__file__).resolve().parent / "HavaPaw_Household_Test_Sheet.pdf"
TEAL = colors.HexColor("#0F766E")
LIGHT = colors.HexColor("#E6F4F1")

ss = getSampleStyleSheet()
H1 = ParagraphStyle("h1", parent=ss["Title"], fontSize=18, textColor=TEAL, spaceAfter=2)
H2 = ParagraphStyle("h2", parent=ss["Heading2"], fontSize=12.5, textColor=TEAL, spaceBefore=5, spaceAfter=3)
BODY = ParagraphStyle("b", parent=ss["BodyText"], fontSize=9.5, leading=12.5)
SMALL = ParagraphStyle("s", parent=BODY, fontSize=8.5, leading=11, textColor=colors.HexColor("#475569"))
CELL = ParagraphStyle("c", parent=BODY, fontSize=9, leading=11.5)
CELLB = ParagraphStyle("cb", parent=CELL, fontName="Helvetica-Bold", textColor=colors.white)

W = A4[0] - 30 * mm


def table(header, rows, widths, row_h=None):
    data = [[Paragraph(h, CELLB) for h in header]]
    data += [[Paragraph(c, CELL) if isinstance(c, str) else c for c in r] for r in rows]
    t = Table(data, colWidths=[w * W for w in widths],
              rowHeights=[None] + [row_h] * len(rows) if row_h else None, repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), TEAL),
        ("GRID", (0, 0), (-1, -1), 0.6, colors.HexColor("#94A3B8")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F8FAFC")]),
        ("TOPPADDING", (0, 0), (-1, -1), 4), ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    return t


def box(text):
    return text


story = [
    Paragraph("HavaPaw Household Test Sheet", H1),
    Paragraph("Short-term test of the smart collar with a real pet (about 2 to 3 hours).", SMALL),
    Spacer(1, 6),
    table(["Detail", "Value", "Detail", "Value"], [
        ["Date", "", "Pet name", ""],
        ["Tester", "", "Breed / weight", ""],
        ["Collar ID", "HavaPaw-ESP32-7BCC", "App version / build", ""],
        ["Start time", "", "End time", ""],
        ["Battery at start (%)", "", "Battery at end (%)", ""],
        ["Wi-Fi network (2.4 GHz)", "", "Location", "Home"],
    ], [0.22, 0.28, 0.22, 0.28], row_h=8 * mm),

    Paragraph("1. Before starting", H2),
    table(["Check", "Done"], [
        [box("Battery fully charged"), ""],
        [box("All exposed pins and joints taped or covered; EN to GND wire on the old board secure"), ""],
        [box("Sensors (MAX30102, DS18B20) face the skin under the neck; GPS antenna faces up"), ""],
        [box("Collar fit: two fingers fit under the strap"), ""],
        [box("Latest app installed; pet's collar ID is HavaPaw-ESP32-7BCC"), ""],
        [box("Readings appear on the Home screen within 5 minutes of switching on"), ""],
        [box("Small geofence zone set up around the home (for the walk test)"), ""],
    ], [0.85, 0.15], row_h=7 * mm),
    Spacer(1, 4),
    Paragraph("Screenshots to take: Home live readings, Health Trends (2 h), AI Insights, Virtual Vet answer, "
              "journal, emergency share dialog, geofence alert, vet PDF.", SMALL),

    Paragraph("2. Heart rate: app vs. manual count", H2),
    Paragraph("Count the pulse (inner thigh or chest) for 15 seconds and multiply by 4. "
              "Read the app value at the same moment. Difference = app minus manual.", SMALL),
    Spacer(1, 3),
    table(["#", "Time", "Activity", "App HR (bpm)", "Manual HR (bpm)", "Difference"], [
        ["1", "", "Resting", "", "", ""],
        ["2", "", "Resting", "", "", ""],
        ["3", "", "Resting", "", "", ""],
        ["4", "", "After play / walk", "", "", ""],
        ["5", "", "After play / walk", "", "", ""],
    ], [0.06, 0.13, 0.25, 0.18, 0.2, 0.18], row_h=8 * mm),

    Paragraph("3. Temperature", H2),
    Paragraph("The collar measures skin temperature, which is lower than core body temperature.", SMALL),
    Spacer(1, 3),
    table(["Time", "Activity", "App temperature (°C)", "Reference (°C, if any)", "Notes"], [
        ["", "", "", "", ""], ["", "", "", "", ""], ["", "", "", "", ""],
    ], [0.13, 0.2, 0.2, 0.2, 0.27], row_h=8 * mm),

    Paragraph("4. Activity and steps", H2),
    table(["Time", "Activity and duration", "App steps", "Counted steps", "App active minutes", "Notes"], [
        ["", "Walk", "", "", "", ""], ["", "Play", "", "", "", ""], ["", "", "", "", "", ""],
    ], [0.11, 0.24, 0.13, 0.15, 0.17, 0.2], row_h=8 * mm),

    Paragraph("5. Feature checks", H2),
    table(["Test", "How", "Expected result", "Worked? Y / N", "Notes (time, delay)"], [
        ["Collar-off detection", "Take collar off for 5 minutes", "App shows collar not worn", "", ""],
        ["GPS fix", "10 minutes outdoors", "Position shown on the map", "", ""],
        ["Geofence alert", "Walk out of the zone", "Notification received", "", ""],
        ["Emergency: Share Location", "Activate, then tap Share Location", "Maps link copied and opens the right place", "", ""],
        ["Abnormal-status alert", "Note any alert that appears", "Alert and \"why this status\" explanation", "", ""],
        ["Virtual Vet", "Ask one question", "Answer that uses the pet's readings", "", ""],
        ["Health Trends", "Open the 2 h view", "Charts show today's data", "", ""],
        ["Vet PDF report", "Export at the end", "PDF opens with today's data", "", ""],
    ], [0.17, 0.2, 0.25, 0.12, 0.26], row_h=8.5 * mm),

    Paragraph("6. Battery and connection log", H2),
    table(["Time", "Battery (%)", "Latest reading time in app", "Any gap or reset? Notes"], [
        ["", "", "", ""], ["", "", "", ""], ["", "", "", ""],
    ], [0.15, 0.15, 0.3, 0.4], row_h=7.5 * mm),

    Paragraph("7. Pet comfort and safety", H2),
    table(["Observation", "Notes"], [
        [box("Pet stayed calm with the collar on (no constant scratching or pawing)"), ""],
        [box("Collar and enclosure stayed cool to the touch"), ""],
        [box("Collar stayed in place (sensors kept skin contact)"), ""],
        [box("Supervised the whole time; breaks taken if needed"), ""],
    ], [0.6, 0.4], row_h=7 * mm),

    Paragraph("8. Summary", H2),
    table(["Item", "Notes"], [
        ["What worked well", ""], ["What did not work / problems", ""], ["Improvements for next time", ""],
    ], [0.3, 0.7], row_h=11 * mm),
]

SimpleDocTemplate(str(OUT), pagesize=A4, leftMargin=15 * mm, rightMargin=15 * mm,
                  topMargin=14 * mm, bottomMargin=14 * mm,
                  title="HavaPaw Household Test Sheet").build(story)
print(f"Wrote {OUT}")
