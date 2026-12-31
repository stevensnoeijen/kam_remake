#!/usr/bin/env python3
"""Regenerate the Lazarus form KM_FormMain.lfm from the Delphi KM_FormMain.dfm.

The .dfm is the source of truth. Run this after changing it:
    python3 tools/dfm2lfm.py
"""
import pathlib
import re

FORMS = pathlib.Path(__file__).resolve().parent.parent / 'src' / 'forms'

# Single line VCL properties which LCL (and KM_CategoryPanels) do not have
VCL_ONLY = re.compile(
    r'^\s*(TextHeight|DoubleBuffered|ParentDoubleBuffered|Explicit(Left|Top|Width|Height)|Ctl3D|ParentCtl3D|ThumbLength'
    r'|HeaderFont\.\w+|HeaderHeight|HeaderStyle)\s*=')


def main():
    dfm = (FORMS / 'KM_FormMain.dfm').read_bytes().decode('latin-1')
    lfm = ''.join(line for line in dfm.splitlines(keepends=True) if not VCL_ONLY.match(line))
    (FORMS / 'KM_FormMain.lfm').write_bytes(lfm.encode('latin-1'))


if __name__ == '__main__':
    main()
