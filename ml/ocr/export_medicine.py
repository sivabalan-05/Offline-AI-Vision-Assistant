"""The two lists of medicine names for the app, in a form that is quick to read: one medicine in a line, a tab between the columns.

Usage: python ml/ocr/export_medicine.py     ->  app/assets/medicine/
The lists come from the Indian Medicine Dataset (MIT licence), see ml/data/make_medicine_names.py.
"""

import shutil

from medicine_match import BRANDS_CSV, INGREDIENTS_CSV, ROOT, read_csv

OUT = ROOT / "app" / "assets" / "medicine"


def main():
    OUT.mkdir(exist_ok=True)
    for name, path in (("ingredients", INGREDIENTS_CSV), ("brands", BRANDS_CSV)):
        rows = ["\t".join(row.values()) for row in read_csv(path)]
        assert all(row.count("\t") == 1 and "\n" not in row for row in rows), "a name must not hold a tab or a new line"
        (OUT / f"{name}.txt").write_text("\n".join(rows) + "\n", encoding="utf-8")
        print(name, len(rows), f"{(OUT / f'{name}.txt').stat().st_size / 1e6:.1f} MB")
    shutil.copy(ROOT / "data" / "medicine_LICENSE.txt", OUT / "LICENSE.txt")


if __name__ == "__main__":
    main()
