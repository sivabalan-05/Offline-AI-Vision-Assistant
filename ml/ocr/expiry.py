"""Pick the expiry date out of the OCR text of a medicine strip or box.

A strip shows two dates: when it was made and when it expires. Saying the wrong one is dangerous, so we say a date only if
  1. it stands right after "EXP" in the same line, and no later date is on the strip, or
  2. there is no "EXP" with a date, but two dates that are at least a year apart: then the later one is the expiry date.
  3. It is never a date that stands after "MFG" (made on): on a blurred strip that can be the only readable one.
  4. The OCR must be sure (SURE_DATE) at least once where it read that date.
In all other cases find_expiry says None, and the app says "Expiry date not clear".

Usage in code:   find_expiry([("MFG.JUL.2024", 0.95), ("EXP.JUN.2027", 0.97)])  ->  (2027, 6)
"""

import re

SURE_DATE = 0.9  # on 120 drawn strips the only wrong date had 0.89, nearly all right ones 0.92 or more
SHORTEST_LIFE = 12  # months between the two dates; nearer ones are from two strips in one photo, or misread
MADE = re.compile(r"M[FE][GDC]|PKD|MANUF")  # "MFG" is often read as "MEG"
MONTHS = "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split()
YEAR = r"(20[1-4]\d|[1-4]\d)(?!\d)"
DAY_TOO = re.compile(r"(?<!\d)(\d\d)([/.\-])(\d\d)\2" + YEAR)  # "30/06/2027": the day is not needed
NUMBERS = re.compile(r"(?<!\d)(0?[1-9]|1[0-2])\s*(?:[/\-]\s*(?=\d\d(?!\d))|[/.\-\s]\s*(?=20\d\d))" + YEAR)  # 06/27, 06.2027
WORDS = re.compile("(" + "|".join(MONTHS) + r")[A-Z]*[\s.,/\-]*" + YEAR)  # JUN.2027, JUNE 27


def dates(text):
    """All dates in a text as (year, month): first those in numbers, then those with the name of the month."""
    # In India the day comes first. Only if the second number cannot be a month, it is the American way: 06/30/2027.
    text = DAY_TOO.sub(lambda m: f"{m[3] if int(m[3]) <= 12 else m[1]}/{m[4]}", text.upper())
    year = lambda y: int(y) if len(y) == 4 else 2000 + int(y)  # noqa: E731
    return ([(year(m[2]), int(m[1])) for m in NUMBERS.finditer(text)]
            + [(year(m[2]), MONTHS.index(m[1]) + 1) for m in WORDS.finditer(text)])


def find_expiry(texts):
    """(year, month) or None, from pairs of (text, OCR score)."""
    found, made, marked = {}, set(), set()  # found: date -> best OCR score; made: after MFG; marked: after EXP
    for text, score in texts:
        before, exp, after = text.upper().partition("EXP")
        for date in dates(text):
            found[date] = max(score, found.get(date, 0))
        if MADE.search(before):
            made.update(dates(before))
        if exp:
            marked.update(dates(after)[:1])
    if not found:
        return None
    last = max(found)
    if marked:
        clear = marked == {last}
    else:
        months = sorted(year * 12 + month for year, month in found)
        clear = months[-1] - months[0] >= SHORTEST_LIFE
    return last if clear and last not in made and found[last] >= SURE_DATE else None
